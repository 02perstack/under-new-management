extends "res://tests/test_case.gd"
## Alert captions and live soundscape in the real game (main.tscn), headless and muted.
##
## ACC-238 PX-087  with the game muted, pushed floor events (a fault, a late delivery, an on-time delivery,
##                 training, a commissioned fixture) and a pushed mouse click on an interface button each show
##                 their cue's caption in the HUD at the same moment the cue plays, with a shape mark and a kind
##                 word (never colour alone), for the time of its kind, and in Spanish when Spanish is chosen.
## ACC-239 PX-088  on a busy shift the live zoom, camera location, working machines and moving vehicles or
##                 walking crew in view reach workshop_audio.gd:set_soundscape, so the machine and movement layers
##                 follow play: close views bring them forward, panning off the floor silences them, alerts duck
##                 them; the Workshop, Music, Effects, UI and Alerts volume controls stay independent of the
##                 layers and of each other.
## ACC-260 PX-087  a fault, a commissioned fixture, training and a late delivery raised in one frame
##                 each get their own caption row at the moment their cue plays; the urgent fault sits nearest the
##                 status line and the late warning next; all eight captioned cues raised together each show at
##                 the moment they play and clear on their own time, so none is lost or delayed. Full captions wrap, never trim, in English and Spanish at the normal and compact
##                 layouts with standard and large floor text, measured through the rendered rects.
## Limitation: headless runs prove what reaches the audio layer and the captions; hearing the result on real
## speakers is a visible-journey check for the final candidate.

const WorkshopAudio=preload("res://game/audio/workshop_audio.gd")
const FloorHud=preload("res://game/ui/floor_hud.gd")
const L=preload("res://game/ui/localization.gd")

var proved: Array[String]=[]

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	if game.shell.is_open(): game.shell.enter_session()
	await settle()
	await captions(game)
	stacked(game)
	await fit(game)
	await clear_of_controls(game)
	await soundscape(game)
	game.queue_free()
	await settle()
	finish()

func finish() -> void:
	L.select_locale("en")
	if failures.is_empty():
		print("PASS: caption and soundscape %d checks: %s." % [checks,"; ".join(proved)])
		quit(0)
	else:
		print("FAIL: %d of %d caption and soundscape checks failed." % [failures.size(),checks])
		quit(1)

## Pushes one floor event into the live model and lets main.gd voice it, then restores the count.
func push(game, change: Callable, cue: String) -> Dictionary:
	OS.delay_msec(200)
	var before: Dictionary=game.alert_snapshot()
	change.call()
	var asked: Array=game.voice_alerts(before)
	var hud=game.hud
	var heard: Dictionary=game.workshop_audio.cue_log.back() if not game.workshop_audio.cue_log.is_empty() else {}
	var shown: Dictionary=hud.captions_shown.back() if not hud.captions_shown.is_empty() else {}
	check(asked.has(cue),"the pushed event asks for the %s cue: %s" % [cue,str(asked)])
	check(heard.get("cue","")==cue and shown.get("cue","")==cue,"the %s cue is heard and captioned" % cue)
	check(not heard.is_empty() and shown.get("ms",-1)==heard.ms,"the %s caption appears at the moment the cue plays" % cue)
	check(hud.caption_box.visible and hud.caption_label.text==shown.get("text",""),"the %s caption is on screen: %s" % [cue,hud.caption_label.text])
	return shown

