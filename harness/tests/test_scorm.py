"""#145 (ACC-1601, ACC-1602): the SCORM 1.2 package and the results its bridge gives a learning platform."""
import contextlib
import io
import json
import shutil
import subprocess
import tempfile
import unittest
import zipfile
from pathlib import Path
from xml.dom.minidom import parseString

from harness import scorm
from harness.core import ROOT

# A fake platform: runs the bridge, calls finish() with each score and prints what the platform holds after each.
FAKE_LMS = '''
const [bridge, cmi, scores, mode, mark] = [process.argv[1], ...process.argv.slice(2).map(a => JSON.parse(a))];
let finished = 0, leave;
const API = mode === "none" ? undefined : {
  LMSInitialize: () => "true", LMSGetValue: k => cmi[k] ?? "", LMSCommit: () => "true",
  LMSSetValue: (k, v) => { cmi[k] = v; return "true"; }, LMSFinish: () => { finished++; return "true"; }
};
const top = { API }; top.parent = top;
global.window = { parent: top, unmCase: { passMark: mark }, addEventListener: (_, f) => { leave = f; } };
require(bridge);
const seen = scores.map(s => ({ sent: window.unmScorm.finish(s), status: cmi["cmi.core.lesson_status"], raw: cmi["cmi.core.score.raw"] }));
leave(); leave();
console.log(JSON.stringify({ seen, finished }));
'''


class PackageTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.web = self.root / 'web'; self.web.mkdir()
        for name in ('index.js', 'index.pck', 'index.wasm'): (self.web / name).write_text(name)
        (self.web / 'index.html').write_text('<html><head><title>g</title></head><body></body></html>')

    def test_package_holds_a_manifest_the_case_and_the_bridge(self):
        case = ROOT / 'Training/rush-order.json'
        out = scorm.package(case, self.web, self.root / 'case.zip', 60, accepted=True)
        with zipfile.ZipFile(out) as z:
            names = set(z.namelist())
            manifest = parseString(z.read('imsmanifest.xml'))
            listed = {f.getAttribute('href') for f in manifest.getElementsByTagName('file')}
            self.assertEqual(names - {'imsmanifest.xml'}, listed)
            self.assertIn('LICENSE', names)
            self.assertEqual('60', manifest.getElementsByTagName('adlcp:masteryscore')[0].firstChild.data)
            self.assertEqual('sco', manifest.getElementsByTagName('resource')[0].getAttribute('adlcp:scormtype'))
            self.assertIn('<script src="unm_case.js"></script><script src="unm_scorm.js"></script></head>', z.read('index.html').decode())
            held = json.loads(z.read('unm_case.js').decode().removeprefix('window.unmCase = ').rstrip(';\n'))
            self.assertEqual({'text': case.read_text(encoding='utf-8'), 'passMark': 60}, held)

    def test_the_package_takes_the_case_s_own_mark(self):
        # #1016 (ACC-2322): rush-order needs 5 of its 6 orders on time (83); a case a passive run already passes has no mark.
        self.assertEqual(83, scorm.case_mark(ROOT / 'Training/rush-order.json'))
        self.assertIsNone(scorm.case_mark(ROOT / 'Training/fabrication-shop.json'))
        self.assertEqual(80, scorm.case_mark(ROOT / 'Training/not-listed.json'))
        for case, mark in (('rush-order', '83'), ('fabrication-shop', None)):
            with zipfile.ZipFile(scorm.package(ROOT / f'Training/{case}.json', self.web, self.root / f'{case}.zip', 'case', accepted=True)) as z:
                found = parseString(z.read('imsmanifest.xml')).getElementsByTagName('adlcp:masteryscore')
                self.assertEqual(mark, found[0].firstChild.data if found else None)
                held = json.loads(z.read('unm_case.js').decode().removeprefix('window.unmCase = ').rstrip(';\n'))
                self.assertEqual(None if mark is None else int(mark), held['passMark'])

    def test_without_a_request_and_an_accepted_warning_nothing_passes_or_fails(self):
        # #1548: practice by default; the titles that the platform shows say so.
        case = ROOT / 'Training/rush-order.json'
        with zipfile.ZipFile(scorm.package(case, self.web, self.root / 'plain.zip')) as z:
            manifest = parseString(z.read('imsmanifest.xml'))
            self.assertEqual([], manifest.getElementsByTagName('adlcp:masteryscore'))
            self.assertEqual({'The Rush Order (practice)'}, {t.firstChild.data for t in manifest.getElementsByTagName('title')})
            self.assertIn('"passMark": null', z.read('unm_case.js').decode())
        for mark in ('case', 75):
            with self.assertRaisesRegex(ValueError, 'learner can change'): scorm.package(case, self.web, self.root / 'no.zip', mark)
        common = [str(case), '--web', str(self.web), '--out']
        with contextlib.redirect_stderr(io.StringIO()) as told, contextlib.redirect_stdout(io.StringIO()):
            self.assertEqual(1, scorm.main([*common, str(self.root / 'no.zip'), '--pass-mark', 'case']))
            self.assertIn('learner can change', told.getvalue())
            self.assertFalse((self.root / 'no.zip').exists())
            self.assertEqual(0, scorm.main([*common, str(self.root / 'marked.zip'), '--pass-mark', 'case', '--i-accept-that-learners-can-change-it']))
        with zipfile.ZipFile(self.root / 'marked.zip') as z: self.assertIn(b'<adlcp:masteryscore>83<', z.read('imsmanifest.xml'))

    def test_a_hazard_lesson_is_packaged_by_its_id_without_a_mark(self):
        # ACC-5703: the package names the lesson the game opens; it only reports completion.
        with zipfile.ZipFile(scorm.package('hazard:noise-exposure', self.web, self.root / 'lesson.zip')) as z:
            manifest = parseString(z.read('imsmanifest.xml'))
            self.assertEqual([], manifest.getElementsByTagName('adlcp:masteryscore'))
            self.assertEqual('The press that is wearing down hearing (practice)', manifest.getElementsByTagName('title')[0].firstChild.data)
            self.assertEqual('unm-noise-exposure', manifest.documentElement.getAttribute('identifier'))
            held = json.loads(z.read('unm_case.js').decode().removeprefix('window.unmCase = ').rstrip(';\n'))
            self.assertEqual({'hazard_lesson': 'noise-exposure'}, json.loads(held['text']))
            self.assertIsNone(held['passMark'])
        for lesson, mark in (('hazard:no-such-lesson', 'case'), ('hazard:noise-exposure', 60)):
            with self.assertRaises(ValueError): scorm.package(lesson, self.web, self.root / 'no.zip', mark, accepted=True)
        self.assertFalse((self.root / 'no.zip').exists())

    def test_package_refuses_what_could_not_run(self):
        case = ROOT / 'Training/rush-order.json'
        empty = self.root / 'empty.json'; empty.write_text('{"name": "x"}')
        for args in ((empty, self.web, 75), (case, self.root, 75), (case, self.web, 101), (case, self.web, 75.5)):
            with self.assertRaises(ValueError): scorm.package(args[0], args[1], self.root / 'no.zip', args[2], accepted=True)
        self.assertFalse((self.root / 'no.zip').exists())


