"""Build 10 harness: transitive supersession (ACC-076), complete re-review diffs (ACC-076) and
owner-approved scope decisions (ACC-077)."""
import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from harness import rereview
from harness.acceptance import evaluate
from harness.core import digest, read_json, write_json
from harness.scope import counts, validate


def target(**fields):
    base = dict(release='v1', scope_type='category sub-item', scope='25 Multiplayer and networking', variant='Matchmaking',
                review_perspective='Assign applicable perspective', coverage='Open',
                acceptance='Identify exact version-specific proof or approved exclusion.')
    base.update(fields)
    return base


def bare(t):
    return {k: v for k, v in t.items() if k in ('release', 'scope_type', 'scope', 'variant', 'review_perspective')}


class TransitiveSupersessionTests(unittest.TestCase):
    """Original record <- build 8 re-review <- build 9 re-review: only the build 9 record is current."""

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.target = target(scope='26 Save systems and persistence', variant='Manual saves')
        write_json(self.root/'harness/review-targets.json', dict(targets=[self.target]))
        self.source = self.root/'save.gd'
        self.proof = self.root/'harness/evidence/check.log'; self.proof.parent.mkdir(parents=True); self.proof.write_text('PASS')
        self.paths = []

    def record(self, text, supersedes=None):
        self.source.write_text(text)
        record = dict(target=bare(self.target), perspective='QA', verdict='verified', finding='Round trip holds.', limitations=[],
                      sources=[dict(path='save.gd', sha256=digest(text.encode()))],
                      proofs=[dict(path='harness/evidence/check.log', sha256=digest(b'PASS'))], command=['godot', 'test'])
        if supersedes is not None:
            record['supersedes'] = [dict(review_file=self.paths[supersedes].relative_to(self.root).as_posix(), index=0)]
        path = self.root/f'harness/evidence/subitem-r{len(self.paths)}-review/reviewed-closures.json'
        write_json(path, dict(records=[record]))
        self.paths.append(path)

    def test_chain_retires_every_stale_ancestor(self):
        self.record('original'); self.record('build 8', supersedes=0); self.record('build 9', supersedes=1)
        result = evaluate(self.root, self.paths)
        self.assertEqual([], result['invalid_reviews'])
        self.assertEqual(2, len(result['superseded_reviews']))
        self.assertEqual(1, result['verified_from_original_open'])

    def test_chain_needs_a_valid_head(self):
        self.record('original'); self.record('build 8', supersedes=0); self.record('build 9', supersedes=1)
        self.source.write_text('build 10')   # every record is stale now: nothing starts a chain
        result = evaluate(self.root, self.paths)
        self.assertEqual(3, len(result['invalid_reviews']))
        self.assertEqual([], result['superseded_reviews'])

    def test_chain_does_not_cross_targets(self):
        other = target(scope='26 Save systems and persistence', variant='Autosave')
        write_json(self.root/'harness/review-targets.json', dict(targets=[self.target, other]))
        self.record('original'); self.record('build 8', supersedes=0)
        # The build 9 record is for another target but names the build 8 record: the chain stops there.
        self.source.write_text('build 9')
        stray = dict(target=bare(other), perspective='QA', verdict='verified', finding='Autosave holds.', limitations=[],
                     sources=[dict(path='save.gd', sha256=digest(b'build 9'))],
                     proofs=[dict(path='harness/evidence/check.log', sha256=digest(b'PASS'))], command=['godot', 'test'],
                     supersedes=[dict(review_file=self.paths[1].relative_to(self.root).as_posix(), index=0)])
        path = self.root/'harness/evidence/subitem-r2-review/reviewed-closures.json'
        write_json(path, dict(records=[stray])); self.paths.append(path)
        result = evaluate(self.root, self.paths)
        self.assertEqual(2, len(result['invalid_reviews']))
        self.assertEqual([], result['superseded_reviews'])


