# Machine placement and catalogue: review

Checked against the `feature/build-mode` code and screenshots from a new game. Not tried by hand with a mouse.

## 1. How it works today, top to bottom

| Step | What happens | Verdict |
|---|---|---|
| Enter Build | 8 machine-type buttons, Blueprints, Catalogue, Draw room | Two ways in that disagree (problem A) |
| Pick a type | A shelf of 10 catalogue models opens over the floor | Covers where you place (problem B, caused by my change) |
| Open catalogue | Full screen: 13 tabs, search, filters, cards, detail panel, compare | Good content, but the floor disappears |
| Aim | Tinted tiles, "Access" marker, long text line | You never see the machine (problem C) |
| Rules checked | Floor free, no person or work there, away from receiving and dispatch, work position reachable, cash, install route | Strong. Better than most games |
| Place | Sound and cost pop; Shift places more | Good |
| Select | Click, then Move or Dismantle in a side panel | Hidden; no drag to move |
| Move | $100, station must be idle | Discourages experimenting |
| Dismantle | 40% back (nothing if broken), with a preview first | Preview is good |
| Undo / copy | Undo and redo (floor unchanged, no time passed), Ctrl+C / Ctrl+V, blueprints | Good, but invisible |

### Problems, worst first

- **A. Two price lists.** The "Cutting $1,800" button places a generic machine. The catalogue sells cutting machines from $250 to $6,500. A player cannot tell what the generic one is.
- **B. The shelf hides the floor.** In the screenshot the preview was completely underneath it.
- **C. The preview is coloured tiles.** Rooms and storage show ghost art; machines do not.
- **D. Likely bug, from reading the code:** the "Access" marker is drawn one tile from the machine's corner, so for machines larger than one tile it can sit on the wrong tile (`floor_painter.gd`, lines 615-623). The rules use the correct tile.
- **E. Unreadable feedback.** The same sentence shows in two bars, both cut off before the useful part ("Install rou...").
- **F. Old message stays.** After cancelling, "Choose free floor tiles..." remained at the bottom.
- **G. No flow.** Nothing shows where work comes from or goes next while you place.

## 2. The catalogue

**Keep:** stage tabs, search, "Fits my floor" and "Affordable", the fact panel, compare.

**Fix:**
- It covers the whole screen, so you cannot judge space.
- Card descriptions are cut off ("Fast square cuts...").
- Cards lack the figures you compare on: cycle time and load limit. You must click each one.
- Pictures repeat: band saw and cold saw look the same; so do the three flat cutters and the tube laser.
- No recent or favourite machines.
- No answer to "what will this change for me?"
- Small wording: "1 batches out".

## 3. How others do it

| Game | What they do | Lesson for us | Basis |
|---|---|---|---|
| Factorio | Transparent ghost, R rotates, Q picks the thing under the cursor, undo covers building | Show the real ghost; add a pick key | Search |
| Two Point Campus | Room panel shows each item's effect as you place it; room templates to reuse | Show the effect while placing | Search |
| Planet Coaster 2 | Criticised for build menus that fill the screen, and no recent list | Keep the floor visible; add recents | Search (player and review comments) |
| The Sims | Catalogue stays at the bottom, house stays visible, hover to preview | Same | My knowledge |
| Satisfactory | Hologram with input and output arrows | Draw in and out arrows | My knowledge |
| RimWorld | Reinstall moves a building without rebuying it | Cheap or free moves | My knowledge |
| Prison Architect | Planning mode sketches before paying | Plan mode | My knowledge |

## 4. How we should do it

**One drawer, floor always visible.**

```
+-----------------------------------------------------------+
|                      factory floor                  [card]|
|             ghost machine  ->  flow arrows          stats |
|                                                     effect|
+-----------------------------------------------------------+
| Cutting Assembly Inspect Forming ...   [search] [recent]  |
| [pic $] [pic $] [pic $] [pic $] [pic $] ...        [ ^ ]  |
+-----------------------------------------------------------+
```

1. **One catalogue, not two.** The bottom drawer replaces the eight price buttons; arrow up expands it for browsing and compare.
2. **Cards you can compare:** picture, name, size, price, cycle time, load limit. Hover shows the rest beside the floor.
3. **Drag from the drawer onto the floor**, or click to pick up and click to drop.
4. **Real ghost** with the machine art, correct work position, and in and out arrows.
5. **One short verdict at the cursor:** green "Walk 6 tiles" or red "Blocks the work position".
6. **Drag a placed machine to move it.** A small toolbar above it: move, rotate, copy, sell.
7. **Free moves and full refunds until the shift starts.** After that, moving costs money and time, which keeps the lesson.
8. **Pick key and recents** for repeating a machine.
9. **Plan mode** later: lay out, compare against today, then commit.

## 5. Order of work

| Step | Contents | Size |
|---|---|---|
| 1. Fix what is wrong | Shelf covering floor, access marker, double and stale messages | Small |
| 2. See what you place | Ghost art, arrows, short verdict at the cursor | Medium |
| 3. One drawer | Replace the two pickers, better cards, recents | Large |
| 4. Handle it directly | Drag to move, toolbar, free moves before the shift | Medium |
| 5. Pictures | A distinct look for each machine | Large (art) |

Step 7 of section 4 changes the game's money rules, so it is your decision.

## Sources

- [Factorio controls](https://wiki.factorio.com/Controls)
- [Factorio blueprints](https://stable.wiki.factorio.com/Blueprint)
- [Two Point Campus room prestige](https://diamondlobby.com/two-point-campus/how-to-increase-room-prestige/)
- [Planet Coaster 2 UI feedback](https://forums.frontier.co.uk/threads/feedback-after-a-few-days-the-ui-lack-of-rides-and-so-much-more-to-say.629756)
