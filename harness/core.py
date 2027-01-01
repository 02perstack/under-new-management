from __future__ import annotations

import hashlib
import itertools
import json
import os
from pathlib import Path
import re
import shutil
import sqlite3
import statistics
import subprocess
import sys
import time
import uuid
from contextlib import contextmanager
from datetime import datetime, timezone


ROOT = Path(__file__).resolve().parents[1]
IGNORED = {'.git', '.godot', '__pycache__', 'evidence', 'state', 'runtime'}


def now():
    return datetime.now(timezone.utc).isoformat()


def digest(data):
    return hashlib.sha256(data).hexdigest()


def encoded(value):
    return json.dumps(value, sort_keys=True, separators=(',', ':')).encode()


def read_json(path):
    return json.loads(Path(path).read_text(encoding='utf-8-sig'))


def write_json(path, value):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_suffix('.tmp')
    temp.write_text(json.dumps(value, indent=2) + '\n', encoding='utf-8')
    temp.replace(path)


def source_manifest(root=ROOT):
    return {p.relative_to(root).as_posix(): digest(p.read_bytes())
            for p in sorted(root.rglob('*')) if p.is_file()
            and not any(part in IGNORED for part in p.relative_to(root).parts)
            and p.suffix not in ('.pyc', '.tmp', '.log')
            and p.relative_to(root).as_posix() != 'harness/release-gates.json'}  # gate status records evidence; it must not invalidate it


def source_digest(root=ROOT):
    return digest(encoded(source_manifest(root)))


def safe_path(root, name):
    path = (root / name).resolve()
    if not path.is_relative_to(root.resolve()):
        raise ValueError('Path escapes project: ' + name)
    return path


# Folders that hold files known by bare name. Requirements, suite lists, acceptance plans and review records
# written before the folders existed name a file alone ("simulation.gd"); locate() finds it.
SOURCE_DIRS = ('tests', 'game', 'game/sim', 'game/ui', 'game/planner', 'game/render', 'game/audio', 'docs', 'docs/archive')


def locate(root, name):
    """The file a reference names: the path itself, else a bare name inside one SOURCE_DIRS folder."""
    root = Path(root)
    path = safe_path(root, name)
    if path.exists() or '/' in name or '\\' in name: return path
    found = [root/d/name for d in SOURCE_DIRS if (root/d/name).is_file()]
    if len(found) > 1: raise ValueError('Ambiguous file name: ' + name)
    return found[0].resolve() if found else path


def relative_source(root, name):
    """``name`` as a project path with forward slashes, following locate()."""
    path = locate(root, name)
    return path.relative_to(Path(root).resolve()).as_posix()


def suite_names(root):
    return sorted(p.name for folder in (root, root/'tests') for p in folder.glob('*_tests.gd'))


def trace_errors(root=ROOT):
    errors = []
    config = read_json(root/'harness/config.json')
    actual = suite_names(root)
    # Every message says what to do, because a newcomer meets it before any rule (#1712).
    for key in ('godot_suites', 'completion'):
        if key not in config: continue
        for name in sorted(set(actual) - set(config[key])):
            errors.append(f'{name}: this test suite is not listed. Add it to "{key}" in harness/config.json, in the form and order of its neighbours.')
        for name in sorted(set(config[key]) - set(actual)):
            errors.append(f'{name}: "{key}" in harness/config.json lists this test suite, but the file does not exist. Remove the entry or restore the file.')
    if config['godot_suites'] != sorted(config['godot_suites']) or len(config['godot_suites']) != len(set(config['godot_suites'])):
        errors.append('"godot_suites" in harness/config.json must be in alphabetical order, with every suite once.')
    requirements = read_json(root/'harness/requirements.json')
    seen = set()
    for req in requirements:
        if req['id'] in seen:
            errors.append(req['id'] + ': two rows in harness/requirements.json have this id. Give the new row the next free ACC- number.')
        seen.add(req['id'])
        for key in ('description', 'release', 'owner', 'acceptance', 'status', 'next_action'):
            if not req.get(key): errors.append(req['id'] + f': its row in harness/requirements.json needs a text for "{key}".')
        if req.get('status') not in ('open', 'implemented', 'blocked'):
            errors.append(req['id'] + ': unsupported status (verification belongs to evidence)')
        for ref in req.get('sources', []) + req.get('tests', []):
            try:
                if not locate(root, ref).is_file(): errors.append(req['id'] + f': its row in harness/requirements.json names {ref}, but there is no such file. Correct the name or restore the file.')
            except ValueError as exc: errors.append(str(exc))
        for dep in req.get('dependencies', []):
            if dep not in {r['id'] for r in requirements}: errors.append(req['id'] + ': missing dependency ' + dep)
    from .scope import trace_errors as scope_trace_errors   # ACC-077; imported late (scope imports core)
    errors.extend(scope_trace_errors(root))
    from .reviews import problems as review_problems   # reviews imports core
    errors.extend(review_problems(root))
    return errors


