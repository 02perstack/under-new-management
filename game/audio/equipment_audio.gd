extends Node
## Plain (non-positional) equipment, vehicle and site sound cues for the floor.
## Maps a station kind / catalogue id / vehicle state / site event to a cue, caps simultaneous voices,
## applies per-cue cooldowns and routes every play to the Effects bus (the project's SFX bus).
## Integrator hooks: on_station_cycle(station), on_vehicle(event), on_site(event).

const WorkshopAudio=preload("res://game/audio/workshop_audio.gd")
const WorkplaceCatalogue=preload("res://game/sim/workplace_catalogue.gd")
const SectorArt=preload("res://game/render/sector_art.gd")
const BUS="Effects"
const DIR="res://Audio/SFX/"
const MAX_VOICES=6
const MAX_PER_CUE=2
const GAIN_DB=-4.0

## Stage index (workplace catalogue stages 0-7) to cue.
static var STAGE_CUES: Array=WorkplaceCatalogue.stage_column("cue")
## Cooldown in ms per cue, so a crowded floor never turns to noise.
const COOLDOWN_MS={
	"saw":1800,"press":1500,"weld":2200,"grinder":2200,"drill":2000,"bench":1700,"inspect":1400,"hum":3000,
	"forklift_drive":2500,"forklift_reverse":1700,"pallet_jack":2200,"truck_arrive":4000,"air_brake":3000,
	"dock_door":3500,"crane_hum":3000,"crane_clank":1500,"rack_clunk":900,"tape":1500,
	"pick_place":1800,"filler":1700,"mould_press":2600,"clean_air":3000,"strap_check":900,"washdown":2500,"dryer":2500,"clearance":1500}
## #155 #157-#159: what a sector pack's own process sounds like (by stage), and its tool, heard when a
## control is put in place or a changeover clean or clearance starts.
const SECTOR_STAGE_CUES={"electronics":{7:"pick_place"},"food":{1:"filler"},"moulding":{0:"mould_press"},"cleanroom":{1:"clean_air"}}
const SECTOR_TOOL_CUES={"electronics":"strap_check","food":"washdown","moulding":"dryer","cleanroom":"clearance"}
const VEHICLE_EVENTS={
	"drive":"forklift_drive","forklift":"forklift_drive","reverse":"forklift_reverse","back":"forklift_reverse",
	"pallet_jack":"pallet_jack","cart":"pallet_jack","jack":"pallet_jack","crane":"crane_hum","crane_travel":"crane_hum",
	"hook":"crane_clank","hook_clank":"crane_clank","lift":"crane_clank"}
const SITE_EVENTS={
	"truck_arrive":"truck_arrive","truck":"truck_arrive","air_brake":"air_brake","brake":"air_brake",
	"dock_door":"dock_door","door":"dock_door","put_away":"rack_clunk","rack":"rack_clunk","tape":"tape","pack":"tape"}
## Catalogue handling ids by kind, storage and packing groups.
const KIND_CUES={"cart":"pallet_jack","vehicle":"forklift_drive","crane":"crane_hum","rack":"rack_clunk"}
const PACKING_CUES={"p00":"tape","p01":"tape","p02":"tape","p03":"tape","p04":"tape","p06":"truck_arrive","p07":"truck_arrive"}
const HAND_CART="h00"

var streams: Dictionary={}
var last_ms: Dictionary={}
var voices: Array=[]  ## {"cue","end"} in ms, whether or not a player was audible
var players: Array=[]
var enabled: bool=true
var silent: bool=false  ## tests: build and route players without starting playback
var clock_ms: int=-1  ## tests may set this; -1 uses the real clock
var played: Dictionary={}
var sector: String=""  ## SectorArt.environment_of the floor being heard
var _watched: Dictionary={}
var _controls: int=0
var _until: int=0


static func all_cues() -> Array:
	return COOLDOWN_MS.keys()


static func stream_path(cue: String) -> String:
	return DIR+cue+".wav"


static func cue_for_stage(stage: int) -> String:
	return STAGE_CUES[stage] if stage>=0 and stage<STAGE_CUES.size() else ""


