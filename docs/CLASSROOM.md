# Classroom delivery

Two things an instructor can run. Neither has been tried on a real learning platform or in a real classroom.

## A case in a learning platform (SCORM 1.2, #145)

Export the web build, then wrap one case around it:

```
godot --headless --path . --export-release Web <web folder>/index.html
python -m harness.scorm Training/rush-order.json --web <web folder> --out rush-order-scorm.zip
```

Upload the zip as a SCORM 1.2 package. The platform receives:

- **Score:** the percentage of the case's orders delivered on time, 0 to 100. It is the game result, not an assessed score.
- **Pass or fail:** against the platform's mastery score, or else the case's own pass mark from `game/data/pass_marks.json` (draft, see [PASS_MARKS.md](PASS_MARKS.md); `--pass-mark` replaces it). A case whose passive run already ships every order on time has no mark: it reports "completed" with its score, never pass or fail.
- **Completion:** when the shift ends. A learner who leaves earlier stays "incomplete".

Rules to know:

- The best score of a platform attempt stands, so replaying a passed case cannot fail it.
- Only the packaged case reports. Other games started inside the package send nothing.
- Opening the package again starts the case from its beginning.
- The score is computed in the learner's browser, so a determined learner can forge it. Do not use it alone for a high-stakes grade.
- Fuller evidence stays in the learner record export in the game.

Open the package once on your platform before giving it to learners.

## A class market on your own computer (#132)

```
UnderNewManagement.exe -- --market-host teams=6 rivals=2
```

From source: `godot --path . -- --market-host teams=6 rivals=2` (add `--headless` for no window). Starting takes some seconds.

| Option | Default | Meaning |
|---|---|---|
| `teams` | 2 | Firms run by students |
| `rivals` | 0 | Firms run by the computer. Teams and rivals together: 2 to 30 |
| `seed` | 0 | Class seed for demand swings and late suppliers; 0 for none |
| `shifts` | 65 | Shifts in a round (65 is a quarter) |
| `port` | 8910 | Port students connect to |
| `folder` | `user://market_session` | Where the session is saved |
| `lang` | `en` | `en` or `es` |
| `bind` | `*` | Network address to listen on; `127.0.0.1` for this computer only |

The window shows the address students open, and your instructor code. Join as instructor with that code to see one join code per firm and role, and to run each round. Windows may ask to allow the app on your network: allow private networks only.

- **Roles:** Sales sets price and customer markets; Operations buys the fixture and machine upgrade; Purchasing picks the supplier. Several students may share a code.
- **A team that sends nothing** keeps its last price, markets and supplier.
- **Rounds** run when you press the button. A 30-firm quarter takes about 6 minutes, and pages answer slowly meanwhile.
- **Saving:** every accepted decision and every finished round. Start again with the same `folder` to continue; the saved teams, rivals, seed and round length are kept. A host stopped mid-round reopens at the last finished round. Use a new folder for a new class.

### What is exposed

The host is off unless you start it, and stops when you close it.

- Anyone who can reach your computer on that port can open the join page.
- Traffic is **plain HTTP**. Someone watching the network can read join codes, including yours, and act with them. Use a network you trust, never public Wi-Fi, and do not forward the port to the internet.
- A code is the only authority. There are no accounts, and no student names are collected or stored.
- Someone on the network can slow or block the host by flooding it.
- Requests are limited to 8 KB, two addresses and plain JSON; no objects are decoded from the network. No file on your computer is served.
- The session folder holds the codes. Treat it like a password list.
