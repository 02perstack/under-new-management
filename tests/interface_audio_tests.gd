extends "res://tests/test_case.gd"
## Interface sounds and the scripted score journey in the real game (main.tscn), headless.
##
## ACC-970 #226  buttons, panels, confirmations and refusals each ask for their own cue, one per action.
## ACC-971 #226  every interface cue plays on the UI bus, which the UI volume setting controls.
## ACC-972 #74   the score has planning and success states.
## ACC-973 #74   a scripted session records the transitions menu, planning, running, risk, success.
## Limitation: headless runs prove which cue and score state are asked for, not how they sound.

const WorkshopAudio=preload("res://game/audio/workshop_audio.gd")

var game

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

## Clears the log and lets the per-cue spacing and the click quiet time pass.
func fresh() -> void:
	await settle()
	OS.delay_msec(220)
	game.workshop_audio.interface_log.clear()

func heard(expected: Array, label: String) -> void:
	await settle()
	check(game.workshop_audio.interface_log==expected,"%s sounds %s, heard %s" % [label,str(expected),str(game.workshop_audio.interface_log)])

func button_named(parent: Node, text: String) -> Button:
	for button in parent.find_children("*","Button",true,false):
		if button.text==text: return button
	return null

func run() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	if game.shell.is_open(): game.shell.enter_session()
	await interface_sounds()
	await score_journey()
	game.queue_free()
	await settle()
	if failures.is_empty():
		print("PASS: interface sounds and score journey, %d checks." % checks)
		quit(0)
	else:
		quit(1)

func interface_sounds() -> void:
	await fresh()
	game.floor_cursor_button.pressed.emit()
	await heard(["ui"],"a floor button")
	game.floor_camera.set_keyboard_floor(false,false)
	game.shell.open_pause()
	await fresh()
	button_named(game.shell.menu_box,"Resume").pressed.emit()
	await heard(["ui"],"a menu button")
	await fresh()
	game.crew_toggle.pressed.emit()
	await heard(["panel"],"a button that opens a panel")
	game.people_panel.hide()
	await fresh()
	var done: Array=[false]
	game.shell.show()
	game.shell.confirm_discard("Restart?",func(): done[0]=true)
	await heard(["panel"],"a confirmation dialog opening")
	await fresh()
	var dialog: ConfirmationDialog=game.shell.find_children("*","ConfirmationDialog",true,false).back()
	dialog.get_ok_button().pressed.emit()
	await heard(["confirm"],"confirming")
	check(done[0],"the confirmed action ran")
	game.shell.hide()
	await fresh()
	var off=Button.new()
	off.disabled=true
	game.ui.add_child(off)
	var click=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	off.gui_input.emit(click)
	await heard(["refuse"],"a disabled button")
	off.queue_free()
	await fresh()
	game.report_action(game.model.buy_spare) # the sample shift has no supply desk
	await heard(["refuse"],"a refused purchase")
	await fresh()
	game.load_game(2)
	await heard(["refuse"],"loading an empty slot")
	for cue in ["ui","panel","confirm","refuse"]:
		check(WorkshopAudio.cue_bus(cue)=="UI","%s plays on the UI bus" % cue)
	game.shell.settings.set_value("audio","ui",0)
	game.shell.apply_audio_settings()
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("UI")),"UI volume zero silences the interface cues")
	game.shell.settings.set_value("audio","ui",45)
	game.shell.apply_audio_settings()

func score_journey() -> void:
	var audio=game.workshop_audio
	game.reset_shift(false)
	audio.music_log.clear()
	audio.music_context=""
	game.shell.open_title()
	await settle()
	game.shell.enter_session()
	await settle()
	game.toggle_run()
	await settle()
	game.model.s.quality_hold=true
	await settle()
	game.running=false
	game.model.s.quality_hold=false
	for job in game.model.s.jobs:
		job.status="Delivered"
		job.finished=job.due
	game.model.s.completed=game.model.s.jobs.size()
	game.ghost=null
	check(game.session_ended() and game.shift_succeeded(),"the scripted shift ends with every order on time")
	await settle()
	var journey: Array=audio.music_log.map(func(entry): return entry.context)
	print("SCORE JOURNEY ",journey)
	check(journey==["menu","planning","busy","pressure","success"],"menu, planning, running, risk, success: "+str(journey))
	game.model.s.jobs[0].finished=game.model.s.jobs[0].due+1
	await settle()
	check(audio.music_context=="results","a shift with a late order ends on the results music")
	for context in ["planning","success"]:
		var layer: Dictionary=WorkshopAudio.LAYERS[context]
		check(WorkshopAudio.LAYERS.keys().filter(func(other): return WorkshopAudio.LAYERS[other]==layer).size()==1,"%s is its own score state" % context)
