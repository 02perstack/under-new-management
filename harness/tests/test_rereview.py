import tempfile
import unittest
from pathlib import Path

from harness.core import digest, read_json, source_digest, write_json
from harness.rereview import apply, stale_records


class RereviewTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root/'harness').mkdir()
        self.source = self.root/'game.gd'; self.source.write_text('old')
        old_proof = self.root/'harness/evidence/subitem-a-review/old.log'; old_proof.parent.mkdir(parents=True)
        old_proof.write_text('PASS old')
        self.target = dict(release='v1', scope_type='category sub-item', scope='S', variant='V', review_perspective='Assign applicable perspective')
        write_json(self.root/'harness/evidence/subitem-a-review/reviewed-closures.json', dict(records=[dict(
            target=self.target, perspective='QA', verdict='verified', finding='Old claim holds.', limitations=['old'],
            sources=[dict(path='game.gd', sha256=digest(b'old'))],
            proofs=[dict(path='harness/evidence/subitem-a-review/old.log', sha256=digest(b'PASS old'))],
            command=['godot', '--script', 'x_tests.gd'])]))
        self.source.write_text('new')
        fresh = self.root/'harness/evidence/subitem-r-review/proofs/x.log'; fresh.parent.mkdir(parents=True)
        fresh.write_text('PASS new')

    def packet(self, passed=True):
        rows = stale_records(self.root)
        for row in rows:
            row['fresh_proof'] = dict(passed=passed, log='harness/evidence/subitem-r-review/proofs/x.log')
        write_json(self.root/'harness/evidence/subitem-r-review/packet.json',
                   dict(base='baseline', source_sha256=source_digest(self.root), records=rows))
        return rows

    def decide(self, **decision):
        outside = tempfile.TemporaryDirectory(); self.addCleanup(outside.cleanup)
        path = Path(outside.name)/'decisions.json'   # decisions live outside the reviewed source
        write_json(path, dict(decisions=[dict(dict(id='subitem-a-review:0', verdict='verified', finding='Claim still holds.', basis='Diff checked.'), **decision)]))
        return path

    def test_stale_record_detected(self):
        rows = stale_records(self.root)
        self.assertEqual(['game.gd'], rows[0]['changed_sources'])

    def test_apply_binds_current_hashes_and_supersedes(self):
        self.packet()
        apply(self.root, 'r', self.decide(), 'tester')
        record = read_json(self.root/'harness/evidence/subitem-r-review/reviewed-closures.json')['records'][0]
        self.assertEqual(digest(b'new'), record['sources'][0]['sha256'])
        self.assertEqual([dict(review_file='harness/evidence/subitem-a-review/reviewed-closures.json', index=0)], record['supersedes'])
        self.assertIn('old', record['limitations'])

    def test_verified_refused_on_failed_fresh_proof(self):
        self.packet(passed=False)
        with self.assertRaises(SystemExit): apply(self.root, 'r', self.decide(), 'tester')
        apply(self.root, 'r', self.decide(verdict='partial'), 'tester')

    def test_refused_when_source_changed_after_packet(self):
        self.packet()
        self.source.write_text('newer')
        with self.assertRaises(SystemExit): apply(self.root, 'r', self.decide(), 'tester')

    def test_finding_and_basis_required(self):
        self.packet()
        with self.assertRaises(SystemExit): apply(self.root, 'r', self.decide(basis=''), 'tester')


if __name__ == '__main__':
    unittest.main()
