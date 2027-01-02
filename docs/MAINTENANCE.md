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

`harness/release.py` writes `Build…-SBOM.spdx.json` and stops if it does not match the packages. To check it again, or to check a downloaded record of a build, run `python -m harness.sbom FOLDER` on the folder with the parts list and the manifest. It checks every build in the folder, names each one, lists every difference and counts the parts without a known version. What is not known is written under **Cannot confirm** in [the notices](../THIRD_PARTY_NOTICES.md). Files inside a `.pck` are compared during the build only.

## Known security warnings

Dependabot watches the GitHub Actions and the Python tools (`harness/requirements-tools.txt`). It does not watch the Godot runtime, which is the only third-party code players receive. So before each release:

1. Read the open [Dependabot alerts](https://github.com/02perstack/under-new-management/security/dependabot) and write down for each whether it touches anything we use.
2. Read Godot's [security advisories](https://github.com/godotengine/godot/security/advisories) and the notes of every Godot release newer than ours.
3. Compare with the parts list of the release (`Build…-SBOM.spdx.json`, written by `harness/sbom.py`).

The exact versions are in the parts list of the candidate. Godot does not put the versions of its own libraries there; they are in `thirdparty/README.md` of the Godot source at the matching tag. To look up a library, ask [OSV](https://osv.dev/) for the commit named there.

**Last check, 31 December 2026, by a coding agent.** Sources: GitHub's advisory database (Python tools and Actions), the advisories and releases of Godot, and OSV by commit (libraries in Godot 4.7.2). Playwright 1.66.1 was looked up on 2 January 2027. No person has checked these answers.

Versions looked up: Godot Engine 4.7.2; pillow 13.0.0, numpy 2.4.6, scipy 1.17.1, playwright 1.66.1; actions/cache v6, actions/checkout v7, actions/configure-pages v6, actions/deploy-pages v5, actions/download-artifact v8, actions/setup-node v7, actions/setup-python v7, actions/upload-artifact v7, actions/upload-pages-artifact v5.

Libraries in Godot 4.7.2: accesskit 0.22.3, amd-fsr 1.0.2, amd-fsr2 2.2.1, astcenc 5.3.0, basis_universal b1110111, brotli 1.2.0, certs cc4096be, clipper2 1.5.4, cvtt 350416da, d3d12ma 3.1.0, directx_headers 25411c74, doctest 2.4.12, dr_libs mp3-0.7.3, embree 4.4.0, enet 1.3.18, etcpak 2.0, freetype 2.14.3, glad 2.0.8, glslang vulkan-sdk-1.4.335.0, graphite 1.3.14, grisu2 667d0ed3, harfbuzz 14.2.0, icu4c 78.3, jolt_physics 5.5.0, libbacktrace 4d2dd0b1, libjpeg-turbo 3.1.3, libktx 4.4.2, libogg 1.3.6, libpng 1.6.58, libtheora 1.2.0, libvorbis 1.3.7, libwebp 1.6.0, manifold 3.3.2, mbedtls 3.6.7, meshoptimizer 1.1.1, mingw-std-threads c931bac2, miniupnpc 2.3.3, minizip 1.3.2, msdfgen 1.13, openxr 1.1.54, pcre2 10.47, recastnavigation 1.6.0, re-spirv 29a77fca, rvo2 f7c53802, rvo2 bfc04867, smaa 71c806a8, sdl 3.2.28, spirv-cross fb0c1a30, spirv-headers vulkan-sdk-1.4.335.0, spirv-reflect vulkan-sdk-1.4.335.0, swappy-frame-pacing 1198bb06, thorvg 1.0.3, tinyexr 1.0.13, ufbx 0.21.3, vhacd 1a49edf2, volk vulkan-sdk-1.4.335.0, vulkan vulkan-sdk-1.4.335.0, wayland 1.24.0, wayland 1.47, wslay 1.1.1+git, xatlas f700c779, zlib 1.3.2, zstd 1.5.7.

| Warning | Touches us? (from reading the game's code) | What was done |
|---|---|---|
| Godot: no published advisory | – | 4.8 is out. Its release notes have not been compared. |
| Pillow 13.0.0: GHSA-rr9w-vmjp-9cg9 and its duplicate GHSA-fmhg-jj2c-g77v (`ImageMath` exception) | No. Development only, and nothing here uses `ImageMath`. | No fixed version exists. |
| Other Pillow, NumPy, SciPy and Playwright warnings | No. The pinned versions are outside their ranges. | Nothing. |
| actions/download-artifact: GHSA-cxww-7g56-2vh6 | No. It names versions before 4.1.3. | Nothing. |
| FreeType 2.14.3: CVE-2026-50811, CVE-2026-95512; HarfBuzz 14.2.0: CVE-2026-113679, CVE-2026-113680, OSV-2026-962; Graphite 1.3.14: CVE-2026-50593; Brotli 1.2.0: CVE-2026-111497, CVE-2026-115946 | Unlikely. They need a crafted font, and the game loads only the fonts it ships. Whether Godot builds HarfBuzz's WebAssembly shaper was not checked. | Wait for a Godot release with newer libraries. |
| ThorVG 1.0.3: CVE-2026-45729, CVE-2026-58496 (SVG and font loader) | Unlikely. A player can load PNG and JPEG pictures, not SVG. | Same. |
| libvorbis 1.3.7: CVE-2026-137078, CVE-2026-137079; dr_libs: CVE-2026-29022, CVE-2026-32836, CVE-2026-32837; TinyEXR 1.0.13: CVE-2026-110597 | Unlikely. The game plays only its own sounds and loads no EXR picture; the dr_libs warnings name other files of that collection than the MP3 reader Godot takes. | Same. |
| Mbed TLS 3.6.7: CVE-2026-115489, CVE-2026-115493; miniupnpc 2.3.3: CVE-2026-107159, CVE-2026-110655, CVE-2026-110656, CVE-2026-5720 | Unlikely. The class hosts use plain HTTP, and the game's scripts call neither TLS nor UPnP. | Same. |
| zlib and minizip 1.3.2: CVE-2026-85091 (`gzwrite`) | Unlikely. The game's scripts read archives and write no gzip stream. | Same. |
| PCRE2 10.47: OSV-2026-343 (compiling a pattern) | Unlikely. The game's patterns are fixed in its own code and data. | Same. |
| stb: OSV-2020-1372, OSV-2021-1239, OSV-2021-1787 (`stb_image`); simdjson: CVE-2026-8295, CVE-2026-88358 (parser) | No. Godot takes only `stb_rect_pack` from stb and number printing from simdjson. | Nothing. |

**Could not be checked:** ANGLE, the fonts built into Godot, GamepadMotionHelpers, metal-cpp and the small single files without a commit; Blender and the Python release on the build machine (versions not recorded); the parts of each GitHub Action; code that OSV does not know. An empty answer is not proof that nothing is wrong.

## Support for a frozen version

**Approved by the owner on 2 January 2027 (#1791).** It counts from the first release. Until then there is no frozen version, and nothing is promised.

A frozen version is a published release with a number such as 1.0.0, for a course or a company that wants the same game for a whole year. One person maintains the project, so the promise is small:

1. **It never changes.** The files of a published version stay as they are. A correction gets a new number, such as 1.0.1.
2. **It stays available** on the release page for at least 24 months after its date, with its checksums, parts list and record. Keep a copy of your own as well: the [licence](../LICENSE) allows it.
3. **Serious faults are corrected** for 12 months after its date, in the two newest frozen versions at most. Serious means: a security problem, lost or damaged saves, a game that does not start, or learning content that could get somebody hurt. Such a correction contains nothing else. Every other fault waits for the next version.
4. **The last day stands there from the first day.** The release page gives both dates, the end of the corrections and the end of the downloads, as calendar dates.
5. **You are told.** A serious fault that is known stands on the release page with what to do until it is corrected, and a correction says what was wrong and who should install it. The game does not look for updates itself. Choose **Watch, Custom, Releases** on GitHub to get a message.
6. **No time to fix is promised.** One person reads the reports and may be away. A security problem goes through the [private form](../SECURITY.md).
7. **Saves of a frozen version** open in its corrections. If a later version cannot open them, its release notes say so first.

**Not promised:** that an old version runs on a later Windows, browser or phone; that laws, prices and sources in a lesson are still right after the date they were read; and help with running a class.

**The record of a version.** `harness/release_record.py` writes it beside the packages: number, source revision, checksums, its section of the changelog, release gates, open points of the checklist, the people who accepted the version and where to report a fault. It names a person only if a signed review in the evidence does. Do not add names by hand.

## Each release

There is no release yet, only the browser preview. The owner approves every release.

Before it, run `python -m harness.growth --base PREVIOUS_RELEASE` and `python -m harness.mutants`, and read [what the tests catch](REGRESSION_EVIDENCE.md).

1. Meet the [release checklist](V1_RELEASE_CHECKLIST.md), or mark the release as a pre-release. Content review follows the [review policy](REVIEW_POLICY.md).
2. Set `config/version` in `project.godot`. The release notes, known limitations, launch guide and support guide must name the same version, or packaging stops. Update `CITATION.cff` too. Test the rules of the [accessibility report](ACCESSIBILITY_REPORT.md) again on that version, then name it there; a test fails until it does.
3. In the changelog, rename **Unreleased** to the version and date, and start a new empty **Unreleased**.
4. Merge to `main` with green checks, then build and test the packages as in [build and publish](DEPLOY.md).
5. Tag that commit and publish the GitHub release with the ZIP files, the parts list, the record of the version and their checksums. Do not attach the evidence ZIP.
6. Download the release on another computer and play it: start, save, quit, continue.
7. Update the README, the [roadmap](ROADMAP.md) and the supported version in the [security policy](../SECURITY.md).
