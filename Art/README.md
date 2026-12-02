# Workshop sprite source

The running game uses pre-rendered, transparent sprites. The source models, palette, lighting and orthographic camera are in workshop_sprite_source.gd. Regenerate from the project root in a graphical Godot session with `godot --path . --script res://Art/bake_workshop.gd`. Reimport the resulting PNGs in Godot before export. Crew use separate idle, walking, carrying and bench-work poses. Reduced motion holds the pose during travel and retains visible work and cargo states.

## Menu artwork

- [Work in Motion wordmark](Menu/work-in-motion.png) was generated with the built-in image tool. The brief called for the exact two-line title in matte ivory beside two copper conveyor bends around a teal cube on transparent alpha.
- [Workshop background](Menu/workshop.webp) was generated with the built-in image tool. The brief called for a warm stylised 3D metal and electrical workshop cutaway at right, with a dark teal left side for the menu and no lettering.

## Interface fonts

- [Baloo 2](Fonts/Baloo2-Variable.ttf) (headings) and [Nunito](Fonts/Nunito-Variable.ttf) (body) are variable fonts from the google/fonts repository, licensed under the SIL Open Font License 1.1 ([Baloo 2 licence](Fonts/Baloo2-OFL.txt), [Nunito licence](Fonts/Nunito-OFL.txt)). `ui_theme.gd` loads them at weights 700/800 with Godot's default font as a glyph fallback; exports include the licence files.
