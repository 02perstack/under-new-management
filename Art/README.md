# Workshop sprite source

The running game uses pre-rendered, transparent sprites. The source models, palette, lighting and orthographic camera are in workshop_sprite_source.gd. Regenerate from the project root in a graphical Godot session with `godot --path . --script res://Art/bake_workshop.gd`. Reimport the resulting PNGs in Godot before export. Crew use separate idle, walking, carrying and bench-work poses. Reduced motion holds the pose during travel and retains visible work and cargo states.

## Brand and menu artwork

The app icon, wordmark, splash and menu backdrop are drawn by `harness/art_source/brand.py` (run it from the project root; needs Pillow) and written to `Art/Brand` and `Art/Menu/backdrop.webp`. Origin and licence of every picture: [PROVENANCE.md](PROVENANCE.md).

The backdrop the first launch, title and settings show is not a picture file: `game/render/daybreak.gd` draws the miniature workshop when the game starts, from the sprites in `Art/Floor`, `Art/Machines` and `Art/Sprites`. Edit that script to change the scene.

## Interface fonts

- [Baloo 2](Fonts/Baloo2-Variable.ttf) (headings) and [Nunito](Fonts/Nunito-Variable.ttf) (body) are variable fonts from the google/fonts repository, licensed under the SIL Open Font License 1.1 ([Baloo 2 licence](Fonts/Baloo2-OFL.txt), [Nunito licence](Fonts/Nunito-OFL.txt)). `ui_theme.gd` loads them at weights 700/800 with Godot's default font as a glyph fallback; exports include the licence files.