@unittest.skipUnless(shutil.which('node'), 'node is not installed')
class BridgeTests(unittest.TestCase):
    def lms(self, scores, cmi=None, mode='api', mark=75):
        cmi = {'cmi.core.lesson_status': 'not attempted', **(cmi or {})}
        run = subprocess.run([shutil.which('node'), '-e', FAKE_LMS, str(scorm.BRIDGE), json.dumps(cmi), json.dumps(scores), json.dumps(mode), json.dumps(mark)],
                             capture_output=True, text=True, timeout=60)
        self.assertEqual(0, run.returncode, run.stderr)
        return json.loads(run.stdout)

    def test_pass_fail_and_the_best_score_stands(self):
        result = self.lms([40, 80, 20])
        self.assertEqual([('failed', '40'), ('passed', '80'), ('passed', '80')], [(s['status'], s['raw']) for s in result['seen']])
        self.assertTrue(all(s['sent'] for s in result['seen']))
        self.assertEqual(1, result['finished'])

    def test_both_sides_of_the_pass_mark(self):
        # #1016: the package mark is 75 here; a score just under it fails even where rounding would reach it.
        for score, want in ((74, 'failed'), (74.5, 'failed'), (74.999, 'failed'), (75, 'passed'), (75.001, 'passed'), (76, 'passed')):
            self.assertEqual(want, self.lms([score])['seen'][0]['status'], score)
        self.assertEqual('74.99', self.lms([74.999])['seen'][0]['raw'])

    def test_a_per_case_mark_on_both_sides(self):
        # rush-order: 5 of 6 on time is 83.33 and passes 83; 4 of 6 is 66.66 and fails.
        for score, want in ((100 * 4 / 6, 'failed'), (82.999, 'failed'), (100 * 5 / 6, 'passed'), (100, 'passed')):
            self.assertEqual(want, self.lms([score], mark=83)['seen'][0]['status'], score)

    def test_a_case_without_a_mark_is_completed_never_failed(self):
        seen = self.lms([0, 100], mark=None)['seen']
        self.assertEqual([('completed', '0'), ('completed', '100')], [(s['status'], s['raw']) for s in seen])
        self.assertEqual('failed', self.lms([40], {'cmi.student_data.mastery_score': '50'}, mark=None)['seen'][0]['status'])

    def test_the_platform_mastery_score_wins_over_the_package(self):
        self.assertEqual('failed', self.lms([80], {'cmi.student_data.mastery_score': '90'})['seen'][0]['status'])
        self.assertEqual('passed', self.lms([50], {'cmi.student_data.mastery_score': '50'})['seen'][0]['status'])

    def test_no_score_is_completed_without_a_score(self):
        self.assertEqual({'sent': True, 'status': 'completed'}, self.lms([None])['seen'][0])

    def test_without_a_platform_nothing_is_claimed(self):
        self.assertEqual(False, self.lms([80], mode='none')['seen'][0]['sent'])


if __name__ == '__main__': unittest.main()
