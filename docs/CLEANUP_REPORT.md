# Repository cleanup report

Findings only. This pull request deleted, moved or rewrote nothing. Every item that would delete files, rewrite text outside the documents added here, or touch git history is marked **needs owner decision**. Counts come from `git ls-files` and `git grep` on `main` at the time of writing and will drift.

## Status on 15 December 2026

Re-checked on `main` after the window A and B pull requests. The findings below are kept as written on 11 December.

Done since:

- `/.claude/` is in `.gitignore`.
- Build-numbered comments: one left in game code (`report_dialogs.gd`), removed. `tests/save_integrity_tests.gd` names the real `build-4` save fixture and stays.
- Build-numbered file names are gone (`Training/Benchmark-Reuse.md`; the harness batch notes are linked from the [documentation index](README.md)).
- Branches: GitHub holds `main` and the open pull request branches only. Merged and superseded branches (the `helper/*` branches and three `fix/*` branches whose work landed in #1083) were deleted.
- Worktrees: 27 merged, clean worktrees and 77 merged local branches were removed. Worktrees with uncommitted changes were kept.
- `docs/archive/` and `harness/recovered/` now say they are frozen; their 34 links to files never in this repository are expected.
- Every live Markdown link resolves, and every file in `docs/` is linked from an index.

Still waiting for the owner: decisions 1, 2, 4 and 6 below (agent files, internal folders, Work in Motion leftovers, private vulnerability reporting). Decision 5 is settled: the menu art and wordmark were replaced with code-drawn brand art in 58f4e7a (see `Art/PROVENANCE.md`).

Not checked: binary art and sound files, scenes and assets for orphans (only scripts and documents were searched by name), the git history of removed files, and the 34 other local worktrees' contents.

## (a) AI-tool footprints and old build comments

| Pattern | Where | Result |
|---|---|---|
| "Claude", "AI-generated", "TODO", "FIXME" | `game/`, `tests/`, `harness/*.py`, `Training/`, `Catalogue/` | None found in code or data |
| "AI-assisted", "Cairn", "Ponytail" | `README.md` development section; `docs/planning/cairn-expansion/`, `docs/programme/` | Intentional and stated openly. Keep or reword: **needs owner decision** |
| `CLAUDE.md` (root) | tracked | A navigation file for coding agents. Looks like an AI tool file to a reviewer. Cannot be removed without losing the agent entry point: **needs owner decision** |
| `docs/research/implementation-readiness/CLAUDE-QUICKSTART.md` | tracked, among 40 files in `docs/research` (1.5 MB) | Historical research tooling. **needs owner decision** (keep, move to an `internal/` folder, or remove) |
| `Co-Authored-By: Claude` trailers | 306 commits on `main`; branch names `claude/...` | In history. Rewriting history is not proposed. **needs owner decision** only if the owner wants it hidden, which is not recommended |
| `.claude/` folder | untracked, **not in `.gitignore`** | Worktrees live here. One careless `git add .` would commit them. Add `/.claude/` to `.gitignore` (safe, small; not done here to keep this pull request to documents) |
| "Build N" and "build NN" comments (e.g. `## Build 9 site placement tool` in `game/main.gd:57`, `## Build 12 split` in `game/main.gd:263`, `## Build 17A: maintenance work orders` in `game/sim/maintenance.gd`, "Split from main.gd (build 12, pure refactor)" in `game/render/floor_painter.gd`) | 26 files: `game/` 14 (`ui` 7, `sim` 5, `render` 1, `main.gd`), `tests/` 11, `harness/` 1 | Old build history left in comments after pull request 427. Edit comments only: no owner decision needed, but it is a code edit so it needs its own pull request |
| `localization_es.gd` comments "Build 19:", "Build 18 sweep UI" | `game/ui/localization_es.gd` | Counted above. Same fix |
| "Wave 3" | `tests/controls_wave3_tests.gd` (file name and header) | Rename needs a harness config change: **needs owner decision** |
| "batch" | 67 files in `game/`, 47 in `tests/`, 25 in `Training/` | Not a footprint. A batch is the parts of an order moved together (CONTRIBUTING). Leave alone. Only `integrate-batch*` branch names and "batch" in `docs/`, `harness/` (5 files) refer to work batches |
| "sweep" | 12 files in `game/`, 5 in `tests/`, 3 in `harness/` | Mostly Ghost parameter sweeps (a feature). A few read as audit history ("Build 18 sweep UI"). Review in the same comment pass |
| Old name "Work in Motion" | 45 tracked files outside historical folders, none in `game/` or `tests/`; also workflow names (`.github/workflows/pages.yml`, `harness.yml`), `Art/README.md`, `docs/BACKLOG.md`, `docs/PROJECT_BRIEF.md` | Partly deliberate (save and file compatibility). Workflow names and `Art/README.md` are visible to reviewers and could be renamed: **needs owner decision** |
| Build-numbered file names | `Training/Benchmark-Reuse-Build19.md`, `harness/BUILD2.md`, `harness/BUILD3.md` | Rename or archive: **needs owner decision** (moving breaks links) |

## (b) Branches and worktrees

- **Remote:** `origin` holds 5 branches: `main`, `claude/agitated-mahavira-519b66`, `claude/friendly-kepler-7b9b0f`, `claude/integrate-batch12`, `claude/planning-method-backlog`. None of the four non-main branches is merged into `main`. Do not delete without checking each: **needs owner decision**.
- **Stale tracking refs:** this clone shows 38 remote-tracking branches, 32 of them merged into `main` and mostly already deleted on GitHub. `git remote prune origin` clears them locally. It removes no commits.
- **Local branches:** 55, of which 50 are merged into `origin/main`.
- **Worktrees:** 34 worktrees under `.claude/worktrees/` plus the main checkout. Many belong to finished sessions. CONTRIBUTING says to remove a merged branch and its worktree after a merge. Removing a worktree deletes its folder: **needs owner decision**, and Windows file locks may block it until the session is closed.
- Pull request 558 (plant hazard cases and method module foundation) is open.

## (c) Possibly orphaned files

Checked by file name search only; a file loaded by directory scan would look unreferenced but is not.

- **Scripts under `game/`:** every `.gd` file is named somewhere outside its own file and outside `tests/`. None is an orphan by name.
- **Training notes referenced nowhere:** `Training/Benchmark-Reuse-Build19.md`, `Training/Owner-Walk-Rehearsal.md`, `Training/Reference-Factories.md`, `Training/Regional-Network.md`. Link them from [`Training/Workshop.md`](../Training/Workshop.md) or archive them: **needs owner decision**.
- **Harness notes:** `harness/BUILD2.md` and `harness/BUILD3.md` describe old integration batches and are not linked.
- **Status counts that contradict each other:** `harness/requirements.json` has 753 rows (714 implemented, 39 open). `docs/KNOWN_LIMITATIONS.md` and `docs/V1_RELEASE_CHECKLIST.md` say 743 and 704. `harness/README.md` says 475, 381 and 94 (marked historical). Update the first two together with the next ledger change.
- **Not searched:** scenes, images, audio and fixtures. `git ls-files` lists 2,325 files in all, and 534 are Godot `.uid` files, which are required.

## (d) Menu artwork licence

AI-generated artwork is recorded in three places:

- [`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md): under "Original and generated assets" it says the menu artwork (`Art/Menu/work-in-motion.png`, `Art/Menu/workshop.webp`) was "generated with an AI image tool", and under "Cannot confirm" that the tool's terms and the rights position "have not been checked or recorded. Confirm before any public release."
- [`Art/README.md`](../Art/README.md): "Menu artwork" says both were made "with the built-in image tool" and gives the briefs. It does not name the tool, its version or the date.
- [`docs/V1_RELEASE_CHECKLIST.md`](V1_RELEASE_CHECKLIST.md) line 89 (HC-41): origin and licence of each file, and the AI-generated menu artwork terms, "need human sign-off".
- `licenses/` holds only the two Godot licence files. No file records the image tool's terms.

Actions: the owner should record the tool, date and terms in `Art/README.md`; confirm that the terms allow free MIT-licensed redistribution; and decide whether to keep, replace or redraw the artwork before any public release. Also, the wordmark reads "Work in Motion", the old name. Replacing it is **needs owner decision**. Whether AI-made images can be covered by the MIT licence is a legal question this report does not answer.

## (e) Other things an outside reviewer may doubt

1. **No published release, no public web address.** The README says so. The "Source verification" badge shows CI only.
2. **Large research and programme folders in the tree:** `docs/research` (1.5 MB), `docs/programme` (1.2 MB), `harness/recovered` (0.9 MB), `docs/planning`. They look like internal audit material. Moving them to a separate repository or an `internal/` folder would tidy the root: **needs owner decision**.
3. **One author for human work plus agent-written commits.** 255 commits are under `02perstack` and 13 under a harness identity. The README now says development is AI-assisted. Keep it.
4. **Content not reviewed by professionals.** Safety lessons, roles, Spanish text and methods are all marked unreviewed. This is honest, but a reviewer will ask who will review them. The College-level method training epic is not yet filed as one epic.
5. **Security contact depends on a setting.** GitHub private vulnerability reporting is not enabled today, so `SECURITY.md` points to a button that may not show. The owner should switch it on under Settings, Code security. **needs owner decision**.
6. **`blank_issues_enabled: true`** and only one issue template (bug report). Add a feature template and contributor labels if wanted.
7. **Release workflow named "Work in Motion Web"** and manual only; the Pages workflow is blocked by `release-check` by design.
8. **Windows only exercised on one machine;** performance and browser support are measured on one computer ([PERFORMANCE.md](PERFORMANCE.md)).
9. **Code of conduct** is a short plain text, not the Contributor Covenant. Adopt the standard text if preferred.
10. **`CHANGELOG.md`** is by theme and pull request number; no release dates exist.
11. **Repository size:** 2,325 tracked files and about 8 MB of tracked content; the `.git` folder is small. No binary packages are tracked.

## Decisions waiting for the owner

1. Keep, relocate or reword `CLAUDE.md`, `CLAUDE-QUICKSTART.md` and the "AI-assisted" credit.
2. Where to put `docs/research`, `docs/programme` and `harness/recovered`.
3. Which of the four unmerged remote branches to keep; which of the 34 worktrees to remove.
4. Rename `Work in Motion` leftovers (workflow names, `Art/README.md`) and build-numbered files.
5. Menu artwork: tool, terms, keep or replace.
6. Turn on GitHub private vulnerability reporting.
7. Add `/.claude/` to `.gitignore`.
8. Approve a separate pull request that edits the Build N comments in 26 code files (no behaviour change; full harness run needed).
