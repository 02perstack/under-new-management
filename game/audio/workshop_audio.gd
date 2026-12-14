extends Node
const MenuAsset=preload("res://Audio/Workshop10/arrival.wav")
const ShiftAsset=preload("res://Audio/Workshop10/floor_a.wav")
const PressureAsset=preload("res://Audio/Workshop10/queue.wav")
const ResultsAsset=preload("res://Audio/Workshop10/close.wav")
## PX-089: the floor plays three loops in turn, and each new shift starts on the next one.
const SHIFT_LOOPS=[ShiftAsset,preload("res://Audio/Workshop10/floor_b.wav"),preload("res://Audio/Workshop10/floor_c.wav")]

const CHANNELS = {"Workshop":45, "Music":32, "Effects":55, "UI":45, "Alerts":60}
const SCORE = {
	"menu": MenuAsset,
	"shift": ShiftAsset,
	"pressure": PressureAsset,
	"results": ResultsAsset
}
## Adaptive score (ACC-089, ACC-972). Contexts and the track, pitch and level each plays. "shift" stays for older callers.
## The shift music follows floor pressure: calm, then busy, then pressure (an overdue order, the rush order,
## an outage or a quality hold). All music uses the plain non-positional Music bus players.
const LAYERS = {
	"menu": {"track":"menu","pitch":1.0,"db":0.0},
	"results": {"track":"results","pitch":1.0,"db":0.0},
	"planning": {"track":"menu","pitch":1.0,"db":-4.0},
	"success": {"track":"results","pitch":1.05946,"db":0.0},
	"shift": {"track":"shift","pitch":1.0,"db":0.0},
	"calm": {"track":"shift","pitch":1.0,"db":-2.0},
	"busy": {"track":"shift","pitch":1.0,"db":0.0},
	"pressure": {"track":"pressure","pitch":1.0,"db":0.0}
}
const BUSY_WAITING = 3
const BUSY_OPEN = 6
## Seconds a calmer reading must hold before the music relaxes, so a flickering queue does not flip tracks.
const RELAX_SECONDS = 6.0
const INTENSITY_RANK = {"calm":0,"busy":1,"pressure":2}
const CROSSFADE_SECONDS = 1.25
const SAMPLE_RATE = 22050
## Event cues (ACC-210). Foley overrides procedural fallback patterns.
## and a visible caption, so a muted player gets the same meaning at the same moment. "ambient" cues repeat while
## machines work and are not captioned.
const EVENT_CUES = {
	"fault": {"text":"Fault: a machine has stopped.","kind":"urgent","notes":[[880,0.07],[620,0.07],[880,0.07],[620,0.07],[880,0.1]],"gain":0.2},
	"late": {"text":"Late delivery: the order missed its promise.","kind":"warning","notes":[[440,0.16],[330,0.2]],"gain":0.18},
	"delivery": {"text":"Delivery shipped on time.","kind":"success","notes":[[523.25,0.07],[659.25,0.07],[783.99,0.12]],"gain":0.14},
	# Order events (ACC-990). Uncaptioned: the good-news notice and the floor sign are the visible equivalent.
	"cash": {"text":"Payment received.","kind":"ambient","bus":"Alerts","notes":[[987.77,0.05],[1318.51,0.14]],"gain":0.11},
	"risk": {"text":"An order may miss its promise.","kind":"ambient","bus":"Alerts","notes":[[554.37,0.1],[554.37,0.05],[466.16,0.14]],"gain":0.16},
	"complete": {"text":"Task complete.","kind":"success","notes":[[392,0.08],[523.25,0.14]],"gain":0.13},
	"training": {"text":"Training complete.","kind":"success","notes":[[523.25,0.1],[523.25,0.04],[698.46,0.15]],"gain":0.12},
	"commission": {"text":"Equipment commissioned.","kind":"info","notes":[[440,0.12],[554.37,0.12],[440,0.12]],"gain":0.12},
	"placement": {"text":"Placed.","kind":"info","notes":[[125,0.12]],"gain":0.12},
	"ui": {"text":"Selected.","kind":"interface","notes":[[620,0.08]],"gain":0.1},
	"action": {"text":"Action.","kind":"ambient","notes":[[480,0.09]],"gain":0.13},
	"cycle": {"text":"Machine cycle.","kind":"ambient","notes":[[170,0.1]],"gain":0.05},
	# Interface sounds (ACC-970). Uncaptioned: the panel, the dialog or the status line is the visible equivalent.
	"panel": {"text":"Panel opened.","kind":"ambient","bus":"UI","notes":[[392,0.04],[587.33,0.06]],"gain":0.09},
	"confirm": {"text":"Confirmed.","kind":"ambient","bus":"UI","notes":[[587.33,0.05],[880,0.07]],"gain":0.1},
	"refuse": {"text":"Refused.","kind":"ambient","bus":"UI","notes":[[220,0.08],[165,0.1]],"gain":0.14}
}
## Older callers say "alert"; it keeps the urgent fault sound and caption.
const CUE_ALIASES = {"alert":"fault"}
const CAPTION_LOG_MAX = 8
## Soundscape layers (ACC-211, ACC-239). Never panned: level follows zoom and how much is working inside the camera view
## (main.gd:soundscape_reading counts it), so the camera location changes what the layers carry.
const ZOOM_NEAR = 1.3
const ZOOM_FAR = 0.7
const ALERT_DUCK_DB = -6.0
const ALERT_DUCK_SECONDS = 0.6
var page_player: AudioStreamPlayer
var page_count=0
var layer_gain=1.0
var gain_target=1.0
var current_score: AudioStreamPlayer
var ambience: AudioStreamPlayer
var score_players: Array[AudioStreamPlayer]=[]
var music_context: String=""
var intensity: String="calm"
var relax_timer: float=0.0
var next_player: int=0
var shift_number: int=0
var between_shifts: bool=true
var transition: Tween
var cue_times: Dictionary={}
var pending_web_context: String=""
var audio_unlocked: bool=false
var cues: Dictionary={}
var layer_players: Dictionary={}
var cue_log: Array=[]  ## recent {"cue","text","kind","ms"}: the visible equivalent of what was heard
var interface_log: Array=[]  ## recent interface-bus cue names, captioned or not
var music_log: Array=[]  ## recent {"context","ms"}: every score transition, headless included
var feedback_ms: int=-1000
const MUSIC_LOG_MAX = 64
## A click that opens a panel, confirms or is refused sounds only that, not the plain click too.
const CLICK_QUIET_MS = 150
const GROUP = "workshop_audio"
var duck_until_ms: int=0
var layer_state: Dictionary={"zoom":1.0,"machines":0,"vehicles":0,"location":Vector2i(-1,-1)}
var levels: Dictionary=layer_levels(1.0,0,0)
signal cue_caption(cue: String, text: String, kind: String)

