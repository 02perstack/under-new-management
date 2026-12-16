# Third-party asset inventory

This inventory lists every font, picture and sound tracked in the repository, with its licence and source. [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md) and [Art/PROVENANCE.md](../Art/PROVENANCE.md) hold the notices players see; this file is the file-by-file map that `harness/tests/test_third_party_assets.py` checks.

Rules for this file:

- Each row is a path, a folder (ending in `/`) or a glob. The test fails when a tracked font, picture or sound matches no row, when a row matches no file, or when a row has an empty licence or source.
- Where the licence, upstream source or revision is not on `main`, the cell says **to be confirmed**. Nothing here is a legal opinion.
- The rows are group-level. Per-file origin is recorded only where the generator or credits file names it.

## Tracked assets

| Path | Kind | Licence | Source | Open items |
|---|---|---|---|---|
| `Art/Fonts/Baloo2-Variable.ttf` | font | SIL OFL 1.1, text in `Art/Fonts/Baloo2-OFL.txt` (copyright 2019 The Baloo 2 Project Authors) | google/fonts repository, per `Art/README.md` | Upstream commit to be confirmed |
| `Art/Fonts/Nunito-Variable.ttf` | font | SIL OFL 1.1, text in `Art/Fonts/Nunito-OFL.txt` (copyright 2014 The Nunito Project Authors) | google/fonts repository, per `Art/README.md` | Upstream commit to be confirmed |
| `Art/Fonts/STIXGeneral*.ttf` | font | STIX Font License, text in `Art/Fonts/STIX-OFL.txt` | Copied from the matplotlib package font folder; converted from OTF to TTF, as stated in `Art/Fonts/STIX-OFL.txt` | Upstream STIX version to be confirmed |
| `Art/Brand/` | picture | Project licence (`LICENSE`). Lettering uses the two OFL fonts above; `workshop-sign.png` uses the heading font | `harness/art_source/brand.py`; `workshop-sign.png` rendered in Godot 4.7.2 by `game/ui/shell.gd` | Criterion 2: THIRD_PARTY_NOTICES says some brand artwork was made with AI image tools; which files is to be confirmed |
| `Art/Menu/backdrop.webp` | picture | Project licence (per `Art/PROVENANCE.md`) | `harness/art_source/brand.py` | Criterion 2: THIRD_PARTY_NOTICES says some menu artwork was made with AI image tools; to be confirmed |
| `Art/Catalogue/` | picture | Project licence | `harness/art_source/catalogue.py` (Pillow, NumPy, fixed seed) | None |
| `Art/Floor/` | picture (SVG) | Project licence | `harness/art_source/render_floor.py` from `floor_models.py` and `people.py` | None |
| `Art/Machines/` | picture (SVG) | Project licence | `harness/art_source/render_sprites.py` from `models.py` | None |
| `Art/Sprites/` | picture (PNG) | Project licence | `Art/bake_workshop.gd` from `Art/workshop_sprite_source.gd`, Godot 4.7.2 | None |
| `docs/media/` | picture (PNG, GIF) | Project licence | Captured from this game; source package only | None |
| `Audio/*.wav` | sound | Project licence (`Audio/CREDITS.md`) | `Audio/render_score.py`, original score loops (menu, pressure, results, shift, shift_b, shift_c) | None |
| `Audio/SFX/` | sound | Project licence (`Audio/CREDITS.md`: original procedural audio) | `Audio/render_sfx.py` | None |
| `Audio/Workshop10/` | sound | Underlying scores are public-domain works named in `Audio/Workshop10/CREDITS.md`; licence of the synthesised output is to be confirmed | `Audio/Workshop10/render.py` (NumPy, SciPy); newly synthesised, no sampled recordings | Public-domain status is the credits file's claim, not checked here; output licence to be confirmed |

## Outside the tracked files

| Item | Kind | Licence | Source | Open items |
|---|---|---|---|---|
| Godot Engine logo on the Web loading screen | picture (exported by the engine) | CC BY 4.0, copyright 2017 Andrea Calabró, per `licenses/GODOT-COPYRIGHT.txt` (`misc/logo`) | Godot export templates; not a file in this repository | None |
| Godot Engine 4.7.2 runtime | software, not an asset | MIT, `licenses/GODOT-LICENSE.txt` | Godot Engine | None |

## Decision still open

**Criterion 2 (AI artwork licence): open. The owner has not decided it.** The affected pieces are the brand and menu artwork that THIRD_PARTY_NOTICES.md says was made with AI image tools and then adapted in code. The retired AI-made files (`Art/Menu/work-in-motion.png`, `Art/Menu/workshop.webp`) are removed and must not ship. Records of the owner's decision belong in `docs/V1_RELEASE_CHECKLIST.md`.
