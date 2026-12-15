"""Run tests/performance_tests.gd (the 50-worker site) inside an exported release build (#47).

Usage: python -m harness.perf_release --target web|windows [--headless] [--sizes EXPORT_DIR] [--godot GODOT] [--templates DIR]
A staging copy of the tracked files is exported with the benchmark as its main loop, so the engine, the
renderer and the game code are the release ones; the game packages themselves hold no benchmark.
Writes perf.json and report.md under harness/runtime/perf-release/<target>. A headless release build is held to
the thresholds recorded in performance_tests.gd from the CI runner; web and rendered builds have none recorded yet.
Breaches are reported, not failed, because another machine is not that runner.
"""
from pathlib import Path
import argparse
import json
import os
import platform
import shutil
import subprocess

from . import perf_report
from .core import ROOT, now
from .release import TEMPLATE_VERSION, sha256_file

PRESETS = {'web': ('Web', 'index.html'), 'windows': ('Windows Desktop', 'UnderNewManagement.exe')}
MARK = 'PERFJSON '
# What the staging copy changes. test_package_content.py fails when a file no longer holds the text.
PATCHES = (
    ('project.godot', 'run/main_scene="res://main.tscn"',
     'run/main_scene="res://perf_empty.tscn"\nrun/main_loop_type="PerfRunner"'),
    ('export_presets.cfg', '*test*.gd, *test*.gd.uid, ', ''),
    ('tests/performance_tests.gd', 'extends "res://tests/test_case.gd"',
     'class_name PerfRunner\nextends "res://tests/test_case.gd"'),
    # A browser context starts with empty storage, so it is already the isolated profile the suite asks for.
    ('tests/test_case.gd', 'if user_dir.contains("/harness/runtime/")',
     'if user_dir.contains("/harness/runtime/") or OS.has_feature("web")'),
)


def patch(path, old, new):
    text = path.read_text(encoding='utf-8')
    if old not in text: raise ValueError(f'{path.name} no longer contains {old!r}')
    path.write_text(text.replace(old, new), encoding='utf-8', newline='\n')


def stage(dest):
    names = subprocess.run(['git', 'ls-files', '-z'], cwd=ROOT, capture_output=True, check=True).stdout.decode().split('\0')
    for name in names:
        if not name or name.startswith(('docs/', 'fixtures/', 'harness/')) or not (ROOT / name).is_file(): continue
        (dest / name).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / name, dest / name)
    (dest / 'perf_empty.tscn').write_text('[gd_scene format=3]\n\n[node name="Empty" type="Node"]\n', encoding='utf-8')
    for name, old, new in PATCHES: patch(dest / name, old, new)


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
        page.on('console', lambda m: log.append(m.text))
        page.goto(f'http://127.0.0.1:{server.server_port}{SUBPATH}index.html')
        for _ in range(900):
            if result(log) or any(line.startswith('FAIL: refusing') for line in log): break
            page.wait_for_timeout(1000)
        gpu = page.evaluate("""() => { const gl = document.createElement('canvas').getContext('webgl2');
            const info = gl.getExtension('WEBGL_debug_renderer_info');
            return gl.getParameter(info ? info.UNMASKED_RENDERER_WEBGL : gl.RENDERER); }""")
        identity = {'browser': 'headless Chrome ' + browser.version, 'webgl_renderer': gpu}
        browser.close()
    server.shutdown()
    return log, identity


def run_windows(build, work, headless):
    env = dict(os.environ)
    for key in ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP'):
        (work / 'profile' / key).mkdir(parents=True, exist_ok=True)
        env[key] = str(work / 'profile' / key)
    done = subprocess.run([str(build / 'UnderNewManagement.exe'), *(['--headless'] if headless else [])], cwd=build, env=env,
                          capture_output=True, text=True, encoding='utf-8', errors='replace', timeout=1800)
    return (done.stdout + done.stderr).splitlines(), {}


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--target', choices=PRESETS, required=True)
    parser.add_argument('--headless', action='store_true', help='Windows only: no renderer, so no frame times')
    parser.add_argument('--godot', default=os.environ.get('GODOT_BIN', 'godot'))
    parser.add_argument('--templates', type=Path, help='folder holding 4.7.2.stable, if Godot does not have them')
    parser.add_argument('--sizes', type=Path, help='the real export folder whose pack and engine sizes to report')
    args = parser.parse_args(argv)
    work = ROOT / 'harness/runtime/perf-release' / args.target
    shutil.rmtree(work, ignore_errors=True)
    source, build = work / 'src', work / 'build'
    build.mkdir(parents=True)
    stage(source)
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
    perf['identity'] = dict(measured=now(), target=args.target + ' release export' + (' (headless)' if args.headless else ''),
                            commit=git('rev-parse', 'HEAD') + (' plus uncommitted changes' if git('status', '--porcelain') else ''),
                            pck_sha256=sha256_file(next(build.glob('*.pck'))) + ' (benchmark staging build)',
                            host=platform.platform(), **identity)
    text = perf_report.render(perf, perf_report.export_sizes(args.sizes))
    (work / 'perf.json').write_text(json.dumps(perf, indent=1), encoding='utf-8')
    (work / 'report.md').write_text(text, encoding='utf-8')
    print(text)
    return 0


if __name__ == '__main__': raise SystemExit(main())
