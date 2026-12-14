# Under New Management audio credits

The active Workshop10 mix uses synthesised adaptations of Bach, Petzold and Beethoven and procedural effects. See [score sources and credits](Workshop10/CREDITS.md).

The six original score loops (including the two alternate floor loops shift_b and shift_c) were composed for Under New Management and synthesised by the included render_score.py script. The workshop ambience and sound effects are synthesised by workshop_audio.gd. No third-party recordings or sample libraries are included. To regenerate the score WAV files, run python Audio/render_score.py from the project folder, then allow Godot to reimport them.

## Equipment, vehicle and site sound effects (Audio/SFX)

All 26 files in Audio/SFX are original procedural audio, synthesised deterministically (fixed seeds, Python standard library only) by Audio/render_sfx.py and mixed quietly for a calm management game. No third-party recordings or sample libraries are included. Run python Audio/render_sfx.py from the project folder to regenerate them, then allow Godot to reimport.

- saw.wav, press.wav, weld.wav, grinder.wav, drill.wav, bench.wav, inspect.wav, hum.wav: one work cycle per stage family (cutting, forming, joining, finishing, machining, assembly, inspection, electrical).
- forklift_drive.wav, forklift_reverse.wav, pallet_jack.wav: material-handling vehicles.
- truck_arrive.wav, air_brake.wav, dock_door.wav: dock and yard events.
- crane_hum.wav, crane_clank.wav: overhead crane travel and hook.
- rack_clunk.wav, tape.wav: rack put-away and packing tape strip.
- pick_place.wav, filler.wav, mould_press.wav, clean_air.wav: the electronics, food, moulding and cleanroom floors' own process machines.
- strap_check.wav, washdown.wav, dryer.wav, clearance.wav: each of those floors' tool, heard when a control goes in or a changeover starts.

Original procedural audio, no attribution required. Played through equipment_audio.gd on the Effects bus.