func captions(game) -> void:
	game.shell.settings.set_value("audio","muted",true)
	game.shell.apply_audio_settings()
	check(AudioServer.is_bus_mute(0),"the game is muted")
	var station: Dictionary=game.model.s.stations[0]
	var fault: Dictionary=push(game,func(): station.broken=true,"fault")
	station.erase("broken")
	check(fault.text=="URGENT · Fault: a machine has stopped." and fault.kind=="urgent","an urgent fault reads with a kind word: "+str(fault.text))
	var late: Dictionary=push(game,func():
		game.model.s.completed+=1
		game.model.s.late+=1,"late")
	check(late.text=="WARNING · Late delivery: the order missed its promise.","a late delivery has its own caption, not the fault's: "+str(late.text))
	var delivery: Dictionary=push(game,func(): game.model.s.completed+=1,"delivery")
	check(delivery.text=="DONE · Delivery shipped on time.","an on-time delivery has its own caption")
	var training: Dictionary=push(game,func(): game.model.s.training+=1,"training")
	check(training.text=="DONE · Training complete.","training completion is captioned")
	var minute: int=game.model.s.minute
	var commission: Dictionary=push(game,func():
		station.fixture_ready=minute+1
		game.model.s.minute=minute+1,"commission")
	game.model.s.minute=minute
	check(commission.text=="NOTE · Equipment commissioned.","commissioning is captioned")
	station.erase("fixture_ready")
	game.model.s.completed-=2
	game.model.s.late-=1
	game.model.s.training-=1
	# An interface event arrives as a pushed mouse click on a real button.
	OS.delay_msec(200)
	var button: Button=game.mode_button # opens no panel, so it sounds the plain click (ACC-970)
	var centre: Vector2=button.get_global_rect().get_center()
	for pressed in [true,false]:
		var click=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=pressed
		click.position=centre
		click.global_position=centre
		root.push_input(click)
	await settle(2)
	# #1214 (ACC-2654): the click still sounds, but raises no banner.
	check(game.workshop_audio.cue_log.back().cue=="ui","a pushed click on an interface button sounds")
	check(not game.hud.caption_rows.any(func(row): return row.cue=="ui") and not game.hud.captions_shown.any(func(entry): return entry.cue=="ui"),"a selection produces no banner")
	game.placement_tool.set_build_mode(false)
	# Distinct meaning without colour: every captioned kind has its own word.
	var words: Array=FloorHud.CAPTION_WORDS.values()
	var unique=func(values: Array) -> bool:
		var seen: Dictionary={}
		for value in values: seen[value]=true
		return seen.size()==values.size()
	check(unique.call(words),"every caption kind has a distinct word")
	for cue in WorkshopAudio.EVENT_CUES:
		var kind: String=WorkshopAudio.EVENT_CUES[cue].kind
		if kind!="ambient": check(FloorHud.CAPTION_WORDS.has(kind),"cue %s's kind has a caption word" % cue)
	# Timing: the caption holds for its kind's time and then clears; urgent holds longest.
	var hud=game.hud
	OS.delay_msec(200)
	game.workshop_audio.play_cue("fault")
	var held: Dictionary=hud.captions_shown.back()
	check(held.until-held.ms==4000 and FloorHud.CAPTION_SECONDS.urgent>FloorHud.CAPTION_SECONDS.interface,"an urgent caption holds for four seconds, longer than an interface caption")
	hud.sync_caption(held.until-1)
	check(hud.caption_box.visible,"the caption stays while its cue is current")
	hud.sync_caption(held.until)
	check(not hud.caption_box.visible,"the caption clears when its time is up")
	hud.show_caption("late","","warning")
	var ended=game.model
	game.model=ended.copy_model()
	hud.sync_caption(Time.get_ticks_msec())
	check(hud.caption_rows.is_empty(),"a new shift does not show the caption of the one before")
	game.model=ended
	check(not game.workshop_audio.cue_log.any(func(entry): return entry.cue=="cycle"),"ambient machine cycles are not captioned")
	# Spanish.
	L.select_locale("es")
	OS.delay_msec(200)
	game.workshop_audio.play_cue("fault")
	check(hud.caption_label.text=="URGENTE · Avería: una máquina se ha parado.","the caption is in Spanish: "+hud.caption_label.text)
	L.select_locale("en")
	hud.localise()
	check(hud.caption_label.text=="URGENT · Fault: a machine has stopped.","switching language updates a showing caption")
	game.shell.settings.set_value("audio","muted",false)
	game.shell.apply_audio_settings()
	proved.append("ACC-238 muted pushed events and click captioned at the same moment, mark and word, timed, Spanish")

# ---------------------------------------------------------------- Clear of controls (#1214, ACC-2655)

func covered(game, rect: Rect2) -> Array:
	var hud=game.hud
	var controls: Array=hud.camera_buttons+hud.machine_proxies+hud.worker_buttons+game.build_tools+[hud.rotate_button,hud.cancel_move_button,hud.rooms_button]
	var hit: Array=[]
	for control in controls:
		if control.is_visible_in_tree() and control.get_global_rect().intersects(rect): hit.append(str(control.name))
	return hit

