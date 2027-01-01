"""Format a performance_tests.gd perf.json plus export sizes into Markdown (ACC-094).

Usage: python harness/perf_report.py PERF_JSON [BUILD_DIR]
BUILD_DIR is searched recursively for .pck and .wasm files; their sizes are reported if found.
The report states what the numbers are (headless, CPU-side) so they cannot be mistaken for device evidence.
"""
import json
import pathlib
import sys


def fmt_us(value):
    value = float(value)
    return '%.2f ms' % (value / 1000.0) if value >= 1000 else '%d us' % round(value)


def fmt_mb(nbytes):
    return '%.2f MB' % (nbytes / 1048576.0)


def export_sizes(build_dir):
    """Return [(relative name, bytes)] for every .pck and .wasm under build_dir, sorted by name."""
    if not build_dir:
        return []
    base = pathlib.Path(build_dir)
    if not base.is_dir():
        return []
    found = [p for p in base.rglob('*') if p.is_file() and p.suffix.lower() in ('.pck', '.wasm')]
    return sorted((p.relative_to(base).as_posix(), p.stat().st_size) for p in found)


def stat_row(label, s):
    median = fmt_us(s['median']) if 'median' in s else '-'
    return '| %s | %d | %s | %s | %s | %s |' % (label, s.get('n', 0), median, fmt_us(s['mean']), fmt_us(s['p95']), fmt_us(s['max']))


def render(perf, sizes=()):
    machine = perf.get('machine', {})
    lines = ['# Performance numbers', '']
    for key, value in perf.get('identity', {}).items():
        lines.append('- %s: %s' % (key.replace('_', ' '), value))
    for key in ('build', 'viewport', 'speed', 'delivered'):
        if key in perf:
            lines.append('- %s: %s' % (key, perf[key]))
    lines += ['', '## Machine', '']
    for key in ('os', 'os_version', 'cpu', 'logical_cpus', 'physical_memory_mb', 'video_adapter', 'rendering_method',
                'rendering_driver', 'display_server', 'headless', 'godot', 'debug_build'):
        if key in machine:
            lines.append('- %s: %s' % (key.replace('_', ' '), machine[key]))
    lines += ['', '## Timings (%s, %s workers, %s stations)' % (perf.get('scenario', '?'), perf.get('workers', '?'), perf.get('stations', '?')), '',
              '| Measure | Samples | Median | Mean | p95 | Max |', '|---|---|---|---|---|---|']
    for s in perf.get('frames', []):
        state = 'running at %sx (%s simulated minutes)' % (s['speed'], s['minutes']) if s['speed'] else 'paused'
        if 'detail' in s:
            step = 'detail chosen by the game, step %s at the end' % s['detail_at_end'] if s['detail'] < 0 else 'detail step %s' % s['detail']
            state += ', %s floor, %s, %s draw calls in the last frame' % (s['floor'], step, s['draw_calls'])
        lines.append(stat_row('Frame to frame, game ' + state, s))
    if 'tick_us' in perf:
        lines.append(stat_row('Simulation tick (full shift, %s ticks)' % perf.get('shift_ticks', '?'), perf['tick_us']))
    if 'frame8_us' in perf:
        lines.append(stat_row('8 ticks = one frame at 60x', perf['frame8_us']))
    if 'frame8_with_ghost_us' in perf:
        lines.append(stat_row('8 ticks with the Ghost comparison', perf['frame8_with_ghost_us']))
    draw = perf.get('draw', {})
    for key, label in (('default_zoom', 'Floor draw, default zoom'), ('max_zoom', 'Floor draw, max zoom')):
        if key in draw:
            lines.append(stat_row(label, draw[key]))
    if 'save_us' in perf:
        lines.append(stat_row('Save (validate, backup, rename)', perf['save_us']))
    if 'load_us' in perf:
        lines.append(stat_row('Load and restore', perf['load_us']))
    if 'save_bytes' in perf:
        limit = perf.get('save_limit_bytes', 0)
        extra = ' (%.1f%% of the %s limit)' % (100.0 * perf['save_bytes'] / limit, fmt_mb(limit)) if limit else ''
        lines += ['', 'Save size: %s (%d bytes)%s.' % (fmt_mb(perf['save_bytes']), perf['save_bytes'], extra)]
    if draw.get('meaning'):
        lines += ['', 'Draw note: ' + draw['meaning'] + '.']
    memory = perf.get('memory', {})
    if memory:
        lines += ['', '## Memory', '', '| Point | Static MB | Static peak MB | Objects | Nodes | Resources |', '|---|---|---|---|---|---|']
        for point, m in memory.items():
            lines.append('| %s | %s | %s | %s | %s | %s |' % (point, m.get('static_mb'), m.get('static_peak_mb'), m.get('objects'), m.get('nodes'), m.get('resources')))
    process = perf.get('process_memory', {})
    if process:  # measured outside the engine, so a release build has a number too
        lines += ['', '## Process memory (release build)', '']
        lines += ['- %s: %s MB' % (key.replace('_mb', '').replace('_', ' '), value) for key, value in process.items()]
        for m in perf.get('memory_limits', []):
            lines.append('- limit for %s: %s MB (baseline %s x %s): %s' % (m['name'].replace('_mb', '').replace('_', ' '), m['limit'],
                         m['baseline'], m['factor'], 'over' if m['measured'] > m['limit'] else 'within'))
    if perf.get('budgets'):
        recorded = [b for b in perf['budgets'] if b.get('budget') is not None]
        over = [b['name'] for b in recorded if b['measured'] > b['budget'] and not b.get('warning')]
        warned = [b['name'] for b in recorded if b['measured'] > b['budget'] and b.get('warning')]
        lines += ['', 'Regression budgets exceeded: %s.' % (', '.join(over) or 'none')]
        if warned: lines += ['', 'Warnings (over the threshold, not failed): %s.' % ', '.join(warned)]
        th = perf.get('thresholds')
        if th:  # #47: say which build the thresholds were recorded on, never apply one build's to another
            lines += ['', '## Thresholds (%s build)' % th['build'], '', 'Recorded from: %s.' % th['source'], '',
                      '| Measure | Measured | Baseline | Factor | Threshold |', '|---|---|---|---|---|']
            for b in perf['budgets']:
                if b.get('budget') is None:
                    lines.append('| %s | %s | not recorded for this build | - | - |' % (b['name'], b['measured']))
                else:
                    lines.append('| %s | %s | %s | %s | %s |' % (b['name'], b['measured'], b['baseline'], b['factor'], b['budget']))
    lines += ['', '## Export sizes', '']
    if sizes:
        lines += ['| File | Size |', '|---|---|'] + ['| %s | %s |' % (name, fmt_mb(size)) for name, size in sizes]
    else:
        lines.append('No .pck or .wasm files were found in the build folder.')
    lines += ['', '## What these numbers are', '']
    for note in perf.get('notes', []):
        lines.append('- ' + note)
    return '\n'.join(lines) + '\n'


def main(argv):
    if not argv or len(argv) > 2:
        print(__doc__)
        return 2
    perf = json.loads(pathlib.Path(argv[0]).read_text(encoding='utf-8'))
    sys.stdout.write(render(perf, export_sizes(argv[1] if len(argv) > 1 else None)))
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
