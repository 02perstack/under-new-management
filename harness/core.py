from __future__ import annotations

import hashlib
import itertools
import json
import os
from pathlib import Path
import re
import shutil
import sqlite3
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
            and p.suffix not in ('.pyc', '.tmp', '.log')}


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
    if config['godot_suites'] != actual:
        errors.append('Godot suite inventory changed; reconcile config explicitly')
    if 'completion' in config and set(config['completion']) != set(actual):
        errors.append('Completion marker inventory does not match suite inventory')
    requirements = read_json(root/'harness/requirements.json')
    seen = set()
    for req in requirements:
        if req['id'] in seen:
            errors.append('Duplicate requirement: ' + req['id'])
        seen.add(req['id'])
        for key in ('description', 'release', 'owner', 'acceptance', 'status', 'next_action'):
            if not req.get(key): errors.append(req['id'] + ': missing ' + key)
        if req.get('status') not in ('open', 'implemented', 'blocked'):
            errors.append(req['id'] + ': unsupported status (verification belongs to evidence)')
        for ref in req.get('sources', []) + req.get('tests', []):
            try:
                if not locate(root, ref).is_file(): errors.append(req['id'] + ': missing ' + ref)
            except ValueError as exc: errors.append(str(exc))
        for dep in req.get('dependencies', []):
            if dep not in {r['id'] for r in requirements}: errors.append(req['id'] + ': missing dependency ' + dep)
    from .scope import trace_errors as scope_trace_errors   # ACC-077; imported late (scope imports core)
    errors.extend(scope_trace_errors(root))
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
    bad = bool(re.search(r'SCRIPT ERROR:|(?:^|\n)ERROR:|Assertion failed|Traceback \(most recent', output))
    completed = completion is None or len(re.findall(completion['pattern'], output)) >= completion['count']
    passed = code == 0 and not bad and completed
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


def verify(root=ROOT, budget_seconds=1800, jobs=None):
    start = time.monotonic()
    config = read_json(root/'harness/config.json')
    jobs = int(jobs or config.get('jobs') or default_jobs())
    if jobs < 1: raise ValueError('jobs must be at least 1')
    run_id = datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%S') + '-' + uuid.uuid4().hex[:8]
    directory = root/'harness/evidence'/run_id
    directory.mkdir(parents=True)
    before = source_manifest(root)
    report = dict(schema=1, run_id=run_id, started=now(), source_sha256=digest(encoded(before)),
                  source_files=before, environment=doctor(), gates=[], scope='automated-source',
                  release_verified=False, jobs=jobs)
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


def release_status(root=ROOT):
    policy = read_json(root/'harness/release-gates.json')
    blockers = [gate for gate in policy if gate.get('status') != 'verified']
    # Policy declarations alone cannot certify a product: each gate must bind to
    # independently retained evidence for this source and the exact artifacts.
    for gate in policy:
        if gate.get('status') == 'verified':
            try:
                evidence = safe_path(root, gate['evidence'])
                record = read_json(evidence)
                if record.get('source_sha256') != source_digest(root) or not record.get('passed'):
                    blockers.append(dict(id=gate['id'], reason='Missing, stale or failed evidence'))
            except (KeyError, OSError, ValueError):
                blockers.append(dict(id=gate['id'], reason='Invalid evidence reference'))
    return dict(release_verified=bool(policy) and not blockers,
                reason='Product acceptance gates evaluated against current evidence',
                blockers=blockers, gates=policy)
