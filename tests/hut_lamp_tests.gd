extends "res://tests/test_case.gd"
## ACC-6361 (#1714): in the first shift the player may put a lamp in a box that nobody asked for. It costs money and no
## time, nothing promises a reward, and only who did it gets the phone call at the end of the shift.
const L=preload("res://game/ui/localization.gd")

func settle(frames: int=4) -> void:
	for frame in frames: await process_frame

func play(game, until: Callable) -> void:
	for tick in 400:
		if until.call(): return
		if not game.running: game.toggle_run()
		game.accumulator=game.SECONDS_PER_TICK
		game._process(0.0)
		game.shell._process(0.0)
	check(false,"the shift goes on")

## The first shift up to the question about the lamp.
func to_the_box(game, take_order: bool, answer: bool=true) -> void:
	var shell=game.shell
	shell.start_guide()
	game.selected_station=1
	game.model.place(1,Vector2i(4,3),1)
	shell._process(0.0)
	check(not shell.lamp_open(),"the lesson comes first")
	play(game,func(): return shell.guide_step==4)
	game.show_report()
	game.report_panel.hide()
	shell.update_guide()
	check(shell.extra_order_open() and not shell.lamp_open(),"one question at a time")
	if not answer: return
	(shell.guide_take if take_order else shell.guide_refuse).pressed.emit()
	await settle()
	check(shell.lamp_open() and not shell.extra_order_open(),"then the lamp")

## One press answers one question: a second Enter or a double click after "Say no" leaves the lamp alone.
func pressed_twice(game) -> void:
	var shell=game.shell
	for way in ["Enter","click"]:
		await to_the_box(game,false,false)
		var at: Vector2=shell.guide_refuse.get_global_rect().get_center()
		shell.guide_refuse.grab_focus()
		for turn in 2:
			for down in [true,false]:
				var event: InputEvent=InputEventKey.new() if way=="Enter" else InputEventMouseButton.new()
				if way=="Enter": event.keycode=KEY_ENTER
				else:
					event.button_index=MOUSE_BUTTON_LEFT
					event.position=at
					event.global_position=at
					event.double_click=down and turn==1
				event.pressed=down
				root.push_input(event)
				await settle(2)
		check(shell.lamp_open() and not shell.extra_order_open(),way+": the second press does not answer the lamp")
		if way=="click": continue
		check(root.gui_get_focus_owner()==shell.guide_text,"the keyboard stands on the new question: %s" % root.gui_get_focus_owner())
		game.hud.update_focus_chain()
		check(shell.guide_text.get_node(shell.guide_text.focus_next)==shell.guide_take,"and Tab goes on to its first answer")

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var shell=game.shell
	await pressed_twice(game)
	var kept: Dictionary={}
	for lamp in [true,false]:
		await to_the_box(game,false)
		check(shell.guide_text.text.begins_with("Nobody asked for this") and shell.guide_text.text.contains("$40") and shell.guide_text.text.contains("nobody will pay you"),"the card says what it costs and promises nothing: "+shell.guide_text.text)
		check(shell.guide_take.text=="Put a lamp in the box" and shell.guide_refuse.text=="Send it as it is" and game.foreman.target().kind=="none" and game.foreman.speech()=="","nothing points at one of the two answers")
		game.hud.update_focus_chain()
		for button in [shell.guide_take,shell.guide_refuse]: check(button.is_visible_in_tree() and button.focus_mode==Control.FOCUS_ALL,"the keyboard reaches both")
		var cash: float=game.model.s.cash
		(shell.guide_take if lamp else shell.guide_refuse).pressed.emit()
		await settle()
		check(game.model.s.cash==cash-(40.0 if lamp else 0.0) and not shell.lamp_open() and not shell.guide_take.visible,"it is paid once, and the question is gone")
		shell.answer_lamp(true)
		check(game.model.s.cash==cash-(40.0 if lamp else 0.0),"a second answer counts for nothing")
		game.save_game(1)
		shell.start_guide()
		game.load_game(1)
		await settle()
		check(game.model.s.workshop_guide.get("lamp")==lamp,"a save keeps the answer")
		for path in game.slot_paths(1): DirAccess.remove_absolute(path)
		check(shell.hut_call()=="","nobody calls before the end")
		play(game,func(): return game.session_ended())
		kept[lamp]=[game.model.on_time(),game.model.s.late,game.model.s.minute]
		game.report_panel.hide()
		game.show_report()
		await settle()
		var call: Array=game.session_panels.comparison.find_children("HutCall","Label",true,false)
		check(call.size()==int(lamp),"only the lamp brings the call: %d" % call.size())
		if lamp: check(call[0].is_visible_in_tree() and call[0].get_index()==0 and call[0].text==shell.hut_call() and call[0].text.contains("two walkers"),"it is the first thing on the report")
	check(kept[true]==kept[false] and kept[true][0]==8,"the lamp changes no delivery: %s" % [kept])
	# Who runs on without an answer sends the box as it is.
	await to_the_box(game,true)
	play(game,func(): return game.model.s.jobs[0].finished>=0)
	shell.update_guide()
	check(not shell.lamp_open() and not shell.guide_take.visible and not game.model.s.workshop_guide.has("lamp"),"when the box has left the question is over")
	var bad: Dictionary=game.model.s.duplicate(true)
	check(game.model.WorkshopGuideState.valid(bad,480),"the shift itself is good")
	bad.workshop_guide.lamp="yes"
	check(not game.model.WorkshopGuideState.valid(bad,480),"a save with another answer is refused")
	# The extra order makes nine: the goal stays the eight that the shift began with, on the card and in the music.
	for locale in ["en","es"]:
		L.select_locale(locale)
		await to_the_box(game,true)
		play(game,func(): return game.session_ended())
		shell.update_guide()
		check(game.model.s.jobs.size()==9 and game.model.on_time()==8,"fixture: eight of nine are kept")
		check(shell.guide_goal.text==("Goal: 8 orders on time.\nSo far: 8" if locale=="en" else "Meta: 8 pedidos a tiempo.\nDe momento: 8"),"the goal is reached: "+shell.guide_goal.text)
		check(game.shift_succeeded() and game.report_dialogs.onward().earned,"and the end sounds and reads like it")
		game.model.s.jobs[1].finished=int(game.model.s.jobs[1].due)+1
		check(not game.shift_succeeded(),"a second late order is one too many")
	L.select_locale("es")
	await to_the_box(game,false)
	check(shell.guide_text.text.begins_with("Nadie ha pedido esto"),"in Spanish too: "+shell.guide_text.text)
	shell.answer_lamp(true)
	play(game,func(): return game.session_ended())
	check(shell.hut_call().contains("dos excursionistas"),shell.hut_call())
	L.select_locale("en")
	if failures.is_empty(): print("PASS: hut lamp %d checks: ACC-6361" % checks)
	quit(0 if failures.is_empty() else 1)
