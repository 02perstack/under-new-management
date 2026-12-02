# Release notes: builds 7–9 (candidate-build9)

Source tag `candidate-build9` (commit `dc0b8e0`), version label `build9-dev`. This is a **development candidate**, not a finished v1 release. Statements below come from the execution checkpoint; "verified" means a recorded harness run, not a human playtest.

## Build 7
- Each machine is charged its own price.
- Card text no longer clips.
- Real-scale machine art (80 SVG sprites) is in the game.

## Build 8
- **Art:** 132 more real-scale sprites: forklifts, pallet jacks, trucks, dock doors, racking, shelving, pick/pack, room furniture and an overhead crane (art and catalogue only).
- **Economy:** machines priced $150–$23,750, with a carrying cost on owned machines. Save format 3 with migration of older saves. Five new stages (sheet-metal enclosures, machined pump parts, control-panel build). Vehicle and room effects in the simulation. A 50-person mature workshop template.
- **Accessibility:** crew markers and the catalogue use text and shape cues as well as colour, support large text and keyboard use. First Spanish localisation.

## Build 9
- **Placement:** you can place, move and dismantle all 55 non-machine items (storage, fleet, packing, rooms, docks, crane), with simulation effects, saves and undo.
- **Spanish:** localised HUD strings; numbers and money follow the language (e.g. `12.000 $`). Catalogue and placement prices use the same format.
- **Interface:** the Orders overdue badge can't be clipped; tooltip, text-scaling, fatigue-badge, preflight-fit and Q/E/W/zoom behaviour have automated proofs.
- **Saves and data:** stricter save checks (`process_minutes`, `name`), more corruption cases, older saves (r67, build 4) tested through migration. An authored policy delivers every order in all 36 Training scenarios.

## What was checked
- Full harness run on `main`: 98 suites passed, source unchanged.
- Exported build checked by the harness for integrity and startup; Web build looked at in the built-in browser at 1280×800 (mouse only).
- Independent re-review of 220 build 8 closures: 144 verified, 76 partial.

## Not checked
See [KNOWN_LIMITATIONS.md](../KNOWN_LIMITATIONS.md): no screen-reader run, native-speaker review, real-device or touch testing, or 50-worker Web performance measurement.
