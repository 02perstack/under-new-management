"""Epic #1488: a reviewer gets every text with a number, and nothing says "reviewed" without a named person."""
import copy
import json
import re
import tempfile
import unittest
import unittest.mock
from pathlib import Path
from harness import reviews
from harness.core import ROOT, read_json

FIXED = {'id': 'x', 'n': 5, 'half': 0.5, 'ok': True, 'none': None, 'list': [{'en': 'Año', 'es': 'b'}], 'review': {'state': 'draft'}, 'run': 1}  # also in tests/review_register_tests.gd


class ReviewTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls): cls.known = reviews.subjects()

    def returned(self, subject='role_day/estimator', corrections=None, **said):
        """The file that a page saves. Everything in it is made up."""
        entry = self.known[subject]
        lines = [{'id': path, 'en': en, 'es': es, 'correction': (corrections or {}).get(path, '')} for path, en, es, _ in reviews.lines(subject.split('/')[0], entry)]
        return {'format': reviews.FORMAT, 'version': 1, 'subject': subject, 'digest': reviews.digest(entry), 'lines': lines} | said

    def record(self, subject='role_day/estimator', **more):
        return {'subject': subject, 'verdict': 'approved', 'reviewer': 'Invented Person', 'job': 'Estimator', 'date': '2026-12-28', 'digest': reviews.digest(self.known.get(subject, {}))} | more

    def test_every_moment_option_result_goal_and_explanation_of_every_day_is_on_its_page(self):
        for subject, role in self.known.items():
            if not subject.startswith('role_day/'): continue
            text = {en for _, en, _, _ in reviews.lines('role_day', role)}
            wanted = [m['prompt'] for m in role['moments']] + [o[k] for m in role['moments'] for o in m['options'] for k in ('text', 'after', 'else') if k in o]
            wanted += [line for m in role['moments'] for part in [m]+m['options'] for line in part.get('also', [])] + [g['text'] for g in role['play_goals']]
            wanted += [role['play_debrief']] + role.get('play_also', []) + [t[k] for t in role.get('play_tradeoffs', role['tradeoffs']) for k in ('choice', 'gain', 'cost')]
            wanted += [e[k] for e in role['play'].get('events', []) for k in ('after', 'else') if k in e]
            self.assertEqual([], [w['en'] for w in wanted if w['en'] not in text], subject)
        page = reviews.page('role_day/estimator', self.known['role_day/estimator'])
        for option in (o for m in self.known['role_day/estimator']['moments'] for o in m['options']):
            for lang in ('en', 'es'): self.assertIn(reviews.html.escape(reviews.readable(option['text'][lang])), page)

    def test_every_text_has_one_number_and_a_place_for_a_correction(self):
        for subject, entry in self.known.items():
            paths = [path for path, *_ in reviews.lines(subject.split('/')[0], entry)]
            self.assertEqual(len(paths), len(set(paths)), subject)
        entry = self.known['role_day/estimator']
        page = reviews.page('role_day/estimator', entry)
        for path, *_ in reviews.lines('role_day', entry): self.assertEqual(1, page.count(f'<textarea data-line="{path}"'), path)
        self.assertIn('role_day/estimator.moments.1.options.2.after', page)
        self.assertEqual(page, reviews.page('role_day/estimator', copy.deepcopy(entry)), 'two pages of the same data are the same')
        self.assertIn('Not reviewed', page)

    def test_a_number_stays_when_another_line_is_edited(self):
        entry = copy.deepcopy(self.known['role_day/estimator'])
        before = [path for path, *_ in reviews.lines('role_day', entry)]
        entry['moments'][0]['prompt']['en'] = 'Another text'
        self.assertEqual(before, [path for path, *_ in reviews.lines('role_day', entry)])

    def test_figures_the_game_fills_in_can_be_read(self):
        self.assertEqual('[sent] order has/orders have gone, $[limit left]', reviews.readable('{sent} {sent|order has|orders have} gone, ${limit_left}'))

    def test_a_page_cannot_be_broken_by_a_text(self):
        entry = {'title': {'en': '<b>&"', 'es': 'T'}, 'moments': [], 'x': {'en': '</script><script>alert(1)</script>', 'es': 'y'}}
        page = reviews.page('module/x', entry)
        self.assertNotIn('<script>alert', page)
        self.assertEqual('</script><script>alert(1)</script>', json.loads(re.search(r'id="data" type="application/json">(.*?)</script>', page, re.S)[1])['lines'][1]['en'])

    def test_a_returned_page_lists_corrected_and_stale_lines_and_leaves_out_the_rest(self):
        file = self.returned(corrections={'moments.0.prompt': 'Better words', 'moments.0.options.0.text': 'Newer words', 'gone.1': ''})
        next(line for line in file['lines'] if line['id'] == 'moments.0.options.0.text')['en'] = 'What the page said'
        file['lines'].append({'id': 'moments.99.prompt', 'en': 'Old', 'es': '', 'correction': 'Too late\x1b[31m'})
        before = json.dumps(self.known, sort_keys=True)
        told = reviews.changes(file)
        self.assertIn('3 proposed changes', told)
        self.assertRegex(told, r'moments\.0\.prompt .*\n  now, English: You put a price.*\n  now, Spanish: .*\n  proposed:     Better words')
        self.assertRegex(told, r'moments\.0\.options\.0\.text .*\n  STALE: the text changed after the page was made. The reviewer read: What the page said')
        self.assertIn('STALE: this line is no longer in the lesson', told)
        self.assertNotIn('moments.1.prompt', told)
        self.assertNotIn('\x1b', told)
        self.assertEqual(before, json.dumps(reviews.subjects(), sort_keys=True))

    def test_only_a_named_dated_verdict_becomes_a_record(self):
        self.assertIn('reviewer is missing', reviews.changes(self.returned()))
        full = dict(reviewer='Invented Person', job='Estimator', date='2026-12-28', verdict='approved', said='Good')
        told = reviews.changes(self.returned(**full))
        record = json.loads(next(line for line in told.splitlines() if line.startswith('{')))
        self.assertEqual([], reviews.record_problems(record, self.known))
        self.assertNotIn('has changed since', told)
        self.assertIn('has changed since', reviews.changes(self.returned(**full) | {'digest': 'old'}))
        told = reviews.changes(self.returned('hazard/hot-work', **full))
        self.assertIn('signed for one place', told)
        self.assertIn('"place": "nsw", "place_version": 1', reviews.changes(self.returned('hazard/hot-work', place='nsw', **full)))
        with self.assertRaises(ValueError): reviews.changes({'format': 'other'})
        with self.assertRaises(ValueError): reviews.changes(self.returned() | {'subject': 'role_day/nobody'})

    def test_a_record_without_a_person_a_job_or_a_real_day_is_refused(self):
        self.assertEqual([], reviews.record_problems(self.record(), self.known))
        for field, value, why in (('reviewer', ' ', 'reviewer is missing'), ('job', '', 'job is missing'), ('date', '2026-13-01', 'not a day'), ('date', '2126-01-01', 'in the future'),
                                  ('verdict', 'fine', 'verdict must be'), ('subject', 'role_day/x', 'no such lesson'), ('digest', '', 'digest is missing')):
            self.assertIn(why, '; '.join(reviews.record_problems(self.record(**{field: value}), self.known)))
        self.assertIn('signed for one place', '; '.join(reviews.record_problems(self.record('hazard/hot-work', place='victoria', place_version=1), self.known)))

    def test_a_review_ends_when_the_lesson_changes_or_a_newer_verdict_is_less(self):
        entry = copy.deepcopy(self.known['role_day/estimator'])
        self.assertEqual(['Invented Person'], [r['reviewer'] for r in reviews.signed({'reviews': [self.record()]}, 'role_day/estimator', entry).values()])
        self.assertEqual({}, reviews.signed({'reviews': [self.record(), self.record(verdict='rejected')]}, 'role_day/estimator', entry))
        entry['moments'][0]['options'][0]['after']['en'] += ' More.'
        self.assertEqual({}, reviews.signed({'reviews': [self.record()]}, 'role_day/estimator', entry))

    def test_a_lesson_on_law_is_signed_for_one_place_and_each_place_stands_alone(self):
        self.assertIn('signed for one place', ' '.join(reviews.record_problems(self.record('module/us9-overtime-pay'), self.known)))
        entry = copy.deepcopy(self.known['hazard/hot-work']) | {'places': {'nsw': {'situation': {'en': 'Made-up text for one place.', 'es': 'Texto inventado para un lugar.'}}}}
        known = {'hazard/hot-work': entry}
        signed = lambda place, version: self.record('hazard/hot-work', place=place, place_version=1, digest=reviews.digest(reviews.version(entry, version)))
        held = lambda *records: list(reviews.signed({'reviews': list(records)}, 'hazard/hot-work', entry))
        self.assertEqual(['nsw'], held(signed('nsw', 'nsw'), signed('osha_federal', '') | {'verdict': 'rejected'}))
        self.assertEqual([], held(signed('nsw', '')), 'the general text is not the version of a place')
        self.assertEqual([], held(signed('nsw', 'nsw') | {'place_version': 0}), 'the law behind the place changed')
        page = reviews.page('hazard/hot-work', entry, place='nsw')
        self.assertIn('Made-up text for one place.', page)
        self.assertIn('<option value="nsw" selected>', page)
        self.assertNotIn('Made-up text for one place.', reviews.page('hazard/hot-work', entry))
        meant = [{'id': path, 'en': en, 'es': es, 'correction': 'Better' if path == 'situation' else ''} for path, en, es, _ in reviews.lines('hazard', reviews.version(entry, 'nsw'))]
        with unittest.mock.patch.object(reviews, 'subjects', lambda root: known):
            said = reviews.changes({'format': reviews.FORMAT, 'subject': 'hazard/hot-work', 'place': 'nsw', 'lines': meant})
        self.assertIn('Made-up text for one place.', said, 'a returned page is compared with the version of its place')
        self.assertNotIn('STALE', said)

    def test_the_places_are_the_ones_of_the_game(self):
        source = (ROOT/'game/sim/safety_basis.gd').read_text(encoding='utf-8')
        self.assertEqual(sorted(reviews.PLACES), sorted(re.findall(r'^\t"(\w+)":\{"title"', source, re.M)))
        for subject, entry in self.known.items(): self.assertIn(entry.get('place', 'generic'), reviews.PLACES, subject)

    def test_trace_refuses_a_lesson_that_calls_itself_reviewed(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            for name in ('game/data', 'Training/modules', 'Training/roles', 'Training/plant-hazards'): (root/name).mkdir(parents=True)
            module = copy.deepcopy(self.known['module/fi4-break-even'])
            role, hazard = copy.deepcopy(self.known['role_day/estimator']), copy.deepcopy(self.known['hazard/hot-work'])
            def faults(records=()):
                (root/reviews.REGISTER).write_text(json.dumps({'reviews': list(records)}), encoding='utf-8')
                (root/'Training/modules/fi4-break-even.json').write_text(json.dumps(module), encoding='utf-8')
                (root/'Training/roles/role-days.json').write_text(json.dumps({'roles': {'estimator': role}}), encoding='utf-8')
                (root/'Training/plant-hazards/a.json').write_text(json.dumps({'cases': [hazard]}), encoding='utf-8')
                return reviews.problems(root)
            self.assertEqual([], faults())
            module['review'] |= {'state': 'reviewed', 'reviewer': 'Invented Person', 'date': '2026-12-28'}
            self.assertIn('holds no approval by that person', faults()[0])
            approval = self.record('module/fi4-break-even')
            self.assertEqual([], faults([approval]))
            self.assertIn('holds no approval', faults([approval | {'reviewer': 'Somebody Else'}])[0])
            module['title']['en'] = 'Another lesson'
            self.assertIn('holds no approval', faults([approval])[0])
            module['review']['state'] = 'draft'
            role['review']['status'] = 'reviewed'; hazard['review']['status'] = 'reviewed by Dr Nobody'
            self.assertEqual(2, len(faults()))

    def test_a_decision_about_a_challenge_names_a_day_an_issue_and_no_person(self):
        good = {'date': '2027-01-31', 'issue': 5, 'decision': {'en': 'Made up.', 'es': 'Inventado.'}}
        self.assertEqual([], reviews.decision_problems({'challenges': [good]}))
        for change, why in (({'date': 'soon'}, 'day'), ({'issue': 0}, 'number'), ({'decision': {'en': 'Only one'}}, 'Spanish'), ({'reviewer': 'Somebody'}, 'nothing else')):
            self.assertIn(why, ' '.join(reviews.decision_problems({'challenges': [good | change]})))

    def test_the_challenge_form_has_the_fields_the_game_fills_in(self):
        form = (ROOT/'.github/ISSUE_TEMPLATE/answer_challenge.yml').read_text(encoding='utf-8')
        self.assertEqual(['lesson', 'version', 'chosen', 'wrong', 'practice', 'job'], re.findall(r'^    id: (\w+)', form, re.M))
        self.assertIn('labels: ["area:content"]', form)
        self.assertIn('people and employers, and anything from an incident record', form)
        self.assertIn('Job title (optional)', form)
        self.assertNotIn('required', form.split('id: job')[1])

    def test_the_register_is_sound_and_no_lesson_claims_a_review(self):
        self.assertEqual([], reviews.problems())
        self.assertIsNone(reviews.place_version('victoria'))

    def test_the_digest_is_the_one_the_game_computes(self):
        self.assertEqual('99920608ebea395c', reviews.digest(FIXED))
        self.assertEqual(reviews.digest(FIXED), reviews.digest(FIXED | {'review': {'state': 'reviewed'}, 'run': 2}))

    def test_the_policy_says_how_a_review_is_recorded(self):
        policy = (ROOT/'docs/REVIEW_POLICY.md').read_text(encoding='utf-8')
        for word in (reviews.REGISTER, 'python -m harness review page', 'python -m harness review changes', 'python -m harness review status'): self.assertIn(word, policy)


if __name__ == '__main__': unittest.main()
