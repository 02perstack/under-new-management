# Build and test the packages

**For the maintainer, and for anyone who wants to build the game themselves.** It covers the browser build, the Windows build, the automated packages and how the website is published. No version has been released yet.

Keep build output and saves outside the project folder. Some file and workflow names still use earlier project names so that old saves and links keep working.

## Before you start

Install [Godot 4.7.2 stable](https://godotengine.org/download/archive/4.7.2-stable/) and the matching standard export templates. On Windows, use the console version of Godot. In the commands below, `godot` means that program.

## Browser build

From the project folder, in PowerShell:

```powershell
New-Item -ItemType Directory -Force ../unm-web-preview/under-new-management | Out-Null
godot --headless --path . --export-release Web ../unm-web-preview/under-new-management/index.html
python -m harness.real_pack ../unm-web-preview/under-new-management
python -m http.server 8000 --bind 127.0.0.1 --directory ../unm-web-preview
```

Then open `http://localhost:8000/under-new-management/`. The subfolder matches the address GitHub Pages would use.

- Keep all the generated files together. `harness.real_pack` adds the realistic pictures, the phone lesson (`lesson.html`) and the script that opens both the lesson and the game without a connection (`offline.js`).
- The browser needs WebAssembly and WebGL 2. The build uses a single thread, so the server needs no special headers.
- The page around the game is [`game/web/page.html`](../game/web/page.html). It shows the download progress, says why the game cannot run, and tells the size of the game before it downloads anything: on a first visit, after a change of the game's size, and always on a phone or tablet. The words come before the engine script, so they are there within a second or two on a slow line ([measured](PERFORMANCE.md#a-first-visit-on-a-slow-connection-2026-12-29)). It loads nothing from other sites.
- The page also switches off two kinds of lamp that the game does not have, area and spot lights, because the engine prepares every 3D material for them and that took most of the first wait ([measured](PERFORMANCE.md#the-first-3d-picture-in-the-browser-2027-01-02)). Take a switch out before you put such a lamp in the game; a test reminds you.
- A window wider than 16:10 is filled by the game. In a taller one the page colours the space above and below.
- Browser saves are separate from Windows saves, and clearing site data deletes them.

To run the same browser test as CI, you need Chrome and `pip install playwright`:

```text
python -m harness.web_smoke --web ../unm-web-preview/under-new-management --evidence harness/runtime/web-smoke/evidence
```

It checks boot, save, reload, import, export, the progress bar, the failure messages, the phone message, a first visit on a slow line, the phone lesson by simulated touch, opening both without a connection, the preview mark and that common window shapes have no black bars. It leaves pictures of those windows in the evidence folder. By hand, also try a campaign, a workshop import, the downloads, pause, full screen and a long Ghost comparison in Chrome and Edge.

## Windows build

```powershell
./Build-Windows.ps1 -Godot 'C:/path/to/Godot_console.exe' -Destination ../under-new-management-windows
```

Keep the `.exe` and `.pck` files together. This script is for local trials.

## Release packages

Release candidates come from `python -m harness.release`, which CI runs for every change to the game. It:

- builds the source, Windows and web packages from one commit;
- adds the guides, release notes, known limitations, licences, third-party notices and the `Training` folder;
- stops if it finds saves or private data, or if the player guides name a different version;
- puts a parts list, checksums and an offline check into each package ([how to use them](#check-a-package-without-the-internet));
- starts the packaged Windows game with the network switched off and expects every host to refuse;
- writes the ZIP files with SHA-256 checksums, and a record of the version with its checks, its open points and the people who accepted it. While nobody has, the record says so.

It also makes an evidence ZIP with the build and test logs. That one stays private and is not attached to a release, because its logs are not scanned for private data.

Before a release, extract the Windows ZIP on another computer and test launch, play, save, quit, Continue and recovery from a backup. Then attach the ZIP and its checksum to the GitHub release for the same commit as the web build.

## Check a package without the internet

Every package holds three files about itself:

| File | What it is |
|---|---|
| `PARTS.spdx.json` | The parts inside, with version and licence, in the SPDX format |
| `CHECKSUMS.txt` | The SHA-256 checksum of every other file in the package |
| `Check-Package.ps1` | A script that compares the files with that list. It changes nothing. |

On Windows, in the unpacked folder:

```powershell
powershell -ExecutionPolicy Bypass -File Check-Package.ps1
```

On Linux or macOS, and for the browser package: `sha256sum -c CHECKSUMS.txt` (`shasum -a 256 -c CHECKSUMS.txt` on macOS). This finds changed and missing files, but not added ones.

**How to read a difference**

| Line | Meaning | What to do |
|---|---|---|
| `CHANGED` | The file is not the one that was packed | Do not run the game. Unpack the ZIP again. If the line stays, download the ZIP again. |
| `MISSING` | The file was in the package and is gone | Unpack again. A virus scanner may have moved it. |
| `ADDED` | Somebody or something put the file there | Find out who. The game itself writes to the user data folder, not here. |

**What the list cannot prove.** Somebody who can change a file can also change the list beside it. So the script ends with the checksum of `CHECKSUMS.txt` itself. Compare that with the same line in the manifest (`…-MANIFEST.json`) that you got from the release page, on another computer if yours has no internet. The packages are not signed with a certificate.

## Switch off every network feature

An administrator can close shared play and web links for every user of a computer. Put an empty file named `no-network.txt` beside `UnderNewManagement.exe`:

```powershell
New-Item -ItemType File 'C:/Program Files/UnderNewManagement/no-network.txt'
```

- **The file counts by being there.** What is written in it does not matter. No setting in the game can weaken it.
- **Protect the folder.** Install the game where players may not write, such as `C:/Program Files`. A player who can delete the file can switch the features on again.
- **The game says so.** The title screen and the shared factory page name the file, and so does each host when it refuses to start. Everything for one player still works.
- **It covers the Windows game.** The browser edition has no hosts. When you serve it yourself, you decide what the page may reach. In a copy run from source, the file belongs beside the Godot program.

### Every port, program and link

This is the whole list for the game. `tests/network_policy_tests.gd` fails when the source holds one that is not here.

| Where | What it does | When | With `no-network.txt` |
|---|---|---|---|
| `game/market_host.gd` | Opens port 8910 for a class market | Only when somebody starts it, after a page that explains the risk | Refused |
| `game/coop_host.gd` | Opens port 8912 for a shared factory, and the browser on this computer | Only when somebody starts it, after the same page | Refused |
| `game/save_host.gd` | Opens port 8911 for the saves of a class | Only with `--save-host` | Refused |
| `game/ui/module_player.gd` | Follows a link in a lesson pack somebody installed | Only when the learner chooses the link | Refused, and the lesson says why |
| `game/ui/answer_challenge.gd` | Opens a public form on GitHub about an answer | Only when the learner chooses it, after a page that shows the whole text | Refused, and the game says why |
| `game/network_policy.gd` | The one place that follows web links | Called by the two above | This is the switch |
| `game/render/real_download.gd` | Fetches the pictures of the realistic floor | Only in the browser, from the server the game came from | Browser only |
| `game/ui/experiment_ui.gd` | Opens a folder of this computer in the file manager | When the player asks for it | Still works: it is not a network feature |

The game looks for no updates and sends no usage data. Links on a printed or saved page are followed by the browser that shows the page, not by the game.

## Development preview

The [Under New Management preview](../.github/workflows/preview.yml) workflow publishes `main` at `https://02perstack.github.io/under-new-management/`. It is unfinished work for people to try, not a release, and it does not count towards any release gate.

- It starts by itself after the verification of a push to `main` passes, and builds the newest commit that passed. Pull requests and forks never start it.
- To start it by hand, open the workflow under **Actions** and choose **Run workflow** on `main`.
- The page, the browser tab, the first screen and the title screen say "Development preview" and name the commit. `mark_preview` in `harness/release.py` writes that mark into the exported page. The Windows game, the packages and the version 1 website do not have it.

To switch it on, an administrator sets **Settings → Pages → Source** to **GitHub Actions** once. Until then the workflow fails at `configure-pages` and publishes nothing. To take the preview down, disable the workflow and choose **Unpublish site** on the same settings page.

The preview and the version 1 website share one address, so only one of them is there at a time:

- They never publish at the same moment. The preview waits for a release that is running, and starting a release cancels a preview that is being published.
- The preview publishes nothing once the version 1 workflow has succeeded on `main`, or once a GitHub release exists that is not a pre-release. The run then says why. Disable the preview workflow at that point.
- Publishing version 1 replaces the preview. Browser saves belong to the address, so saves made in the preview are still there afterwards. Check that they open.

## Version 1 website

The [Under New Management Web](../.github/workflows/pages.yml) workflow is started by hand. It runs the full verification, then `python3 -m harness release-check`. That check fails until every gate on the [release checklist](V1_RELEASE_CHECKLIST.md) has evidence, so the site cannot be published before then. This is deliberate.

When the gates pass, set **Settings → Pages → Source** to **GitHub Actions** and run the workflow from `main`. The address is the one the preview uses. Test the game at that address and record the commit, the browser and the result. See GitHub's guide to [custom workflows for Pages](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages).
