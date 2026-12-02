import importlib.util
import json
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]


class WorkshopTemplateSourceTests(unittest.TestCase):
    """ACC-019: the committed 50-person workshop template is exactly what its generator writes."""

    def load_generator(self):
        spec = importlib.util.spec_from_file_location('workshop_template_source', ROOT / 'harness' / 'workshop_template_source.py')
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        return module

    def test_committed_template_matches_generator(self):
        generator = self.load_generator()
        committed = json.loads((ROOT / 'Training' / 'mature-workshop.json').read_text(encoding='utf-8'))
        self.assertEqual(committed, generator.DATA)

    def test_roster_mix_matches_the_brief(self):
        roles = [worker['role'] for worker in self.load_generator().DATA['workers']]
        self.assertEqual(len(roles), 50)
        self.assertEqual(roles.count('fabrication') + roles.count('assembly'), 30)
        self.assertEqual(roles.count('logistics'), 8)
        self.assertEqual(roles.count('maintenance'), 5)
        self.assertEqual(roles.count('quality'), 2)
        self.assertEqual(roles.count('office'), 5)

    def test_template_fits_the_scenario_text_limit(self):
        self.assertLess((ROOT / 'Training' / 'mature-workshop.json').stat().st_size, 65536)


if __name__ == '__main__':
    unittest.main()
