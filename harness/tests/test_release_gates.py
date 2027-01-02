import tempfile
import io
import json
from contextlib import redirect_stdout, redirect_stderr
from unittest.mock import patch
import unittest
from pathlib import Path

from harness import release_record
from harness.core import ROOT, digest, release_status, source_digest, write_json, GATE_EVIDENCE
import harness.core as core
from harness.__main__ import main


class ReleaseGateTests(unittest.TestCase):
    def setUp(self):
        t = tempfile.TemporaryDirectory(); self.addCleanup(t.cleanup)
        self.root = Path(t.name)
        (self.root/'harness/runtime').mkdir(parents=True)
        (self.root/'harness/config.json').write_text('{"godot_suites":[]}')
        self.pkg = self.root/'harness/runtime/game.zip'; self.pkg.write_bytes(b'package-v1')
        self.policy = [dict(id=i, status='open') for i in ['GAME-ROUTE', 'GAME-ACCEPTANCE', 'ARTIFACTS', 'PLATFORMS']] + \
                      [dict(id='V2', status='blocked'), dict(id='V3', status='blocked')]

    def art(self):
        return [dict(path='harness/runtime/game.zip', sha256=digest(self.pkg.read_bytes()))]

    def human(self, kind, **over):
        rec = dict(type=kind, passed=True, source_sha256=source_digest(self.root), reviewer='facilitator',
                   recorded_by='integrator', observations=['ok'], artifacts=self.art()); rec.update(over); return rec

    def route_report(self):  # a real verification report, as validate_evidence requires
        d = self.root/'harness/evidence/run'; d.mkdir(parents=True, exist_ok=True)
        gates = []
        for n in ['trace', 'harness-tests', 'godot-import']:
            (d/(n+'.log')).write_text('PASS')
            gates.append(dict(name=n, passed=True, exit_code=0, log=n+'.log', log_sha256=digest(b'PASS')))
        write_json(d/'report.json', dict(passed=True, source_unchanged=True, source_sha256=source_digest(self.root), gates=gates))
        return 'harness/evidence/run/report.json'

    def verify_gate(self, gate_id, record=None, name=None):
        g = next(g for g in self.policy if g['id'] == gate_id)
        path = 'harness/evidence/%s.json' % (name or gate_id)
        if record is not None: write_json(self.root/path, record)
        g.update(status='verified', evidence=path)

    def all_v1(self, **over):
        self.verify_gate('GAME-ROUTE'); self.policy[0]['evidence'] = self.route_report()
        self.verify_gate('GAME-ACCEPTANCE', self.human('human-acceptance', **over))
        self.verify_gate('ARTIFACTS', self.human('artifact-acceptance', **over))
        self.verify_gate('PLATFORMS', self.human('platform-acceptance', **over))

    def status(self, release='v1'):
        write_json(self.root/'harness/release-gates.json', self.policy); return release_status(self.root, release)

    def reasons(self, s): return {b['id']: b['reason'] for b in s['blockers']}

    def test_v1_passes_while_later_gates_blocked(self):
        self.all_v1(); s = self.status()
        self.assertTrue(s['release_verified'], s['blockers'])
        self.assertFalse(self.status('v2')['release_verified'])

    def test_the_record_of_a_version_names_only_people_who_signed(self):
        manifest = dict(version='1.0.0', build=1, commit='c0ffee', source_sha256='ab', packages={'game.zip': dict(sha256='cd')})
        (self.root/'docs').mkdir(); (self.root/'docs/V1_RELEASE_CHECKLIST.md').write_text('| [ ] Clean system, [read](NOTES.md) and [log](../CHANGELOG.md) | open |\n| [x] Trace | done |\n')
        self.all_v1(reviewer='Sam Tester'); self.assertTrue(self.status()['release_verified'])
        page = release_record.text(self.root, manifest)
        self.assertEqual(3, page.count('Sam Tester (reviewer)')); self.assertNotIn(release_record.NOBODY, page)
        self.assertIn('- Clean system, [read]({0}/docs/NOTES.md) and [log]({0}/CHANGELOG.md)'.format(release_record.SOURCE + '/c0ffee'), page); self.assertIn('1 points', page); self.assertNotIn('Trace', page)
        self.verify_gate('PLATFORMS', self.human('platform-acceptance', reviewer='integrator'))  # signed by whoever recorded it
        self.status(); page = release_record.text(self.root, manifest)
        self.assertNotIn('for PLATFORMS', page); self.assertIn('| PLATFORMS | open: No independent reviewer record |', page)
        self.assertIn('**not a release**', page)
        self.policy = [dict(id=g['id'], status='open') for g in self.policy]; self.status()
        self.assertIn(release_record.NOBODY, release_record.text(self.root, manifest))

    def test_the_record_of_a_version_says_what_changed_and_where_to_report_a_fault(self):
        (self.root/'CHANGELOG.md').write_text('# Changelog\n\n## Unreleased\n\n- Later work.\n\n## 1.0.0 (3 May 2027)\n\nFirst.\n\n- A calmer floor.\n- A new desk. See [Desks](docs/DESKS.md#new) and [the site](https://example.org/a.md).\n\n## 0.9.0\n\n- Old work.\n')
        self.status()
        page = lambda version: release_record.text(self.root, dict(version=version, build=1, commit='c0ffee', source_sha256='ab', packages={}))
        frozen = page('1.0.0')
        self.assertIn('## What changed\n\n- A calmer floor.\n- A new desk. See [Desks](https://github.com/02perstack/under-new-management/blob/c0ffee/docs/DESKS.md#new) and [the site](https://example.org/a.md).\n\n##', frozen)
        self.assertIn('- Later work.', page('1.0.1')); self.assertIn('no section for this version', page('1.0.1'))
        for contact in (release_record.ISSUES, release_record.ADVISORIES, 'Name version 1.0.0'): self.assertIn(contact, frozen)
        # The two addresses are the ones the project's own pages give.
        self.assertIn(release_record.ADVISORIES, (ROOT/'SECURITY.md').read_text(encoding='utf-8'))
        self.assertIn(release_record.ISSUES, (ROOT/'docs/SUPPORT_GUIDE.md').read_text(encoding='utf-8'))

    def test_the_support_promise_says_who_approved_it_and_the_guide_leads_to_it(self):
        section = (ROOT/'docs/MAINTENANCE.md').read_text(encoding='utf-8').split('## Support for a frozen version', 1)[1].split('\n## ', 1)[0]
        for words in (r'\*\*Approved by the owner on \d+ \w+ \d{4}', r'at least \d+ months', r'\*\*No time to fix is promised', r'\*\*Not promised:\*\*'):
            self.assertRegex(section, words)
        self.assertIn('MAINTENANCE.md#support-for-a-frozen-version', (ROOT/'docs/SUPPORT_GUIDE.md').read_text(encoding='utf-8'))

    def test_malformed_policy_fails_closed(self):
        (self.root/'harness/release-gates.json').write_text('{not json')
        self.assertFalse(release_status(self.root)['release_verified'])
        write_json(self.root/'harness/release-gates.json', {'id': 'GAME-ROUTE'})
        self.assertFalse(release_status(self.root)['release_verified'])

    def test_unknown_release_is_an_error(self):
        with self.assertRaises(ValueError): release_status(self.root, 'v9')

    def test_missing_required_gate(self):
        self.all_v1(); self.policy = [g for g in self.policy if g['id'] != 'PLATFORMS']
        self.assertEqual('Required gate missing', self.reasons(self.status())['PLATFORMS'])

    def test_duplicate_and_unknown_gate(self):
        self.all_v1(); self.policy.append(dict(self.policy[1])); self.policy.append(dict(id='EXTRA', status='verified'))
        r = self.reasons(self.status())
        self.assertIn('GAME-ACCEPTANCE', r); self.assertIn('EXTRA', r)

    def test_generic_passed_json_does_not_certify_human_gate(self):
        self.all_v1(); self.verify_gate('GAME-ACCEPTANCE', dict(passed=True, source_sha256=source_digest(self.root)))
        self.assertIn('GAME-ACCEPTANCE', self.reasons(self.status()))

    def test_wrong_evidence_type(self):
        self.all_v1(); self.verify_gate('PLATFORMS', self.human('human-acceptance'))
        self.assertIn('Wrong evidence type', self.reasons(self.status())['PLATFORMS'])

    def test_stale_digest(self):
        self.all_v1(source_sha256='0'*64)
        self.assertIn('Stale', self.reasons(self.status())['GAME-ACCEPTANCE'])

    def test_self_reviewed_is_not_independent(self):
        self.all_v1(); self.verify_gate('GAME-ACCEPTANCE', self.human('human-acceptance', reviewer='integrator'))
        self.assertIn('independent', self.reasons(self.status())['GAME-ACCEPTANCE'])

    def test_changed_package_invalidates_artifact_gate(self):
        self.all_v1(); self.assertTrue(self.status()['release_verified'])
        self.pkg.write_bytes(b'tampered'); r = self.reasons(self.status())
        self.assertIn('ARTIFACTS', r); self.assertIn('PLATFORMS', r)

    def test_v2_needs_frozen_predecessor(self):
        self.all_v1(); self.verify_gate('V2', self.human('platform-acceptance'))
        self.assertIn('V1', self.reasons(self.status('v2')))
        freeze = dict(type='release-freeze', release='v1', commit='abc', approved_by='owner', artifacts=self.art())
        write_json(self.root/'harness/evidence/freeze-v1.json', freeze)
        next(g for g in self.policy if g['id'] == 'V2')['predecessor_freeze'] = 'harness/evidence/freeze-v1.json'
        self.assertTrue(self.status('v2')['release_verified'], self.status('v2')['blockers'])
        write_json(self.root/'harness/evidence/freeze-v1.json', dict(freeze, approved_by=''))
        self.assertIn('V1', self.reasons(self.status('v2')))

    def test_v3_needs_v2_freeze_not_v1(self):
        self.all_v1()
        self.verify_gate('V3', self.human('platform-acceptance'))
        self.assertIn('V2', self.reasons(self.status('v3')))
        freeze = dict(type='release-freeze', release='v1', commit='abc',
                      approved_by='owner', artifacts=self.art())
        path = 'harness/evidence/freeze-predecessor.json'
        write_json(self.root/path, freeze)
        next(g for g in self.policy if g['id'] == 'V3')['predecessor_freeze'] = path
        self.assertIn('V2', self.reasons(self.status('v3')))
        freeze['release'] = 'v2'
        write_json(self.root/path, freeze)
        self.assertTrue(self.status('v3')['release_verified'])
        self.pkg.write_bytes(b'changed')
        self.assertIn('V2', self.reasons(self.status('v3')))

    def test_cli_selects_later_release_and_returns_blocked(self):
        write_json(self.root/'harness/release-gates.json', self.policy)
        for release, expected in [('v1', 'GAME-ROUTE'), ('v2', 'V1'), ('v3', 'V2')]:
            argv = ['harness', 'release-check'] + ([] if release == 'v1' else ['--release', release])
            out = io.StringIO()
            with patch('sys.argv', argv), patch('harness.__main__.release_status',
                    side_effect=lambda release: release_status(self.root, release)), redirect_stdout(out):
                self.assertEqual(1, main())
            record = json.loads(out.getvalue())
            self.assertEqual(release, record['release'])
            self.assertIn(expected, self.reasons(record))

    def test_cli_rejects_unknown_release(self):
        with patch('sys.argv', ['harness','release-check','--release','v9']), redirect_stderr(io.StringIO()):
            with self.assertRaises(SystemExit) as cm:
                main()
        self.assertEqual(2, cm.exception.code)

    def test_shipped_policy_stays_blocked(self):
        s = release_status(); self.assertFalse(s['release_verified'])
        self.assertTrue(set(GATE_EVIDENCE) == {g['id'] for g in s['gates']})


    def test_checklist_names_every_open_requirement(self):
        # #78 / HC-43: an open ledger row with no checklist item would drop out of release review.
        import json, re
        root = Path(core.ROOT)
        rows = json.loads((root/'harness/requirements.json').read_text(encoding='utf-8'))
        checklist = (root/'docs/V1_RELEASE_CHECKLIST.md').read_text(encoding='utf-8')
        missing = [r['id'] for r in rows if r['status'] != 'implemented' and not re.search(r'\b%s\b' % re.escape(r['id']), checklist)]
        self.assertEqual([], missing, 'open requirement rows missing from docs/V1_RELEASE_CHECKLIST.md')

    def test_the_export_leaves_out_no_script_of_the_game(self):
        # The export skips every file named *test*: a game script named so works here and is missing in the released game.
        import re
        from fnmatch import fnmatch
        root = Path(core.ROOT)
        skipped = [p.strip() for line in re.findall(r'^exclude_filter="(.*)"', (root/'export_presets.cfg').read_text(encoding='utf-8'), re.M) for p in line.split(',')]
        self.assertIn('*test*.gd', skipped)
        lost = [f.relative_to(root).as_posix() for f in (root/'game').rglob('*.gd') if any(fnmatch(f.relative_to(root).as_posix(), p) for p in skipped)]
        self.assertEqual([], lost, 'rename these, or they are missing in the released game')


if __name__ == '__main__': unittest.main()