class Ledger:
    """Transactional append-only event log; hash chain detects accidental alteration.

    This is not a security boundary against a process with filesystem write access.
    SQLite serializes writers; task state is reconstructed after every transaction.
    """
    def __init__(self, path):
        self.path = Path(path)
        self.path.parent.mkdir(parents=True, exist_ok=True)
        with self.connect() as db:
            db.execute('CREATE TABLE IF NOT EXISTS events (seq INTEGER PRIMARY KEY, payload TEXT NOT NULL, previous TEXT NOT NULL, hash TEXT NOT NULL)')
            db.execute("CREATE TRIGGER IF NOT EXISTS no_update BEFORE UPDATE ON events BEGIN SELECT RAISE(ABORT, 'append-only'); END")
            db.execute("CREATE TRIGGER IF NOT EXISTS no_delete BEFORE DELETE ON events BEGIN SELECT RAISE(ABORT, 'append-only'); END")

    @contextmanager
    def connect(self):
        connection = sqlite3.connect(self.path, timeout=10)
        try:
            with connection:
                yield connection
        finally:
            connection.close()

    def _events(self, db):
        previous = ''
        events = []
        for seq, payload, prev, value in db.execute('SELECT * FROM events ORDER BY seq'):
            if seq != len(events)+1 or prev != previous or digest((prev+payload).encode()) != value:
                raise ValueError('Ledger integrity failure')
            events.append(json.loads(payload))
            previous = value
        return events, previous

    def events(self):
        with self.connect() as db: return self._events(db)[0]

    def append(self, event, expected_state=None):
        with self.connect() as db:
            db.execute('BEGIN IMMEDIATE')
            events, previous = self._events(db)
            task_events = [e for e in events if e.get('task') == event.get('task')]
            current = task_events[-1]['state'] if task_events else None
            if current != expected_state:
                raise ValueError(f'State conflict: expected {expected_state}, got {current}')
            payload = encoded(dict(event, at=now())).decode()
            db.execute('INSERT INTO events VALUES (?,?,?,?)',
                       (len(events)+1, payload, previous, digest((previous+payload).encode())))

    def task(self, task_id):
        result = {}
        for event in self.events():
            if event.get('task') == task_id: result.update(event)
        if not result: raise ValueError('Unknown task: ' + task_id)
        return result


def judge(code, output, completion=None):
    """A gate passes when it ends with 0, prints no error and prints its PASS lines."""
    bad = bool(re.search(r'SCRIPT ERROR:|(?:^|\n)ERROR:|Assertion failed|Traceback \(most recent', output))
    return code == 0 and not bad and (completion is None or len(re.findall(completion['pattern'], output)) >= completion['count'])


def execute(command, cwd, env, timeout, log, completion=None):
    start = time.monotonic()
    timed_out = False
    try:
        proc = subprocess.run(command, cwd=cwd, env=env, capture_output=True, timeout=timeout)
        output = (proc.stdout + proc.stderr).decode('utf-8', 'replace')
        code = proc.returncode
    except subprocess.TimeoutExpired as exc:
        output = ((exc.stdout or b'') + (exc.stderr or b'')).decode('utf-8', 'replace')
        code, timed_out = 124, True
    except OSError as exc:
        output, code = str(exc), 127
    log.parent.mkdir(parents=True, exist_ok=True)
    log.write_text(output, encoding='utf-8')
    passed = judge(code, output, completion)
    return dict(command=command, exit_code=code, timeout=timed_out, passed=passed,
                seconds=round(time.monotonic()-start, 3), log=log.name, log_sha256=digest(log.read_bytes()))


def godot_path():
    return os.environ.get('GODOT_BIN') or shutil.which('godot_console') or shutil.which('godot') or 'godot'