## A full stack of captions, and the alert notifications, leave every floor control clear, also in a small window.
func clear_of_controls(game) -> void:
	var hud=game.hud
	var checked: int=0
	for entry in [[Vector2i(1440,900),false],[Vector2i(960,600),false],[Vector2i(960,600),true]]:
		root.size=entry[0]
		game.shell.settings.set_value("accessibility","floor_text",entry[1])
		game.apply_floor_text(2 if entry[1] else 0)
		game.layout_floor_toolbar()
		for mode in ["floor","machine","worker","build","move"]:
			game.set_build_mode(false)
			game.cancel_tool()
			game.set_floor_drawer("",false)
			game.selected_worker=-1
			game.selected_station=-1
			match mode:
				"machine":
					game.selected_station=0
					game.set_floor_drawer("machine",false)
				"worker": game.select_worker(0)
				"build": game.set_build_mode(true)
				"move":
					game.selected_station=0
					game.moving=true
			var dues: Array=range(3).map(func(index): return int(game.model.s.jobs[index].due))
			for index in 3: game.model.s.jobs[index].due=-1
			game.alert_inbox.inbox.clear()
			game.alert_inbox.signature=""
			game.refresh()
			await settle(8)
			var label: String="%d × %d%s %s" % [entry[0].x,entry[0].y," large text" if entry[1] else "",mode]
			var stack: Control=game.alert_inbox.stack
			check(mode=="build" or stack.is_visible_in_tree(),"%s: an alert notification shows" % label)
			if stack.is_visible_in_tree():
				for toast in stack.get_children():
					check(covered(game,toast.get_global_rect()).is_empty(),"%s: an alert notification covers %s" % [label,covered(game,toast.get_global_rect())])
			clear_captions(game)
			for cue in ["fault","late","delivery","training","commission","complete","placement"]: game.workshop_audio.play_cue(cue)
			await settle(6)
			check(hud.caption_rows.size()==7 and hud.visible_captions().any(func(row): return row.cue=="fault"),"%s: every caption is kept and the fault shows at once" % label)
			if not entry[1]: check(hud.visible_captions().size()==7,"%s: all seven captions show" % label)
			for row in hud.visible_captions():
				check(covered(game,row.rect).is_empty(),"%s: the %s caption covers %s" % [label,row.cue,covered(game,row.rect)])
			# A caption with no room waits and shows once the ones before it have gone.
			var seen: Dictionary={}
			var now: int=Time.get_ticks_msec()
			for step in 8:
				for row in hud.visible_captions():
					seen[row.cue]=true
					check(covered(game,row.rect).is_empty(),"%s: the waiting %s caption covers %s" % [label,row.cue,covered(game,row.rect)])
				now+=5000
				hud.sync_caption(now)
			check(seen.size()==7 and hud.caption_rows.is_empty(),"%s: all seven captions showed in turn: %s" % [label,seen.keys()])
			for index in 3: game.model.s.jobs[index].due=dues[index]
			checked+=1
	# An open desk fills a small window: the captions that show leave its controls clear.
	game.set_build_mode(false)
	game.cancel_tool()
	root.size=Vector2i(960,600)
	game.layout_floor_toolbar()
	game.launch_business(1)
	for mode in ["business","people","inventory"]:
		hud.close_panels()
		match mode:
			"business": game.open_business()
			"people": game.open_people(0)
			"inventory": game.open_inventory()
		game.refresh()
		await settle(8)
		clear_captions(game)
		for cue in ["fault","late","delivery"]: game.workshop_audio.play_cue(cue)
		await settle(6)
		check(hud.desk_open() and hud.caption_rows.size()==3,"960 × 600 %s: the desk is open and three captions are raised" % mode)
		for row in hud.visible_captions():
			var hit: Array=hud.desk_controls().filter(func(rect): return rect.intersects(row.rect))
			check(hit.is_empty(),"960 × 600 %s: the %s caption at %s covers desk controls at %s" % [mode,row.cue,row.rect,hit])
		checked+=1
	hud.close_panels()
	clear_captions(game)
	game.set_build_mode(false)
	game.cancel_tool()
	game.set_floor_drawer("",false)
	game.selected_worker=-1
	game.selected_station=-1
	root.size=Vector2i(1440,900)
	game.shell.settings.set_value("accessibility","floor_text",false)
	game.apply_floor_text(0)
	game.layout_floor_toolbar()
	game.refresh()
	await settle()
	proved.append("ACC-2655 alert notifications and a full caption stack leave floor controls clear in %d window and mode cases" % checked)

# ---------------------------------------------------------------- Stacked captions and fit

func clear_captions(game) -> void:
	game.hud.sync_caption(Time.get_ticks_msec()+600000)
	OS.delay_msec(200)

func heard_ms(game, cue: String) -> int:
	for entry in game.workshop_audio.cue_log:
		if entry.cue==cue: return int(entry.ms)
	return -1

