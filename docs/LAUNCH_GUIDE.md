# Under New Management: A Matter of Process — launch guide

The game was formerly called Work in Motion. Existing executable/PCK filenames, repository paths and the custom save directory retain their historical identifiers for compatibility.

## Windows build
1. Extract the whole ZIP to a folder (spaces in the path are fine).
2. Keep `WorkInMotion.exe` and `WorkInMotion.pck` together; the runtime is built in.
3. Run `WorkInMotion.exe`, then choose **New game → Guided First Shift**.

Check the ZIP against its SHA-256 manifest before first use (`Get-FileHash <zip> -Algorithm SHA256`).

To run from source instead, open `project.godot` in Godot 4.7.2 and press F5.

## Web build
1. Unzip all files into one folder, e.g. `work-in-motion/`, and keep them together.
2. Serve it over HTTP from the **parent** of that subfolder, as in [DEPLOY.md](DEPLOY.md):
   ```powershell
   python -m http.server 8000 --bind 127.0.0.1 --directory ../wim-web-preview
   ```
3. Open `http://localhost:8000/work-in-motion/`. Opening `index.html` as a file will not work.

No special server headers are needed (single-threaded build).

## System requirements (as far as known)
- Windows 11 was used for development. Other Windows versions are untested.
- Web: a desktop browser with WebAssembly and WebGL 2. Only desktop Chrome and Edge are intended; no other browser or phone has been tested.
- Rendering uses Godot's Compatibility renderer; the window is 1440×900 by default.
- Minimum RAM, CPU and GPU have **not** been measured.

## Where saves live
- **Windows:** the user data folder `%APPDATA%\Godot\app_userdata\Factory - Fork — First Shift` (the old project name is kept so existing saves still load). It holds saves, a backup copy, settings and rankings.
- **Web:** browser local storage for that exact site address. Clearing site data deletes saves. Windows and Web saves are separate.

## Backing up
- Close the game, then copy the whole Windows folder above somewhere safe. To restore, close the game and copy it back.
- In the game, **Menu → Save → Export portable save…** writes a file you can keep, and **Import portable save…** reads it back. On Web this is the only way to move a save out of the browser.
- Reports (HTML/CSV/JSON) are not save backups.
