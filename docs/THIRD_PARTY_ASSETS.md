# Third-party asset inventory

**For anyone who wants to reuse or redistribute the game.** Where each font, picture and sound came from, and under what licence.

This inventory lists every font, picture and sound tracked in the repository, with its licence and source. [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md) and [Art/PROVENANCE.md](../Art/PROVENANCE.md) hold the notices players see; this file is the file-by-file map that `harness/tests/test_third_party_assets.py` checks.

Rules for this file:

- Each row is a path, a folder (ending in `/`) or a glob. The test fails when a tracked font, picture or sound matches no row, when a row matches no file, or when a row has an empty licence or source.
- Where the licence, upstream source or revision is not on `main`, the cell says **to be confirmed**. Nothing here is a legal opinion.
- The rows are group-level. Per-file origin is recorded only where the generator or credits file names it.

## Tracked assets

| Path | Kind | Licence | Source | Open items |
|---|---|---|---|---|
| `Art/Fonts/Baloo2-Variable.ttf` | font | SIL OFL 1.1, text in `Art/Fonts/Baloo2-OFL.txt` (copyright 2019 The Baloo 2 Project Authors) | google/fonts repository, per `Art/README.md`; version 1.700 | Upstream commit not recorded |
| `Art/Fonts/Nunito-Variable.ttf` | font | SIL OFL 1.1, text in `Art/Fonts/Nunito-OFL.txt` (copyright 2014 The Nunito Project Authors) | google/fonts repository, per `Art/README.md`; version 3.602 | Upstream commit not recorded |
| `Art/Fonts/STIXGeneral*.ttf` | font | STIX Font License, text in `Art/Fonts/STIX-OFL.txt` | Copied from the matplotlib package font folder; converted from OTF to TTF, as stated in `Art/Fonts/STIX-OFL.txt` | Version 1.0.0 (from the font files) |
| `Art/Fonts/WorkshopSigns.ttf` | font | STIX Font License, text in `Art/Fonts/STIX-OFL.txt` | 18 signs cut out of `Art/Fonts/STIXGeneral.ttf` by `harness/art_source/signs_font.py`, under another name | None |
| `Art/Brand/` | picture | Project licence (`LICENSE`). Lettering uses the two OFL fonts above; `workshop-sign.png` uses the heading font | `harness/art_source/brand.py`; `workshop-sign.png` rendered in Godot 4.7.2 by `game/ui/shell.gd` | AI-made (ChatGPT and Claude); approved by the owner on 16 Dec 2026 (#1020) |
| `Art/Menu/backdrop.webp` | picture | Project licence (per `Art/PROVENANCE.md`) | `harness/art_source/brand.py` | AI-made (ChatGPT and Claude); approved by the owner on 16 Dec 2026 (#1020) |
| `Art/Catalogue/` | picture | Project licence | `harness/art_source/catalogue.py` (Pillow, NumPy, fixed seed) | None |
| `Art/Floor/` | picture (SVG) | Project licence | `harness/art_source/render_floor.py` from `floor_models.py` and `people.py` | None |
| `Art/Machines/` | picture (SVG) | Project licence | `harness/art_source/render_sprites.py` from `models.py` | None |
| `Art/Foundry/` | 3D model (GLB) and picture (PNG) | Project licence | Scripts in `Art/Foundry/source/`, written with AI assistance | None |
| `Art/Real/` | picture (WebP) | Project licence; made with CC0 source material (next column) | Rendered in Blender by `harness/art_source/render_real.py`, `render_real_walls.py`, `render_real_people.py` and `real_ground.py`. Machines, storage, vehicles, dock doors, room furniture, walls, batches and van are modelled in those scripts, written with AI assistance. From Poly Haven (CC0): light picture "Autoshop 01", surfaces "Concrete Floor Worn 001" and "Asphalt 02". From MakeHuman (CC0, stated in each clothing and hair file): body, skins, hair, suits and shoes | None |
| `Art/Sprites/` | picture (PNG) | Project licence | `Art/bake_workshop.gd` from `Art/workshop_sprite_source.gd`, Godot 4.7.2 | None |
| `docs/media/` | picture (PNG, GIF, JPEG) | Project licence | Captured from this game; source package only | None |
| `Audio/*.wav` | sound | Project licence (`Audio/CREDITS.md`) | `Audio/render_score.py`, original score loops (menu, pressure, results, shift, shift_b, shift_c) | None |
| `Audio/SFX/` | sound | Project licence (`Audio/CREDITS.md`: original procedural audio) | `Audio/render_sfx.py` | None |
| `Audio/Workshop10/` | sound | Underlying scores are public-domain works named in `Audio/Workshop10/CREDITS.md`; the synthesised output is under the project licence | `Audio/Workshop10/render.py` (NumPy, SciPy); newly synthesised, no sampled recordings | Public-domain status is the credits file's claim, not checked here |

## Outside the tracked files

| Item | Kind | Licence | Source | Open items |
|---|---|---|---|---|
| Godot Engine logo on the Web loading screen | picture (exported by the engine) | CC BY 4.0, copyright 2017 Andrea Calabró, per `licenses/GODOT-COPYRIGHT.txt` (`misc/logo`) | Godot export templates; not a file in this repository | None |
| Godot Engine 4.7.2 runtime | software, not an asset | MIT, `licenses/GODOT-LICENSE.txt` | Godot Engine | None |

## AI artwork decision

**Criterion 2 (AI artwork licence): decided.** All artwork in the project was made with AI image tools (ChatGPT image generation and Claude). The owner approved using it on 16 December 2026 ([#1020 comment](https://github.com/02perstack/under-new-management/issues/1020#issuecomment-7761898192)). Caveat: in some countries AI-generated images may not be protected by copyright, so the MIT licence grants only the rights the project holds. The retired files (`Art/Menu/work-in-motion.png`, `Art/Menu/workshop.webp`), whose tool and terms were never recorded, are removed and must not ship.
