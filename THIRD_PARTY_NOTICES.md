# Third-party notices

Under New Management: A Matter of Process (formerly Work in Motion) bundles the following third-party material. Full licence texts are in the files named below and ship with every package.

## Godot Engine 4.7.2
- Licence: MIT. Text in [GODOT-LICENSE.txt](licenses/GODOT-LICENSE.txt); component copyrights and licences in [GODOT-COPYRIGHT.txt](licenses/GODOT-COPYRIGHT.txt).
- The Windows and Web builds include the Godot runtime (export templates), so these files must stay with any package.

## Fonts (Art/Fonts)
| Font | Used for | Licence | Licence file |
|---|---|---|---|
| Baloo 2 (variable), `Art/Fonts/Baloo2-Variable.ttf` | Headings | SIL Open Font License 1.1 | [Baloo2-OFL.txt](Art/Fonts/Baloo2-OFL.txt) |
| Nunito (variable), `Art/Fonts/Nunito-Variable.ttf` | Body text | SIL Open Font License 1.1 | [Nunito-OFL.txt](Art/Fonts/Nunito-OFL.txt) |
| STIX General, Bold and Italic, `Art/Fonts/STIXGeneral.ttf`, `Art/Fonts/STIXGeneralBol.ttf`, `Art/Fonts/STIXGeneralItalic.ttf` | Catalogue print type | STIX Font License (OFL-based) | [STIX-OFL.txt](Art/Fonts/STIX-OFL.txt) |

Both were taken from the google/fonts repository (per `Art/README.md`). Keep the licence files beside the fonts.

## Original and generated assets
- **Workshop score** (`Audio/Workshop10/`): newly synthesised adaptations of public-domain Bach BWV 846 (1866), Petzold BWV Anh. 114 (1725 notebook) and Beethoven Symphony No. 9 (1826), plus procedural effects. See `Audio/Workshop10/CREDITS.md`.
- **Legacy score and equipment** (`Audio/`): six score loops are original, rendered by `Audio/render_score.py`; the 26 equipment, vehicle and site effects in `Audio/SFX` are synthesised by `Audio/render_sfx.py`; ambience and interface sounds are synthesised in `workshop_audio.gd`. No third-party recordings or sample libraries (`Audio/CREDITS.md`).
- **Sprites and machine art** (`Art/Sprites`, `Art/Machines`, `Art/Floor`): pre-rendered from the project's own models (`Art/workshop_sprite_source.gd`), including the SVG sprites. No third-party art found.
- **Brand and menu art** (`Art/Brand/`, `Art/Menu/`): the icon, wordmark, splash and menu backdrop are drawn by `harness/art_source/brand.py` from shapes and numbers. The lettering uses the two fonts above. Some artwork was made with AI image tools and then adapted in code. No third-party picture was used. Each file's origin is in [Art/PROVENANCE.md](Art/PROVENANCE.md).
- **Catalogue art** (`Art/Catalogue/spread.jpg`, `Art/Catalogue/slip.jpg`, `Art/Catalogue/desk.jpg`, `Art/Catalogue/leather.jpg`, `Art/Catalogue/stain.png`, `Art/Catalogue/curl.png`, `Art/Catalogue/paperclip.png`): painted by `harness/art_source/catalogue.py` from noise and shapes. The STIX fonts were copied from the matplotlib package's font folder, which redistributes them under the STIX Font License.
- **Screenshots and animations** (`docs/media/`): captures of this game, in the source package only.
- **Web loading screen** (Web build): the Godot Engine logo, copyright 2017 Andrea Calabró, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/), as exported by the engine; the page icon is the project's own `Art/Brand/icon.png`. See `misc/logo` in [GODOT-COPYRIGHT.txt](licenses/GODOT-COPYRIGHT.txt).

## Cannot confirm
- **Font source revisions.** The exact upstream commit of each font is not recorded.
- **Other files.** This list comes from listing the Art and Audio folders. `harness/release.py` fails a package holding a font, picture or sound outside the paths named above; it cannot tell where a file in those folders came from. Nobody has run a full provenance audit of every file in the repository, so nothing here is a legal opinion.
