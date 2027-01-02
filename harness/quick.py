"""Run many Godot suites in a few shared processes, for quick answers while you work (python -m harness quick).

Loading the game's scripts takes most of a short suite's time, so suites that extend tests/test_case.gd run one after
another in one Godot, as nodes. A suite that does not pass that way runs again alone, and only that result counts.
This is never evidence: `verify` and GitHub still give every suite a process of its own.
"""
import os
import re
import shutil
import subprocess
from concurrent.futures import ThreadPoolExecutor

from .core import ROOT, godot_path, judge, read_json, run_suites, suite_env

SHARED = 'extends "res://tests/test_case.gd"'
RUNTIME = 'harness/runtime/quick'
# What a suite uses of SceneTree, for a suite that runs as a node inside somebody else's tree.
AS_NODE = '''extends Node
signal finished(code: int)
var root: Window:
	get: return get_tree().root
var process_frame: Signal:
	get: return get_tree().process_frame
var physics_frame: Signal:
	get: return get_tree().physics_frame
var paused: bool:
	get: return get_tree().paused
	set(value): get_tree().paused=value
func create_timer(seconds: float, always: bool=true, physics: bool=false, ignore_scale: bool=false) -> SceneTreeTimer: return get_tree().create_timer(seconds,always,physics,ignore_scale)
func quit(code: int=0) -> void: finished.emit(code)
'''


def changed_suites(root=ROOT):
    """The suites that are changed since main, or that name a changed file."""
    git = lambda *a: subprocess.run(['git', *a], cwd=root, capture_output=True, text=True, encoding='utf-8', check=True).stdout.split('\n')
    base = git('merge-base', 'HEAD', 'origin/main')[0]
    files = {f for f in git('diff', '--name-only', base) + git('ls-files', '--others', '--exclude-standard') if f}
    texts = {name: (root/'tests'/name).read_text(encoding='utf-8') for name in read_json(root/'harness/config.json')['godot_suites']}
    return sorted(name for name, text in texts.items() if f'tests/{name}' in files or any('res://' + f in text for f in files))


def shareable(name, config, root=ROOT):
    text = (root/'tests'/name).read_text(encoding='utf-8')
    return name not in config.get('serial_suites', {}) and text.startswith(SHARED) and '\nfunc run(' in text and 'isolated_profile()' not in text


def split_log(output):
    """{suite: (exit code or None, its own output)} from one shared run."""
    parts = re.split(r'^QUICK BEGIN (\S+)\r?\n', output, flags=re.M)[1:]
    found = {}
    for name, text in zip(parts[::2], parts[1::2]):
        end = re.search(r'^QUICK END (-?\d+)\r?$', text, re.M)
        found[name] = (int(end[1]) if end else None, text)
    return found


def run_shared(names, slot, config, root=ROOT):
    """The names that passed in one shared Godot."""
    folder = root/RUNTIME
    shutil.rmtree(folder/f'profile-{slot}', ignore_errors=True)
    limit = config['timeout_seconds']
    command = [godot_path(), '--headless', '--path', str(root), '--script', 'harness/quick_runner.gd', '--', *names]
    try:
        run = subprocess.run(command, cwd=root, env=suite_env(os.environ, folder, f'profile-{slot}'), stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, timeout=limit * (1 + len(names) // 10))
        output = run.stdout
    except subprocess.TimeoutExpired as late: output = late.stdout or b''
    output = output.decode('utf-8', 'replace')
    (folder/f'{slot}.log').write_text(output, encoding='utf-8')
    left = re.search(r'^ERROR:.*$', output.rpartition('\nQUICK END ')[2], re.M)
    if left: print(f'Left behind at exit by one of {", ".join(names)}: {left[0]}\n  verify fails that suite; find it with: python -m harness suite NAME', flush=True)
    return {name for name, (code, text) in split_log(output).items() if judge(code, text, config['completion'][name])}


def quick(names, jobs=2, root=ROOT):
    config = read_json(root/'harness/config.json')
    names = sorted({name.removesuffix('.gd').removesuffix('_tests') + '_tests.gd' for name in names})
    unknown = [name for name in names if name not in config['completion']]
    if unknown: raise ValueError('No such test suite: ' + ', '.join(unknown))
    shared = [name for name in names if shareable(name, config, root)]
    folder = root/RUNTIME/'suites'
    shutil.rmtree(folder, ignore_errors=True)
    folder.mkdir(parents=True)
    base = (root/'tests/test_case.gd').read_text(encoding='utf-8')
    helpers = base[base.index('## Sets cash the way'):]  # everything after the parts that start and end a process
    (folder/'case.gd').write_text(AS_NODE + 'var failures: Array[String]=[]\nvar checks: int=0\n\n' + helpers, encoding='utf-8', newline='\n')
    for name in shared:
        text = (root/'tests'/name).read_text(encoding='utf-8')
        (folder/name).write_text(text.replace(SHARED, f'extends "res://{RUNTIME}/suites/case.gd"', 1), encoding='utf-8', newline='\n')
    recorded = root/'harness/suite-seconds.json'
    seconds = read_json(recorded) if recorded.is_file() else {}
    slots = [[] for _ in range(max(1, min(jobs, len(shared))))]
    for name in sorted(shared, key=lambda name: (-seconds.get(name, 5), name)):
        min(slots, key=lambda slot: sum(seconds.get(n, 5) for n in slot)).append(name)
    with ThreadPoolExecutor(len(slots)) as pool:
        passed = set().union(*pool.map(lambda item: run_shared(item[1], item[0], config, root) if item[1] else set(), enumerate(slots)))
    for name in sorted(passed): print(name, 'PASS')
    alone = [name for name in names if name not in passed]
    if alone: print(f'{len(alone)} of {len(names)} run alone:', flush=True)
    return run_suites(alone, root) if alone else True
