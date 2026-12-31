# Maintenance guide

**For the maintainer, and for coding agents working for the maintainer.** What to do for each pull request, each month and each release, so that the repository keeps matching the game.

## Each pull request

1. **Read the whole diff.** Look for private data, local paths, and claims that no test or person supports.
2. **Check the description.** It says what was checked and what was not. "Closes #n" is there only if every acceptance point of the issue is met.
3. **Check the player's documents.** If a player would notice the change, it has a line under **Unreleased** in the [changelog](../CHANGELOG.md), and [known limitations](KNOWN_LIMITATIONS.md), [accessibility](ACCESSIBILITY.md) and the [README](../README.md) are still true.
4. **Wait for green checks:** `verify` and `package`. Never pass a check by hiding its error.
5. **Merge.** GitHub deletes the branch.
6. **Update the issues:** run `python harness/issue_status.py`, read what it would change, then run it again with `--write`.

## Each month

- [ ] **Security:** read the [Dependabot alerts](https://github.com/02perstack/under-new-management/security/dependabot) and open Dependabot pull requests. If an alert has no fixed version yet, check whether the project uses the affected part, and look again next month.
- [ ] **Issues:** answer new ones. Close an issue only with a comment that says what shows each point is met. Reopen or replace one that turns out not to be done.
- [ ] **Labels:** look at issues that wait for a person or a decision. Is that still what they wait for?
- [ ] **Branches:** delete a remote branch only if `git rev-list --count origin/main..origin/NAME` prints `0` and no open pull request uses it. The `evidence/...` branches hold screenshots that issues may show; keep them.
- [ ] **README:** follow it as a stranger would. Do the commands and links work, and do the pictures still look like the game?
- [ ] **Known limitations:** re-check the oldest dated points.
- [ ] **Suite times:** if one CI machine takes much longer than the others, refresh `harness/suite-seconds.json` ([how](../harness/README.md#parallel-verify-har-010)).

## The parts list of a candidate

`harness/release.py` writes `Build…-SBOM.spdx.json` and stops if it does not match the packages. To check it again, or to check a downloaded record of a build, run `python -m harness.sbom FOLDER` on the folder with the parts list and the manifest. It lists every difference and counts the parts without a known version. What is not known is written under **Cannot confirm** in [the notices](../THIRD_PARTY_NOTICES.md). Files inside a `.pck` are compared during the build only.

## Known security warnings

Dependabot watches the GitHub Actions and the Python tools (`harness/requirements-tools.txt`). It does not watch the Godot runtime, which is the only third-party code players receive. So before each release:

1. Read the open [Dependabot alerts](https://github.com/02perstack/under-new-management/security/dependabot) and write down for each whether it touches anything we use.
2. Read Godot's [security advisories](https://github.com/godotengine/godot/security/advisories) and the notes of every Godot release newer than ours.
3. Compare with the parts list of the release (`Build…-SBOM.spdx.json`, written by `harness/sbom.py`).

**Last check, 25 December 2026** (Godot 4.7.2, tools as in `harness/requirements-tools.txt`):

| Warning | Touches us? | What we do |
|---|---|---|
| Pillow up to 13.0.0: a hardware exception in `ImageMath` | No. Pillow only makes and checks pictures during development, and nothing here uses `ImageMath`. | No fixed version exists yet. Update when it does. |
| Godot: no published advisories | – | 4.8 is out; its release notes have not been compared yet. |

Not covered: the libraries inside Godot (listed in `licenses/GODOT-COPYRIGHT.txt`, without versions) were not checked one by one. An empty list here is not proof that nothing is wrong.

## Support for a frozen version

**Proposed text, not approved by the owner.** It counts only after that, and for the first release at the earliest. Until then nothing is promised.

A frozen version is a published release with a number such as 1.0.0. One person maintains the project, so the promise is small:

1. **It never changes.** The files of a published version stay as they are. A correction gets a new number.
2. **It stays available** on the release page for at least 24 months after its date, with its checksums, parts list and record.
3. **Some faults are corrected** for 12 months after its date: a security problem, lost or damaged saves, a game that does not start, and learning content that is dangerously wrong. Such a correction contains nothing else. Every other fault waits for the next version.
4. **Corrections are announced** in the changelog and on the release page, with what was wrong and who should install it. The game does not look for updates itself.
5. **No time to fix is promised.** Reports are read by one person, who may be away.
6. **Saves of a frozen version** open in its corrections. If a later version cannot open them, its release notes say so first.

**The record of a version.** `harness/release_record.py` writes it beside the packages: number, source revision, checksums, its section of the changelog, release gates, open points of the checklist, the people who accepted the version and where to report a fault. It names a person only if a signed review in the evidence does. Do not add names by hand.

## Each release

There is no release yet, only the browser preview. The owner approves every release.

1. Meet the [release checklist](V1_RELEASE_CHECKLIST.md), or mark the release as a pre-release. Content review follows the [review policy](REVIEW_POLICY.md).
2. Set `config/version` in `project.godot`. The release notes, known limitations, launch guide and support guide must name the same version, or packaging stops. Update `CITATION.cff` too. Test the rules of the [accessibility report](ACCESSIBILITY_REPORT.md) again on that version, then name it there; a test fails until it does.
3. In the changelog, rename **Unreleased** to the version and date, and start a new empty **Unreleased**.
4. Merge to `main` with green checks, then build and test the packages as in [build and publish](DEPLOY.md).
5. Tag that commit and publish the GitHub release with the ZIP files, the parts list, the record of the version and their checksums. Do not attach the evidence ZIP.
6. Download the release on another computer and play it: start, save, quit, continue.
7. Update the README, the [roadmap](ROADMAP.md) and the supported version in the [security policy](../SECURITY.md).
