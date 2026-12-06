import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from focused_verify import (
    run, select, summarize, plan_requirements,
    ci_failure, workflow_escape
)

class FakeCore:
    def __init__(self):
        self.config = {"godot_suites": ["a_tests.gd", "b_tests.gd"],
                       "godot_version": "4.7.2", "timeout_seconds": 10,
                       "suite_timeouts": {"b_tests.gd": 3}}
        self.calls = []
        self.bad_trace = False
        self.bad_engine = False
        self.fail = set()
        self.changed = False
    def read_json(self, path): return self.config
    def source_manifest(self, root): return {"game": "changed" if self.changed and self.calls else "original"}
    def digest(self, data): return hashlib.sha256(data).hexdigest()
    def encoded(self, value): return json.dumps(value, sort_keys=True).encode()
    def now(self): return "test-time"
    def write_json(self, path, value): path.write_text(json.dumps(value), encoding="utf-8")
    def trace_errors(self, root): return ["bad trace"] if self.bad_trace else []
    def doctor(self): return {"tools": {"godot": {"exit_code": 0, "output": "wrong" if self.bad_engine else "4.7.2.stable"}}}
    def gate_commands(self, root, config):
        return [(n, [n], None if n == "godot-import" else {"pattern": "PASS", "count": 1})
                for n in ["harness-tests", "godot-import", *config["godot_suites"]]]
    def suite_env(self, base, directory, name): return {"profile": str(directory / name)}
    def execute(self, command, root, env, timeout, log, completion):
        name = command[0]
        self.calls.append((name, env["profile"], timeout, completion))
        success = name not in self.fail
        log.write_text("PASS\n" if success else "before\nERROR: sample\nafter\n", encoding="utf-8")
        return {"passed": success, "exit_code": int(not success), "timeout": False,
                "log": log.name, "log_sha256": self.digest(log.read_bytes())}

class PartialTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.core = FakeCore()
    def test_select(self):
        self.assertEqual(select(self.core.config, ["b_tests.gd", "a_tests.gd", "b_tests.gd"]), ["a_tests.gd", "b_tests.gd"])
        for values in [[], ["../a_tests.gd"], ["unknown"]]:
            with self.assertRaises(ValueError): select(self.core.config, values)
    def test_requirement_plan(self):
        # Direct registry references only. No engine or filesystem writes by the planner.
        (self.root / "tests").mkdir()
        for name in ["a_tests.gd", "b_tests.gd", "manual.md"]:
            (self.root / "tests" / name).write_text("", encoding="utf-8")
        def locate(root, ref):
            return root / ("tests/" + ref if "/" not in ref else ref)
        rows = [
            {"id": "R1", "status": "open", "tests": ["b_tests.gd", "tests/a_tests.gd", "manual.md", "missing.gd"], "dependencies": ["R2"]},
            {"id": "R2", "status": "implemented", "tests": ["b_tests.gd"]},
            {"id": "R3", "status": "open", "tests": []}
        ]
        result = plan_requirements(self.root, self.core.config, rows, ["R1", "R2", "R1", "R3"], locate)
        self.assertEqual(result["selected"], ["a_tests.gd", "b_tests.gd"])
        self.assertEqual([r["id"] for r in result["requirements"]], ["R1", "R2", "R3"])
        self.assertEqual(result["requirements"][0]["other_test_refs"], [
            {"ref": "manual.md", "status": "not_registered_godot_suite"},
            {"ref": "missing.gd", "status": "missing"}])
        self.assertEqual(result["requirements"][0]["dependencies_not_expanded"], ["R2"])
        self.assertTrue(result["requirements"][2]["no_direct_suite"])
        self.assertEqual(result["command_args"][-2:], result["selected"])
        self.assertEqual(self.core.calls, [])
        self.assertIsNone(plan_requirements(self.root, self.core.config, rows, ["R3"], locate)["command_args"])
        with self.assertRaises(ValueError):
            plan_requirements(self.root, self.core.config, rows, ["UNKNOWN"], locate)
        with self.assertRaises(ValueError):
            plan_requirements(self.root, self.core.config, rows + [rows[0]], ["R1"], locate)
        (self.root / "tests/a_tests.gd").unlink()
        with self.assertRaises(ValueError):
            plan_requirements(self.root, self.core.config, rows, ["R1"], locate)

    def test_success_is_partial_and_isolated(self):
        path = run(self.root, ["b_tests.gd"], 60, self.core)
        report = json.loads(path.read_text())
        self.assertEqual([x[0] for x in self.core.calls], ["godot-import", "b_tests.gd"])
        self.assertNotEqual(self.core.calls[0][1], self.core.calls[1][1])
        self.assertEqual(self.core.calls[1][2], 3)
        self.assertEqual(self.core.calls[1][3], {"pattern": "PASS", "count": 1})
        self.assertTrue(report["passed"])
        self.assertFalse(report["release_verified"])
        self.assertEqual(report["scope"], "partial-development-only")
        self.assertTrue(path.is_relative_to(self.root / "harness/runtime"))
    def test_trace_and_engine_refuse(self):
        for prop in ["bad_trace", "bad_engine"]:
            core = FakeCore()
            setattr(core, prop, True)
            p = run(self.root, ["a_tests.gd"], 60, core)
            self.assertFalse(summarize(p, self.root)["passed"])
            self.assertEqual(core.calls, [])
    def test_import_failure_stops(self):
        self.core.fail.add("godot-import")
        p = run(self.root, ["a_tests.gd"], 60, self.core)
        self.assertEqual([x[0] for x in self.core.calls], ["godot-import"])
        self.assertFalse(summarize(p, self.root)["passed"])
    def test_log_excerpt_and_tampering(self):
        self.core.fail.add("a_tests.gd")
        p = run(self.root, ["a_tests.gd"], 60, self.core)
        result = summarize(p, self.root, 2)
        self.assertEqual(result["failures"][0]["excerpt"], ["before", "ERROR: sample"])
        (p.parent / "a_tests.gd.log").write_text("edited")
        self.assertEqual(summarize(p, self.root)["failures"][0]["log_status"], "hash_missing_or_mismatch")
    def test_changed_source_fails(self):
        self.core.changed = True
        p = run(self.root, ["a_tests.gd"], 60, self.core)
        result = summarize(p, self.root)
        self.assertFalse(result["passed"])
        self.assertFalse(result["source_unchanged"])
    def test_budget_exhaustion(self):
        p = run(self.root, ["a_tests.gd"], 0, self.core)
        self.assertEqual(self.core.calls, [])
        self.assertFalse(summarize(p, self.root)["passed"])
    def test_summary_path_boundaries(self):
        with self.assertRaises(ValueError): summarize(self.root / "outside.json", self.root)
        p = run(self.root, ["a_tests.gd"], 60, self.core)
        data = json.loads(p.read_text())
        data["gates"][0].update(passed=False, log="../../outside.log")
        p.write_text(json.dumps(data))
        self.assertEqual(summarize(p, self.root)["failures"][0]["log_status"], "missing_or_outside_report_directory")


    def ci_fixture(self):
        self.core.fail.add("a_tests.gd")
        path = run(self.root, ["a_tests.gd"], 60, self.core)

        evidence = self.root / "harness/evidence"
        evidence.mkdir(parents=True)

        destination = evidence / "test-run"
        path.parent.rename(destination)

        config = self.root / "harness/config.json"
        config.write_text(json.dumps(self.core.config), encoding="utf-8")

        return destination / "report.json"

    def test_ci_failure_summary_and_location(self):
        path = self.ci_fixture()
        source = self.root / "game/sample.gd"
        source.parent.mkdir()
        source.write_text("extends RefCounted\n", encoding="utf-8")

        report = json.loads(path.read_text())
        failure = next(g for g in report["gates"] if not g["passed"])
        log = path.parent / failure["log"]
        log.write_text(
            "SCRIPT ERROR: sample\n"
            "at: sample (res://game/sample.gd:1)\n",
            encoding="utf-8"
        )
        failure["log_sha256"] = self.core.digest(log.read_bytes())
        path.write_text(json.dumps(report), encoding="utf-8")

        before = path.read_bytes()
        summary, annotations = ci_failure(self.root)

        self.assertIn("a_tests.gd", summary)
        self.assertIn("focused_verify.py a_tests.gd", summary)
        self.assertIn("game/sample.gd,line=1", annotations[0])
        self.assertEqual(before, path.read_bytes())

        # Modified evidence must not produce a source annotation.
        log.write_text("unverified replacement", encoding="utf-8")
        summary, annotations = ci_failure(self.root)
        self.assertIn("hash_missing_or_mismatch", summary)
        self.assertNotIn("file=", annotations[0])

    def test_ci_missing_ambiguous_and_invalid_evidence(self):
        summary, annotations = ci_failure(self.root)
        self.assertIn("found 0", summary)
        self.assertTrue(annotations[0].startswith("::warning::"))

        path = self.ci_fixture()
        other = path.parent.parent / "other-run"
        other.mkdir()
        (other / "report.json").write_text("{}")
        self.assertIn("found 2", ci_failure(self.root)[0])

        (other / "report.json").unlink()
        path.write_text("invalid json")
        self.assertIn("Invalid evidence", ci_failure(self.root)[0])

    def test_ci_source_integrity_failure(self):
        path = self.ci_fixture()
        report = json.loads(path.read_text())
        report["source_unchanged"] = False

        for gate in report["gates"]:
            gate["passed"] = True

        path.write_text(json.dumps(report))
        _, annotations = ci_failure(self.root)
        self.assertIn(
            "::error::Source integrity changed during verification",
            annotations
        )

    def test_ci_workflow_command_escaping(self):
        self.assertEqual(
            workflow_escape("a%\r\nb"),
            "a%25%0D%0Ab"
        )
        self.assertEqual(
            workflow_escape("a:b,c", True),
            "a%3Ab%2Cc"
        )


if __name__ == "__main__": unittest.main()