func _ready() -> void:
	for channel in CHANNELS: ensure_bus(channel)
	add_to_group(GROUP)
	get_tree().node_added.connect(wire_control)
	if DisplayServer.get_name()=="headless": return
	page_player=make_player("UI",preload("res://Audio/Workshop10/paper.wav"))
	ambience=make_player("Workshop",loop_bed(preload("res://Audio/Workshop10/room.wav")))
	for index in 2:
		var player=make_player("Music",null)
		player.volume_db=-60.0
		score_players.append(player)
	for cue in EVENT_CUES: cues[cue]=make_player(cue_bus(cue),cue_stream(cue))
	layer_players.machines=make_player("Workshop",loop_bed(preload("res://Audio/Workshop10/drive.wav")))
	layer_players.movement=make_player("Workshop",loop_bed(preload("res://Audio/Workshop10/travel.wav")))
	for layer in layer_players: layer_players[layer].volume_db=-60.0

## One place gives every control under the game its interface sound, so no screen has to remember to.
func wire_control(node: Node) -> void:
	if not get_parent().is_ancestor_of(node): return
	if node is BaseButton and not node.pressed.is_connected(click):
		node.pressed.connect(click)
		node.gui_input.connect(refuse_disabled.bind(node))
	elif node is PopupMenu and not node.id_pressed.is_connected(menu_pick):
		node.id_pressed.connect(menu_pick)
	elif node is AcceptDialog or node is PopupPanel: wire_panel(node)
	if node is ConfirmationDialog and not node.confirmed.is_connected(confirm_or_refuse):
		node.confirmed.connect(confirm_or_refuse.bind(node))

## A panel, popup or dialog sounds when it opens. Tooltips are popups too and stay silent.
func wire_panel(node: Node) -> void:
	if node is PopupPanel and node.theme_type_variation=="TooltipPanel": return
	node.visibility_changed.connect(func():
		if node.visible: feedback("panel"))

func click() -> void:
	play_click.call_deferred()

func play_click() -> void:
	if Time.get_ticks_msec()-feedback_ms>=CLICK_QUIET_MS: play_cue("ui")

func menu_pick(_id: int) -> void:
	click()