def doctor():
    result = dict(at=now(), python=sys.version, platform=sys.platform, tools={})
    for name, command in {'git':['git','--version'], 'godot':[godot_path(),'--version'],
                          'node':['node','--version'], 'docker':['docker','--version'],
                          'uv':['uv','--version']}.items():
        try:
            p = subprocess.run(command, capture_output=True, timeout=15)
            result['tools'][name] = dict(exit_code=p.returncode, output=(p.stdout+p.stderr).decode('utf-8','replace').strip())
        except (OSError, subprocess.TimeoutExpired) as exc:
            result['tools'][name] = dict(available=False, error=str(exc))
    return result


PROFILE_KEYS = ('APPDATA', 'LOCALAPPDATA', 'XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_CACHE_HOME')
TEMP_KEYS = ('TEMP', 'TMP', 'TMPDIR')
_LISTEN = re.compile(r'\b(TCPServer|UDPServer|PacketPeerUDP|ENetMultiplayerPeer|WebSocketMultiplayerPeer|DTLSServer)\b')
_PORT = re.compile(r'\.(?:listen|bind|create_server)\(\s*(\d+)')
_RES_WRITE = re.compile(r'(?:FileAccess\.open|ConfigFile\(\)\.save|\.save|DirAccess\.\w+_absolute|make_dir\w*)\(\s*"(res://[^"]+)"[^)\n]*(?:WRITE|\))')


