extends "res://tests/test_case.gd"
## Adaptive soundscape control trace (#74 Stage 71), on the existing workshop_audio.gd. No audio is played or heard.
##
## ACC-2159  a deterministic wall-clock trace through choose_context and set_music_context: calm at t0,
##           three waiting at t2 is busy, a hold at t4 is pressure, the hold clears at t8 and the music
##           relaxes to calm only after six continuous calm seconds (t14), a pause at t15 is planning,
##           results at the close. A new risk during the relaxation cancels it and restarts the six seconds.
##           Each change is logged once; repeating a context, even inside the 1.25 s crossfade, logs nothing.
## ACC-2160  layer_levels oracle at zoom 1.3 with 3 machines and 2 vehicles: room -10 dB, machines -13 dB,
##           movement -14.8 dB; an alert ducks each active layer by 6 dB; no machines or vehicles is -60 dB.
##           These are internal gains, not measured loudness.
## ACC-2161  with Master and every channel muted, a fault still records its visible caption, and the layer
##           gains never change a channel volume set in Settings.
## Limitation: headless; no player exists, so crossfade gain curves, clicks and loop seams need a human listen.

const WorkshopAudio=preload("res://game/audio/workshop_audio.gd")
const STEP=0.25

var proved: Array[String]=[]

func near(a: float, b: float) -> bool: return absf(a-b)<0.001

## Floor reading the script gives at wall time t (the reading holds over [t, t+STEP)).
func trace_reading(t: float, risk_at: float) -> Dictionary:
	if t>=risk_at and t<risk_at+1.0: return {"hold":true}
	if t>=4.0 and t<8.0: return {"hold":true}
	if t>=2.0 and t<4.0: return {"waiting":3}
	return {}

## Runs the trace and returns {time: context} for every step, plus the audio node for its log.
func run_trace(risk_at: float, until: float, pause_at: float=15.0) -> Array:
	var audio=WorkshopAudio.new()
	root.add_child(audio)
	var states: Dictionary={}
	var t: float=0.0
	audio.set_music_context(audio.choose_context("shift",trace_reading(0.0,risk_at),0.0))
	states[0.0]=audio.music_context
	while t<until:
		var base: String="results" if t>=pause_at+2.0 else ("planning" if t>=pause_at else "shift")
		var context: String=audio.choose_context(base,trace_reading(t,risk_at),STEP)
		t+=STEP
		audio.set_music_context(context)
		states[t]=audio.music_context
	return [states,audio]

func run() -> void:
	# ACC-2159: the plain trace (no extra risk).
	var result: Array=run_trace(99.0,18.0)
	var states: Dictionary=result[0]
	var audio=result[1]
	check(states[0.0]=="calm" and states[2.0]=="calm" and states[2.25]=="busy","t2 three waiting turns busy at once: "+states[2.25])
	check(states[4.25]=="pressure","t4 an unresolved hold is pressure at once")
	check(states[13.75]=="pressure" and states[14.0]=="calm","calm returns only after 6 continuous calm seconds: t13.75 %s, t14 %s" % [states[13.75],states[14.0]])
	check(states[15.25]=="planning","a pause at t15 is planning")
	check(states[17.25]=="results","the close is results")
	var journey: Array=audio.music_log.map(func(entry): return entry.context)
	check(journey==["calm","busy","pressure","calm","planning","results"],"each change is logged once: "+str(journey))
	var logged: int=audio.music_log.size()
	audio.set_music_context("results")
	audio.set_music_context("results")
	check(audio.music_log.size()==logged,"repeating the playing context, as each frame of a crossfade does, logs nothing")
	audio.queue_free()
	# ACC-2159: a new risk at t11 (one second) cancels the relaxation; calm then needs 6 s from t12.
	result=run_trace(11.0,19.0,30.0)
	states=result[0]
	check(states[11.25]=="pressure" and states[14.0]=="pressure","a new risk at t11 cancels the relaxation that would have ended at t14")
	check(states[17.75]=="pressure" and states[18.0]=="calm","after the risk clears at t12, calm returns at t18: t17.75 %s, t18 %s" % [states[17.75],states[18.0]])
	result[1].queue_free()
	proved.append("ACC-2159 control trace calm/busy/pressure/relax/planning/results, risk cancels relaxation, one log per change")

	# ACC-2160: the layer gain oracle, worked by hand from the formula's end points.
	var busy: Dictionary=WorkshopAudio.layer_levels(1.3,3,2)
	check(near(busy.room,-10.0) and near(busy.machines,-13.0) and near(busy.movement,-14.8),"zoom 1.3, 3 machines, 2 vehicles: "+str(busy))
	var ducked: Dictionary=WorkshopAudio.layer_levels(1.3,3,2,true)
	check(near(ducked.room,-16.0) and near(ducked.machines,-19.0) and near(ducked.movement,-20.8),"an alert ducks each active layer by 6 dB: "+str(ducked))
	var empty: Dictionary=WorkshopAudio.layer_levels(1.3,0,0,true)
	check(near(empty.machines,-60.0) and near(empty.movement,-60.0),"no machines or vehicles is -60 dB, alert or not")
	proved.append("ACC-2160 layer gain oracle -10/-13/-14.8 dB, duck -6, silent -60")

	# ACC-2161: muting never hides a warning, and the layers never touch Settings volumes.
	var muted=WorkshopAudio.new()
	root.add_child(muted)
	var buses: Array=["Master"]+WorkshopAudio.CHANNELS.keys()
	var workshop: int=AudioServer.get_bus_index("Workshop")
	AudioServer.set_bus_volume_db(workshop,-12.0)
	for bus in buses: AudioServer.set_bus_mute(AudioServer.get_bus_index(bus),true)
	muted.set_music_context("pressure")
	muted.play_cue("fault")
	muted.set_music_context("calm")
	var shown: Dictionary=muted.cue_log.back() if not muted.cue_log.is_empty() else {}
	check(shown.get("cue","")=="fault" and not str(shown.get("text","")).is_empty(),"every bus muted mid-transition: the fault still shows its caption "+str(shown))
	muted.set_soundscape(1.3,3,2)
	check(near(AudioServer.get_bus_volume_db(workshop),-12.0),"the layer gains leave the Workshop volume set in Settings alone")
	for bus in buses: AudioServer.set_bus_mute(AudioServer.get_bus_index(bus),false)
	AudioServer.set_bus_volume_db(workshop,0.0)
	muted.queue_free()
	proved.append("ACC-2161 muted fault captioned, Settings volumes untouched")
	await process_frame
	if failures.is_empty():
		print("PASS: soundscape trace %d checks: %s." % [checks,"; ".join(proved)])
		quit(0)
	else:
		print("FAIL: %d of %d soundscape trace checks failed." % [failures.size(),checks])
		quit(1)