## "panel", "confirm" or "refuse".
func turn_page() -> void:
	feedback_ms=Time.get_ticks_msec()
	page_count+=1
	if page_player==null or (OS.has_feature("web") and not audio_unlocked): return
	page_player.pitch_scale=[0.98,1.04,1.0][page_count%3]
	page_player.play()

static func loop_bed(asset: AudioStreamWAV) -> AudioStreamWAV:
	var sound: AudioStreamWAV=asset.duplicate()
	sound.loop_mode=AudioStreamWAV.LOOP_FORWARD
	sound.loop_end=sound.data.size()/2
	return sound

func feedback(cue: String) -> void:
	feedback_ms=Time.get_ticks_msec()
	play_cue(cue)

## An inline refusal in a screen that has no reference to the game (the planner editors, #226): sounds it and
## passes the reason through, so the call wraps the text being shown. play_cue's spacing absorbs a double.
static func refused(from: Node, text: String) -> String:
	if from.is_inside_tree(): from.get_tree().call_group(GROUP,"feedback","refuse")
	return text

## A dialog that keeps itself open after OK has refused it. Checked after the dialog's own handler.
func confirm_or_refuse(dialog: ConfirmationDialog) -> void:
	(func():
		var kept: bool=is_instance_valid(dialog) and not dialog.dialog_hide_on_ok and dialog.visible and not dialog.is_queued_for_deletion()
		feedback("refuse" if kept else "confirm")).call_deferred()

func refuse_disabled(event: InputEvent, button: BaseButton) -> void:
	if not button.disabled: return
	if (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT) or event.is_action_pressed("ui_accept"):
		feedback("refuse")

static func ensure_bus(channel: String) -> int:
	var index=AudioServer.get_bus_index(channel)
	if index>=0: return index
	AudioServer.add_bus()
	index=AudioServer.bus_count-1
	AudioServer.set_bus_name(index,channel)
	AudioServer.set_bus_send(index,"Master")
	return index

func make_player(channel: String, stream: AudioStreamWAV) -> AudioStreamPlayer:
	var player=AudioStreamPlayer.new()
	player.bus=channel
	player.stream=stream
	add_child(player)
	return player

func set_active(active: bool) -> void:
	if ambience==null: return
	if active and not ambience.playing: ambience.play()
	elif not active and ambience.playing:
		ambience.stop()
		for layer in layer_players: layer_players[layer].stop()

## Plays an event cue and always records its caption, so muted, headless and web-locked play still shows the
## same meaning at the same moment. The bus mute only silences the sound.
func play_cue(cue: String) -> void:
	cue=CUE_ALIASES.get(cue,cue)
	if not EVENT_CUES.has(cue): return
	var now=Time.get_ticks_msec()
	var spacing: int=1400 if cue=="cycle" else 180
	if now-int(cue_times.get(cue,-spacing))<spacing: return
	cue_times[cue]=now
	var info: Dictionary=EVENT_CUES[cue]
	if cue_bus(cue)=="UI":
		interface_log.append(cue)
		if interface_log.size()>CAPTION_LOG_MAX: interface_log.pop_front()
	if info.kind!="ambient":
		cue_log.append({"cue":cue,"text":caption(cue),"kind":info.kind,"ms":now})
		if cue_log.size()>CAPTION_LOG_MAX: cue_log.pop_front()
		cue_caption.emit(cue,caption(cue),str(info.kind))
	if info.kind in ["urgent","warning"]: duck_until_ms=now+int(ALERT_DUCK_SECONDS*1000.0)
	if cues.has(cue): cues[cue].play()

static func caption(cue: String) -> String:
	var info: Dictionary=EVENT_CUES.get(CUE_ALIASES.get(cue,cue),{})
	return str(TranslationServer.translate(str(info.get("text","")))) if not info.is_empty() else ""

static func cue_bus(cue: String) -> String:
	if EVENT_CUES[cue].has("bus"): return str(EVENT_CUES[cue].bus)
	var kind: String=str(EVENT_CUES[cue].kind)
	if kind in ["urgent","warning","success"]: return "Alerts"
	return "UI" if kind=="interface" else "Effects"