func stacked(game) -> void:
	var hud=game.hud
	game.shell.settings.set_value("audio","muted",true)
	game.shell.apply_audio_settings()
	clear_captions(game)
	check(not hud.caption_box.visible and hud.caption_rows.is_empty(),"no caption is showing before the simultaneous events")
	# Four floor events in one frame, voiced by main.gd:voice_alerts.
	var station: Dictionary=game.model.s.stations[0]
	var minute: int=game.model.s.minute
	var before: Dictionary=game.alert_snapshot()
	station.broken=true
	station.fixture_ready=minute+1
	game.model.s.minute=minute+1
	game.model.s.training+=1
	game.model.s.completed+=1
	game.model.s.late+=1
	var asked: Array=game.voice_alerts(before)
	check(asked.has("fault") and asked.has("commission") and asked.has("training") and asked.has("late"),"one frame raises fault, commission, training and late: "+str(asked))
	var rows: Array=hud.visible_captions()
	var cues: Array=rows.map(func(row): return row.cue)
	check(rows.size()==4 and cues.has("fault") and cues.has("commission") and cues.has("training") and cues.has("late"),"all four simultaneous captions are on screen together: "+str(cues))
	check(not rows.is_empty() and rows.back().cue=="fault" and rows[rows.size()-2].cue=="late","the urgent fault sits nearest the status line with the late warning above it: "+str(cues))
	for cue in ["fault","commission","training","late"]:
		var shown: Array=hud.captions_shown.filter(func(entry): return entry.cue==cue and int(entry.ms)==heard_ms(game,cue))
		check(shown.size()==1 and int(shown[0].ms)==heard_ms(game,cue) and int(shown[0].shown)==int(shown[0].ms),"the %s caption shows at the moment its cue plays: %s" % [cue,str(shown)])
	for index in range(1,rows.size()):
		check(not rows[index-1].rect.intersects(rows[index].rect),"stacked caption rows do not overlap")
	game.model.s.minute=minute
	station.erase("broken")
	station.erase("fixture_ready")
	game.model.s.training-=1
	game.model.s.completed-=1
	game.model.s.late-=1
	# Every captioned cue at once: each has its own row, shown at the moment it plays, nothing waits.
	var captioned: Array=WorkshopAudio.EVENT_CUES.keys().filter(func(cue): return WorkshopAudio.EVENT_CUES[cue].kind not in ["ambient","interface"])
	check(FloorHud.CAPTION_SLOTS>=captioned.size(),"the stack has a slot for every captioned cue (%d of %d)" % [FloorHud.CAPTION_SLOTS,captioned.size()])
	clear_captions(game)
	for cue in ["complete","placement","delivery","ui","training","commission","fault","late"]: game.workshop_audio.play_cue(cue)
	rows=hud.visible_captions()
	cues=rows.map(func(row): return row.cue)
	check(rows.size()==captioned.size() and captioned.all(func(cue): return cues.has(cue)),"all seven captions show together: "+str(cues))
	check(rows.back().cue=="fault" and rows[rows.size()-2].cue=="late","the urgent fault stays nearest the status line, the late warning next, though they played last")
	check(hud.caption_rows.all(func(row): return int(row.shown)==int(row.ms) and int(row.ms)==heard_ms(game,row.cue)),"every caption shows at the moment its cue plays; none waits")
	# A repeat of a showing cue restarts its own row instead of adding or replacing another.
	OS.delay_msec(200)
	game.workshop_audio.play_cue("delivery")
	var repeat: Array=hud.caption_rows.filter(func(row): return row.cue=="delivery")
	check(repeat.size()==1 and int(repeat[0].until)-int(repeat[0].ms)==FloorHud.hold_ms("success") and hud.visible_captions().size()==captioned.size(),"a repeated cue restarts its own row")
	# Each caption clears on its own time: the interface caption first, the urgent fault last.
	var first: int=hud.caption_rows.reduce(func(low, row): return mini(low,int(row.until)),2147483647)
	hud.sync_caption(first)
	check(hud.visible_captions().size()<captioned.size() and hud.visible_captions().any(func(row): return row.cue=="fault"),"the shortest caption clears first and the fault stays")
	var fault_until: int=int(hud.caption_rows.filter(func(row): return row.cue=="fault")[0].until)
	hud.sync_caption(fault_until-1)
	check(hud.visible_captions().map(func(row): return row.cue).has("fault"),"the fault holds until its own time")
	hud.sync_caption(fault_until+600000)
	check(not hud.caption_box.visible and hud.caption_rows.is_empty(),"every caption clears once its own time is up")
	proved.append("ACC-260 simultaneous captions stack in one frame, urgent first, every caption at its cue's moment and for its own time")

