# Build and test the packages

**For the maintainer, and for anyone who wants to build the game themselves.** It covers the browser build, the Windows build, the automated packages and how a website would be published. Nothing has been published yet.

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
- Browser saves are separate from Windows saves, and clearing site data deletes them.

To run the same browser test as CI, you need Chrome and `pip install playwright`:

```text
python -m harness.web_smoke --web ../unm-web-preview/under-new-management --evidence harness/runtime/web-smoke/evidence
```

It checks boot, save, reload, import, export and the failure messages. By hand, also try a campaign, a workshop import, the downloads, pause, full screen and a long Ghost comparison in Chrome and Edge.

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

## Website

The [Under New Management Web](../.github/workflows/pages.yml) workflow is started by hand. It runs the full verification, then `python3 -m harness release-check`. That check fails until every gate on the [release checklist](V1_RELEASE_CHECKLIST.md) has evidence, so the site cannot be published before then. This is deliberate.

When the gates pass, set **Settings → Pages → Source** to **GitHub Actions** and run the workflow from `main`. The address would be `https://02perstack.github.io/under-new-management/`. Test the game at that address and record the commit, the browser and the result. See GitHub's guide to [custom workflows for Pages](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages).