const FOLEY={
	"ui":preload("res://Audio/Workshop10/key.wav"),
	"panel":preload("res://Audio/Workshop10/drawer.wav"),
	"confirm":preload("res://Audio/Workshop10/latch.wav"),
	"refuse":preload("res://Audio/Workshop10/reject.wav"),
	"placement":preload("res://Audio/Workshop10/stamp.wav"),
	"action":preload("res://Audio/Workshop10/ratchet.wav"),
	"cycle":preload("res://Audio/Workshop10/air.wav"),
	"complete":preload("res://Audio/Workshop10/relay.wav"),
	"cash":preload("res://Audio/Workshop10/coin.wav"),
	"delivery":preload("res://Audio/Workshop10/printer.wav"),
	"commission":preload("res://Audio/Workshop10/rattle.wav")
}
static func cue_stream(cue: String) -> AudioStreamWAV:
	if FOLEY.has(cue): return FOLEY[cue]
	var info: Dictionary=EVENT_CUES[cue]
	var samples=PackedByteArray()
	for note in info.notes:
		var frames=roundi(float(note[1])*SAMPLE_RATE)
		var start=samples.size()
		samples.resize(start+frames*2)
		for frame in frames:
			var time=float(frame)/SAMPLE_RATE
			var envelope=minf(time/0.008,1.0)*pow(maxf(0.0,1.0-time/float(note[1])),1.5)
			var pitch=float(note[0])
			var value=sin(TAU*pitch*time)*0.7+sin(TAU*pitch*2.0*time)*0.2+sin(TAU*pitch*3.0*time)*0.1
			samples.encode_s16(start+frame*2,roundi(value*float(info.gain)*envelope*32767.0))
	var wave=AudioStreamWAV.new()
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate=SAMPLE_RATE
	wave.data=samples
	return wave

## Layer levels in dB for the view. `zoom` is camera zoom (higher is closer), `machines` the working stations and
## `vehicles` the moving vehicles. Close views bring machines and movement forward; wide views sit them back under
## the room tone. `alerting` ducks the layers so an alert stays intelligible on a busy shift. Never pans.
static func layer_levels(zoom: float, machines: int, vehicles: int, alerting: bool=false) -> Dictionary:
	var closeness: float=clampf((zoom-ZOOM_FAR)/(ZOOM_NEAR-ZOOM_FAR),0.0,1.0)
	var duck: float=ALERT_DUCK_DB if alerting else 0.0
	var machine_db: float=-60.0
	if machines>0: machine_db=lerpf(-24.0,-12.0,closeness)-minf(float(machines-1),12.0)*0.5+duck
	var move_db: float=-60.0
	if vehicles>0: move_db=lerpf(-26.0,-14.0,closeness)-minf(float(vehicles-1),6.0)*0.8+duck
	return {"room":lerpf(-6.0,-10.0,closeness)+duck,"machines":machine_db,"movement":move_db}

## Applies layer_levels to the layer players only; channel volumes set in Settings are never touched.
## main.gd:soundscape_reading feeds the live camera zoom and location and the working machines and moving
## vehicles or walking crew inside the camera's view (PX-088), so the layers follow play. `levels` keeps
## the applied dB values, the same in headless runs where no player exists.
func set_soundscape(zoom: float, machines: int, vehicles: int, location: Vector2i=Vector2i(-1,-1)) -> void:
	layer_state={"zoom":zoom,"machines":machines,"vehicles":vehicles,"location":location}
	levels=layer_levels(zoom,machines,vehicles,Time.get_ticks_msec()<duck_until_ms)
	if ambience!=null: ambience.volume_db=levels.room
	for layer in layer_players:
		var player: AudioStreamPlayer=layer_players[layer]
		var db: float=levels[layer]
		player.volume_db=db
		if db>-59.0 and not player.playing and ambience!=null and ambience.playing: player.play()
		elif db<=-59.0 and player.playing: player.stop()

func _process(_delta: float) -> void:
	if current_score!=null and current_score.playing and (transition==null or not transition.is_running()):
		var duck: bool=Time.get_ticks_msec()<duck_until_ms
		var target: float=gain_target*(0.48 if duck else (1.2 if music_context=="busy" else 1.0))
		layer_gain=lerpf(layer_gain,target,1.0-exp(-_delta*(14.0 if duck else 2.8)))
		set_score_gain(layer_gain,current_score)
	if ambience==null or not ambience.playing: return
	set_soundscape(layer_state.zoom,layer_state.machines,layer_state.vehicles,layer_state.location)

## Pure state selection from floor readings: {"overdue": int, "rush": bool, "outage": bool, "hold": bool,
## "waiting": int, "open": int}. Pressure wins over busy, busy over calm.
static func intensity_for(reading: Dictionary) -> String:
	if int(reading.get("overdue",0))>0 or bool(reading.get("rush",false)) or bool(reading.get("outage",false)) or bool(reading.get("hold",false)): return "pressure"
	if int(reading.get("waiting",0))>=BUSY_WAITING or int(reading.get("open",0))>=BUSY_OPEN: return "busy"
	return "calm"

