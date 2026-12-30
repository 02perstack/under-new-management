# Support guide

**For players and facilitators with a problem.** Common fixes first, then how to report a bug safely.

Version: build20-dev, a development preview. These steps apply to the [browser preview](https://02perstack.github.io/under-new-management/) and to a copy run from source or built locally. There is no release yet.

The title screen shows the version and whether it is a release. A photograph of it is enough to say which version you have. How long a released version will be supported is [a proposal](MAINTENANCE.md#support-for-a-frozen-version) until the owner approves it.

## Common problems
- **Continue is missing or a save won't load.** Continue appears once a save can be read. The game keeps a backup copy and shows "Recovered from backup" when it uses it. It rejects invalid or hand-edited saves instead of loading them. Copy your save folder first (see [LAUNCH_GUIDE.md](LAUNCH_GUIDE.md)), then try importing a portable save.
- **Settings reset.** Settings live in the same folder as your saves. They reset if that folder is moved or deleted, or if a different Windows account runs the game. In a browser they reset when site data is cleared or the address changes.
- **Web build stays on loading or shows a blank page.** Serve it over HTTP from the correct subfolder (not `file://`), keep every exported file together, and use a current desktop Chrome or Edge with WebGL 2. Try a hard refresh. A message that a game file did not load means the server's copy is incomplete.
- **Web saves vanished.** Browser privacy settings or cleared site data remove them; the page warns when the browser blocks storage. Export a portable save regularly.
- **Language.** Choose it in Settings (English or Español). No native speaker has checked the Spanish yet. Numbers and money follow the chosen language. You can also install up to eight [translation packs](#translation-packs) from **Settings → Translation packs…**.

## Send a save with a report
The quickest report is **Escape → Save problem report…**. It shows you the file before saving it: the build, the save (including names you typed) and the end of the game log with your home folder name removed.

To send only the save, open **Menu → Save → Export portable save…**.

**Everything attached to a GitHub issue is public.** Look through saves, screenshots and logs before you share them. Remove personal names, client records, confidential layouts and passwords. Never upload your whole user data folder. If the problem only happens with confidential data, describe it without attaching the data.

## Report a barrier
If you are disabled and the game stops you, or your equipment does not work with it, open **Settings → Something stops me from playing…**. It gives you a text to fill in and copy, with the version and your display settings and nothing of your save, and the address of the [form](https://github.com/02perstack/under-new-management/issues/new?template=access_barrier.yml). The game sends nothing. Every barrier goes on the [public list](ACCESSIBILITY.md#known-barriers) with its state and a way past it.

## Report a bug
Include:
- the build label shown on the title menu;
- Windows or Web (with browser and version);
- what you did, what you expected, and what happened;
- the exported save, if the bug depends on game state;
- a screenshot for display problems.

Search [existing issues](https://github.com/02perstack/under-new-management/issues) first, then use the [bug report form](https://github.com/02perstack/under-new-management/issues/new/choose). Include the relevant commit SHA if running from source. See also [Training/Playtest-feedback.md](../Training/Playtest-feedback.md).

## Translation packs
For people who write or install a language pack. A pack is a data file; it cannot run code.

- Use a language code such as `fr`, `zh_Hans` or `pt_BR`. The codes `en` and `es` are built in.
- Anything left out stays in English. Translate `Mon` to `Sun` for short weekday names.
- To set number and money formats, add the optional top-level field `"formats": {"decimal": ",", "group": " ", "symbol": "EUR", "position": "after"}`. This example shows `1 234,56 EUR`. It changes the display only and does not convert prices. Use two different separators, and one currency sign or three capital letters.
- To change the order of values, number each one from 1: translate `%s shipped %d` as `%2$d expédiés par %1$s`. Keep each value's type and precision. Leave `%%` as it is. Translations that keep the English order need no numbers.
