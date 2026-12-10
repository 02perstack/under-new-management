extends "res://tests/test_case.gd"
## The sector floors' look and sound, and planner refusals, in the real game (main.tscn), headless.
##
## ACC-1420 #155 the electronics floor has its own props, bench lamps, process sound and static-check tool sound.
## ACC-1421 #157 the food floor: washdown props, filler heads, filling sound and washdown on a changeover clean.
## ACC-1422 #158 the moulding floor: dryer, granulator and resin props, hoppers, press sound and dryer.
## ACC-1423 #159 the cleanroom floor: clean-air props, canopies, clean-air sound and line-clearance wipe.
## ACC-1424 #155 #157 #158 #159 a machine's mat shows whether its controls are in place.
## ACC-1425 #226 an inline refusal in a scenario planner editor sounds the refusal; an accepted entry does not.
## Limitation: headless runs prove what is asked of the screen and speakers, not how it looks or sounds.

const Scenario=preload("res://game/sim/scenario_io.gd")
const SectorArt=preload("res://game/render/sector_art.gd")
const SectorFloor=preload("res://game/sim/environment_pack.gd")
const EquipmentAudio=preload("res://game/audio/equipment_audio.gd")
const SiteEditor=preload("res://game/planner/site_editor.gd")
const PartsEditor=preload("res://game/planner/scenario_parts_editor.gd")

var game

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func run() -> void:
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	if game.shell.is_open(): game.shell.enter_session()
	for name in ["electronics","food","moulding","cleanroom"]: await sector(name)
	await refusals()
	game.queue_free()
	await settle()
	if failures.is_empty():
		print("PASS: sector looks %d checks: ACC-1420 electronics, ACC-1421 food, ACC-1422 moulding, ACC-1423 cleanroom, ACC-1424 control mats, ACC-1425 planner refusals." % checks)
		quit(0)
	else:
		quit(1)

func sector(name: String) -> void:
	var parsed: Dictionary=Scenario.parse(FileAccess.get_file_as_string("res://Training/sector-%s.json" % name))
	check(not parsed.has("error"),name+" loads")
	game.restore_save_data({"current":parsed.model.s,"ghost":null,"opening_shift":{},"guide_progress":{}})
	var model=game.model
	check(SectorArt.environment_of(model)==name and SectorArt.dressing_of(model) is String,name+" floor is recognised")
	var items: Array=SectorArt.placements(model,name)
	var ids: Array=items.map(func(item): return item.id)
	check(SectorArt.props(name).all(func(id): return id in ids and SectorArt.BOXES.has(id)),"%s stands all its own props: %s" % [name,str(ids)])
	for item in items:
		check(not SectorArt.busy_tiles(model).has(item.cell) and SectorArt.against_back_wall(model,item.cell),"%s %s keeps clear of work" % [name,item.id])
	var process: Array=model.s.stations.filter(func(station): return SectorArt.has_topper(model,station))
	check(not process.is_empty() and process.size()<model.s.stations.size(),name+" tops only its process machines")

	var audio=game.equipment_audio
	audio.floor_change(model)
	var cue: String=audio.station_cue(process[0])
	check(cue==EquipmentAudio.SECTOR_STAGE_CUES[name].values()[0] and audio.stream_for(cue)!=null,"%s process machine sounds %s" % [name,cue])

	var before: Dictionary=game.equipment_snapshot()
	process[0].worked=int(process[0].get("worked",0))+1
	audio.last_ms.clear()
	audio.voices.clear()
	check(cue in game.sound_equipment(before),name+" ticks voice the process sound")

	var station: Dictionary=process[0]
	var art: String=JSON.stringify(model.s)
	check(SectorArt.mat_state(model,int(station.kind))=="bare",name+" shows a bare mat before its controls")
	game.queue_redraw()
	await settle()
	check(JSON.stringify(model.s)==art,name+" drawing changes no state")

	var tool_cue: String=EquipmentAudio.SECTOR_TOOL_CUES[name]
	audio.played.erase(tool_cue)
	audio.last_ms.clear()
	audio.voices.clear()
	for entry in SectorFloor.book(model).controls: SectorFloor.put_in_place(model,entry.id)
	await settle()
	check(int(audio.played.get(tool_cue,0))==1,"%s: putting a control in place sounds %s once" % [name,tool_cue])
	check(SectorArt.mat_state(model,int(station.kind))=="ready",name+" lays its mat once the controls are in")
	check(audio.floor_change(model)=="",name+" an unchanged floor is quiet")
	station.control_until=int(model.s.minute)+10
	check(audio.floor_change(model)==tool_cue,name+" a changeover start sounds the tool")
	model.s=model.s.duplicate(true)
	check(audio.floor_change(model)=="",name+" loading a floor is quiet")

func refusals() -> void:
	var input:=TextEdit.new()
	input.text=Scenario.template()
	game.add_child(input)
	var editor=SiteEditor.new()
	game.add_child(editor)
	editor.setup(input)
	await settle()
	await heard(func(): editor.type_tile_length("3 m"),[],"an accepted tile length is quiet")
	await heard(func(): editor.type_tile_length("banana"),["refuse"],"a refused tile length")
	await heard(func(): editor.set_floor_size("x","y"),["refuse"],"a refused floor size")
	input.text="{"
	await heard(func(): editor.read_draft(),["refuse"],"broken scenario text")
	await heard(func(): PartsEditor.open(editor,{},null),["refuse"],"an editor that will not open")
	game.blueprint_panel.open_blueprints()
	game.blueprint_panel.blueprint_name.text=""
	await heard(func(): game.blueprint_panel.capture(),["refuse"],"a blueprint with no name")
	game.blueprint_panel.hide()
	editor.queue_free()
	input.queue_free()
	await settle()

func heard(action: Callable, expected: Array, label: String) -> void:
	OS.delay_msec(220)
	await settle()
	game.workshop_audio.interface_log.clear()
	action.call()
	check(game.workshop_audio.interface_log==expected,"%s: heard %s" % [label,str(game.workshop_audio.interface_log)])