## Next music context. Menu, planning (paused or building), results and success override the floor; on the floor the intensity rises at once and
## falls only after RELAX_SECONDS of a calmer reading. `delta` is the frame time.
func choose_context(base: String, reading: Dictionary, delta: float) -> String:
	if base in ["menu","planning","results","success"]:
		relax_timer=0.0
		return base
	var wanted: String=intensity_for(reading)
	if INTENSITY_RANK[wanted]>=INTENSITY_RANK[intensity]:
		intensity=wanted
		relax_timer=0.0
	else:
		relax_timer+=delta
		if relax_timer>=RELAX_SECONDS:
			intensity=wanted
			relax_timer=0.0
	return intensity

func set_music_context(context: String) -> void:
	if context==music_context or not LAYERS.has(context): return
	if OS.has_feature("web") and not audio_unlocked:
		pending_web_context=context
		return
	var previous=music_context
	music_context=context
	# Menu and results end a shift; the next time the floor is heard it is a new one.
	if context in ["menu","results","success"]: between_shifts=true
	elif between_shifts:
		between_shifts=false
		shift_number+=1
	music_log.append({"context":context,"ms":Time.get_ticks_msec()})
	if music_log.size()>MUSIC_LOG_MAX: music_log.pop_front()
	if score_players.is_empty(): return
	var layer: Dictionary=LAYERS[context]
	gain_target=db_to_linear(float(layer.db))
	if current_score!=null and current_score.playing and LAYERS.has(previous) and LAYERS[previous].track==layer.track:
		current_score.pitch_scale=float(layer.pitch)
		return
	if transition!=null and transition.is_running(): transition.kill()
	var incoming=score_players[next_player]
	var outgoing=score_players[1-next_player]
	next_player=1-next_player
	current_score=incoming
	layer_gain=gain_target
	incoming.stream=score_stream(context)
	incoming.pitch_scale=float(layer.pitch)
	incoming.volume_db=-60.0
	incoming.play()
	transition=create_tween().set_parallel(true)
	transition.tween_method(set_score_gain.bind(incoming),0.001,gain_target,CROSSFADE_SECONDS)
	if outgoing.playing:
		transition.tween_method(set_score_gain.bind(outgoing),db_to_linear(outgoing.volume_db),0.001,CROSSFADE_SECONDS)
		transition.chain().tween_callback(outgoing.stop)

## The shift states play SHIFT_LOOPS as one playlist, rotated by shift; every other state loops its one track.
func score_stream(context: String) -> AudioStream:
	var track_name: String=LAYERS[context].track
	if track_name!="shift":
		var track: AudioStreamWAV=SCORE[track_name].duplicate()
		track.loop_mode=AudioStreamWAV.LOOP_FORWARD
		track.loop_begin=0
		track.loop_end=roundi(track.get_length()*track.mix_rate)
		return track
	var playlist=AudioStreamPlaylist.new()
	playlist.loop=true
	playlist.stream_count=SHIFT_LOOPS.size()
	for index in SHIFT_LOOPS.size(): playlist.set_list_stream(index,SHIFT_LOOPS[(shift_number+index)%SHIFT_LOOPS.size()])
	return playlist

func _input(event: InputEvent) -> void:
	if not OS.has_feature("web") or audio_unlocked or not event.is_pressed(): return
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch): return
	audio_unlocked=true
	set_music_context(pending_web_context)

func set_score_gain(gain: float, player: AudioStreamPlayer) -> void:
	player.volume_db=linear_to_db(maxf(gain,0.001))

func make_wave(seconds: float, pitch: float, gain: float, loop: bool=false) -> AudioStreamWAV:
	var frames=roundi(seconds*SAMPLE_RATE)
	var samples=PackedByteArray()
	samples.resize(frames*2)
	for frame in frames:
		var time=float(frame)/SAMPLE_RATE
		var envelope=1.0 if loop else minf(time/0.012,1.0)*pow(maxf(0.0,1.0-time/seconds),2.0)
		var signal_value=sin(TAU*pitch*time)*0.65+sin(TAU*pitch*1.5*time)*0.23+sin(TAU*pitch*2.0*time)*0.12
		if loop: signal_value*=0.75+0.25*cos(TAU*time/seconds)
		samples.encode_s16(frame*2,roundi(signal_value*gain*envelope*32767.0))
	var wave=AudioStreamWAV.new()
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate=SAMPLE_RATE
	wave.data=samples
	if loop:
		wave.loop_mode=AudioStreamWAV.LOOP_FORWARD
		wave.loop_end=frames
	return wave



