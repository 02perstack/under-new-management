# Under New Management: A Matter of Process — support guide

This guide applies to the development source preview and locally built packages. See the [project README](../README.md) for current distribution status. Do not assume a local preview is an approved release.

## Common problems
- **Continue is greyed out or a save won't load.** The game keeps a backup copy and shows "Backup" when it recovers from it. It rejects invalid or hand-edited saves instead of loading them. Copy your save folder first (see [LAUNCH_GUIDE.md](LAUNCH_GUIDE.md)), then try importing a portable save.
- **Settings reset.** Settings live in the user data folder (`shell_settings.cfg`, `view_settings.cfg`). They reset if that folder is moved or deleted, or if a different Windows account runs the game. On Web they reset when site data is cleared or the address changes.
- **Web build stays on loading or shows a blank page.** Serve it over HTTP from the correct subfolder (not `file://`), keep every exported file together, and use a current desktop Chrome or Edge with WebGL 2. Try a hard refresh.
- **Web saves vanished.** Browser privacy settings or cleared site data remove them. Export a portable save regularly.
- **Language.** Choose it in Settings (English or Español). Spanish is a pilot: reports, order lists and some older panels may still show English. Numbers and money follow the chosen language.

## Export a save for support
Open **Menu → Save → Export portable save…** to create a portable file. GitHub issues and attachments in this public repository are publicly visible. Prefer a small fictional reproduction; inspect saves, screenshots and logs before sharing. Remove personal names, confidential layouts, client records, credentials and other sensitive information. Do not upload your entire user data folder. If a problem cannot be reproduced without confidential data, describe the behaviour without attaching that data.

## Report a bug
Include:
- the build label shown on the title menu;
- Windows or Web (with browser and version);
- what you did, what you expected, and what happened;
- the exported save, if the bug depends on game state;
- a screenshot for display problems.

Search [existing issues](https://github.com/02perstack/under-new-management/issues) first, then use the [bug report form](https://github.com/02perstack/under-new-management/issues/new/choose). Include the relevant commit SHA if running from source. See also [Training/Playtest-feedback.md](../Training/Playtest-feedback.md).
