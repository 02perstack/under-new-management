import importlib.util
import json
import pathlib
import re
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
    'draw': {'default_zoom': STAT, 'max_zoom': STAT, 'meaning': 'headless CPU-side only'},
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
        self.assertIn('| Simulation tick (full shift, 480 ticks) | 10 | - | 120 us | 250 us | 1.50 ms |', text)
        self.assertIn('Save size: 1.00 MB (1048576 bytes) (25.0% of the 4.00 MB limit).', text)
        self.assertIn('| index.pck | 2.00 MB |', text)
        self.assertIn('| index.wasm | 1.00 MB |', text)
        self.assertIn('Not real Web browser frame rate.', text)
        self.assertIn('Draw note: headless CPU-side only.', text)

    def test_frames_name_their_step_of_detail(self):
        """#1698: a frame time without its step of detail cannot be compared."""
        frame = dict(STAT, speed=1, minutes=50, floor='3D', draw_calls=900, detail_at_end=2)
        text = perf_report.render(dict(PERF, frames=[dict(frame, detail=2), dict(frame, detail=-1)]))
        self.assertIn('running at 1x (50 simulated minutes), 3D floor, detail step 2, 900 draw calls in the last frame', text)
        self.assertIn('detail chosen by the game, step 2 at the end', text)

    def test_process_memory_is_reported_when_measured(self):
        text = perf_report.render(dict(PERF, process_memory={'wasm_memory_peak_mb': 312.0}))
        self.assertIn('## Process memory (release build)', text)
        self.assertIn('- wasm memory peak: 312.0 MB', text)
        self.assertNotIn('Process memory', perf_report.render(PERF))
        limited = dict(PERF, process_memory={'wasm_memory_peak_mb': 312.0},
                       memory_limits=[{'name': 'wasm_memory_peak_mb', 'measured': 312.0, 'baseline': 198.8, 'factor': 1.5, 'limit': 298.2}])
        self.assertIn('- limit for wasm memory peak: 298.2 MB (baseline 198.8 x 1.5): over', perf_report.render(limited))

    def test_release_memory_limits_apply_only_where_recorded(self):
        import harness.perf_release as release
        within = release.memory_limits('web', {'wasm_memory_peak_mb': 250.0})
        self.assertEqual(within, [{'name': 'wasm_memory_peak_mb', 'measured': 250.0, 'baseline': 198.8, 'factor': 1.5, 'limit': 298.2}])
        self.assertEqual(release.memory_limits('windows', {'peak_private_mb': 999.0}), [])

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

    def test_thresholds_name_their_build(self):
        """ACC-2240: the report says which build the thresholds were recorded on and marks unrecorded rows."""
        perf = dict(PERF, frame8_with_ghost_us=STAT, thresholds={'build': 'release', 'source': 'CI runs'}, budgets=[
            {'name': 'tick mean (us)', 'measured': 120.5, 'build': 'release', 'baseline': 5200.0, 'factor': 2.0, 'budget': 10400.0},
            {'name': 'peak static memory (MB)', 'measured': 0.0, 'build': 'release', 'budget': None}])
        text = perf_report.render(perf, [])
        self.assertIn('## Thresholds (release build)', text)
        self.assertIn('Recorded from: CI runs.', text)
        self.assertIn('| tick mean (us) | 120.5 | 5200.0 | 2.0 | 10400.0 |', text)
        self.assertIn('| peak static memory (MB) | 0.0 | not recorded for this build | - | - |', text)
        self.assertIn('Regression budgets exceeded: none.', text)
        self.assertIn('| 8 ticks with the Ghost comparison |', text)

    def test_suite_records_editor_and_release_thresholds(self):
        """ACC-2240: performance_tests.gd keeps one baseline per build and picks the one for the build it runs in."""
        suite = (ROOT / 'tests' / 'performance_tests.gd').read_text(encoding='utf-8')
        self.assertIn('var build: String="editor" if OS.is_debug_build() else ("web release" if OS.has_feature("web") else ("headless release"', suite)
        self.assertIn('(row[3] if build=="headless release" else -1.0)', suite)
        rows = re.findall(r'^\t\t\["([^"]+)",.*,([-\w.]+),([-\d.]+),[\d.]+\]', suite, re.M)
        self.assertEqual(len(rows), 11, rows)
        recorded = [name for name, _, release in rows if float(release) > 0]
        self.assertGreaterEqual(len(recorded), 9)

    def test_no_unmeasured_worker_count_claim(self):
        """ACC-2241: published docs name only the measured site's worker count, and never claim one as supported."""
        site = json.loads((ROOT / 'Training' / 'mature-workshop.json').read_text(encoding='utf-8'))
        measured = len(site['workers'])
        files = [ROOT / 'README.md'] + sorted((ROOT / 'docs').glob('*.md'))
        claim = re.compile(r'\b(supports?|handles?|copes? with|up to|scales? to)\b[^.\n]{0,40}?\b\d+\+?\s+(workers|staff|employees)\b', re.I)
        for path in files:
            text = path.read_text(encoding='utf-8')
            self.assertIsNone(claim.search(text), '%s claims a worker count' % path.name)
            if path.name in ('PERFORMANCE.md', 'KNOWN_LIMITATIONS.md'):
                for count in re.findall(r'\b(\d+)\s+workers\b', text):
                    self.assertEqual(int(count), measured, '%s names %s workers; %d were measured' % (path.name, count, measured))
        self.assertIn('No worker count is claimed as supported.', (ROOT / 'docs' / 'PERFORMANCE.md').read_text(encoding='utf-8'))


if __name__ == '__main__':
    unittest.main()