static func cue_for_station(station: Dictionary) -> String:
	if station.has("kind"): return cue_for_stage(int(station.kind))
	if station.has("stage"): return cue_for_stage(int(station.stage))
	return cue_for_catalogue_id(str(station.get("type",station.get("machine",""))))


## Catalogue ids: machines (m..) use their stage; handling by kind; storage racks; packing by id.
static func cue_for_catalogue_id(id: String) -> String:
	var data: Dictionary=WorkplaceCatalogue.data()
	for machine in data.get("machines",[]):
		if machine.get("id")==id: return cue_for_stage(int(machine.stage))
	if id==HAND_CART: return ""
	for group in ["handling","storage"]:
		for entry in data.get(group,[]):
			if entry.get("id")==id: return KIND_CUES.get(entry.get("kind",""),"")
	return PACKING_CUES.get(id,"")


static func cue_for_vehicle(event) -> String:
	return VEHICLE_EVENTS.get(_event_name(event),"")


static func cue_for_site(event) -> String:
	return SITE_EVENTS.get(_event_name(event),"")


static func _event_name(event) -> String:
	if event is Dictionary:
		for key in ["event","state","kind","type"]:
			if event.has(key): return str(event[key])
		return ""
	return str(event)


func stream_for(cue: String) -> AudioStream:
	if not streams.has(cue):
		streams[cue]=load(stream_path(cue)) if ResourceLoader.exists(stream_path(cue)) else null
	return streams[cue]


func now() -> int:
	return clock_ms if clock_ms>=0 else Time.get_ticks_msec()


func station_cue(station: Dictionary) -> String:
	var stage: int=int(station.get("kind",station.get("stage",-1)))
	return SECTOR_STAGE_CUES.get(sector,{}).get(stage,cue_for_station(station))


func on_station_cycle(station: Dictionary) -> bool:
	return play(station_cue(station))


## Call every frame: returns the sector's tool cue when a control went in or a changeover started since the
## last call on this state, else "". A newly loaded floor is only remembered.
func floor_change(model) -> String:
	sector=SectorArt.environment_of(model)
	if sector.is_empty(): return ""
	var controls: int=model.s.quality_gates.environment.on.size()
	var until: int=0
	for station in model.s.stations: until=maxi(until,int(station.get("control_until",0)))
	var changed: bool=is_same(_watched,model.s) and (controls>_controls or until>_until)
	_watched=model.s
	_controls=controls
	_until=until
	return SECTOR_TOOL_CUES[sector] if changed else ""


func on_vehicle(event) -> bool:
	return play(cue_for_vehicle(event))


func on_site(event) -> bool:
	return play(cue_for_site(event))


## Plays a cue unless disabled, unknown, cooling down or over the voice limits. Returns whether it played.
func play(cue: String) -> bool:
	if not enabled or not COOLDOWN_MS.has(cue): return false
	var t: int=now()
	if t-int(last_ms.get(cue,-1000000))<int(COOLDOWN_MS[cue]): return false
	voices=voices.filter(func(v): return int(v.end)>t)
	if voices.size()>=MAX_VOICES: return false
	if voices.filter(func(v): return v.cue==cue).size()>=MAX_PER_CUE: return false
	var stream=stream_for(cue)
	if stream==null: return false
	last_ms[cue]=t
	voices.append({"cue":cue,"end":t+int(stream.get_length()*1000.0)})
	played[cue]=int(played.get(cue,0))+1
	if is_inside_tree(): _start_player(stream)
	return true


func _start_player(stream: AudioStream) -> void:
	var player: AudioStreamPlayer=null
	for candidate in players:
		if not candidate.playing:
			player=candidate
			break
	if player==null:
		if players.size()>=MAX_VOICES: return
		WorkshopAudio.ensure_bus(BUS)
		player=AudioStreamPlayer.new()
		player.bus=BUS
		player.volume_db=GAIN_DB
		add_child(player)
		players.append(player)
	WorkshopAudio.ensure_bus(BUS)
	player.bus=BUS
	# Reduce dense banks of simultaneous tools without changing the Effects slider.
	player.volume_db=GAIN_DB-1.25*maxi(0,voices.size()-1)
	player.pitch_scale=[1.0,0.993,1.007][voices.size()%3]
	player.stream=stream
	if not silent: player.play()