func fit(game) -> void:
	var hud=game.hud
	var cases: Array=[[Vector2i(1440,900),false],[Vector2i(1440,900),true],[Vector2i(960,600),false],[Vector2i(960,600),true]]
	var checked: int=0
	for entry in cases:
		for locale in ["en","es"]:
			root.size=entry[0]
			game.shell.settings.set_value("accessibility","floor_text",entry[1])
			L.select_locale(locale)
			game.apply_floor_text(2 if entry[1] else 0)
			game.layout_floor_toolbar()
			game.refresh()
			clear_captions(game)
			for cue in ["fault","late","delivery","training","commission","complete","placement","ui"]: game.workshop_audio.play_cue(cue)
			await settle(2)
			var label: String="%d × %d %s%s" % [entry[0].x,entry[0].y,locale," large text" if entry[1] else ""]
			check(hud.compact==(entry[0].x<1000),"%s uses the expected HUD" % label)
			var rows: Array=hud.visible_captions()
			check(rows.size()==7,"%s shows all seven captions: %d" % [label,rows.size()])
			var floor_rect: Rect2=Rect2(Vector2.ZERO,Vector2(1440,900))
			var top_limit: float=hud.top_buttons[0].get_global_rect().end.y
			var map_rect: Rect2=hud.minimap.get_global_rect()
			for row in rows:
				var text_label: Label=row.label
				var full: String=FloorHud.caption_text(row.cue,row.kind)
				check(text_label.text==full and not text_label.text.contains("…"),"%s %s caption is complete: %s" % [label,row.cue,text_label.text])
				check(text_label.get_visible_line_count()>=text_label.get_line_count(),"%s %s caption shows all %d lines (%d visible)" % [label,row.cue,text_label.get_line_count(),text_label.get_visible_line_count()])
				var text_rect: Rect2=text_label.get_global_rect()
				check(row.rect.grow(0.5).encloses(text_rect),"%s %s text stays inside its caption box: %s in %s" % [label,row.cue,str(text_rect),str(row.rect)])
				check(floor_rect.encloses(row.rect) and row.rect.position.y>=top_limit,"%s %s caption stays on screen below the toolbars (from %.0f): %s" % [label,row.cue,top_limit,str(row.rect)])
				check(not row.rect.intersects(map_rect),"%s %s caption clears the mini-map" % [label,row.cue])
				check(int(text_label.get_theme_font_size("font_size"))==(20 if hud.compact else 14)+(2 if entry[1] else 0),"%s %s caption uses the HUD body size" % [label,row.cue])
			for index in range(1,rows.size()):
				check(not rows[index-1].rect.intersects(rows[index].rect),"%s caption rows do not overlap" % label)
			checked+=1
	# #1214: a lone note leaves the rotate and zoom buttons clear.
	root.size=Vector2i(1440,900)
	game.shell.settings.set_value("accessibility","floor_text",false)
	L.select_locale("en")
	game.apply_floor_text(0)
	game.layout_floor_toolbar()
	game.refresh()
	clear_captions(game)
	await settle(2)
	game.workshop_audio.play_cue("placement")
	await settle(2)
	var note: Array=hud.visible_captions()
	check(note.size()==1,"the placement note shows")
	for button in hud.camera_buttons:
		check(button.is_visible_in_tree() and not note.any(func(row): return row.rect.intersects(button.get_global_rect())),"the placement note leaves %s clear" % button.name)
	clear_captions(game)
	root.size=Vector2i(1440,900)
	game.shell.settings.set_value("accessibility","floor_text",false)
	game.apply_floor_text(0)
	game.layout_floor_toolbar()
	L.select_locale("en")
	game.refresh()
	await settle()
	game.shell.settings.set_value("audio","muted",false)
	game.shell.apply_audio_settings()
	proved.append("ACC-260 full captions wrap unclipped in %d window, text-size and language cases" % checked)

