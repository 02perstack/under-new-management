# Self-hosting for training providers

**For training providers and their IT staff.** What you run, where learner data lives and what you are responsible for.

**You host the game yourself.** The project runs no hosted service, keeps no learner data and charges nothing ([owner decision](https://github.com/02perstack/under-new-management/issues/1014), 15 December 2026).

This guide describes the code on `main`. It is not legal or security advice. No privacy professional or independent security reviewer has checked it, and no provider is recorded as having used it. Try everything with test data first.

**Contents:** [the browser edition](#1-serve-the-browser-edition) · [the class market](#2-run-the-class-market) · [learner saves](#3-keep-learner-saves-centrally) · [where data lives](#4-where-learner-data-lives) · [backups](#5-backups-and-restore) · [separating clients](#6-keep-client-organisations-apart) · [privacy duties](#7-your-privacy-duties)

## What you run

| Piece | What it is | Needs | Guide |
|---|---|---|---|
| Browser edition | Static files from the Web export. Learners play in a browser with no install. | Any web server that serves static files | [Serve the browser edition](#1-serve-the-browser-edition) |
| Class market host | The game started with `--market-host`: teams compete in one market | The game (Windows build or Godot) on a computer learners can reach | [CLASSROOM.md](CLASSROOM.md) |
| Class save host | The game started with `--save-host`: each learner's latest save, kept centrally | The same | [Keep learner saves centrally](#3-keep-learner-saves-centrally) |
| SCORM package | One case inside your learning platform | Your platform | [CLASSROOM.md](CLASSROOM.md) |

All of it runs on computers you control. Nothing is sent to the project.

## 1. Serve the browser edition

Build the Web export (see [DEPLOY.md](DEPLOY.md)):

```powershell
godot --headless --path . --export-release Web ../unm-web/index.html
python -m harness.real_pack ../unm-web
```

The second command also adds a small lesson for phones, `lesson.html`. You can give learners its address directly.

Copy the whole folder to your web server and keep the files together. Requirements:

- Serve `.wasm` as `application/wasm`. The Web preset is single-threaded, so no cross-origin isolation headers are needed.
- Serve it over **HTTPS** on any address learners will use outside one room.
- To try it locally first: `python -m http.server 8000 --bind 127.0.0.1 --directory ../unm-web`, then open `http://localhost:8000/`.

**One address per client organisation.** A browser keeps a site's saves, settings and learner record under that site's origin (scheme, host and port). Give each client organisation its own origin, for example `https://acme.training.example/` and `https://globex.training.example/`, so their browser data never mixes on a shared computer. Two folders under one host name (`/acme/` and `/globex/`) share one origin and therefore one browser storage.

**Your name and logo on every copy.** Make a brand pack in the game (**Create → Brand pack**), save it as `brand.json`, and rename it after the organisation. Then make one folder per organisation:

```powershell
python -m harness.provider_web --web ../unm-web --out ../sites acme.json globex.json
```

`../sites/acme` and `../sites/globex` are complete copies; learners see the name and logo at once. The pack is part of the page, so anyone who can open the page can read it. An existing folder is never overwritten: after a game update, make new copies and keep the addresses the same, so browser saves stay.

Browser storage is not a backup: privacy settings or "clear site data" remove it. That is why the class save host exists.

## 2. Run the class market

See [CLASSROOM.md](CLASSROOM.md#a-class-market-on-your-own-computer-132). Everything in "What is exposed" there applies.

**Where not to use the hosts.** The class market, the shared factory and the class save host send plain HTTP. Do not use them where strangers share the network (public or guest Wi-Fi, conference and hotel networks), where your rules ask for encrypted traffic, or where a result must be protected from another learner. The save host can stand behind an HTTPS server of yours; the other two cannot yet. The owner decided on 28 December 2026 to keep plain HTTP with a warning before each session, and accepts that risk ([the ways that were compared](SECURITY_REVIEW_MARKET.md#ways-to-protect-the-traffic), #1805). For a class, use a network of its own without strangers.

## 3. Keep learner saves centrally

The class save host keeps each learner's latest portable save on your computer, so a save made in one browser opens in another ([#230](https://github.com/02perstack/under-new-management/issues/230)).

```
UnderNewManagement.exe -- --save-host folder=C:/ClassSaves/acme-march
```

From source: `godot --headless --path . -- --save-host folder=...`.

| Option | Default | Meaning |
|---|---|---|
| `folder` | `user://class_saves` | Where the class's roster and saves are kept. One folder is one class. |
| `port` | 8911 | Port learners connect to |
| `bind` | `*` | Network address to listen on; `127.0.0.1` when a reverse proxy sits in front |
| `hosts` | none | Comma-separated host names learners use, such as `hosts=saves.acme.example` behind a reverse proxy. Requests to any other name are refused; numeric addresses and `localhost` always work. |
| `lang` | `en` | `en` or `es` |

The window (or console) shows the address learners open and your **instructor code**.

**Instructor (class roster).** Open the address, enter the instructor code. Add learner codes (1 to 50 at a time, up to 500 a class) and give one code to each learner. Revoke a code when a learner leaves: it stops working at once, and the learner's save stays in the folder for your records. There are no seats to buy, no licence end dates and no billing; the roster only decides who can reach the class's saves ([#151](https://github.com/02perstack/under-new-management/issues/151), free version).

The host stores codes only, never names. If you need to know which code is whose, keep that list yourself, outside the class folder.

**Learner.**

1. In the game: **Menu → Save → Export portable save…**
2. On the class save host page: enter your learner code, choose the file, **Upload**. The page says "Saved on the class server as revision N" only after the host has stored it.
3. In another browser or on another computer: open the page, enter the code, **Download my save**, then in the game **Menu → Save → Import portable save…**. The game checks the save before it replaces anything.

**When two browsers disagree.** Each upload names the revision it replaces. If another browser uploaded meanwhile, the host refuses and keeps the newer save; the page says so and offers **Replace the class server's save with mine**. Nothing is merged and nothing is replaced without the learner choosing. An upload sent again after a lost reply is stored once.

**What the host refuses:** text that is not a portable save the game can open, saves over 2 MiB, unknown or revoked codes, and anything malformed. A refusal changes nothing.

**Limits.** The game does not talk to the host by itself: the learner exports and uploads. The host keeps the latest save per learner, not a history. A game left running in a hidden browser tab may pause; there is no server-side clock.

## 4. Where learner data lives

| Data | Where | Who can read it |
|---|---|---|
| Browser saves, settings, learner record (random id and the name the learner types) | The learner's browser storage for your site's origin | Anyone using that browser profile |
| Downloaded files (portable saves, learner records, reports) | Wherever the learner saves them | Whoever has the file |
| Class roster: instructor code, learner codes, revoked flags | `roster.save` in the class folder | Anyone who can read the folder |
| Each learner's latest save and its revision | `learner-N.save` in the class folder | Anyone who can read the folder |
| Class market: join codes, decisions, results | The market `folder` | Anyone who can read the folder |
| Instructor cohort (learner records dropped in) | The instructor's game data, `user://cohort/` | The instructor's computer |
| SCORM score and completion | Your learning platform | Per your platform |

A portable save holds the whole business: factory, orders, money, crew and any names typed into it. Treat a class folder like a password list plus personal files.

## 5. Backups and restore

- The host writes each file beside the old one and renames it into place, so a copy never holds half a file. For one consistent copy, close the host, copy the class folder, start it again.
- To restore: close the host, put the copied folder back, start the host with the same `folder`.
- Backups hold the codes and saves: store and delete them with the same care. Deleting a learner's file does not remove copies in backups, downloads, cohorts or your learning platform.
- Try a restore once before you rely on it.

## 6. Keep client organisations apart

Isolation is by process and folder ([#153](https://github.com/02perstack/under-new-management/issues/153)):

- Run **one host process, one folder and one port per class**, and never let two client organisations share a class. Codes from one class are refused by every other class.
- A request reaches exactly one learner's save: the one its code names. Naming another learner, class or organisation in the request changes nothing (tested in `tests/save_host_tests.gd`).
- Give each organisation its own web origin (section 1).
- Keep class folders where only the provider's own account can read them.

### Threat model (draft)

| Threat | Control in the game | What you must do |
|---|---|---|
| Someone on the network reads codes or saves in transit | None: the hosts speak plain HTTP | Use a trusted network, or bind to `127.0.0.1` and put an HTTPS reverse proxy in front |
| A guessed or leaked code | Codes are random (5 bytes for learners, 8 for the instructor); a revoked code is refused like an unknown one | Give codes privately; revoke and replace leaked ones; rate-limit at your proxy |
| A learner reaching another learner's or class's save | The code alone decides; each class is its own folder and process | One class per folder; never reuse a folder |
| A malformed or huge request | Bodies over the limit, non-ASCII bytes, non-JSON and wrong types are refused; nothing is decoded but plain JSON values; no file is served | Keep the game updated |
| Flooding the host | At most 256 connections and a 10 s timeout | Put a proxy with rate limits in front on any shared network |
| The instructor code read from a log | None: both hosts print it to the window, the console and Godot's log (`user://logs/`) | Do not share the log while the class runs; restrict the folder |
| A client's names, orders or notes inside a shared file | None: a portable save or scenario holds whatever was typed into it, and nothing is removed for you | Use made-up names; read a file before sharing it |
| Someone reading the class folder or a backup | None | Restrict file permissions; encrypt backups |
| A stale browser overwriting a newer save | Revision check; nothing merged | None |

Report problems as described in [SECURITY.md](../SECURITY.md).

## 7. Your privacy duties

You are the one holding learner data, not the project. In particular:

- Tell learners what is kept (section 4), where, for how long and who sees it.
- Decide how long to keep class folders and backups, and delete them when the course ends.
- Collect no more than you need: the hosts work with codes only; avoid putting real names or real employer data into saves you collect.
- Whether a save or learner record is personal data where you are, and what notice or consent you need, is for you and your adviser. See [PRIVACY.md](PRIVACY.md).

## Not built

- The game uploading or downloading saves by itself (the learner exports and uploads).
- Accounts, single sign-on or administration across several classes or organisations: each class is its own folder.
- Paid seats and licence end dates: out of scope, nothing is paid (#262).
- A save history, server-side session clock or automatic merging.
- An independent security or privacy review.
