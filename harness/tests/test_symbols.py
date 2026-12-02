"""HAR-011: symbol-level review binding; file-bound records behave exactly as before."""
import tempfile
import unittest
from pathlib import Path

from harness.acceptance import evaluate
from harness.core import digest, read_json, source_digest, write_json
from harness.rereview import apply, stale_records
from harness.symbols import HEADER, bind_text, derive, ref_matches, units

SOURCE = '''extends Node
const LIMIT := 3
var orders: Array = []

## Adds an order when under the limit.
func add_order(order) -> bool:
\tif orders.size() >= LIMIT:
\t\treturn false
\torders.append(order)
\treturn true

func clear_orders():
\torders = []

func unrelated_paint():
\tvar data := {
\t\t"a": 1,
}
\treturn data

@warning_ignore("unused")
func helper_only():
\treturn 1
'''
TEST = '''extends SceneTree
func check_order_limit():
\tvar sim = load("res://sim.gd").new()
\tassert(sim.add_order(1))
func _initialize():
\tcheck_order_limit()
\tprint("PASS")
'''


class SymbolUnitTests(unittest.TestCase):
    def test_units_and_closure(self):
        table = units(SOURCE)
        self.assertEqual({'LIMIT', 'orders', 'add_order', 'clear_orders', 'unrelated_paint', 'helper_only', HEADER}, set(table))
        self.assertIn('"a": 1', table['unrelated_paint'][1])     # bracket continuation stays in the unit
        self.assertIn('@warning_ignore', table['helper_only'][1])  # own-line annotation joins its function
        names = [r['symbol'] for r in bind_text('sim.gd', SOURCE, {'add_order'})]
        # add_order reads LIMIT and orders; clear_orders writes orders, so it is bound too.
        self.assertEqual(sorted([HEADER, 'LIMIT', 'add_order', 'clear_orders', 'orders']), names)

    def test_no_root_binds_nothing_symbolic(self):
        self.assertEqual([], bind_text('sim.gd', SOURCE, {'not_declared'}))


class SymbolBindingTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root/'sim.gd').write_text(SOURCE, newline='\n')
        (self.root/'sim_tests.gd').write_text(TEST, newline='\n')
        self.target = dict(release='v1', scope_type='category sub-item', scope='S', variant='V', review_perspective='QA')
        proof = self.root/'harness/evidence/subitem-a-review/p.log'; proof.parent.mkdir(parents=True); proof.write_text('PASS')
        refs, whole = derive(['sim.gd', 'sim_tests.gd'], lambda p: (self.root/p).read_text() if (self.root/p).is_file() else None,
                             'add_order() rejects past LIMIT', 'check_order_limit proves the limit', ['godot', '--script', 'sim_tests.gd'])
        self.assertEqual(['sim_tests.gd'], whole)
        sources = refs + [dict(path='sim_tests.gd', sha256=digest((self.root/'sim_tests.gd').read_bytes()))]
        self.record = dict(target=self.target, perspective='QA', verdict='verified', finding='Limit holds.', limitations=[],
                           sources=sources, proofs=[dict(path='harness/evidence/subitem-a-review/p.log', sha256=digest(b'PASS'))],
                           command=['godot', '--script', 'sim_tests.gd'])
        write_json(self.root/'harness/review-targets.json', dict(targets=[dict(self.target, coverage='Open')]))
        self.review = self.root/'harness/evidence/subitem-a-review/reviewed-closures.json'
        write_json(self.review, dict(records=[self.record]))

    def edit(self, old, new):
        path = self.root/'sim.gd'
        text = path.read_text(); self.assertIn(old, text)
        path.write_text(text.replace(old, new), newline='\n')

    def stale(self):
        return bool(stale_records(self.root))

    def accepted(self):
        return evaluate(self.root, [self.review])['counts'].get('Verified', 0) == 1

    def test_fresh_record_is_valid(self):
        self.assertFalse(self.stale()); self.assertTrue(self.accepted())

    def test_unrelated_function_edit_keeps_record_valid(self):
        self.edit('"a": 1', '"a": 2')
        self.edit('return 1', 'return 2')
        self.assertFalse(self.stale()); self.assertTrue(self.accepted())

    def test_bound_function_edit_stales(self):
        self.edit('return false', 'return true')
        rows = stale_records(self.root)
        self.assertEqual(['sim.gd'], rows[0]['changed_sources']); self.assertEqual(['sim.gd#add_order'], rows[0]['changed_symbols'])
        self.assertFalse(self.accepted())

    def test_dependency_edits_stale(self):
        self.edit('LIMIT := 3', 'LIMIT := 4')
        self.assertTrue(self.stale())

    def test_writer_edit_and_new_writer_stale(self):
        self.edit('\torders = []', '\torders = [0]')
        self.assertTrue(self.stale())
        self.setUp(); self.edit('func unrelated_paint():\n', 'func unrelated_paint():\n\torders.clear()\n')
        self.assertTrue(self.stale())

    def test_deleting_bound_function_stales(self):
        self.edit('func clear_orders():\n\torders = []\n', '')
        self.assertTrue(self.stale()); self.assertFalse(self.accepted())

    def test_deleting_file_stales(self):
        (self.root/'sim.gd').unlink()
        self.assertTrue(self.stale()); self.assertFalse(self.accepted())

    def test_test_file_bound_whole(self):
        (self.root/'sim_tests.gd').write_text(TEST + '# note\n')
        self.assertTrue(self.stale())

    def test_whitespace_only_edits(self):
        # Documented choice: blank lines, trailing spaces and CRLF are ignored; indentation is semantic.
        self.edit('\torders.append(order)\n', '\torders.append(order)   \n\n\n')
        (self.root/'sim.gd').write_bytes((self.root/'sim.gd').read_bytes().replace(b'\n', b'\r\n'))
        self.assertFalse(self.stale())
        self.edit('\treturn true', '    return true')
        self.assertTrue(self.stale())

    def test_symbol_ref_cannot_escape_project(self):
        self.assertFalse(ref_matches(self.root, dict(path='sim.gd', symbol='missing', sha256='x')))


class ApplyBindingTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root/'sim.gd').write_text(SOURCE, newline='\n')
        (self.root/'other.gd').write_text('func untouched():\n\tpass\n', newline='\n')
        (self.root/'sim_tests.gd').write_text(TEST, newline='\n')
        self.target = dict(release='v1', scope_type='category sub-item', scope='S', variant='V', review_perspective='QA')
        old = self.root/'harness/evidence/subitem-a-review/old.log'; old.parent.mkdir(parents=True); old.write_text('old')
        write_json(self.root/'harness/evidence/subitem-a-review/reviewed-closures.json', dict(records=[dict(
            target=self.target, perspective='QA', verdict='verified', finding='Old.', limitations=[],
            sources=[dict(path=p, sha256='0'*64) for p in ('sim.gd', 'other.gd', 'sim_tests.gd')],
            proofs=[dict(path='harness/evidence/subitem-a-review/old.log', sha256=digest(b'old'))],
            command=['godot', '--script', 'sim_tests.gd'])]))
        fresh = self.root/'harness/evidence/subitem-r-review/proofs/x.log'; fresh.parent.mkdir(parents=True); fresh.write_text('PASS')
        rows = stale_records(self.root)
        for row in rows: row['fresh_proof'] = dict(passed=True, log='harness/evidence/subitem-r-review/proofs/x.log')
        write_json(self.root/'harness/evidence/subitem-r-review/packet.json', dict(base='b', source_sha256=source_digest(self.root), records=rows))

    def apply(self, **decision):
        outside = tempfile.TemporaryDirectory(); self.addCleanup(outside.cleanup)
        path = Path(outside.name)/'d.json'
        write_json(path, dict(decisions=[dict(dict(id='subitem-a-review:0', verdict='verified', finding='Limit holds.', basis='Read add_order.'), **decision)]))
        apply(self.root, 'r', path, 'tester')
        return read_json(self.root/'harness/evidence/subitem-r-review/reviewed-closures.json')['records'][0]

    def test_apply_writes_symbols_and_whole_file_fallback(self):
        record = self.apply()
        self.assertEqual('symbol', record['binding'])
        sym = sorted(s['symbol'] for s in record['sources'] if s.get('symbol'))
        self.assertIn('add_order', sym); self.assertNotIn('unrelated_paint', sym)
        whole = sorted(s['path'] for s in record['sources'] if not s.get('symbol'))
        self.assertEqual(['other.gd', 'sim_tests.gd'], whole)   # nothing cited in other.gd: whole file
        self.assertEqual(digest((self.root/'other.gd').read_bytes()), next(s for s in record['sources'] if s['path'] == 'other.gd')['sha256'])

    def test_claim_named_test_function_supplies_roots(self):
        record = self.apply(basis='Diff read.', finding='check_order_limit shows the limit holds.')
        self.assertIn('add_order', [s.get('symbol') for s in record['sources']])

    def test_no_derivable_symbols_binds_whole_files(self):
        record = self.apply(basis='Diff read; behaviour unchanged.')
        self.assertEqual('file', record['binding'])
        self.assertEqual(['sim.gd', 'other.gd', 'sim_tests.gd'], [s['path'] for s in record['sources']])
        self.assertFalse(any(s.get('symbol') for s in record['sources']))

    def test_file_binding_override(self):
        self.assertEqual('file', self.apply(file_binding=True)['binding'])


if __name__ == '__main__': unittest.main()
