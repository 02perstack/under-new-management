"""Run tests/performance_tests.gd (the 50-worker site) inside an exported release build (#47).

Usage: python -m harness.perf_release --target web|windows [--headless] [--sizes EXPORT_DIR] [--godot GODOT] [--templates DIR]
       --scene terminal runs tests/terminal_busy.gd instead: 2,000 containers and 100 trucks (#2224); it has no thresholds.
A staging copy of the tracked files is exported with the benchmark as its main loop, so the engine, the
renderer and the game code are the release ones; the game packages themselves hold no benchmark.
Writes perf.json and report.md under harness/runtime/perf-release/<target>. A headless release build is held to
the thresholds recorded in performance_tests.gd from the CI runner; web and rendered builds have none recorded yet.
Breaches are reported, not failed, because another machine is not that runner. Peak process memory is the exception:
it is held to MEMORY_LIMITS (#1093), because memory hardly depends on the machine's speed.
"""
from pathlib import Path
import argparse
import json
import os
import platform
import shutil
import subprocess
import sys

from . import perf_report
from .core import PROFILE_KEYS, ROOT, TEMP_KEYS, now
from .release import TEMPLATE_VERSION, sha256_file

PRESETS = {'web': ('Web', 'index.html'), 'windows': ('Windows Desktop', 'UnderNewManagement.exe')}
SCENES = {'workshop': 'tests/performance_tests.gd', 'terminal': 'tests/terminal_busy.gd'}
MARK = 'PERFJSON '
# Release builds count no static memory, so the process is measured from outside. WebAssembly memory only grows,
# so its size at the end is the run's peak. The hook records every memory the page creates or instantiates.
# #1093, owner decision 2026-12-17: release-build peak memory limits, the measured baseline times 1.5 (the factor
# performance_tests.gd uses for memory). Keyed by target and mode; a measure with no entry is reported, not held.
MEMORY_LIMITS = {
    # main 234e84f, one local run, headless Chrome 158 (2026-12-17)
    'web': {'wasm_memory_peak_mb': 198.8},
    # the higher of the two CI package runs of PR #1208 (runs 49977644019, 49978081248; 2026-12-17, GitHub windows runner)
    'windows headless': {'peak_working_set_mb': 276.0, 'peak_private_mb': 242.8},
}
MEMORY_FACTOR = 1.5
WASM_HOOK = '''(() => { const seen = window.__wasmMemories = [];
  const Memory = WebAssembly.Memory;
  WebAssembly.Memory = function (...a) { const m = new Memory(...a); seen.push(m); return m; };
  WebAssembly.Memory.prototype = Memory.prototype;
  const keep = r => { const i = r.instance || r; for (const v of Object.values((i && i.exports) || {})) if (v instanceof Memory) seen.push(v); return r; };
  for (const name of ['instantiate', 'instantiateStreaming']) { const f = WebAssembly[name]; if (f) WebAssembly[name] = (...a) => f(...a).then(keep); }
})();'''
# What the staging copy changes. test_package_content.py fails when a file no longer holds the text.
PATCHES = (
    ('project.godot', 'run/main_scene="res://main.tscn"',
     'run/main_scene="res://perf_empty.tscn"\nrun/main_loop_type="PerfRunner"'),
    ('export_presets.cfg', '*test*.gd, *test*.gd.uid, ', ''),
    # A browser context starts with empty storage, so it is already the isolated profile the suite asks for.
    ('game/automation_profile.gd', 'static func check(tree: SceneTree) -> bool:',
     'static func check(tree: SceneTree) -> bool:\n\tif OS.has_feature("web"): return true'),
)
# The script of the chosen scene becomes the main loop.
RUNNER = ('extends "res://tests/test_case.gd"', 'class_name PerfRunner\nextends "res://tests/test_case.gd"')


def patch(path, old, new):
    text = path.read_text(encoding='utf-8')
    if old not in text: raise ValueError(f'{path.name} no longer contains {old!r}')
    path.write_text(text.replace(old, new), encoding='utf-8', newline='\n')