class CompleteDiffTests(unittest.TestCase):
    """The packet writes one diff for every changed or new referenced file and none for unchanged ones."""

    def git(self, *args):
        subprocess.run(['git', '-c', 'user.name=harness', '-c', 'user.email=harness@example.invalid', *args],
                       cwd=self.root, check=True, capture_output=True)

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root/'changed.gd').write_text('base\n')
        (self.root/'same.gd').write_text('same\n')
        write_json(self.root/'harness/config.json', dict(completion={}))
        self.git('init', '-q'); self.git('add', '-A'); self.git('commit', '-q', '-m', 'base')
        (self.root/'changed.gd').write_text('changed\n')
        (self.root/'new.gd').write_bytes(b'brand new\nsecond line\n')        # untracked, absent from base
        (self.root/'added.gd').write_text('added\n'); self.git('add', 'added.gd')  # tracked, absent from base
        proof = self.root/'harness/evidence/subitem-old-review/old.log'; proof.parent.mkdir(parents=True); proof.write_text('PASS')
        sources = [dict(path=p, sha256=digest(b'older')) for p in ('changed.gd', 'new.gd', 'added.gd', 'same.gd')]
        write_json(self.root/'harness/evidence/subitem-old-review/reviewed-closures.json', dict(records=[dict(
            target=bare(target()), perspective='QA', verdict='verified', finding='Holds.', limitations=[],
            sources=sources, proofs=[dict(path='harness/evidence/subitem-old-review/old.log', sha256=digest(b'PASS'))],
            command=['godot', '--script', 'x_tests.gd'])]))
        stale = self.root/'harness/evidence/subitem-fresh-review/diffs/same.gd.diff'
        stale.parent.mkdir(parents=True); stale.write_text('left over from an earlier packet')

    def test_packet_diffs_cover_changed_and_new_files_only(self):
        log = self.root/'harness/evidence/subitem-fresh-review/proofs/x.log'

        def fake_rerun(commands, root, outdir, timeout=600):
            log.parent.mkdir(parents=True, exist_ok=True); log.write_text('PASS')
            return {tuple(c): dict(passed=True, log=log.relative_to(root).as_posix()) for c in commands}

        with mock.patch.object(rereview, 'rerun', fake_rerun):
            data = rereview.packet(self.root, 'HEAD', 'fresh')
        diff_dir = self.root/'harness/evidence/subitem-fresh-review/diffs'
        written = sorted(p.name for p in diff_dir.glob('*.diff'))
        self.assertEqual(['added.gd.diff', 'changed.gd.diff', 'new.gd.diff'], written)
        self.assertEqual(['added.gd', 'changed.gd', 'new.gd'], data['diffs'])
        self.assertEqual(['same.gd'], data['unchanged_since_base'])
        new = (diff_dir/'new.gd.diff').read_bytes().decode()
        self.assertIn('+brand new', new); self.assertIn('+second line', new); self.assertNotIn('\r\n', new)
        self.assertIn('+changed', (diff_dir/'changed.gd.diff').read_text())
        self.assertIn('+added', (diff_dir/'added.gd.diff').read_text())

    def test_unchanged_file_has_no_diff(self):
        self.assertEqual('', rereview.file_diff(self.root, 'HEAD', 'same.gd'))
        self.assertEqual('', rereview.file_diff(self.root, 'HEAD', 'missing.gd'))


class ScopeDecisionTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.inventory = [
            target(),
            target(variant='Anti-cheat'),
            target(scope_type='category', variant='', review_perspective='Trainer', acceptance='Per-perspective case.'),
            target(scope='26 Save systems and persistence', variant='Player profiles'),
            target(scope='05 Progression design', variant='Skill trees'),
            target(scope_type='playable', scope='Shift loop', variant='Supported', review_perspective='Trainer', acceptance='Play it.'),
        ]
        write_json(self.root/'harness/review-targets.json', dict(targets=self.inventory))
        (self.root/'crew_tests.gd').write_text('extends SceneTree')
        self.decisions = dict(schema=1, decisions=[
            dict(id='SD-1', kind='exclude', owner='Project owner', date='2026-11-19', quote='agree', decision='Exclude multiplayer.',
                 reason='Single-player training game.', selectors=[dict(scope='25 Multiplayer and networking', scope_type='category sub-item'),
                                                                   dict(scope='25 Multiplayer and networking', scope_type='category')]),
            dict(id='SD-2', kind='defer', owner='Project owner', date='2026-11-19', quote='agree', decision='Profiles later.',
                 reason='Needs v2 accounts.', deferred_to='v2', selectors=[dict(scope_type='category sub-item', variant='Player profiles')]),
            dict(id='SD-3', kind='keep', owner='Project owner', date='2026-11-19', quote='agree', decision='Skill trees as qualifications.',
                 reason='Crew qualifications are the tree.', selectors=[dict(variant='Skill trees', proof='Qualification unlocks.', tests=['crew_tests.gd'])]),
        ])

    def evaluate(self):
        with open(self.root/'harness/scope-decisions.json', 'w', encoding='utf-8', newline='') as handle:
            json.dump(self.decisions, handle)
        return evaluate(self.root, [])

    def test_excluded_is_its_own_status_and_never_verified(self):
        result = self.evaluate()
        self.assertEqual([], result['scope_errors'])
        status = [row['status'] for row in result['targets']]
        self.assertEqual(['Excluded', 'Excluded', 'Excluded', 'Open', 'Open', 'Open'], status)
        self.assertEqual(0, result['verified_from_original_open'])
        self.assertEqual(3, result['excluded_from_original_open'])
        self.assertEqual(3, result['remaining_original_open'])
        self.assertIn('Deferred to v2', result['targets'][3]['scope_decision'][0])
        self.assertIn('Qualification unlocks.', result['targets'][4]['scope_decision'][0])
        self.assertEqual([3, 1, 1], [row['targets'] for row in result['scope_decisions']])

    def test_exclusion_beats_a_verified_record(self):
        source = self.root/'net.gd'; source.write_text('x')
        proof = self.root/'harness/evidence/p.log'; proof.parent.mkdir(parents=True, exist_ok=True); proof.write_text('PASS')
        review = self.root/'harness/evidence/subitem-x-review/reviewed-closures.json'
        write_json(review, dict(records=[dict(target=bare(self.inventory[0]), perspective='QA', verdict='verified', finding='f',
                                              limitations=[], sources=[dict(path='net.gd', sha256=digest(b'x'))],
                                              proofs=[dict(path='harness/evidence/p.log', sha256=digest(b'PASS'))], command=['c'])]))
        with open(self.root/'harness/scope-decisions.json', 'w', encoding='utf-8', newline='') as handle:
            json.dump(self.decisions, handle)
        result = evaluate(self.root, [review])
        self.assertEqual('Excluded', result['targets'][0]['status'])
        self.assertNotIn('Verified', result['counts'])

    def test_validation_rejects_bad_decisions(self):
        cases = {
            'missing quote': lambda d: d['decisions'][0].pop('quote'),
            'bad date': lambda d: d['decisions'][0].update(date='19/11/2026'),
            'unknown kind': lambda d: d['decisions'][0].update(kind='drop'),
            'no match': lambda d: d['decisions'][0]['selectors'].append(dict(scope_type='category', scope='99 Nothing')),
            'playable excluded': lambda d: d['decisions'][0]['selectors'].append(dict(scope_type='playable', scope='Shift loop')),
            'exclusion without scope_type': lambda d: d['decisions'][0]['selectors'].append(dict(scope='25 Multiplayer and networking')),
            'defer without release': lambda d: d['decisions'][1].pop('deferred_to'),
            'keep without proof': lambda d: d['decisions'][2]['selectors'][0].pop('proof'),
            'keep with a missing test': lambda d: d['decisions'][2]['selectors'][0].update(tests=['gone_tests.gd']),
            'duplicate id': lambda d: d['decisions'][1].update(id='SD-1'),
            'conflict': lambda d: d['decisions'][2]['selectors'].append(dict(variant='Matchmaking', proof='p')),
            'unknown selector field': lambda d: d['decisions'][1]['selectors'][0].update(colour='red'),
        }
        self.assertEqual([], validate(self.decisions, self.inventory, self.root))
        for label, mutate in cases.items():
            data = json.loads(json.dumps(self.decisions)); mutate(data)
            self.assertTrue(validate(data, self.inventory, self.root), label)

    def test_invalid_file_excludes_nothing(self):
        self.decisions['decisions'][0]['date'] = 'soon'
        result = self.evaluate()
        self.assertTrue(result['scope_errors'])
        self.assertNotIn('Excluded', result['counts'])

    def test_trace_validates_the_file(self):
        from harness.scope import trace_errors
        self.evaluate()
        self.assertEqual([], trace_errors(self.root))
        self.decisions['decisions'][0]['owner'] = ''
        self.evaluate()
        self.assertTrue(trace_errors(self.root))

    def test_counts_are_distinct_targets(self):
        self.decisions['decisions'][0]['selectors'].append(dict(scope_type='category sub-item', scope='25 Multiplayer and networking', variant='Matchmaking'))
        self.assertEqual(3, counts(self.decisions, self.inventory)[0]['targets'])


if __name__ == '__main__':
    unittest.main()
