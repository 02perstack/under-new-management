import tempfile
import unittest
from pathlib import Path
from harness.acceptance import evaluate,key,target_id
from harness.core import write_json,digest


class AcceptanceTests(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory();self.addCleanup(self.temp.cleanup)
        self.root=Path(self.temp.name)
        self.target=dict(release='v1',scope_type='category sub-item',scope='Persistence',variant='Manual saves',review_perspective='Assign applicable perspective',coverage='Open')
        write_json(self.root/'harness/review-targets.json',dict(targets=[self.target]))
        source=self.root/'save.gd';source.write_text('tested source')
        proof=self.root/'harness/evidence/check.log';proof.parent.mkdir(parents=True);proof.write_text('PASS: round trip')
        self.record=dict(target={k:v for k,v in self.target.items() if k!='coverage'},perspective='QA',verdict='verified',finding='Manual state round-trip preserves the tested state.',limitations=['Source fixture; no browser claim.'],sources=[dict(path='save.gd',sha256=digest(source.read_bytes()))],proofs=[dict(path='harness/evidence/check.log',sha256=digest(proof.read_bytes()))],command=['godot','test'])
        self.review=self.root/'harness/evidence/subitem-save-review/reviewed-closures.json'

    def result(self):
        write_json(self.review,dict(records=[self.record]))
        return evaluate(self.root,[self.review])

    def test_explicit_verified_closes_only_matching_target(self):
        result=self.result();self.assertEqual(1,result['verified_from_original_open']);self.assertFalse(result['invalid_reviews'])

    def test_partial_never_closes(self):
        self.record['verdict']='partial'
        result=self.result();self.assertEqual(1,result['remaining_original_open']);self.assertTrue(result['targets'][0]['has_partial_support'])

    def test_source_change_invalidates(self):
        (self.root/'save.gd').write_text('changed')
        result=self.result();self.assertTrue(result['invalid_reviews']);self.assertEqual(1,result['remaining_original_open'])

    def test_proof_change_invalidates(self):
        (self.root/'harness/evidence/check.log').write_text('altered')
        self.assertTrue(self.result()['invalid_reviews'])

    def test_unknown_target_rejected(self):
        self.record['target']['variant']='Other'
        self.assertTrue(self.result()['invalid_reviews'])

    def test_unassigned_lens_rejected(self):
        self.record['perspective']='Assign applicable perspective'
        self.assertTrue(self.result()['invalid_reviews'])

    def test_missing_proof_rejected(self):
        self.record['proofs']=[]
        self.assertTrue(self.result()['invalid_reviews'])

    def test_historical_inventory_unchanged(self):
        self.result()
        self.assertEqual('Open',self.target['coverage'])

    def test_stable_target_identity_ignores_findings(self):
        other=dict(self.target,finding='new')
        self.assertEqual(key(self.target),key(other));self.assertEqual(target_id(self.target),target_id(other))

    def stale_and_rereview(self, same_target=True, proof_ok=True):
        write_json(self.review,dict(records=[self.record]))
        (self.root/'save.gd').write_text('changed')
        fresh=dict(self.record)
        fresh['sources']=[dict(path='save.gd',sha256=digest((self.root/'save.gd').read_bytes()))]
        if not proof_ok: fresh['proofs']=[dict(path='harness/evidence/check.log',sha256='0'*64)]
        stale_target=dict(self.record['target'])
        if not same_target:
            other=dict(self.target,variant='Other');write_json(self.root/'harness/review-targets.json',dict(targets=[self.target,other]))
            fresh['target']={k:v for k,v in other.items() if k!='coverage'}
        fresh['supersedes']=[dict(review_file='harness/evidence/subitem-save-review/reviewed-closures.json',index=0)]
        rereview=self.root/'harness/evidence/subitem-rereview-review/reviewed-closures.json'
        write_json(rereview,dict(records=[fresh]))
        return evaluate(self.root,[self.review,rereview])

    def test_valid_rereview_supersedes_stale_record(self):
        result=self.stale_and_rereview()
        self.assertFalse(result['invalid_reviews']);self.assertEqual(1,len(result['superseded_reviews']));self.assertEqual(1,result['verified_from_original_open'])

    def test_rereview_cannot_supersede_another_target(self):
        result=self.stale_and_rereview(same_target=False)
        self.assertEqual(1,len(result['invalid_reviews']));self.assertFalse(result['superseded_reviews'])

    def test_invalid_rereview_supersedes_nothing(self):
        result=self.stale_and_rereview(proof_ok=False)
        self.assertEqual(2,len(result['invalid_reviews']));self.assertFalse(result['superseded_reviews']);self.assertEqual(1,result['remaining_original_open'])
