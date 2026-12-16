# Under New Management: A Matter of Process harness

A local verification and continuity harness for the game. It traces requirements to
tests, runs every Godot suite in isolated profiles and records hash-checked evidence.
No API key or third-party Python package is needed; it uses existing Godot and Python
installations.

From this source directory in PowerShell or a Unix shell:

```text
python -m harness doctor
python -m harness trace
python -m unittest discover -s harness/tests -v
python -m harness plan baseline-check HAR-001 HAR-004 --max-attempts 2 --budget-seconds 1800
python -m harness run baseline-check
python -m harness status
python -m harness release-check
```

`run` returns nonzero and persists `blocked` if verification fails. `verify` runs
the same verification without creating a task. `release-check` intentionally returns
nonzero: phase one cannot certify a product release. If a process was interrupted,
use `python -m harness recover TASK`. Recovery conservatively consumes the task's
remaining time allowance; create a new explicitly bounded task after reviewing logs.
`GODOT_BIN` can contain the full path to the console engine executable.

Verification runs trace checks, the harness unit tests, a Godot import and every
configured game suite. Each game suite receives separate application-data paths.
Commands are fixed, passed as argument lists with no shell expansion, and have
per-command and total execution limits. Reports include source hashes, environment,
commands, exit codes, timing, log hashes and source-change detection. Evidence is in
`harness/evidence/<run>/report.json`; state is in `harness/state/ledger.sqlite3`.
Back up both directories to preserve continuity. SQLite transactions and a hash
chain protect against accidental corruption, not a hostile filesystem writer.

### Parallel verify (HAR-010)

`python -m harness verify --jobs N` runs the Godot suites on N workers (default:
config `jobs`, else `min(6, cpu_count//2)`); `--jobs 1` is the old serial order.
Trace, harness tests and the Godot import still run first, one at a time. Every
suite keeps its own APPDATA/LOCALAPPDATA/XDG profile, TEMP/TMP (Godot suites) and timeout; markers,
logs, the before/after source manifest and the pass rule are unchanged, and
`report.json` lists gates in configured order (plus `jobs`, `serial_suites`,
`wall_seconds`). Suites that open a network port or write into `res://` are detected
and run alone after the pool, with the reason in `serial_suites`; config
`serial_suites` (`{suite: reason}`) adds owner-declared cases. Four are declared today (the performance, speed, market performance and full campaign suites); see `harness/config.json`.

### Symbol-bound review records (HAR-011)

A review source ref may carry `symbol` (`{"path": "main.gd", "symbol": "save_game",
"sha256": ...}`): the hash of that top-level GDScript declaration's normalised text
(see `harness/symbols.py`). Such a record goes stale only when a bound symbol or a
whole-bound file changes or disappears; refs without `symbol` are whole-file hashes
exactly as before. `rereview apply` derives symbols from the reviewer's `basis`, the
test functions the finding names and explicit `symbols` (`path#name`), closes them
over same-record dependencies (callees, constants, variables and every function that
writes a bound variable, across the record's sources) and binds the proof test files
whole; a source with nothing derivable is bound whole (`file_binding: true` forces
it). Blank lines, trailing spaces and CRLF are ignored; indentation and comments
inside a unit count. `python -m harness.symbols --base A --head B REVIEW...`
simulates file vs symbol staleness without writing records.

## Scope and references

- `requirements.json`: authoritative implementation-status ledger. The 5 December 2026 source baseline (an automated check, not a human review) contained 475 rows, including 230 original IDs; 381 marked implemented and 94 open. Counts are historical; derive current status from the ledger. Implementation is distinct from independently reviewed acceptance. See [programme scope crosswalk](../docs/programme/release-scope-crosswalk.json) for the dated traceability review; unresolved expansion allocation is not an approval.
- `recovered/`: roadmap, scope audit, manufacturing spec, review framework,
  full coverage CSV and original-ID evidence leads, preserved rather than rewritten.
- `release-gates.json`: product, artifact and platform blockers.
- Release notes R7 to R41, except R35, and the r67 source-hash baseline were removed in #87. Git history keeps them.

CI uses the same command and uploads evidence even when tests fail. The inherited
engine checksum is retained from r67's Pages workflow. The existing Pages workflow is now manual and depends on source verification and
`release-check`. The latter intentionally blocks publication in phase one until a
later implementation can validate the full product release policy.

## Integrator scripts

Stdlib-only helpers that reproduce the manual integration steps; each has `--help` and `--dry-run`.

- `python -m harness.integrate BRANCH... [--build N]`: no-ff merges into `main` as the harness identity. Conflicts are allowed only in `harness/config.json` and `harness/requirements.json`, resolved by structural union (base/ours/theirs; list items keyed by `id`/`name`/`suite`/`path`; a one-sided change wins; a real two-sided conflict or any other file aborts the merge cleanly). Re-sorts `godot_suites`/`completion`, optionally sets `config/version="buildN-dev"`, runs `trace`, commits.
- `python -m harness.release --build N --tag TAG --verify-run DIR [--rereview-run DIR]`: records the source digest, exports Windows/Web in an isolated profile under `harness/runtime/exportN/` (templates copied from `--templates`), writes `provenance.json`, runs `harness.artifacts`, builds the four `UnderNewManagement-*-BuildN-Candidate.zip` packages plus `BuildN-Candidate-MANIFEST.json` and `BuildN-Candidate-SHA256SUMS.txt`, and self-checks. It requires a clean checkout at `TAG`, puts the licence, notices and guides in each payload and refuses to overwrite existing packages. CI runs it on Windows and keeps only the manifest, checksums and logs.

Tests use temporary git repos and fixtures. Never point `integrate` or `release` at the real `main` or `outputs` without the owner's go-ahead.
