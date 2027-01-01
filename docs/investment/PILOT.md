# Matched pilot: two ways of working on six small tasks (#2167)

For a delivery lead who wants to compare two ways of giving work to an AI model.

**It has not been run. There is no result, and nothing here favours either way.** [pilot-register.csv](pilot-register.csv) holds its header only.

## The two ways

| Way | What the worker gets |
|---|---|
| `plain` | the task below and the checkout without `CLAUDE.md` and `CONTRIBUTING.md` |
| `guided` | the same, plus the project's planning records and working rules: the Cairn context of the issue and the Ponytail rules |

Everything else is the same for both: the model and version, the tools, the starting commit and a limit of 20 minutes a try.

## The six tasks

Each is a small change that was made here once, so its check exists and is known to fail before the change and pass after it. Give the worker the words under `Task` and nothing from the later history.

| Task | Start from | Task | Check |
|---|---|---|---|
| T1 | `aab44db29a487a5b179c7dc23447c9849ba491e5` | In `harness/issue_status.py`, an issue must not be ready to close while a requirement row of it is not implemented, or while a row of its method catalogue says `Catalogued, not started`. Add `catalogued_methods(body)` (the number of such rows), let `classify(labels, children, rows, catalogued)` answer `status:to-build` in both cases, keeping a deferred or waiting label, and let `comment(..., catalogued)` add `outside the linked sub-issue count): N.` | `harness.tests.test_issue_status` |
| T2 | `4b4a497ad6fd3fd6bec4c5f7e03f0b639117333a` | In `harness/issue_status.py`, an issue labelled `draft-built` waits for a person unless it is deferred or a row of it is open. `comment(..., open_prs=...)` names open pull requests on a line of their own, `- Open PRs naming this issue: #9, #12.`, after the merged ones | `harness.tests.test_issue_status` |
| T3 | `0986827e77a7e48d9832b5252f12cbea23682c05` | Add `harness/package_versions.py`: `--source`, `--windows` and `--web` zip files, the version read from the source package's `project.godot`, and every document of `release.VERSION_DOCS` in all three must name it. `check_packages` returns the version or raises `ValueError` listing each mismatch | `harness.tests.test_package_versions` |
| T4 | `f1c356f83f91f4cd490a1023592731198630d379` | Performance thresholds recorded from a headless Windows release run must hold only that build. In `tests/performance_tests.gd` name the build `editor`, `web release`, `headless release` or `rendered release`; the kinds without a record (web release, rendered release) get the baseline `-1.0`. The check reads the script's text, so write these two lines exactly: `var build: String="editor" if OS.is_debug_build() else ("web release" if OS.has_feature("web") else ("headless release" if DisplayServer.get_name()=="headless" else "rendered release"))` and, in the loop over the rows, `var baseline: float=row[2] if build=="editor" else (row[3] if build=="headless release" else -1.0)` | `harness.tests.test_perf_report.PerfReportTests.test_suite_records_editor_and_release_thresholds` |
| T5 | `37263e8bd4f5d8e64840e88ada1df3c425c4a5b6` | The record of a version (`harness/release_record.py`) says under `## What changed` the entries of that version in `CHANGELOG.md`, or the unreleased ones with the words `no section for this version`, and says where to report a fault: constants `ISSUES` and `ADVISORIES` with the addresses the project's own pages give, and `Name version N` | `harness.tests.test_release_gates.ReleaseGateTests.test_the_record_of_a_version_says_what_changed_and_where_to_report_a_fault` |
| T6 | `9ba7aa211858297889f066070680ed59cf270161` | In the record of a version, links to files of the repository in the changes and open points lead to that revision: `release_record.SOURCE` (the repository's `blob` address), then the commit and the path. Links to the web and to a heading stay | `harness.tests.test_release_gates.ReleaseGateTests.test_the_record_of_a_version_names_only_people_who_signed` |

The check of T1, T2 and T3 is the whole test file; the others are one test. The test file is the one of the commit that first made the change: T1 `e31ed8fb4975d193499c09d363541430f1ee613e`, T2 `8fad0280566d92eb139c0e0fefdd389efb680c74`, T3 `c321ab04811db1c56f77a7eb0bc2bcdb80377d9e`, T4 `65a00cee069059008dad4b9d5cb42b3650e161d2`, T5 `27d055d4b339a609047ece8e459b151fa81df149`, T6 `2a05b43ef0a1b0c5bf4c576b9ecc2a4a09e280b5`.

## Run a try

1. Make a folder that holds the starting commit and no later history, so the answer cannot be read: `git init`, then `git fetch --depth 1 <repository> <start commit>` with the full 40 characters of the commit (git cannot fetch a short one), then check it out.
2. For a `plain` try, delete `CLAUDE.md` and `CONTRIBUTING.md` from the folder before the worker starts, and turn off your own instruction files, memory and plugins. Give the task in the chosen way. Run T1, T3 and T5 `plain` first and T2, T4 and T6 `guided` first. Start each try in a new session.
3. After the worker stops or the 20 minutes end, copy the check's test file from its commit into the folder and run `python -m unittest <check>`.
4. Write one row, for every try. A failed or abandoned try stays in the register. Do not merge the duplicate work.

| Outcome | When |
|---|---|
| `accepted` | the check passes, and a reviewer who was not told the way finds nothing that must be changed |
| `failed` | the try ended with the check failing, or the reviewer sends it back |
| `abandoned` | the try stopped before it ended: the limit, a usage stop, a broken tool |

In the register write `task`, `way`, `start_commit`, `model`, `outcome`, `minutes` of the try, `review_minutes`, `context_tokens` only when the tool reports them, `reviewer` and `note`. Leave a cell empty when unknown.

## Limits of so small a test

- Twelve tries can show that a way failed somewhere. They cannot show which is better in general, and no percentage from them should be quoted.
- All six are small changes to the Python tools or one script, with a test. Nothing is learned about lessons, screens, research or large work.
- The tasks were solved here before. The repository is public, so a model may have seen the solution.
- The task texts name the functions the check expects. That helps both ways alike and hides how each would design them.
- The check of T4 reads the script's text and does not run it, so its task gives that text: T4 shows little more than that the lines were put in the right place.
- The working rules cannot be removed from `plain` completely. Code comments, tests, documents in `docs/`, the pull request template and the style of the code itself still show them, and so may what the model learned from the public repository.
- One person's review and one model. Another model or reviewer may give another result.
- The order is alternated, not random, and the person running it knows the way.
