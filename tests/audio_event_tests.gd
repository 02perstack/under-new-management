extends SceneTree
## Build 14C alert sounds and layered soundscape.
##
## ACC-210 PX-087  every event cue has a distinct original sound and a visible text equivalent.
## ACC-211 PX-087  muted, headless play records the same caption at the same moment; "alert" keeps its meaning.
## ACC-212 PX-087  captions have Spanish text; cue streams stay short and small.
## ACC-213 PX-088  zoom and location layers follow zoom and activity; busy shifts duck under alerts.
## ACC-214 PX-088  non-spatial: layers never touch channel volumes or pan, so volume controls stay independent.

const WorkshopAudio=preload("res://game/audio/workshop_audio.gd")
const L=preload("res://game/ui/localization.gd")
const SIZE_BUDGET_BYTES=120000

var failures: Array[String]=[]


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
		printerr("FAIL: "+label)


func run() -> void:
	var cues: Array=WorkshopAudio.EVENT_CUES.keys()
	var shown: Array=[]
	var total_bytes: int=0
	var signatures: Dictionary={}
	for cue in cues:
		var info: Dictionary=WorkshopAudio.EVENT_CUES[cue]
		var stream: AudioStreamWAV=WorkshopAudio.cue_stream(cue)
		check(stream.mix_rate==22050 and not stream.stereo and stream.get_length()>0.05 and stream.get_length()<0.6,"cue %s is short 22.05 kHz mono" % cue)
		total_bytes+=stream.data.size()
		var signature: int=hash(stream.data)
		check(not signatures.has(signature),"cue %s sounds different from %s" % [cue,signatures.get(signature,"")])
		signatures[signature]=cue
		if info.kind!="ambient":
			shown.append(cue)
			check(WorkshopAudio.caption(cue).length()>=4,"cue %s has a visible text equivalent" % cue)
			check(WorkshopAudio.cue_bus(cue) in ["Alerts","UI","Effects"],"cue %s has a bus" % cue)
	check(total_bytes<SIZE_BUDGET_BYTES,"procedural cues stay small (%d bytes)" % total_bytes)
	for needed in ["fault","late","delivery","complete","ui"]:
		check(shown.has(needed),"event %s has a captioned cue" % needed)
	check(WorkshopAudio.caption("fault")!=WorkshopAudio.caption("late") and WorkshopAudio.caption("late")!=WorkshopAudio.caption("delivery"),"fault, late and delivery captions differ")
	check(WorkshopAudio.cue_bus("fault")=="Alerts" and WorkshopAudio.cue_bus("ui")=="UI","urgent cues use Alerts and interface cues use UI")
	check(WorkshopAudio.EVENT_CUES.fault.notes.size()>WorkshopAudio.EVENT_CUES.late.notes.size(),"urgent fault is a more insistent pattern than a late delivery")
	print("CUES ",shown.size()," captioned, ",total_bytes," bytes")

	var audio=WorkshopAudio.new()
	root.add_child(audio)
	await process_frame
	var heard: Array=[]
	audio.cue_caption.connect(func(cue,text,kind): heard.append([cue,text,kind]))
	var alerts: int=AudioServer.get_bus_index("Alerts")
	AudioServer.set_bus_mute(alerts,true)
	audio.play_cue("alert")
	AudioServer.set_bus_mute(alerts,false)
	check(heard.size()==1 and heard[0][0]=="fault" and heard[0][1]==WorkshopAudio.caption("fault") and heard[0][2]=="urgent","muted alert still shows its fault caption")
	check(audio.cue_log.size()==1 and audio.cue_log[0].text==WorkshopAudio.caption("fault"),"caption log keeps the event text")
	audio.play_cue("cycle")
	check(audio.cue_log.size()==1,"ambient cycle sounds are not captioned")
	audio.play_cue("nonsense")
	check(audio.cue_log.size()==1,"unknown cue is ignored")
	for cue in ["late","delivery","complete","ui"]:
		audio.play_cue(cue)
	check(audio.cue_log.size()==5 and audio.cue_log[4].cue=="ui","each event cue records a caption")
	for cue in ["training","commission","placement"]:
		audio.play_cue(cue)
	check(audio.cue_log.size()==WorkshopAudio.CAPTION_LOG_MAX,"caption log is capped")

	L.install()
	TranslationServer.set_locale("es")
	for cue in shown:
		check(WorkshopAudio.caption(cue)!=str(WorkshopAudio.EVENT_CUES[cue].text),"cue %s has a Spanish caption" % cue)
	TranslationServer.set_locale("en")

	var near: Dictionary=WorkshopAudio.layer_levels(1.5,6,2)
	var far: Dictionary=WorkshopAudio.layer_levels(0.5,6,2)
	check(near.machines>far.machines and near.movement>far.movement,"closer zoom brings machines and movement forward")
	check(near.room<far.room,"wide views keep the room tone more present")
	var idle: Dictionary=WorkshopAudio.layer_levels(1.0,0,0)
	check(idle.machines<=-60.0 and idle.movement<=-60.0,"no working machines or moving vehicles means silent layers")
	check(WorkshopAudio.layer_levels(1.0,12,0).machines<WorkshopAudio.layer_levels(1.0,1,0).machines,"a crowded floor sits each machine back")
	check(WorkshopAudio.layer_levels(1.0,40,0).machines>-60.0,"a very busy floor never disappears")
	var ducked: Dictionary=WorkshopAudio.layer_levels(1.0,8,3,true)
	var plain: Dictionary=WorkshopAudio.layer_levels(1.0,8,3,false)
	check(is_equal_approx(ducked.machines,plain.machines+WorkshopAudio.ALERT_DUCK_DB) and ducked.room<plain.room,"layers duck under an alert on a busy shift")
	var ceiling: float=-12.0
	check(near.machines<=ceiling and near.movement<=-14.0+0.001,"layers stay below the alert and effect cues")

	var before: Dictionary={}
	for channel in WorkshopAudio.CHANNELS:
		var bus: int=AudioServer.get_bus_index(channel)
		AudioServer.set_bus_volume_db(bus,-5.0-float(before.size()))
		before[channel]=AudioServer.get_bus_volume_db(bus)
	audio.set_soundscape(1.4,10,4)
	audio.set_soundscape(0.6,0,0)
	for channel in before:
		check(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(channel))==before[channel],"soundscape leaves the %s channel volume alone" % channel)
	var panned: bool=false
	for child in audio.get_children():
		if child is AudioStreamPlayer2D or child is AudioStreamPlayer3D: panned=true
	for bus in AudioServer.bus_count:
		for effect in AudioServer.get_bus_effect_count(bus):
			if AudioServer.get_bus_effect(bus,effect) is AudioEffectPanner: panned=true
	check(not panned,"audio is non-spatial: no positional players and no panner")

	audio.queue_free()
	if failures.is_empty():
		print("PASS: audio events (%d captioned cues, layered soundscape)" % shown.size())
		quit(0)
	else:
		quit(1)
