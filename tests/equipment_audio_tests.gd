extends "res://tests/test_case.gd"
## Equipment audio: every catalogue stage, vehicle and site event maps to an importable SFX
## stream; a burst of 200 events respects cooldowns and the voice limit; all voices use the Effects bus;
## the SFX folder stays within its size budget.

const EquipmentAudio=preload("res://game/audio/equipment_audio.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const WorkshopAudio=preload("res://game/audio/workshop_audio.gd")
const BUDGET_BYTES=1500000

func run() -> void:
	var stream_ok={}
	for cue in EquipmentAudio.all_cues():
		var stream=load(EquipmentAudio.stream_path(cue))
		check(stream is AudioStreamWAV,"cue %s has an importable stream" % cue)
		if stream is AudioStreamWAV:
			check(stream.mix_rate==22050 and not stream.stereo and stream.get_length()>0.2 and stream.get_length()<2.5,"cue %s is short 22.05 kHz mono" % cue)
			stream_ok[cue]=true
	var data=Catalogue.data()
	for stage in data.stages:
		var cue=EquipmentAudio.cue_for_stage(int(stage.id))
		check(stream_ok.has(cue),"stage %s maps to a stream" % stage.name)
		check(EquipmentAudio.cue_for_station({"kind":int(stage.id)})==cue,"station kind %d maps" % int(stage.id))
	for machine in data.machines:
		check(stream_ok.has(EquipmentAudio.cue_for_catalogue_id(machine.id)),"machine %s maps" % machine.id)
	for group in ["handling","storage","packing"]:
		for entry in data[group]:
			var cue=EquipmentAudio.cue_for_catalogue_id(entry.id)
			check(cue=="" or stream_ok.has(cue),"%s maps to a stream or deliberately nothing" % entry.id)
	for id in ["h01","h03","h07","s00","p00","p06"]:
		check(EquipmentAudio.cue_for_catalogue_id(id)!="","%s has a cue" % id)
	for name in EquipmentAudio.VEHICLE_EVENTS:
		check(stream_ok.has(EquipmentAudio.cue_for_vehicle(name)) and stream_ok.has(EquipmentAudio.cue_for_vehicle({"state":name})),"vehicle event %s maps" % name)
	for name in EquipmentAudio.SITE_EVENTS:
		check(stream_ok.has(EquipmentAudio.cue_for_site(name)) and stream_ok.has(EquipmentAudio.cue_for_site({"event":name})),"site event %s maps" % name)
	check(EquipmentAudio.cue_for_vehicle("nonsense")=="" and EquipmentAudio.cue_for_site({})=="","unknown events are silent")
	for cue in EquipmentAudio.all_cues():
		var found=EquipmentAudio.STAGE_CUES.has(cue) or EquipmentAudio.VEHICLE_EVENTS.values().has(cue) or EquipmentAudio.SITE_EVENTS.values().has(cue) \
			or EquipmentAudio.SECTOR_TOOL_CUES.values().has(cue) or EquipmentAudio.SECTOR_STAGE_CUES.values().any(func(stages): return stages.values().has(cue))
		check(found,"cue %s is reachable" % cue)
	burst()
	await bus_routing()
	await gameplay_feed()
	check(EquipmentAudio.BUS in WorkshopAudio.CHANNELS,"Effects is a workshop audio bus")
	size_budget()
	if failures.is_empty():
		print("PASS: equipment audio maps every stage, vehicle and site event to an importable stream, holds cooldowns and the voice limit under 200 events, uses the Effects bus and stays under budget; gameplay ticks voice station cycles, vehicle moves and truck/site events within the limiter, silent headless and muted by the Effects setting.")
	quit(1 if not failures.is_empty() else 0)

func burst() -> void:
	var audio=EquipmentAudio.new()
	audio.clock_ms=1000
	var rng=RandomNumberGenerator.new()
	rng.seed=7
	var accepted: Array=[]
	var peak_voices=0
	for i in 200:
		audio.clock_ms+=rng.randi_range(0,12)  # 200 events inside about a second
		var roll=i%4
		var cue=""
		match roll:
			0: cue=EquipmentAudio.cue_for_stage(rng.randi_range(0,7)); audio.on_station_cycle({"kind":EquipmentAudio.STAGE_CUES.find(cue)})
			1: cue="forklift_drive"; audio.on_vehicle("drive")
			2: cue="rack_clunk"; audio.on_site("put_away")
			3: cue="saw"; audio.on_station_cycle({"kind":0})
		var total=0
		for count in audio.played.values(): total+=int(count)
		accepted.append(total)
		peak_voices=maxi(peak_voices,audio.voices.size())
		for player in audio.players: check(player.bus==EquipmentAudio.BUS,"player routed to Effects")
	check(peak_voices<=EquipmentAudio.MAX_VOICES,"voice limit holds (peak %d)" % peak_voices)
	var total_played=accepted[-1]
	check(total_played<=24,"burst of 200 plays only %d" % total_played)
	check(total_played>=2,"burst still plays something")
	for cue in audio.played:
		var window=maxf(1.0,float(audio.clock_ms-1000))
		var limit=int(window/float(EquipmentAudio.COOLDOWN_MS[cue]))+1
		check(int(audio.played[cue])<=limit,"cooldown holds for %s (%d plays)" % [cue,int(audio.played[cue])])
	# After the cooldown a cue plays again; the disabled module and unknown cues stay silent.
	audio.clock_ms+=10000
	check(audio.play("saw"),"cue plays again after cooldown")
	check(not audio.play("saw"),"immediate repeat is refused")
	check(not audio.play("no_such_cue"),"unknown cue refused")
	audio.enabled=false
	audio.clock_ms+=10000
	check(not audio.play("saw"),"disabled module is silent")
	audio.free()

func size_budget() -> void:
	var total=0
	for file in DirAccess.get_files_at("res://Audio/SFX"):
		if file.ends_with(".wav"): total+=FileAccess.get_file_as_bytes("res://Audio/SFX/"+file).size()
	check(total>0 and total<BUDGET_BYTES,"SFX folder %d bytes is under %d" % [total,BUDGET_BYTES])

func bus_routing() -> void:
	var audio=EquipmentAudio.new()
	root.add_child(audio)
	audio.clock_ms=5000
	audio.silent=true
	check(audio.on_station_cycle({"kind":0}) and audio.on_vehicle("reverse") and audio.on_site("tape"),"three distinct cues play")
	check(audio.players.size()>=1,"a player was created")
	for player in audio.players: check(player.bus==EquipmentAudio.BUS and AudioServer.get_bus_index(player.bus)>=0,"player routed to the Effects bus")
	for player in audio.players:
		player.stop()
		player.stream=null
	root.remove_child(audio)
	audio.free()
	for i in 10: await process_frame

## main.gd feeds equipment_audio from tick diffs. A mature workshop run voices station cycles,
## fleet moves and truck phases; voices never exceed the limiter; headless runs never start playback;
## master mute or an Effects level of zero silences the feed.
func gameplay_feed() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 3: await process_frame
	var audio=game.equipment_audio
	check(audio.get_parent()==game and audio.silent,"main adds equipment_audio and keeps it silent headless")
	game.shell.settings.set_value("audio","muted",false)
	game.shell.settings.set_value("audio","effects",55)
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/mature-workshop.json"))=="","mature workshop loads")
	game.running=false
	audio.clock_ms=10000
	var cues: Dictionary={}
	var peak: int=0
	for tick in 240:
		var before: Dictionary=game.equipment_snapshot()
		game.model.tick()
		audio.clock_ms+=300
		for cue in game.sound_equipment(before): cues[cue]=int(cues.get(cue,0))+1
		peak=maxi(peak,audio.voices.size())
		if game.model.shift_ended(): break
	var station_cues: Array=cues.keys().filter(func(cue): return cue in EquipmentAudio.STAGE_CUES)
	var vehicle_cues: Array=cues.keys().filter(func(cue): return cue in EquipmentAudio.VEHICLE_EVENTS.values())
	var site_cues: Array=cues.keys().filter(func(cue): return cue in EquipmentAudio.SITE_EVENTS.values())
	check(not station_cues.is_empty(),"station cycles play stage cues: %s" % [cues])
	check(not vehicle_cues.is_empty(),"fleet moves play vehicle cues: %s" % [cues])
	check(not site_cues.is_empty(),"truck or packing events play site cues: %s" % [cues])
	check(peak<=EquipmentAudio.MAX_VOICES,"gameplay stays within the voice limit (peak %d)" % peak)
	for cue in cues:
		check(int(audio.played.get(cue,0))>=int(cues[cue]),"%s counted by the limiter" % cue)
	check(audio.players.all(func(player): return not player.playing),"headless runs never start playback")
	# The _process path feeds the same hook while the shift runs.
	var before_total: int=audio.played.values().reduce(func(sum,count): return sum+int(count),0)
	game.speed=4
	game.running=true
	for frame in 40:
		audio.clock_ms+=5000
		game._process(0.5)
	game.running=false
	var after_total: int=audio.played.values().reduce(func(sum,count): return sum+int(count),0)
	check(after_total>before_total,"running the shift through _process plays equipment cues (%d -> %d)" % [before_total,after_total])
	# Effects setting: master mute or Effects at zero silences the feed even when stations cycle.
	for setting in [["muted",true],["effects",0]]:
		game.shell.settings.set_value("audio","muted",false)
		game.shell.settings.set_value("audio","effects",55)
		game.shell.settings.set_value("audio",setting[0],setting[1])
		var forced: Dictionary=game.equipment_snapshot()
		for index in forced.worked.size(): forced.worked[index]=int(forced.worked[index])-1
		audio.clock_ms+=60000
		check(game.sound_equipment(forced).is_empty() and not audio.enabled,"audio %s=%s silences equipment cues" % setting)
	game.shell.settings.set_value("audio","muted",false)
	game.shell.settings.set_value("audio","effects",55)
	var before_lift: Dictionary=game.equipment_snapshot()
	game.model.crane_lifts+=2
	audio.clock_ms+=60000
	check(game.sound_equipment(before_lift)==["crane_clank"],"two lifts within a frame give one hook sound")
	audio.clock_ms+=60000
	check(game.sound_equipment(game.equipment_snapshot()).is_empty(),"an idle crane stays quiet")
	var forced_on: Dictionary=game.equipment_snapshot()
	for index in forced_on.worked.size(): forced_on.worked[index]=int(forced_on.worked[index])-1
	audio.clock_ms+=60000
	check(not game.sound_equipment(forced_on).is_empty(),"with Effects on the same cycles are heard again")
	root.remove_child(game)
	game.queue_free()
	for i in 5: await process_frame