def stage(dest, scene):
    names = subprocess.run(['git', 'ls-files', '-z'], cwd=ROOT, capture_output=True, check=True).stdout.decode().split('\0')
    for name in names:
        if not name or name.startswith(('docs/', 'fixtures/', 'harness/')) or not (ROOT / name).is_file(): continue
        (dest / name).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / name, dest / name)
    (dest / 'perf_empty.tscn').write_text('[gd_scene format=3]\n\n[node name="Empty" type="Node"]\n', encoding='utf-8')
    for name, old, new in (*PATCHES, (SCENES[scene], *RUNNER)): patch(dest / name, old, new)


def result(lines):
    for line in lines:
        if line.startswith(MARK): return json.loads(line[len(MARK):])
    return None


def run_web(build):
    from playwright.sync_api import sync_playwright
    from .web_smoke import SUBPATH, serve
    log = []
    server = serve(build)
    with sync_playwright() as p:
        browser = p.chromium.launch(channel='chrome', args=['--enable-gpu', '--use-angle=d3d11' if os.name == 'nt' else '--use-gl=egl'])
        page = browser.new_page(viewport={'width': 1440, 'height': 900})
        page.add_init_script(WASM_HOOK)
        page.on('console', lambda m: log.append(m.text))
        page.goto(f'http://127.0.0.1:{server.server_port}{SUBPATH}index.html')
        for _ in range(900):
            if result(log) or any(line.startswith('FAIL: refusing') for line in log): break
            page.wait_for_timeout(1000)
        gpu = page.evaluate("""() => { const gl = document.createElement('canvas').getContext('webgl2');
            const info = gl.getExtension('WEBGL_debug_renderer_info');
            return gl.getParameter(info ? info.UNMASKED_RENDERER_WEBGL : gl.RENDERER); }""")
        identity = {'browser': 'headless Chrome ' + browser.version, 'webgl_renderer': gpu}
        wasm = page.evaluate('() => Math.max(0, ...Array.from(new Set(window.__wasmMemories || []), m => m.buffer.byteLength))')
        identity['process_memory'] = {'wasm_memory_peak_mb': round(wasm / 1048576.0, 1)} if wasm else {}
        browser.close()
    server.shutdown()
    return log, identity


def run_windows(build, work, headless):
    env = dict(os.environ)
    # game/automation_profile.gd refuses to run unless every profile root is set under harness/runtime.
    for key in PROFILE_KEYS + TEMP_KEYS:
        (work / 'profile' / key).mkdir(parents=True, exist_ok=True)
        env[key] = str(work / 'profile' / key)
    proc = subprocess.Popen([str(build / 'UnderNewManagement.exe'), *(['--headless'] if headless else [])], cwd=build, env=env,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding='utf-8', errors='replace')
    out, _ = proc.communicate(timeout=1800)
    peak = windows_peak(proc)
    return out.splitlines(), {'process_memory': peak} if peak else {}


def build_dir(work):
    """Where the game is exported: beside the work folder, because an exported game takes the folder two
    above its own for harness/runtime (game/automation_profile.gd)."""
    return work.with_name(work.name + '-build')


def windows_peak(proc):
    """Peak working set and peak private bytes of a finished process, read before its handle closes."""
    if sys.platform != 'win32': return {}
    import ctypes
    from ctypes import wintypes

    class Counters(ctypes.Structure):
        _fields_ = [('cb', wintypes.DWORD), ('PageFaultCount', wintypes.DWORD)] + [(n, ctypes.c_size_t) for n in (
            'PeakWorkingSetSize', 'WorkingSetSize', 'QuotaPeakPagedPoolUsage', 'QuotaPagedPoolUsage',
            'QuotaPeakNonPagedPoolUsage', 'QuotaNonPagedPoolUsage', 'PagefileUsage', 'PeakPagefileUsage')]
    counters = Counters(cb=ctypes.sizeof(Counters))
    if not ctypes.WinDLL('psapi').GetProcessMemoryInfo(wintypes.HANDLE(int(proc._handle)), ctypes.byref(counters), counters.cb): return {}
    mb = lambda n: round(n / 1048576.0, 1)
    return {'peak_working_set_mb': mb(counters.PeakWorkingSetSize), 'peak_private_mb': mb(counters.PeakPagefileUsage)}


