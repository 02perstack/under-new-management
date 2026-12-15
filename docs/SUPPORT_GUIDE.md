# Under New Management: A Matter of Process — support guide

Version: build20-dev. This guide applies to the development source preview and locally built packages. See the [project README](../README.md) for current distribution status. Do not assume a local preview is an approved release.

## Common problems
- **Continue is missing or a save won't load.** Continue appears once a save can be read. The game keeps a backup copy and shows "Recovered from backup" when it uses it. It rejects invalid or hand-edited saves instead of loading them. Copy your save folder first (see [LAUNCH_GUIDE.md](LAUNCH_GUIDE.md)), then try importing a portable save.
- **Settings reset.** Settings live in the user data folder (`shell_settings.cfg`, `view_settings.cfg`). They reset if that folder is moved or deleted, or if a different Windows account runs the game. On Web they reset when site data is cleared or the address changes.
- **Web build stays on loading or shows a blank page.** Serve it over HTTP from the correct subfolder (not `file://`), keep every exported file together, and use a current desktop Chrome or Edge with WebGL 2. Try a hard refresh. A message that a game file did not load means the server's copy is incomplete.
- **Web saves vanished.** Browser privacy settings or cleared site data remove them; the page warns when the browser blocks storage. Export a portable save regularly.
- **Language.** Choose it in Settings (English or Español). Spanish is a pilot: reports, order lists and some older panels may still show English. Installed translation packs appear in the same list. Numbers and money follow the chosen language.

  Install up to eight packs. Use a language code such as `esu`, `zh_Hans` or `pt_BR`. The exact codes `en` and `es` are built in. Translate `Mon` through `Sun` for short weekday labels. Missing short names stay in English.

  * Add the optional top-level field `"formats": {"decimal": ",", "group": " ", "symbol": "EUR", "position": "after"}` to display `1 234,56 EUR`. This changes display only. It does not convert prices. Use distinct separators and a single currency sign or three uppercase letters.
  * To reorder values, translate `%s shipped %d` as `%2$d expédiés par %1$s`. Number every value once from 1, retaining its type and precision. Leave `%%` unchanged for a literal percent sign. Existing translations with values in source order still work.


## Export a save for support
The quickest report is **Escape → Save problem report…**. It shows you the file before saving it: the build, the save (including names you typed) and the end of the game log with your home folder name removed.

Open **Menu → Save → Export portable save…** to create a portable file. GitHub issues and attachments in this public repository are publicly visible. Prefer a small fictional reproduction; inspect saves, screenshots and logs before sharing. Remove personal names, confidential layouts, client records, credentials and other sensitive information. Do not upload your entire user data folder. If a problem cannot be reproduced without confidential data, describe the behaviour without attaching that data.

## Report a bug
Include:
- the build label shown on the title menu;
- Windows or Web (with browser and version);
- what you did, what you expected, and what happened;
- the exported save, if the bug depends on game state;
- a screenshot for display problems.

Search [existing issues](https://github.com/02perstack/under-new-management/issues) first, then use the [bug report form](https://github.com/02perstack/under-new-management/issues/new/choose). Include the relevant commit SHA if running from source. See also [Training/Playtest-feedback.md](../Training/Playtest-feedback.md).
