# Under New Management: A Matter of Process — launch guide

Version: build20-dev (development preview, not a release). The packaging check (`harness/release.py`) refuses a package whose version in `project.godot` this guide does not name.

**No packaged build is published yet.** The Windows and web steps below apply once a release is on the project's GitHub releases page. To play now, run from source as described in the [README](../README.md#play-it).

The game was formerly called Work in Motion, and before that Factory / Fork. The custom save directory and some file-format identifiers keep their historical names so old saves still load.

## Windows build
1. Extract the whole ZIP to a folder (spaces in the path are fine).
2. Keep `UnderNewManagement.exe` and `UnderNewManagement.pck` together; the runtime is built in.
3. Run `UnderNewManagement.exe`, choose **Enter workshop** on the first launch, then **Learn → Guided First Shift**.

The program is not code-signed (owner decision, #1022), so Windows may show "Windows protected your PC" or an unknown-publisher warning on first run. Check the ZIP against its manifest as below, then choose **More info → Run anyway**. Only do this for a ZIP downloaded from the project's GitHub releases page.

Check the ZIP against its SHA-256 manifest before first use (`Get-FileHash <zip> -Algorithm SHA256`).

To run from source instead, open `project.godot` in Godot 4.7.2 and press F5.

## Web build
1. Unzip all files into one folder, e.g. `under-new-management/`, and keep them together.
2. Serve it over HTTP from the **parent** of that subfolder, as in [DEPLOY.md](DEPLOY.md):
   ```powershell
   python -m http.server 8000 --bind 127.0.0.1 --directory <the parent folder>
   ```
3. Open `http://localhost:8000/under-new-management/`. Opening `index.html` as a file will not work.

No special server headers are needed (single-threaded build).

## System requirements (as far as known)
- Windows 11 was used for development. Other Windows versions are untested.
- Web: a desktop browser with WebAssembly and WebGL 2. Only desktop Chrome and Edge are intended; the automated smoke test covers Chrome. No other browser or phone has been tested.
- Rendering uses Godot's Compatibility renderer; the window is 1440×900 by default.
- Minimum RAM, CPU and GPU have **not** been measured.

## Where saves live
- **Windows:** the user data folder `%APPDATA%\Godot\app_userdata\Factory - Fork — First Shift` (the old project name is kept so existing saves still load). It holds the three save slots, the autosave, the saved market, backup copies, settings, rankings, installed scenario packs and logs.
- **Web:** browser local storage for that exact site address. Clearing site data deletes saves. Windows and Web saves are separate.

## Backing up
- Close the game, then copy the whole Windows folder above somewhere safe. To restore, close the game and copy it back.
- In the game, **Menu → Save → Export portable save…** (or press Escape, **Save game**, **Export portable save…**) writes a file you can keep, and **Import portable save…** reads it back. On Web this is the only way to move a save out of the browser.
- Reports (HTML/CSV/JSON) are not save backups.

## In the package
Beside the game: these guides, the [release notes](RELEASE_NOTES.md), [known limitations](KNOWN_LIMITATIONS.md), [third-party notices](../THIRD_PARTY_NOTICES.md) with licence texts, and the `Training` folder with the workshop guides and scenario files. Start with [Training/Workshop.md](../Training/Workshop.md).
