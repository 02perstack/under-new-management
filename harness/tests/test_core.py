import json
import os
from pathlib import Path
import sqlite3
import sys
import tempfile
import unittest
from unittest.mock import patch

from harness.core import (Ledger, digest, encoded, execute, plan, read_json, recover,
                          release_status, run_task, safe_path, source_digest,
                          source_manifest, trace_errors, validate_evidence, write_json)


class HarnessTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root/'harness').mkdir()
        (self.root/'one_tests.gd').write_text('fixture')
        write_json(self.root/'harness/config.json', {'godot_suites':['one_tests.gd']})
        self.requirement = dict(id='HAR-001',description='fixture',release='phase-1',owner='test',
                                acceptance='runs',status='open',next_action='verify',
                                tests=['one_tests.gd'],sources=[],dependencies=[])
        write_json(self.root/'harness/requirements.json',[self.requirement])
        self.ledger = Ledger(self.root/'harness/state/ledger.sqlite3')

    def evidence(self):
        directory = self.root/'harness/evidence/run'
        directory.mkdir(parents=True)
        gates=[]
        for name in ['trace','harness-tests','godot-import','one_tests.gd']:
            log=directory/(name+'.log'); log.write_text('PASS')
            gates.append(dict(name=name,passed=True,exit_code=0,log=log.name,log_sha256=digest(log.read_bytes())))
        report=dict(passed=True,source_unchanged=True,source_sha256=source_digest(self.root),gates=gates)
        path=directory/'report.json'; write_json(path,report)
        return path

    def task(self, **kwargs): plan(self.ledger,'test',['HAR-001'],self.root,**kwargs)

    def test_trace_valid(self): self.assertEqual([],trace_errors(self.root))

    def test_trace_missing_and_duplicate(self):
        self.requirement['tests']=['missing.gd']
        write_json(self.root/'harness/requirements.json',[self.requirement,self.requirement])
        self.assertGreaterEqual(len(trace_errors(self.root)),2)

    def test_trace_suite_drift(self):
        (self.root/'two_tests.gd').write_text('new')
        self.assertTrue(trace_errors(self.root))

    def test_path_escape(self):
        with self.assertRaises(ValueError): safe_path(self.root,'../outside')

    def test_ledger_survives_restart(self):
        self.task()
        self.assertEqual('planned',Ledger(self.ledger.path).task('test')['state'])

    def test_ledger_rejects_duplicate_and_stale_writer(self):
        self.task()
        with self.assertRaises(ValueError): self.task()
        self.ledger.append(dict(task='test',state='running'),'planned')
        with self.assertRaises(ValueError): Ledger(self.ledger.path).append(dict(task='test',state='running'),'planned')

    def test_ledger_append_only(self):
        self.task()
        with self.ledger.connect() as db:
            with self.assertRaises(sqlite3.IntegrityError): db.execute('DELETE FROM events')
            with self.assertRaises(sqlite3.IntegrityError): db.execute("UPDATE events SET payload='{}'")

    def test_ledger_detects_corruption(self):
        self.task()
        with self.ledger.connect() as db:
            db.execute('DROP TRIGGER no_update')
            db.execute("UPDATE events SET payload='{}'")
        with self.assertRaises(ValueError): self.ledger.events()

    def test_plan_unknown_requirements(self):
        with self.assertRaises(ValueError): plan(self.ledger,'test',['NOPE'],self.root)

    def test_plan_invalid_budgets(self):
        with self.assertRaises(ValueError): self.task(max_attempts=0)
        with self.assertRaises(ValueError): self.task(budget_seconds=0)

    def test_interruption_recovery(self):
        self.task(); self.ledger.append(dict(task='test',state='running'),'planned')
        recover(self.ledger,'test')
        self.assertEqual('blocked',self.ledger.task('test')['state'])
        with self.assertRaises(ValueError): run_task(self.ledger,'test',self.root)

    def test_accepts_current_evidence(self): validate_evidence(self.evidence(),self.root)

    def test_rejects_stale_source(self):
        path=self.evidence(); (self.root/'one_tests.gd').write_text('changed')
        with self.assertRaisesRegex(ValueError,'stale'): validate_evidence(path,self.root)

    def test_rejects_changed_log(self):
        path=self.evidence(); (path.parent/'trace.log').write_text('forged')
        with self.assertRaisesRegex(ValueError,'log changed'): validate_evidence(path,self.root)

    def test_rejects_incomplete_evidence(self):
        path=self.evidence(); report=read_json(path); report['gates'].pop(); write_json(path,report)
        with self.assertRaisesRegex(ValueError,'Incomplete'): validate_evidence(path,self.root)

    def test_rejects_duplicate_gate(self):
        path=self.evidence(); report=read_json(path); report['gates'][0]=report['gates'][1]; write_json(path,report)
        with self.assertRaises(ValueError): validate_evidence(path,self.root)

    def test_rejects_failed_gate_even_with_top_level_pass(self):
        path=self.evidence(); report=read_json(path); report['gates'][0]['exit_code']=1; write_json(path,report)
        with self.assertRaises(ValueError): validate_evidence(path,self.root)

    def test_worker_cannot_skip_verification(self):
        self.task()
        with patch('harness.core.verify',side_effect=RuntimeError('test failure')):
            result=run_task(self.ledger,'test',self.root)
        self.assertEqual('blocked',result['state'])
        self.assertEqual(1,result['attempts'])

    def test_verified_transition_with_evidence(self):
        self.task(); path=self.evidence()
        with patch('harness.core.verify',return_value=path): result=run_task(self.ledger,'test',self.root)
        self.assertEqual('verified',result['state'])
        self.assertEqual(['planned','running','verifying','verified'],[e['state'] for e in self.ledger.events()])

    def test_attempt_limit(self):
        self.task(max_attempts=1)
        with patch('harness.core.verify',side_effect=RuntimeError('failure')): run_task(self.ledger,'test',self.root)
        with self.assertRaisesRegex(ValueError,'Attempt'): run_task(self.ledger,'test',self.root)

    def test_real_process_error_despite_zero_exit(self):
        result=execute([sys.executable,'-c',"print('SCRIPT ERROR: broken'); print('PASS')"],self.root,os.environ.copy(),5,self.root/'error.log',dict(pattern='PASS',count=1))
        self.assertFalse(result['passed']); self.assertEqual(0,result['exit_code'])

    def test_real_process_missing_completion(self):
        result=execute([sys.executable,'-c',"print('started')"],self.root,os.environ.copy(),5,self.root/'missing.log',dict(pattern='PASS',count=1))
        self.assertFalse(result['passed'])

    def test_real_process_timeout(self):
        result=execute([sys.executable,'-c','import time; time.sleep(5)'],self.root,os.environ.copy(),0.1,self.root/'timeout.log')
        self.assertTrue(result['timeout']); self.assertFalse(result['passed'])

    def test_real_process_success(self):
        result=execute([sys.executable,'-c',"print('PASS')"],self.root,os.environ.copy(),5,self.root/'success.log',dict(pattern='PASS',count=1))
        self.assertTrue(result['passed'])

    def test_evidence_and_state_do_not_change_source(self):
        before=source_digest(self.root); self.task(); self.evidence()
        self.assertEqual(before,source_digest(self.root))

    def test_release_fails_closed(self):
        write_json(self.root/'harness/release-gates.json',[])
        self.assertFalse(release_status(self.root)['release_verified'])



if __name__ == '__main__': unittest.main()