def default_jobs():
    return max(1, min(6, (os.cpu_count() or 2)//2))


def suite_env(base, profile, name, temp=True):
    """A private copy of the environment whose profile, data, cache (and temp) roots are per suite.

    ``temp=False`` keeps the system temp directory: the Python harness tests nest whole fake
    project trees in temp, which would exceed the Windows path limit under harness/runtime.
    """
    env = dict(base)
    for key in PROFILE_KEYS + (TEMP_KEYS if temp else ()):
        location = profile/name/key
        location.mkdir(parents=True, exist_ok=True)
        env[key] = str(location)
    return env


def concurrency_plan(root, config):
    """Suites that must not overlap another suite, with the reason (HAR-010).

    Each suite gets its own user:// (APPDATA/XDG) and temp directory, so profile files never
    collide. What can still collide is a shared fixed network port or a write into res:// (the
    shared project tree). Config ``serial_suites`` ({suite: reason}) adds owner-declared cases.
    """
    serial = dict(config.get('serial_suites', {}))
    ports, writes = {}, {}
    for name in config['godot_suites']:
        path = locate(root, name)
        text = path.read_text(encoding='utf-8', errors='replace') if path.is_file() else ''
        if _LISTEN.search(text):
            for port in _PORT.findall(text) or ['dynamic']: ports.setdefault(port, []).append(name)
        for target in _RES_WRITE.findall(text):
            if '/harness/runtime' not in target: writes.setdefault(target, []).append(name)
    for port, names in ports.items():
        for name in names:
            serial.setdefault(name, f'opens network port {port}' + (f' shared with {", ".join(n for n in names if n != name)}' if len(names) > 1 else ''))
    for target, names in writes.items():
        for name in names:
            serial.setdefault(name, f'writes shared project path {target}')
    return {name: serial[name] for name in config['godot_suites'] if name in serial}


def run_gates(specs, jobs, budget_end, serial=()):
    """Yield (name, result) for (name, command, completion, timeout, env, log, cwd) specs.

    ``jobs`` workers run non-serial specs concurrently; ``serial`` specs then run one at a time
    with nothing else running. Each spec keeps its own timeout, capped by the remaining budget
    when it starts. ``jobs == 1`` runs every spec in order, exactly as before.
    """
    from concurrent.futures import ThreadPoolExecutor, as_completed

    def one(spec):
        name, command, completion, timeout, env, log, cwd = spec
        remaining = budget_end - time.monotonic()
        if remaining <= 0:
            return name, dict(passed=False, reason='run budget exhausted')
        return name, execute(command, cwd, env, min(timeout, remaining), log, completion)

    pooled = [s for s in specs if jobs > 1 and s[0] not in serial]
    if pooled:
        with ThreadPoolExecutor(max_workers=jobs) as pool:
            for future in as_completed([pool.submit(one, spec) for spec in pooled]):
                yield future.result()
    for spec in specs:
        if spec not in pooled: yield one(spec)


def gate_commands(root, config):
    commands = [('harness-tests', [sys.executable,'-m','unittest','discover','-s','harness/tests','-v'], {'pattern':r'\nOK\s*$', 'count':1}),
                ('godot-import', [godot_path(),'--headless','--path',str(root),'--editor','--import','--quit'], None)]
    commands += [(name, [godot_path(),'--headless','--path',str(root),'--script',relative_source(root, name)], config['completion'][name]) for name in config['godot_suites']]
    return commands


def shard_suites(config, shard, seconds=None):
    """The Godot suites shard (k, n) runs: longest first, each to the shard with the least work so far.

    ``seconds`` ({gate: recorded duration}) only decides where a suite runs; one without a record counts as the median.
    """
    k, n = shard
    seconds = seconds or {}
    serial = config.get('serial_suites', {})
    typical = statistics.median(seconds.values()) if seconds else 1
    # A serial suite has its machine to itself, so it costs twice as much as one of the two suites a CI machine runs at once.
    cost = {name: seconds.get(name, typical) * (2 if name in serial else 1) for name in config['godot_suites']}
    load = [2 * seconds.get('harness-tests', 0)] + [0] * (n - 1)  # shard 1 also runs the harness tests, alone
    parts = [set() for _ in range(n)]
    for name in sorted(cost, key=lambda name: (-cost[name], name)):
        least = load.index(min(load))
        parts[least].add(name)
        load[least] += cost[name]
    return parts[k - 1]


def record_seconds(paths, root=ROOT):
    """Write harness/suite-seconds.json, which balances the shards, from the mean durations in verify reports."""
    known = {'harness-tests', *read_json(root/'harness/config.json')['godot_suites']}
    found = {}
    for path in paths:
        for gate in read_json(path)['gates']:
            if gate['name'] in known and gate.get('passed') and 'seconds' in gate:
                found.setdefault(gate['name'], []).append(gate['seconds'])
    if not found: raise ValueError('No recorded durations in these reports')
    write_json(root/'harness/suite-seconds.json', {name: round(statistics.mean(found[name]), 1) for name in sorted(found)})
    return root/'harness/suite-seconds.json'


def verify(root=ROOT, budget_seconds=1800, jobs=None, shard=None):
    """shard=(k, n): run only shard k of n (CI runs the n shards on separate machines; merge_evidence joins them).
    Every shard runs trace and godot-import; harness-tests runs in shard 1."""
    start = time.monotonic()
    config = read_json(root/'harness/config.json')
    if shard and not 1 <= shard[0] <= shard[1]: raise ValueError('shard must be K/N with 1 <= K <= N')
    jobs = int(jobs or config.get('jobs') or default_jobs())
    if jobs < 1: raise ValueError('jobs must be at least 1')
    run_id = datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%S') + '-' + uuid.uuid4().hex[:8]
    directory = root/'harness/evidence'/run_id
    directory.mkdir(parents=True)
    before = source_manifest(root)
    report = dict(schema=1, run_id=run_id, started=now(), source_sha256=digest(encoded(before)),
                  source_files=before, environment=doctor(), gates=[], scope='automated-source',
                  release_verified=False, jobs=jobs)
    if shard: report['shard'] = list(shard)
    profile = root/'harness/runtime'/run_id
    trace = trace_errors(root)
    engine = report['environment']['tools'].get('godot', {})
    if engine.get('exit_code') != 0 or not engine.get('output','').startswith(config['godot_version']+'.'):
        trace.append('Required Godot version unavailable: ' + config['godot_version'])
    trace_log = directory/'trace.log'
    trace_log.write_text('\n'.join(trace) if trace else 'PASS: requirement references and suite inventory\n', encoding='utf-8')
    report['gates'].append(dict(name='trace', passed=not trace, exit_code=int(bool(trace)), log=trace_log.name, log_sha256=digest(trace_log.read_bytes())))
    serial = concurrency_plan(root, config) if jobs > 1 else {}
    report['serial_suites'] = serial
    commands = gate_commands(root, config)
    if shard:
        recorded = root/'harness/suite-seconds.json'
        keep = shard_suites(config, shard, read_json(recorded) if recorded.is_file() else None) | {'godot-import'} | ({'harness-tests'} if shard[0] == 1 else set())
        commands = [c for c in commands if c[0] in keep]
    order = {name: position for position, (name, _, _) in enumerate(commands)}
    specs = []
    for name, command, completion in commands:
        timeout = config.get('suite_timeouts', {}).get(name, config['timeout_seconds'])
        specs.append((name, command, completion, timeout, suite_env(os.environ, profile, name, temp=name != 'harness-tests'),
                      directory/(name+'.log'), root))
    budget_end = start + budget_seconds
    # harness-tests and godot-import stay first and sequential: suites need the import cache.
    prefix = [s for s in specs if s[0] in ('harness-tests', 'godot-import')]
    suites = [s for s in specs if s not in prefix]
    finished = []
    for name, result in itertools.chain(run_gates(prefix, 1, budget_end), run_gates(suites, jobs, budget_end, serial)):
        finished.append(dict(name=name, **result))
        # Report entries keep the configured gate order whatever the completion order.
        report['gates'] = report['gates'][:1] + sorted(finished, key=lambda g: order[g['name']])
        write_json(directory/'report.json', report)
        print(name, 'PASS' if result['passed'] else 'FAIL', flush=True)
    report['wall_seconds'] = round(time.monotonic()-start, 3)
    report['source_unchanged'] = before == source_manifest(root)
    report['passed'] = report['source_unchanged'] and all(g['passed'] for g in report['gates'])
    report['finished'] = now()
    write_json(directory/'report.json', report)
    return directory/'report.json'


def run_suites(names, root=ROOT):
    """Run single Godot suites, each with a throw-away player profile, and print why one failed. This is no evidence for a review."""
    config = read_json(root/'harness/config.json')
    names = [name.removesuffix('.gd').removesuffix('_tests') + '_tests.gd' for name in names]
    unknown = [name for name in names if name not in config['completion']]
    if unknown: raise ValueError('No such test suite: ' + ', '.join(unknown) + '. The suites are the files in tests/ that end in _tests.gd.')
    folder = root/'harness/runtime/suites'
    commands = [c for c in gate_commands(root, config) if c[0] in names or c[0] == 'godot-import' and not (root/'.godot/imported').is_dir()]
    good = True
    for name, command, completion in commands:
        shutil.rmtree(folder/name, ignore_errors=True)  # what the last run saved would decide this one
        if (folder/name).exists(): print(f'{name}: the profile of the last run could not be removed, so what it saved may decide this run. Close the program that uses {folder/name}.', flush=True)
        log = folder/(name + '.log')
        result = execute(command, root, suite_env(os.environ, folder, name), config.get('suite_timeouts', {}).get(name, config['timeout_seconds']), log, completion)
        good = good and result['passed']
        print(name, 'PASS' if result['passed'] else 'FAIL', flush=True)
        if result['exit_code'] == 127: raise ValueError(f'Godot was not found. Install Godot {config["godot_version"]} and set GODOT_BIN to the full path of its console program.')
        if not result['passed']:
            lines = [line for line in log.read_text(encoding='utf-8').splitlines() if re.search(r'FAIL|SCRIPT ERROR|Assertion failed|^ERROR|^\s+at: ', line)]
            print('\n'.join(lines[:20]) or 'It ended without its PASS line.', f'Whole log: {log}', sep='\n')
    return good


def merge_evidence(paths, root=ROOT):
    """Join the shard reports of one source into a single run, as one unsharded verify would have written it."""
    reports = [(Path(p).resolve(), read_json(p)) for p in paths]
    if not reports: raise ValueError('No shard reports to merge')
    shards = sorted(tuple(r.get('shard') or ()) for _, r in reports)
    n = shards[0][1] if shards[0] else 0
    if not n or shards != [(k, n) for k in range(1, n+1)]: raise ValueError('Shard reports must be exactly 1/N..N/N')
    if len({r['source_sha256'] for _, r in reports}) != 1: raise ValueError('Shard reports are for different sources')
    run_id = datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%S') + '-' + uuid.uuid4().hex[:8]
    directory = root/'harness/evidence'/run_id
    directory.mkdir(parents=True)
    first = dict(sorted(reports, key=lambda item: item[1]['shard'][0])[0][1])
    gates = {}
    for folder, report in sorted(reports, key=lambda item: item[1]['shard'][0]):
        for gate in report['gates']:
            if gate['name'] in gates:  # trace and godot-import run in every shard: keep shard 1's, but every one must pass
                if not gate['passed']: gates[gate['name']] = dict(gate, passed=False)
                continue
            shutil.copyfile(safe_path(folder.parent, gate['log']), directory/gate['log'])
            gates[gate['name']] = gate
    order = {name: position for position, name in enumerate(['trace', 'harness-tests', 'godot-import', *read_json(root/'harness/config.json')['godot_suites']])}
    first.update(run_id=run_id, gates=sorted(gates.values(), key=lambda g: order.get(g['name'], len(order))),
                 shards=[r['run_id'] for _, r in reports], wall_seconds=max(r.get('wall_seconds', 0) for _, r in reports),
                 source_unchanged=all(r.get('source_unchanged') for _, r in reports), finished=now())
    first.pop('shard', None)
    first['passed'] = first['source_unchanged'] and all(g['passed'] for g in first['gates'])
    write_json(directory/'report.json', first)
    return directory/'report.json'


def validate_evidence(path, root=ROOT):
    path = Path(path).resolve()
    if not path.is_relative_to((root/'harness/evidence').resolve()): raise ValueError('Evidence must be inside project evidence directory')
    report = read_json(path)
    expected = {'trace','harness-tests','godot-import',*read_json(root/'harness/config.json')['godot_suites']}
    gates = report.get('gates', [])
    if len(gates) != len(expected) or {g['name'] for g in gates} != expected:
        raise ValueError('Incomplete or duplicate verification gates')
    if not report.get('passed') or not report.get('source_unchanged') or not all(g.get('passed') and g.get('exit_code') == 0 for g in gates):
        raise ValueError('Verification did not pass')
    if report['source_sha256'] != source_digest(root): raise ValueError('Evidence is stale for current source')
    for gate in gates:
        log = safe_path(path.parent, gate['log'])
        if digest(log.read_bytes()) != gate['log_sha256']: raise ValueError('Evidence log changed: ' + gate['name'])
    return report


def plan(ledger, task_id, requirement_ids, root=ROOT, max_attempts=2, budget_seconds=1800):
    if not re.fullmatch(r'[a-z0-9][a-z0-9-]{0,63}', task_id): raise ValueError('Invalid task ID')
    known = {r['id'] for r in read_json(root/'harness/requirements.json')}
    if not requirement_ids or not set(requirement_ids) <= known: raise ValueError('Unknown or empty requirements')
    if not 1 <= max_attempts <= 5 or not 1 <= budget_seconds <= 7200: raise ValueError('Invalid bounded budget')
    ledger.append(dict(task=task_id, state='planned', requirements=requirement_ids, attempts=0,
                       max_attempts=max_attempts, budget_seconds=budget_seconds, spent_seconds=0))


def run_task(ledger, task_id, root=ROOT):
    task = ledger.task(task_id)
    if task['state'] not in ('planned','blocked'): raise ValueError('Task must be planned or blocked; recover interrupted tasks first')
    if task['attempts'] >= task['max_attempts']: raise ValueError('Attempt budget exhausted')
    remaining = task['budget_seconds'] - task['spent_seconds']
    if remaining <= 0: raise ValueError('Time budget exhausted')
    ledger.append(dict(task=task_id, state='running', attempts=task['attempts']+1), task['state'])
    start = time.monotonic()
    try:
        evidence = verify(root, remaining)
        ledger.append(dict(task=task_id, state='verifying', evidence=evidence.relative_to(root).as_posix()), 'running')
        validate_evidence(evidence, root)
        state, reason = 'verified', 'Automated source gates passed; no product release claim'
    except Exception as exc:
        state, reason = 'blocked', str(exc)
    current = ledger.task(task_id)['state']
    ledger.append(dict(task=task_id, state=state, reason=reason,
                       spent_seconds=task['spent_seconds']+time.monotonic()-start), current)
    return ledger.task(task_id)


def recover(ledger, task_id):
    task = ledger.task(task_id)
    if task['state'] not in ('running','verifying'): raise ValueError('Task is not interrupted')
    # Conservatively consume remaining time: an interrupted process cannot prove its elapsed usage.
    ledger.append(dict(task=task_id, state='blocked', reason='Interrupted run; create a new bounded task to retry',
                       spent_seconds=task['budget_seconds']), task['state'])


# Release policy: gate IDs a release requires, the evidence type each gate needs, and the predecessor whose freeze it needs.
RELEASE_GATES = {'v1': ('GAME-ROUTE', 'GAME-ACCEPTANCE', 'ARTIFACTS', 'PLATFORMS'), 'v2': ('V2',), 'v3': ('V3',)}
GATE_EVIDENCE = {'GAME-ROUTE': 'harness-verify', 'GAME-ACCEPTANCE': 'human-acceptance',
                 'ARTIFACTS': 'artifact-acceptance', 'PLATFORMS': 'platform-acceptance',
                 'V2': 'platform-acceptance', 'V3': 'platform-acceptance'}
PREDECESSOR = {'v2': 'v1', 'v3': 'v2'}


def _artifacts_match(root, record):
    items = record.get('artifacts')
    if not isinstance(items, list) or not items: return False
    try:
        return all(isinstance(a, dict) and digest(safe_path(root, a['path']).read_bytes()) == a['sha256'] for a in items)
    except (KeyError, TypeError, OSError, ValueError):
        return False


def _gate_error(root, gate, frozen_release=None):
    """Why this gate's evidence does not certify it, or None. A matching source hash and passed=true are never enough."""
    kind = 'release-freeze' if frozen_release else GATE_EVIDENCE[gate['id']]
    try:
        path = safe_path(root, gate['evidence'])
        if kind == 'harness-verify':  # a real verification report: gates, log digests and source all re-checked
            validate_evidence(path, root); return None
        record = read_json(path)
        if record.get('type') != kind: return 'Wrong evidence type: expected ' + kind
        if kind == 'release-freeze':
            if record.get('release') != frozen_release: return 'Freeze is for another release'
            if not record.get('approved_by') or not record.get('commit'): return 'Freeze lacks commit or owner approval'
            return None if _artifacts_match(root, record) else 'Frozen artifact digest changed or missing'
        if record.get('source_sha256') != source_digest(root) or record.get('passed') is not True: return 'Stale or failed evidence'
        # Independent proof: a named reviewer who is not whoever recorded it, with their observations.
        if not record.get('reviewer') or record.get('reviewer') == record.get('recorded_by') or not record.get('observations'):
            return 'No independent reviewer record'
        if kind != 'human-acceptance' and not _artifacts_match(root, record): return 'Exact artifact digest does not match'
    except (KeyError, OSError, ValueError, AttributeError) as exc:
        return 'Invalid evidence: ' + str(exc)
    return None


def _release_blockers(root, release, policy):
    required = RELEASE_GATES[release]
    ids = [g.get('id') if isinstance(g, dict) else None for g in policy]
    known = {i for ids_ in RELEASE_GATES.values() for i in ids_}
    blockers = [dict(id=i, reason='Unknown or duplicate gate') for i in set(ids) if i not in known or ids.count(i) > 1]
    gates = {g['id']: g for g in policy if isinstance(g, dict) and ids.count(g.get('id')) == 1 and g.get('id') in required}
    for gate_id in required:
        gate = gates.get(gate_id)
        if gate is None:
            if not any(b['id'] == gate_id for b in blockers): blockers.append(dict(id=gate_id, reason='Required gate missing'))
        elif gate.get('status') != 'verified': blockers.append(dict(id=gate_id, reason='Gate not verified: ' + str(gate.get('status'))))
        elif (why := _gate_error(root, gate)): blockers.append(dict(id=gate_id, reason=why))
    return blockers


def release_status(root=ROOT, release='v1'):
    """Eligibility of one release for owner approval. Later releases' gates never block an earlier one; a later release
    needs its predecessor frozen. Eligibility is not publishing approval: that is the freeze record's owner approval."""
    if release not in RELEASE_GATES: raise ValueError('Unknown release: ' + str(release))
    try:
        policy = read_json(root/'harness/release-gates.json')
        if not isinstance(policy, list) or not policy: raise ValueError('empty')
    except (OSError, ValueError):
        return dict(release=release, release_verified=False, reason='Release policy missing or malformed',
                    blockers=[dict(id='policy', reason='Release policy missing or malformed')], gates=[])
    blockers = _release_blockers(root, release, policy)
    if release in PREDECESSOR:  # the gate names the frozen, owner-approved predecessor record
        gate = next((g for g in policy if isinstance(g, dict) and g.get('id') == RELEASE_GATES[release][0]), {})
        why = _gate_error(root, dict(id='FREEZE', evidence=gate.get('predecessor_freeze', '')), PREDECESSOR[release])
        if why: blockers.append(dict(id=PREDECESSOR[release].upper(), reason='Predecessor release is not frozen: ' + why))
    return dict(release=release, release_verified=not blockers,
                reason='Eligible for owner approval only; publishing needs the owner-approved freeze record',
                blockers=blockers, gates=policy)
