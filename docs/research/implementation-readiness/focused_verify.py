"""Opt-in partial verification. Reuse current harness; never create full evidence."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import sys
import time
import uuid

ERROR = re.compile(r'SCRIPT ERROR:|^ERROR:|Assertion failed|Traceback \(most recent', re.M)

def select(config, names):
    requested = list(dict.fromkeys(names))
    unknown = sorted(set(requested) - set(config["godot_suites"]))
    if unknown or not requested:
        raise ValueError("Specify registered suite names; unknown: " + ", ".join(unknown))
    return [n for n in config["godot_suites"] if n in requested]

def summarize(report_path, project, max_lines=10):
    project = Path(project).resolve()
    path = Path(report_path).resolve()
    allowed = [project / "harness/runtime", project / "harness/evidence"]
    if not any(path.is_relative_to(p.resolve()) for p in allowed):
        raise ValueError("Report must be under harness/runtime or harness/evidence")
    report = json.loads(path.read_text(encoding="utf-8"))
    failures = []
    for g in report.get("gates", []):
        if g.get("passed") is True:
            continue
        f = {k: g[k] for k in ("name", "exit_code", "timeout", "reason", "log") if k in g}
        if g.get("log"):
            log = (path.parent / g["log"]).resolve()
            if not log.is_relative_to(path.parent) or not log.is_file():
                f["log_status"] = "missing_or_outside_report_directory"
            else:
                raw = log.read_bytes()
                if not g.get("log_sha256") or hashlib.sha256(raw).hexdigest() != g["log_sha256"]:
                    f["log_status"] = "hash_missing_or_mismatch"
                else:
                    lines = raw.decode("utf-8", "replace").splitlines()
                    first = next((j for j, line in enumerate(lines) if ERROR.search(line)), None)
                    start = max(0, first - 2) if first is not None else max(0, len(lines) - max_lines)
                    f["excerpt"] = [line[:400] for line in lines[start:start + max_lines]]
                    f["excerpt_start_line"] = start + 1
                    f["log_lines"] = len(lines)
                    if first is None and g.get("exit_code") == 0:
                        f["hint"] = "Inspect required completion marker or other gate condition"
        failures.append(f)
    return {"scope": report.get("scope", "unknown"), "passed": report.get("passed") is True,
            "report": str(path), "source_unchanged": report.get("source_unchanged"),
            "finished": report.get("finished"), "gates": len(report.get("gates", [])),
            "failed_count": len(failures), "failures": failures[:8],
            "omitted_failures": max(0, len(failures) - 8),
            "release_verified": False}

def run(root, names, budget, core):
    config = core.read_json(root / "harness/config.json")
    selected = select(config, names)
    start = time.monotonic()
    directory = root / "harness/runtime" / ("focused-" + uuid.uuid4().hex)
    directory.mkdir(parents=True, exist_ok=False)
    path = directory / "report.json"
    before = core.source_manifest(root)
    report = {"schema": 1, "scope": "partial-development-only", "release_verified": False,
              "started": core.now(), "selected": selected,
              "source_sha256": core.digest(core.encoded(before)), "gates": [], "passed": False}
    core.write_json(path, report)
    def record(g):
        report["gates"].append(g)
        core.write_json(path, report)
    def finish():
        report["source_unchanged"] = before == core.source_manifest(root)
        expected = {"trace", "godot-import", *selected}
        names = [g["name"] for g in report["gates"]]
        report["passed"] = (report["source_unchanged"] and len(names) == len(expected)
                            and set(names) == expected and all(g["passed"] for g in report["gates"]))
        report["finished"] = core.now()
        report["wall_seconds"] = round(time.monotonic() - start, 3)
        core.write_json(path, report)
        return path
    problems = core.trace_errors(root)
    engine = core.doctor()["tools"].get("godot", {})
    if engine.get("exit_code") != 0 or not engine.get("output", "").startswith(config["godot_version"] + "."):
        problems.append("Required Godot version unavailable: " + config["godot_version"])
    log = directory / "trace.log"
    log.write_text("\n".join(problems) if problems else "PASS: current trace and engine version\n", encoding="utf-8")
    record({"name": "trace", "passed": not problems, "exit_code": int(bool(problems)),
            "log": log.name, "log_sha256": core.digest(log.read_bytes())})
    if problems:
        return finish()
    commands = {name: (cmd, completion) for name, cmd, completion in core.gate_commands(root, config)}
    # Serial, isolated, import first. Never overlap another verifier in this worktree.
    for name in ["godot-import", *selected]:
        remaining = budget - (time.monotonic() - start)
        if remaining <= 0:
            record({"name": name, "passed": False, "reason": "partial run budget exhausted"})
            break
        cmd, completion = commands[name]
        timeout = config.get("suite_timeouts", {}).get(name, config["timeout_seconds"])
        env = core.suite_env(os.environ, directory / "profiles", name)
        result = core.execute(cmd, root, env, min(timeout, remaining),
                              directory / (name + ".log"), completion)
        record({"name": name, **result})
        if name == "godot-import" and not result["passed"]:
            break
    return finish()

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("suites", nargs="*")
    parser.add_argument("--list", action="store_true")
    parser.add_argument("--summary", type=Path)
    parser.add_argument("--budget", type=int, default=600)
    parser.add_argument("--max-lines", type=int, default=10, choices=range(1, 31))
    args = parser.parse_args()
    root = Path.cwd().resolve()
    if not (root / "harness/core.py").is_file() or not (root / "project.godot").is_file():
        raise ValueError("Run from the actual project root")
    if args.budget < 1 or args.budget > 3600:
        raise ValueError("Budget must be 1–3600 seconds")
    if sum([bool(args.suites), args.list, args.summary is not None]) != 1:
        raise ValueError("Select suites, --list, or --summary")
    if args.summary:
        out = summarize(args.summary, root, args.max_lines)
    else:
        sys.path.insert(0, str(root))
        from harness import core
        if args.list:
            print(json.dumps(core.read_json(root / "harness/config.json")["godot_suites"]))
            return 0
        path = run(root, args.suites, args.budget, core)
        out = summarize(path, root, args.max_lines)
    print(json.dumps(out, ensure_ascii=True))
    return 0 if out["passed"] else 1

if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, TypeError, ImportError) as exc:
        print(json.dumps({"error": str(exc), "scope": "partial-development-only"}), file=sys.stderr)
        sys.exit(2)
