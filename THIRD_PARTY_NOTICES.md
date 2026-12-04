# Third-party notices

Work in Motion bundles the following third-party material. Full licence texts are in the files named below and ship with every package.

## Godot Engine 4.7.2
- Licence: MIT. Text in [GODOT-LICENSE.txt](licenses/GODOT-LICENSE.txt); component copyrights and licences in [GODOT-COPYRIGHT.txt](licenses/GODOT-COPYRIGHT.txt).
- The Windows and Web builds include the Godot runtime (export templates), so these files must stay with any package.

## Fonts (Art/Fonts)
| Font | Used for | Licence | Licence file |
|---|---|---|---|
| Baloo 2 (variable) | Headings | SIL Open Font License 1.1 | [Baloo2-OFL.txt](Art/Fonts/Baloo2-OFL.txt) |
| Nunito (variable) | Body text | SIL Open Font License 1.1 | [Nunito-OFL.txt](Art/Fonts/Nunito-OFL.txt) |

Both were taken from the google/fonts repository (per `Art/README.md`). Keep the licence files beside the fonts.

## Original and generated assets
- **Audio** (`Audio/`): four score loops are original, rendered by `Audio/render_score.py`. Ambience and sound effects are synthesised in `workshop_audio.gd`. No third-party recordings or sample libraries (`Audio/CREDITS.md`).
- **Sprites and machine art** (`Art/Sprites`, `Art/Machines`, `Art/Floor`): pre-rendered from the project's own models (`Art/workshop_sprite_source.gd`), including the SVG sprites. No third-party art found.
- **Menu artwork** (`Art/Menu/work-in-motion.png`, `workshop.webp`): generated with an AI image tool from the project's own written brief (`Art/README.md`).

## Cannot confirm
- **Menu artwork licensing.** The AI image tool's terms and any rights position on generated images have not been checked or recorded. Confirm before any public release.
- **Font source revisions.** The exact upstream commit of each font is not recorded.
- **Other files.** This list comes from listing `Art/` and `Audio/` only. Nobody has run a full provenance audit of every file in the repository, so nothing here is a legal opinion.
