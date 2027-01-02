extends "res://tests/test_case.gd"
## ACC-6857 (#1697): a case that begins in the customer's workplace: the need is in what people do, and the design follows the visit.
const Ui=preload("res://game/ui/customer_visit_ui.gd")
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
	if failures.is_empty(): print("PASS: %d customer visit checks: the design follows from what was watched." % checks)
	quit(0 if failures.is_empty() else 1)

func content() -> void:
	var data: Dictionary=Ui.file()
	check(data.moments.size()==5 and int(data.visits)==3 and data.questions.size()==3,"five moments, three visits, three parts")
	check(Text.has_both(data.order) and Text.has_both(data.as_ordered) and data.moments.all(func(m): return Text.has_both(m.name) and Text.has_both(m.see)),"the visit is in both languages")
	for question in data.questions:
		var fits: Array=question.options.filter(func(o): return o.has("because"))
		check(Text.has_both(question.prompt) and question.options.size()==3 and fits.size()==1 and question.options.all(func(o): return Text.has_both(o.text) and Text.has_both(o.after)),"one answer fits: "+question.prompt.en)
		check(fits[0].because.all(func(at): return int(at)>=0 and int(at)<4),"what Mr Soto says shows no need")
	for lang in ["en","es"]:
		for pick in ["max","min"]:
			var given: int=data.questions.filter(func(q):
				var sizes: Array=q.options.map(func(o): return o.text[lang].length())
				var edge: int=sizes.max() if pick=="max" else sizes.min()
				return q.options[sizes.find(edge)].has("because")).size()
			check(given<=1,"the length does not give the answer away (%s %s: %d of 3)" % [lang,pick,given])
	var places: Array=range(3).map(func(q): return Text.mixed(3,["visit",q]).find(range(3).filter(func(i): return data.questions[q].options[i].has("because"))[0]))
	check(places.any(func(at): return at!=places[0]),"the fitting answer is not always in the same place: "+str(places))

func best(question: Dictionary) -> int:
	return range(3).filter(func(i): return question.options[i].has("because"))[0]

func screen() -> void:
	var data: Dictionary=Ui.file()
	root.size=Vector2i(1440,900)
	await settle()
	game.shell.open_door("Learn")
	await settle()
	var cards: Array=game.shell.menu_box.get_children().filter(func(b): return b is Button and b.text.begins_with("A visit before the design"))
	check(cards.size()==1,"the Learn page has the case")
	if cards.is_empty(): return
	var save: String=var_to_str(game.model.s)
	cards[0].pressed.emit()
	await settle()
	save=var_to_str(game.model.s) # opening a lesson starts a session; the case itself must change nothing after that
	check(game.report_text.text.contains(data.order.en) and game.report_text.text.contains("Not reviewed") and link("Design")==null,"the case starts with the order, and nothing to design yet")
	await press("AsOrdered")
	check(game.report_text.text.contains(data.as_ordered.en),"what was ordered can be made, and its result is shown")
	await press("Back")
	await press("Visit")
	check(not game.report_text.text.contains(data.moments[0].see.en),"nothing is seen before it is watched")
	link("Moment4").grab_focus()
	check(link("Moment4").has_focus(),"the keys reach the moments")
	await press("Moment4")
	await press("Moment1")
	check(link("Moment1")==null and game.report_text.text.contains("You can watch one more moment."),"a moment is watched once, and one is left")
	await press("Moment3")
	check(link("Moment0")==null and game.report_text.text.contains(data.moments[3].see.en),"three moments and no more")
	await press("Design")
	for question in data.questions: await press("Pick%d" % best(question))
	# Moments 4, 1, 3: the place (0 or 2) was not watched, the contents (1) and the closing (3) were.
	var text: String=game.report_text.text
	check(text.contains("2 of the three parts follow") and text.contains("This helps, but it was a guess") and text.contains("You saw why: Closing time.") and data.questions.all(func(q): return text.contains(q.options[best(q)].after.en)),"the design follows the visit: "+text)
	await press("Again")
	await press("Visit")
	for name_now in ["Moment0","Moment1","Moment2"]: await press(name_now)
	await press("Design")
	await press("Pick%d" % ((best(data.questions[0])+1)%3))
	await press("Pick%d" % best(data.questions[1]))
	await press("Pick%d" % best(data.questions[2]))
	text=game.report_text.text
	check(text.contains("One of the three parts follows") and text.contains("Watch again what happens here") and text.contains("you did not watch Closing time"),"another visit and another design end differently: "+text)
	check(var_to_str(game.model.s)==save,"nothing is saved in the factory")
	for size in [Vector2i(844,390),Vector2i(800,600)]:
		root.size=size
		game.shell.settings.set_value("accessibility","menu_text_size",Shell.MENU_TEXT_SIZES.max())
		game.shell.apply_settings()
		L.select_locale("es")
		Ui.design(game,[0,1,3],[])
		await settle()
		for i in 3:
			link("Pick%d" % i).grab_focus()
			await settle()
			check(link("Pick%d" % i).has_focus() and Rect2(Vector2.ZERO,root.get_visible_rect().size).encloses(link("Pick%d" % i).get_global_rect()),"answer %d can be reached in large Spanish text at %s" % [i,size])
	check(game.report_text.text.contains(data.questions[0].prompt.es) and game.report_text.text.contains("Parte 1 de 3"),"in Spanish too")
	L.select_locale("en")
