extends "res://tests/test_case.gd"
## ACC-6870 (#1688): one failed bearing ring with three marks: turned, seen, described in words and linked to a cause, with keys.
const Ui=preload("res://game/ui/failed_part_ui.gd")
const Part=preload("res://game/sim/failed_part.gd")
const Text=preload("res://game/sim/module_text.gd")
const L=preload("res://game/ui/localization.gd")
const Shell=preload("res://game/ui/shell.gd")

var game

func settle() -> void:
	for frame in 3: await process_frame

func link(node_name: String) -> Button:
	for b in game.report_links.get_children()+[game.session_panels.primary_action]: if b is Button and b.name==node_name and not b.is_queued_for_deletion(): return b
	return null

func press(node_name: String) -> void:
	var button: Button=link(node_name)
	check(button!=null,"the page offers "+node_name)
	if button!=null: button.pressed.emit()
	await settle()

func ring() -> Control:
	for child in game.session_panels.briefing.get_children():
		if child.name=="Ring" and not child.is_queued_for_deletion(): return child
	return null

func run() -> void:
	L.install()
	L.select_locale("en")
	content()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	await screen()
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: %d failed part checks: three marks, each turned to and linked to a cause." % checks)
	quit(0 if failures.is_empty() else 1)

func content() -> void:
	check(Part.SIGNS.size()==3 and Part.SIGNS.map(func(s): return s.cause).all(func(c): return c in Part.CAUSES),"three marks, each with a cause")
	var seen: Dictionary={}
	for turn in Part.STEPS:
		var sign: Dictionary=Part.facing(turn)
		if not sign.is_empty(): seen[sign.id]=true
		check(Part.SIGNS.filter(func(s): return absi(Part.away(s,turn))<=1).size()<=1,"one mark in front at a time (turn %d)" % turn)
	check(seen.size()==3,"a whole turn shows every mark")
	check(Part.facing(0).id=="band" and Part.facing(1).is_empty() and Part.facing(3).id=="pit" and Part.facing(7).id=="dents","the marks sit where they are said to")
	var places: Array=Part.SIGNS.map(func(s): return Text.mixed(4,["part",s.id]).find(Part.CAUSES.find(s.cause)))
	check(places.any(func(at): return at!=places[0]),"the right cause is not always in the same place: "+str(places))

func screen() -> void:
	root.size=Vector2i(1440,900)
	await settle()
	game.shell.open_door("Learn")
	await settle()
	var cards: Array=game.shell.menu_box.get_children().filter(func(b): return b is Button and b.text.begins_with("A part that failed"))
	check(cards.size()==1,"the Learn page has the part")
	if cards.is_empty(): return
	cards[0].pressed.emit()
	await settle()
	var save: String=var_to_str(game.model.s)
	check(game.report_text.text.contains("Not reviewed") and game.report_text.text.contains("no fitter has checked"),"a draft that says so")
	# Only the keyboard: focus a turn button, and it stays focused on the next page.
	link("Right").grab_focus()
	check(link("Right").has_focus(),"the keys reach the turning")
	await press("Right")
	check(link("Right").has_focus(),"and stay on it")
	check(game.report_text.text.contains("smooth track") and link("Cause_fatigue")==null,"a smooth part of the track asks nothing")
	await press("Right")
	await press("Right")
	var pit: Dictionary=Part.SIGNS[0]
	check(ring()!=null and ring().turn==3 and game.report_text.text.contains(pit.sees) and ring().accessibility_name.contains(pit.sees),"the drawing and the words show the same mark")
	await press("Cause_water")
	check(game.report_text.text.contains("would not leave this mark") and game.report_text.text.contains("Causes found: 0 of 3."),"a wrong cause can be tried again")
	await press("Cause_fatigue")
	await press("Cause_fatigue") if link("Cause_fatigue")!=null else null
	check(link("Cause_fatigue")==null and game.report_text.text.contains(pit.why) and game.report_text.text.contains("Causes found: 1 of 3."),"a found mark counts once")
	for turn in 4: await press("Right")
	await press("Cause_blow")
	for turn in 4: await press("Right")
	await press("Cause_heat")
	check(game.report_text.text.contains("Causes found: 3 of 3.") and link("Again")!=null,"all three found")
	await press("Again")
	check(game.report_text.text.contains("Causes found: 0 of 3.") and ring().turn==0,"once more from the start")
	await press("Left")
	check(ring().turn==Part.STEPS-1,"it turns both ways")
	check(var_to_str(game.model.s)==save,"nothing is saved in the factory")
	for size in [Vector2i(844,390),Vector2i(800,600)]:
		root.size=size
		game.shell.settings.set_value("accessibility","menu_text_size",Shell.MENU_TEXT_SIZES.max())
		game.shell.apply_settings()
		L.select_locale("es")
		Ui.show(game,3)
		await settle()
		for node_name in ["Left","Right","Cause_fatigue","Cause_blow","Cause_heat","Cause_water"]:
			link(node_name).grab_focus()
			await settle()
			check(link(node_name).has_focus() and Rect2(Vector2.ZERO,root.get_visible_rect().size).encloses(link(node_name).get_global_rect()),"%s can be reached in large Spanish text at %s" % [node_name,size])
	check(game.report_text.text.contains("Delante:") and ring().accessibility_name.contains("Delante:"),"in Spanish too")
	L.select_locale("en")
