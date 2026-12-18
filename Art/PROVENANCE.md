# Art provenance

Every picture in the repository has a row here. A test (`harness/tests/test_art_provenance.py`) fails when a shipped image has no entry. "Project licence" means the licence in `LICENSE`. All artwork in this project was made with AI image tools: ChatGPT image generation (OpenAI) and Claude (Anthropic), which also wrote the generator scripts named below. The owner approved AI-made artwork on 16 December 2026 ([#1020](https://github.com/02perstack/under-new-management/issues/1020#issuecomment-7761898192)). Both providers' terms assign their rights in outputs to the user. In some countries AI-generated images may not be protected by copyright, so the project licence grants only the rights the project holds. No picture was copied from another project, a photo or a stock library.

| Path | What it is | Origin | Licence |
|---|---|---|---|
| `Art/Brand/icon.png`, `Art/Brand/icon.ico` | App icon: copper conveyor bend carrying a teal cube | Drawn from shapes and numbers by `harness/art_source/brand.py` (author: the project) | Project licence |
| `Art/Brand/wordmark.png` | Title lettering "Under New Management: A Matter of Process" beside the icon mark | `harness/art_source/brand.py`. Lettering uses the project's two OFL fonts (below) | Project licence; lettering from SIL OFL 1.1 fonts |
| `Art/Brand/workshop-sign.png` | Boot sign rendered in Godot 4.7.2 | `game/ui/shell.gd` WorkshopSign at 640 × 400 with project heading font | Project licence and SIL OFL 1.1 font |
| `Art/Brand/splash.png` | Start-up splash: the wordmark on dark teal | `harness/art_source/brand.py` | Project licence |
| `Art/Catalogue/spread.jpg`, `Art/Catalogue/slip.jpg`, `Art/Catalogue/desk.jpg`, `Art/Catalogue/leather.jpg`, `Art/Catalogue/stain.png`, `Art/Catalogue/curl.png`, `Art/Catalogue/paperclip.png` | Build catalogue: paper spread, order slip, desk, book cloth, coffee ring, page curl, paperclip | Drawn procedurally by `harness/art_source/catalogue.py` (Pillow and NumPy, fixed seed) | Project licence |
| `Art/Menu/backdrop.webp` | Menu background: an isometric factory cutaway in the game's palette | `harness/art_source/brand.py` | Project licence |
| (no file) Title, first-launch and settings backdrop | Miniature workshop scene, drawn at run time (#61). A pipeline-drawn redraw; the AI-generated image from the 13 December trial is not used or shipped | `game/render/daybreak.gd`, from the floor, machine and crew sprites listed below | Project licence |
| `Art/Floor/` (also `Art/Floor/hd/`) | Floor finishes, vehicles, crew, docks and site items | `harness/art_source/render_floor.py` from `floor_models.py` and `people.py` | Project licence |
| `Art/Machines/` (also `Art/Machines/hd/`) | Machine pictures | `harness/art_source/render_sprites.py` from `models.py` | Project licence |
| `Art/Sprites/` | Pre-rendered workshop sprites | `Art/bake_workshop.gd` from the models in `Art/workshop_sprite_source.gd` | Project licence |
| `docs/media/` | Screenshots and animations of this game (source package only), including `docs/media/menu-desktop.png` and `docs/media/menu-mobile.png`, the new menu at 1440x900 and 390x844 | Captured from the running game | Project licence |

To regenerate the brand art, run `python harness/art_source/brand.py` from the project root. It needs Pillow. The outputs are reproducible.

## Catalogue

`Art/Catalogue/*.jpg` and `*.png` (paper spread, order slip, desk, book cloth, coffee ring, page curl, paperclip) are drawn procedurally by `harness/art_source/catalogue.py` (Python, Pillow and NumPy, fixed seed). No outside image is used. Rerun the script to regenerate them.

## Fonts

`Art/Fonts/Baloo2-Variable.ttf` and `Art/Fonts/Nunito-Variable.ttf` are not project art. They are SIL Open Font License 1.1 fonts (Baloo 2 version 1.700, Nunito version 3.602), and `Art/Fonts/STIXGeneral*.ttf` (version 1.0.0) is under the STIX Fonts licence (STIX Fonts Project), all listed in `THIRD_PARTY_NOTICES.md`.

## Retired

`Art/Menu/work-in-motion.png` (old "Work in Motion" wordmark) and `Art/Menu/workshop.webp` (old menu background) were made with an AI image tool whose name and terms were never recorded. They are removed and must not ship.
