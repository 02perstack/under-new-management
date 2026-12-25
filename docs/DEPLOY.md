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
python -m http.server 8000 --bind 127.0.0.1 --directory ../unm-web-preview
```

Then open `http://localhost:8000/under-new-management/`. The subfolder matches the address GitHub Pages would use.

- Keep all the generated files together.
- The browser needs WebAssembly and WebGL 2. The build uses a single thread, so the server needs no special headers.
- The page around the game is [`game/web/page.html`](../game/web/page.html). It shows the download progress, says why the game cannot run, and asks phone and tablet users before it downloads anything. It loads nothing from other sites.
- A window wider than 16:10 is filled by the game. In a taller one the page colours the space above and below.
- Browser saves are separate from Windows saves, and clearing site data deletes them.

To run the same browser test as CI, you need Chrome and `pip install playwright`:

```text
python -m harness.web_smoke --web ../unm-web-preview/under-new-management --evidence harness/runtime/web-smoke/evidence
```

It checks boot, save, reload, import, export, the progress bar, the failure messages, the phone message, the preview mark and that common window shapes have no black bars. It leaves pictures of those windows in the evidence folder. By hand, also try a campaign, a workshop import, the downloads, pause, full screen and a long Ghost comparison in Chrome and Edge.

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
- writes the ZIP files with SHA-256 checksums.

It also makes an evidence ZIP with the build and test logs. That one stays private and is not attached to a release, because its logs are not scanned for private data.

Before a release, extract the Windows ZIP on another computer and test launch, play, save, quit, Continue and recovery from a backup. Then attach the ZIP and its checksum to the GitHub release for the same commit as the web build.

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
