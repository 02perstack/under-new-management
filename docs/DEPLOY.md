# Build and publish Under New Management: A Matter of Process

The repository is [`02perstack/work-in-motion-`](https://github.com/02perstack/work-in-motion-). The public product name has changed; retain the existing repository URL, workflow names, export paths and executable/PCK pair until a reviewed migration verifies their dependencies. Keep build outputs and local saves outside the source tree, and review staged files for credentials, private workplace data and generated assets before pushing.

## Local browser build

Install [Godot 4.7.2 stable](https://godotengine.org/download/archive/4.7.2-stable/) and its matching standard export templates. The `Web` preset uses a single-threaded Compatibility build, so the host does not need cross-origin isolation headers.

From the repository root, using the Godot console executable on Windows:

```powershell
New-Item -ItemType Directory -Force ../wim-web-preview/work-in-motion | Out-Null
godot --headless --path . --export-release Web ../wim-web-preview/work-in-motion/index.html
python -m http.server 8000 --bind 127.0.0.1 --directory ../wim-web-preview
```

Open `http://localhost:8000/work-in-motion/`. The subdirectory test models the GitHub Pages repository path. Keep all generated files together. The browser needs WebAssembly and WebGL 2. Test with desktop Chrome and Edge before expanding support.

Save and reload at the same URL, and test campaign, workshop import, JSON/HTML/CSV downloads, pause, fullscreen, and a larger Ghost trial. Browser saves use local browser storage and can be cleared by privacy settings or by clearing site data. They are separate from Windows saves. Downloaded reports are experiment evidence and do not serve as game-save backups.

## GitHub Pages

After repository creation and permission checks, configure **Settings → Pages → Build and deployment → Source → GitHub Actions**. The phase-one harness makes **Work in Motion Web** a manual Actions workflow. It first calls source verification, then runs `python3 -m harness release-check`. Phase one intentionally refuses product release certification, so publication remains blocked until a later implementation verifies all product gates. Pushes and pull requests run source verification without publishing. The export workflow retains the recorded engine/template digests and Pages configuration for later authorized use. Hosted execution remains unverified. See [GitHub Pages custom workflows](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages).

Verify the URL shown by the deployment job. With the default account domain, the URL is `https://02perstack.github.io/work-in-motion-/`. Confirm the built revision, test directly at that URL, and record the browser version and results in the playtest checklist.

## Windows release

Install the matching Windows export template, then run:

```powershell
./Build-Windows.ps1 -Godot 'C:/path/to/Godot_console.exe' -Destination ../work-in-motion-windows
```

Keep the executable and its matching PCK together. Add the launch guide, versioned release notes, engine licence and third-party notices, the workshop cases and facilitator guide, and the feedback form. Create a versioned ZIP and its SHA-256 checksum. Extract it elsewhere and test launch, play, save, quit, Continue and backup recovery. Attach the verified ZIP and checksum to the GitHub release tagged for the same source revision that built the browser version.
