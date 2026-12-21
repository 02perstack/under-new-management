# Build and publish Under New Management: A Matter of Process

The repository is [`02perstack/under-new-management`](https://github.com/02perstack/under-new-management). The repository uses the current product identity. Existing workflow names, export paths and executable/PCK names are retained for compatibility. Keep build outputs and local saves outside the source tree, and review staged files for credentials, private workplace data and generated assets before pushing.

## Local browser build

Install [Godot 4.7.2 stable](https://godotengine.org/download/archive/4.7.2-stable/) and its matching standard export templates. The `Web` preset uses a single-threaded Compatibility build, so the host does not need cross-origin isolation headers.

From the repository root, using the Godot console executable on Windows:

```powershell
New-Item -ItemType Directory -Force ../unm-web-preview/under-new-management | Out-Null
godot --headless --path . --export-release Web ../unm-web-preview/under-new-management/index.html
python -m http.server 8000 --bind 127.0.0.1 --directory ../unm-web-preview
```

Open `http://localhost:8000/under-new-management/`. The subdirectory test models the GitHub Pages repository path. Keep all generated files together. The browser needs WebAssembly and WebGL 2. Test with desktop Chrome and Edge before expanding support.

`python -m harness.web_smoke --web ../unm-web-preview/under-new-management --evidence harness/runtime/web-smoke/evidence` (needs `pip install playwright` and Chrome) checks boot, save, reload, import, export and the failure messages; CI runs it on the packaged Web files. By hand, save and reload at the same URL, and test campaign, workshop import, JSON/HTML/CSV downloads, pause, fullscreen, and a larger Ghost trial. Browser saves use local browser storage and can be cleared by privacy settings or by clearing site data. They are separate from Windows saves. Downloaded reports are experiment evidence and do not serve as game-save backups.

## GitHub Pages

After repository creation and permission checks, configure **Settings → Pages → Build and deployment → Source → GitHub Actions**. The phase-one harness makes **Under New Management Web** a manual Actions workflow. It first calls source verification, then runs `python3 -m harness release-check`. Phase one intentionally refuses product release certification, so publication remains blocked until a later implementation verifies all product gates. Pushes and pull requests run source verification and build candidate packages without publishing them. The export workflow retains the recorded engine/template digests and Pages configuration for later authorised use. Hosted execution remains unverified. See [GitHub Pages custom workflows](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages).

Verify the URL shown by the deployment job. With the default account domain, the URL is `https://02perstack.github.io/under-new-management/`. Confirm the built revision, test directly at that URL, and record the browser version and results in the playtest checklist.

## Windows release

Install the matching Windows export template, then run:

```powershell
./Build-Windows.ps1 -Godot 'C:/path/to/Godot_console.exe' -Destination ../under-new-management-windows
```

Keep the executable and its matching PCK together. That script is for local trials; candidate packages come from `python -m harness.release`, which adds the guides, release notes, known limitations, licences, third-party notices and `Training` folder, checks that no saves or private data are inside, and writes ZIPs with SHA-256 checksums. The Evidence ZIP stays private and is not attached to a release: it carries the verify and export logs and is not scanned for private data (owner decision, 17 December 2026, #1021). Extract it elsewhere and test launch, play, save, quit, Continue and backup recovery. Attach the verified ZIP and checksum to the GitHub release tagged for the same source revision that built the browser version.