def memory_limits(kind, measured):
    """[{name, measured, baseline, factor, limit}] for each measured process-memory value with a recorded baseline."""
    baselines = MEMORY_LIMITS.get(kind, {})
    return [{'name': name, 'measured': value, 'baseline': baselines[name], 'factor': MEMORY_FACTOR,
             'limit': round(baselines[name] * MEMORY_FACTOR, 1)} for name, value in measured.items() if name in baselines]


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--target', choices=PRESETS, required=True)
    parser.add_argument('--scene', choices=SCENES, default='workshop')
    parser.add_argument('--headless', action='store_true', help='Windows only: no renderer, so no frame times')
    parser.add_argument('--godot', default=os.environ.get('GODOT_BIN', 'godot'))
    parser.add_argument('--templates', type=Path, help='folder holding 4.7.2.stable, if Godot does not have them')
    parser.add_argument('--sizes', type=Path, help='the real export folder whose pack and engine sizes to report')
    args = parser.parse_args(argv)
    work = ROOT / 'harness/runtime/perf-release' / args.target
    source, build = work / 'src', build_dir(work)
    for folder in (work, build): shutil.rmtree(folder, ignore_errors=True)
    build.mkdir(parents=True)
    stage(source, args.scene)
    env = dict(os.environ)
    if args.templates:
        env['APPDATA'] = str(work / 'APPDATA')
        shutil.copytree(args.templates / TEMPLATE_VERSION, work / 'APPDATA/Godot/export_templates' / TEMPLATE_VERSION)
    preset, entry = PRESETS[args.target]
    with open(work / 'export.log', 'w', encoding='utf-8') as log:
        for step in (['--import'], ['--export-release', preset, str(build / entry)]):
            subprocess.run([args.godot, '--headless', '--path', str(source), *step], env=env, check=True,
                           stdout=log, stderr=subprocess.STDOUT)
    lines, identity = run_web(build) if args.target == 'web' else run_windows(build, work, args.headless)
    (work / 'run.log').write_text('\n'.join(lines) + '\n', encoding='utf-8')
    perf = result(lines)
    if not perf:
        print('FAIL: the release build printed no result; see', work / 'run.log')
        return 1
    git = lambda *a: subprocess.run(['git', *a], cwd=ROOT, capture_output=True, text=True, check=True).stdout.strip()
    process_memory = identity.pop('process_memory', {})
    if process_memory: perf['process_memory'] = process_memory
    perf['memory_limits'] = memory_limits(args.target + (' headless' if args.headless else ''), process_memory)
    perf['identity'] = dict(measured=now(), target=args.target + ' release export' + (' (headless)' if args.headless else ''),
                            commit=git('rev-parse', 'HEAD') + (' plus uncommitted changes' if git('status', '--porcelain') else ''),
                            pck_sha256=sha256_file(next(build.glob('*.pck'))) + ' (benchmark staging build)',
                            host=platform.platform(), **identity)
    if args.scene == 'terminal':
        (work / 'perf.json').write_text(json.dumps(perf, indent=1), encoding='utf-8')
        print(json.dumps(perf, indent=1))
        return 0
    text = perf_report.render(perf, perf_report.export_sizes(args.sizes))
    (work / 'perf.json').write_text(json.dumps(perf, indent=1), encoding='utf-8')
    (work / 'report.md').write_text(text, encoding='utf-8')
    print(text)
    over = [m['name'] for m in perf['memory_limits'] if m['measured'] > m['limit']]
    if over:
        print('FAIL: release peak memory over its limit:', ', '.join(over))
        return 1
    return 0


if __name__ == '__main__': raise SystemExit(main())
