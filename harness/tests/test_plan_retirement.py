import hashlib
import unittest

from harness.acceptance import KEYS
from harness.core import ROOT, read_json


class PlanRetirementTests(unittest.TestCase):
    def test_retired_and_current_sources_are_recorded(self):
        record = read_json(ROOT/'harness/acceptance-plan.json')['backlog_retirement']
        for path in record['retired']:
            self.assertTrue(path.startswith('docs/archive/') and (ROOT/path).is_file(), path)
        for name in ('human_release_gates', 'requirement_status'):
            self.assertTrue((ROOT/record['current'][name]).is_file(), name)

    def test_record_leaves_target_identities_and_statuses_unchanged(self):
        plan = read_json(ROOT/'harness/acceptance-plan.json')
        # input_sha256 was taken over CRLF bytes; the repository now checks out LF.
        raw = (ROOT/plan['input']).read_bytes().replace(b'\r\n', b'\n').replace(b'\n', b'\r\n')
        self.assertEqual(plan['input_sha256'], hashlib.sha256(raw).hexdigest())
        targets = read_json(ROOT/plan['input'])['targets']
        for row in plan['plans']:
            target = targets[row['original_index']]
            self.assertEqual([str(row['target_key'].get(k, '')) for k in KEYS], [str(target.get(k, '')) for k in KEYS])
            self.assertEqual(row['recorded_status'], target['coverage'])
        self.assertEqual(len(plan['plans']), plan['open_targets'])


if __name__ == '__main__': unittest.main()