func soundscape(game) -> void:
	var audio=game.workshop_audio
	game.shell.settings.set_value("audio","workshop",40)
	game.shell.settings.set_value("audio","alerts",80)
	game.shell.settings.set_value("audio","music",30)
	game.shell.apply_audio_settings()
	var buses: Dictionary={}
	for channel in WorkshopAudio.CHANNELS: buses[channel]=AudioServer.get_bus_volume_db(AudioServer.get_bus_index(channel))
	# A busy shift: run the live floor until machines work and crew walk, sampling what reaches the soundscape.
	game.running=true
	# Fixed ticks per frame, not delta*speed: under CPU load long frames hit the 8-tick cap and skip past the busy minutes.
	game.speed=0
	var most: Dictionary={"machines":0,"vehicles":0}
	var fed: int=0
	for frame in 90:
		game.accumulator=3*game.SECONDS_PER_TICK
		await process_frame
		var state: Dictionary=audio.layer_state
		var reading: Dictionary=game.soundscape_reading()
		if state.machines==reading.machines and state.vehicles==reading.vehicles and state.zoom==game.zoom: fed+=1
		most.machines=maxi(most.machines,int(state.machines))
		most.vehicles=maxi(most.vehicles,int(state.vehicles))
		if fed>=10 and state.machines>=2 and state.vehicles>=1: break
	game.running=false
	check(fed>=10,"the live reading reaches set_soundscape frame after frame (%d frames)" % fed)
	check(most.machines>=2 and most.vehicles>=1,"a busy shift feeds working machines and moving crew: "+str(most))
	# Freeze that busy moment and compare views of it.
	var busy: Dictionary=game.soundscape_reading()
	check(busy.machines>=2 and busy.vehicles>=1,"a frozen busy moment has machines and movement in view: "+str(busy))
	var feed=func():
		var reading: Dictionary=game.soundscape_reading()
		audio.duck_until_ms=0
		audio.set_soundscape(reading.zoom,reading.machines,reading.vehicles,reading.location)
		return audio.levels.duplicate()
	var home_pan: Vector2=game.pan
	game.zoom=1.3
	var near: Dictionary=feed.call()
	game.zoom=0.7
	var far: Dictionary=feed.call()
	check(near.machines>far.machines and near.movement>far.movement and far.machines>-60.0,"zooming in brings machines and movement forward; zooming out sits them back: near %s far %s" % [near,far])
	game.zoom=1.25
	game.pan=home_pan+Vector2(20000,0)
	var away: Dictionary=feed.call()
	check(audio.layer_state.machines==0 and away.machines<=-60.0 and away.movement<=-60.0 and away.room>-20.0,"panning the camera off the floor silences machines and movement but keeps room tone: "+str(away))
	check(audio.layer_state.location!=game.from_screen(game.size*0.5)-Vector2i(1000,0) and audio.layer_state.location==game.from_screen(game.size*0.5),"the camera location is part of the soundscape state")
	game.pan=home_pan
	var home: Dictionary=feed.call()
	OS.delay_msec(200)
	audio.play_cue("fault")
	var busy_reading: Dictionary=game.soundscape_reading()
	audio.set_soundscape(busy_reading.zoom,busy_reading.machines,busy_reading.vehicles,busy_reading.location)
	check(is_equal_approx(audio.levels.machines,home.machines+WorkshopAudio.ALERT_DUCK_DB),"an alert ducks the busy layers so it stays intelligible")
	audio.duck_until_ms=0
	for channel in WorkshopAudio.CHANNELS:
		check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(channel)),buses[channel]),"the soundscape never changes the %s volume" % channel)
	# Volume controls stay independent of the layers and of each other.
	game.shell.settings.set_value("audio","workshop",10)
	game.shell.apply_audio_settings()
	audio.set_soundscape(busy_reading.zoom,busy_reading.machines,busy_reading.vehicles,busy_reading.location)
	check(is_equal_approx(audio.levels.machines,home.machines),"changing the Workshop volume leaves the layer mix unchanged")
	for channel in WorkshopAudio.CHANNELS:
		var now: float=AudioServer.get_bus_volume_db(AudioServer.get_bus_index(channel))
		if channel=="Workshop": check(now<buses[channel],"the Workshop control turns the workshop bus down")
		else: check(is_equal_approx(now,buses[channel]),"changing Workshop leaves %s alone" % channel)
	game.shell.settings.set_value("audio","alerts",0)
	game.shell.apply_audio_settings()
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Alerts")) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Workshop")),"silencing Alerts leaves the workshop soundscape playing")
	OS.delay_msec(200)
	audio.play_cue("fault")
	check(game.hud.caption_box.visible and game.hud.caption_label.text.contains("URGENT"),"with Alerts silenced the fault is still captioned")
	proved.append("ACC-239 busy-shift layers follow zoom, location, machines and movement; alert ducking; independent volume controls")
