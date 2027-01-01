# Launch guide

**For players and facilitators.** How to install, start and back up Under New Management: A Matter of Process.

Version: build20-dev (a development preview, not a release).

**No download is published yet.** The Windows and web steps below apply once a release is on the project's GitHub releases page. To play now, [run the game from source](../README.md#play-it).

Before you download, read [who should not use the game](WHO_IT_IS_NOT_FOR.md).

## Windows build
1. Download the ZIP and its checksum file from the releases page.
2. Check the download. In PowerShell, run `Get-FileHash <zip> -Algorithm SHA256` and compare the result with the SHA-256 value in the checksum file. If they differ, delete the ZIP and download it again.
3. Extract the whole ZIP to a folder. Spaces in the path are fine.
4. Keep `UnderNewManagement.exe` and `UnderNewManagement.pck` together. Nothing else needs installing.
5. Run `UnderNewManagement.exe`, choose **Enter workshop** on the first launch, then **Learn → Guided First Shift**.

The program is not code-signed, so Windows may show "Windows protected your PC" or an unknown-publisher warning the first time. If the checksum matched, choose **More info → Run anyway**. Only do this for a ZIP from the project's GitHub releases page.

## Web build
These steps are for someone who hosts the game. For a class or a client, see [self-hosting](SELF_HOSTING.md).

1. Unzip all files into one folder, e.g. `under-new-management/`, and keep them together.
2. Serve it over HTTP from the **parent** of that subfolder, as in [DEPLOY.md](DEPLOY.md):
   ```powershell
   python -m http.server 8000 --bind 127.0.0.1 --directory <the parent folder>
   ```
3. Open `http://localhost:8000/under-new-management/`. Opening `index.html` as a file will not work.

No special server headers are needed.

## System requirements (as far as known)
- **Windows:** Windows 11 was used for development. Other versions are untested.
- **Web:** a desktop browser with WebAssembly and WebGL 2. Chrome is the only browser tested, and only automatically. Edge is intended to work. Phones and other browsers are untested; one [short lesson for phones](../Training/Phone-Lesson.html) needs only a browser.
- **Screen:** the window opens at 1440×900.
- **Memory, processor and graphics:** the minimum has **not** been measured. Large sites run slowly in the browser ([known limitations](KNOWN_LIMITATIONS.md)).

## Where saves live
- **Windows:** the user data folder `%APPDATA%\Godot\app_userdata\Factory - Fork — First Shift` (an earlier project name, kept so old saves still load). It holds the three save slots, the autosave, the saved market, backup copies, settings, rankings, installed scenario packs and logs.
- **Web:** the browser's storage for that exact site address. Clearing site data deletes saves. Windows and Web saves are separate.

## Backing up
- Close the game, then copy the whole Windows folder above somewhere safe. To restore, close the game and copy it back.
- In the game, **Menu → Save → Export portable save…** (or press Escape, **Save game**, **Export portable save…**) writes a file you can keep, and **Import portable save…** reads it back. On Web this is the only way to move a save out of the browser.
- Reports (HTML/CSV/JSON) are not save backups.

## In the package
Beside the game: these guides, the [release notes](RELEASE_NOTES.md), [known limitations](KNOWN_LIMITATIONS.md), [third-party notices](../THIRD_PARTY_NOTICES.md) with licence texts, and the `Training` folder with the workshop guides and scenario files. Start with [Training/Workshop.md](../Training/Workshop.md).
