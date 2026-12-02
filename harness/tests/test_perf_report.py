import importlib.util
import pathlib
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location('perf_report', ROOT / 'harness' / 'perf_report.py')
perf_report = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(perf_report)

STAT = {'n': 10, 'mean': 120.5, 'p95': 250.0, 'max': 1500.0}
PERF = {
    'scenario': 'res://Training/mature-workshop.json', 'workers': 50, 'stations': 30, 'shift_ticks': 480,
    'machine': {'os': 'Windows', 'cpu': 'Test CPU', 'rendering_driver': 'dummy', 'headless': True},
    'tick_us': STAT, 'frame8_us': STAT, 'save_us': STAT, 'load_us': STAT,
    'draw': {'default_zoom': STAT, 'max_zoom': STAT, 'idle_frame': STAT, 'meaning': 'headless CPU-side only'},
    'save_bytes': 1048576, 'save_limit_bytes': 4194304,
    'memory': {'start': {'static_mb': 1.5, 'static_peak_mb': 2.0, 'objects': 10, 'nodes': 3, 'resources': 4}},
    'notes': ['Not real Web browser frame rate.'],
}


class PerfReportTests(unittest.TestCase):
    """ACC-094: perf.json plus export sizes become Markdown that keeps its caveats."""

    def test_formats_units(self):
        self.assertEqual(perf_report.fmt_us(120.4), '120 us')
        self.assertEqual(perf_report.fmt_us(2500), '2.50 ms')
        self.assertEqual(perf_report.fmt_mb(1048576), '1.00 MB')

    def test_render_contains_numbers_and_caveats(self):
        text = perf_report.render(PERF, [('index.pck', 2097152), ('index.wasm', 1048576)])
        self.assertIn('| Simulation tick (full shift, 480 ticks) | 10 | 120 us | 250 us | 1.50 ms |', text)
        self.assertIn('Save size: 1.00 MB (1048576 bytes) (25.0% of the 4.00 MB limit).', text)
        self.assertIn('| index.pck | 2.00 MB |', text)
        self.assertIn('| index.wasm | 1.00 MB |', text)
        self.assertIn('Not real Web browser frame rate.', text)
        self.assertIn('Draw note: headless CPU-side only.', text)

    def test_export_sizes_finds_pck_and_wasm_only(self):
        with tempfile.TemporaryDirectory() as folder:
            base = pathlib.Path(folder)
            (base / 'sub').mkdir()
            (base / 'a.pck').write_bytes(b'x' * 10)
            (base / 'sub' / 'b.WASM').write_bytes(b'y' * 20)
            (base / 'c.js').write_bytes(b'z')
            self.assertEqual(perf_report.export_sizes(base), [('a.pck', 10), ('sub/b.WASM', 20)])
            self.assertEqual(perf_report.export_sizes(base / 'missing'), [])
            self.assertEqual(perf_report.export_sizes(None), [])

    def test_missing_exports_are_reported_not_invented(self):
        text = perf_report.render(PERF, [])
        self.assertIn('No .pck or .wasm files were found', text)


if __name__ == '__main__':
    unittest.main()
