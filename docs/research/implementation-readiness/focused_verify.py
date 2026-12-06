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

def plan_requirements(root, config, requirements, ids, locate):
    """Return direct registered test leads, not a coverage or execution claim."""
    by_id = {}
    for row in requirements:
        if row["id"] in by_id:
            raise ValueError("Duplicate requirement: " + row["id"])
        by_id[row["id"]] = row
    requested = list(dict.fromkeys(ids))
    unknown = sorted(set(requested) - set(by_id))
    if unknown or not requested:
        raise ValueError("Specify known requirement IDs; unknown: " + ", ".join(unknown))
    root = Path(root).resolve()
    registered = {}
    for name in config["godot_suites"]:
        path = locate(root, name).resolve()
        if not path.is_file() or not path.is_relative_to(root):
            raise ValueError("Invalid registered suite: " + name)
        if path in registered:
            raise ValueError("Ambiguous registered suite: " + name)
        registered[path] = name
    rows, chosen = [], set()
    for rid in requested:
        row = by_id[rid]
        matches, other = [], []
        for ref in dict.fromkeys(row.get("tests", [])):
            path = locate(root, ref).resolve()
            if path in registered:
                matches.append(registered[path])
                chosen.add(registered[path])
            else:
                other.append({"ref": ref, "status": "not_registered_godot_suite" if path.is_file()
                              else "missing"})
        rows.append({"id": rid, "implementation_status": row.get("status"),
                     "registered_suites": matches, "other_test_refs": other,
                     "dependencies_not_expanded": row.get("dependencies", []),
                     "no_direct_suite": not matches})
    suites = [name for name in config["godot_suites"] if name in chosen]
    return {"scope": "direct-test-leads-only", "requirements": rows,
            "selected": suites,
            "command_args": [sys.executable, "docs/research/implementation-readiness/focused_verify.py",
                             *suites] if suites else None,
            "notice": "Review live Cairn, source, dependencies and unregistered leads. "
                      "This is not coverage, test execution, or approval. Full harness verification remains required."}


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


def workflow_escape(value, property_value=False):
    """Escape GitHub workflow-command data."""
    value = str(value).replace("%", "%25")
    value = value.replace("\r", "%0D").replace("\n", "%0A")
    if property_value:
        value = value.replace(":", "%3A").replace(",", "%2C")
    return value


def ci_failure(project):
    """Present existing source-gate evidence without altering it."""
    project = Path(project).resolve()
    reports = sorted((project / "harness/evidence").glob("*/report.json"))
    annotations = []

    def unavailable(reason):
        return (
            "## Source verification diagnostics\n\n"
            "Diagnostics unavailable: " + reason + ".\n\n"
            "Inspect the verification step and preserved evidence.\n",
            ["::warning::" + workflow_escape(reason)]
        )

    # Do not guess which run produced a failure.
    if len(reports) != 1:
        return unavailable(
            f"Expected one current CI report, found {len(reports)}"
        )

    try:
        result = summarize(reports[0], project)
        config = json.loads(
            (project / "harness/config.json").read_text(encoding="utf-8")
        )
        suites = set(config["godot_suites"])

        for failure in result["failures"]:
            name = str(failure.get("name", "unknown gate"))
            message = (
                name
                + " | exit=" + str(failure.get("exit_code", "unknown"))
                + " | timeout=" + str(failure.get("timeout", False))
            )

            if failure.get("reason"):
                message += " | " + str(failure["reason"])

            # Only recommend the existing registered focused verifier.
            if name in suites and re.fullmatch(r"[A-Za-z0-9_.-]+\.gd", name):
                failure["reproduce"] = (
                    "python docs/research/implementation-readiness/"
                    "focused_verify.py " + name
                )
            elif name == "trace":
                failure["reproduce"] = "python -m harness trace"

            # Attach only an explicit, existing repository source location.
            location = ""
            for line in failure.get("excerpt", []):
                match = re.search(
                    r"res://((?:game|tests)/[A-Za-z0-9_./-]+\.gd):([1-9]\d*)",
                    line
                )
                if not match:
                    continue

                source = (project / match.group(1)).resolve()
                if source.is_relative_to(project) and source.is_file():
                    relative = source.relative_to(project).as_posix()
                    location = (
                        " file=" + workflow_escape(relative, True)
                        + ",line=" + match.group(2)
                    )
                    break

            annotations.append(
                "::error" + location + "::" + workflow_escape(message)
            )

        if result["source_unchanged"] is False:
            annotations.append(
                "::error::Source integrity changed during verification"
            )

        if not result["passed"] and not annotations:
            annotations.append(
                "::error::Verification failed without a recorded failed gate"
            )

        if result["passed"]:
            annotations.append(
                "::warning::Harness command failed but its report indicates pass"
            )

        # Keep the existing bounded summary and prevent Markdown fence injection.
        payload = json.dumps(result, indent=2, ensure_ascii=True)
        payload = payload.replace("`", r"\u0060")

        summary = (
            "## Source verification diagnostics\n\n"
            "Diagnostic evidence only; not release certification.\n\n"
            "```json\n" + payload + "\n```\n\n"
            "Complete logs remain in the harness evidence artifact.\n"
        )

        return summary, annotations

    except (OSError, ValueError, KeyError, TypeError, AttributeError) as exc:
        return unavailable("Invalid evidence: " + type(exc).__name__)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("suites", nargs="*")
    parser.add_argument("--list", action="store_true")
    parser.add_argument("--plan-requirement", action="append", metavar="ID", default=[],
                        help="List direct registered test leads for a requirement; repeat for more IDs")
    parser.add_argument("--summary", type=Path)
    parser.add_argument("--ci-failure", action="store_true")
    parser.add_argument("--budget", type=int, default=600)
    parser.add_argument("--max-lines", type=int, default=10, choices=range(1, 31))
    args = parser.parse_args()
    root = Path.cwd().resolve()
    if not (root / "harness/core.py").is_file() or not (root / "project.godot").is_file():
        raise ValueError("Run from the actual project root")
    if args.budget < 1 or args.budget > 3600:
        raise ValueError("Budget must be 1–3600 seconds")
    if sum([bool(args.suites), args.list, args.summary is not None,
            bool(args.plan_requirement), args.ci_failure]) != 1:
        raise ValueError("Select suites, --list, --summary, --ci-failure, or --plan-requirement")
    if args.ci_failure:
        summary, annotations = ci_failure(root)
        for annotation in annotations:
            print(annotation)
        destination = os.environ.get("GITHUB_STEP_SUMMARY")
        if destination:
            with open(destination, "a", encoding="utf-8") as output:
                output.write(summary)
        else:
            print(summary)
        return 0
    if args.summary:
        out = summarize(args.summary, root, args.max_lines)
    else:
        sys.path.insert(0, str(root))
        from harness import core
        if args.plan_requirement:
            plan = plan_requirements(root, core.read_json(root / "harness/config.json"),
                                     core.read_json(root / "harness/requirements.json"),
                                     args.plan_requirement, core.locate)
            print(json.dumps(plan, ensure_ascii=True))
            return 0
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
