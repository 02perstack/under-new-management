extends "res://tests/test_case.gd"
## ACC-6161 (#1762): a rehearsal with an invented class: varied answers, silence, a joke and an argument, then advice.
const L=preload("res://game/ui/localization.gd")
const Text=preload("res://game/sim/module_text.gd")
const Tools=preload("res://game/ui/trainer_tools.gd")
const FirstSession=preload("res://game/ui/first_session_ui.gd")

func settle() -> void:
	for frame in 4: await process_frame

func shown(dialog: AcceptDialog) -> String:
	return "\n".join(dialog.find_child("Body",true,false).get_children().map(func(node): return node.text))

func enter(dialog: AcceptDialog, name: String) -> void:
	var button: Button=dialog.find_child("Body",true,false).get_node(name)
	button.grab_focus()
	check(button.has_focus(),name+" can be reached with the keyboard")
	button.pressed.emit()

func run() -> void:
	L.install()
	L.select_locale("en")
	var data: Dictionary=Tools.rehearsal()
	var words: Array=data["class"].map(func(who): return who.about)+data.closing
	var speakers: Array=data["class"].map(func(who): return who.id)
	for moment in data.moments:
		words.append_array([moment.title,moment.scene]+moment.said.map(func(line): return line.text))
		for choice in moment.choices: words.append_array([choice.text,choice.then,choice.advice])
		check(moment.said.all(func(line): return line.who in speakers),moment.id+" is said by people of the class")
		check(moment.choices.size()==3 and moment.choices.any(func(c): return c.works) and moment.choices.any(func(c): return not c.works),moment.id+" can go well and badly")
	check(words.all(Text.has_both),"every text is in English and Spanish")
	var ids: Array=data.moments.map(func(moment): return moment.id)
	for needed in ["silence","joke","argument"]: check(needed in ids,"the rehearsal has "+needed)
	var varied: Array=data.moments.filter(func(moment): return moment.id=="answers")[0].said
	check(varied.size()==6 and varied.map(func(line): return line.who).all(func(who): return who in speakers),"every learner gives an answer of their own")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.close_menu()
	var before: String=JSON.stringify(game.model.s)
	FirstSession.show(game)
	var link: Button=game.report_links.find_children("*","Button",true,false).filter(func(b): return b.text=="Rehearse with a pretend class")[0]
	link.pressed.emit()
	await settle()
	var dialog: AcceptDialog=game.get_node("Rehearsal")
	check(shown(dialog).contains("invented") and shown(dialog).contains("Daria is quiet"),"the class is introduced, and it says that it is invented: "+shown(dialog))
	enter(dialog,"Begin")
	for moment in data.moments:
		check(shown(dialog).contains(moment.scene.en),"the scene of "+moment.id)
		if moment.id=="silence":
			for second in 12: dialog.get_node("Silence").timeout.emit()
			check(shown(dialog).contains("Silence: 12 seconds"),"the silence is counted")
		var choice: Dictionary=moment.choices.filter(func(c): return c.works!=(moment.id=="joke"))[0]
		enter(dialog,"Choice_"+choice.id)
		check(shown(dialog).contains(choice.then.en),"the class answers in "+moment.id)
		enter(dialog,"Next")
	var advice: String=shown(dialog)
	check(advice.contains("In 7 of 8 moments the class went on thinking.") and advice.contains("A joke · Try another way: ") and advice.contains("An argument · Keep this: ") and advice.contains("You let the silence last 12 seconds. That gave people time to think."),"the advice follows the choices: "+advice)
	enter(dialog,"Again")
	check(shown(dialog).contains("Moment 1 of 8"),"it can be done once more")
	check("\n".join(Tools.advice(data,data.moments.reduce(func(all,moment): return all.merged({moment.id:moment.choices[0].id}),{}),3)).contains("Count to 10"),"a trainer who fills the silence is told to wait")
	check(JSON.stringify(game.model.s)==before,"the rehearsal leaves the factory alone")
	dialog.free()
	for size in [Vector2i(1440,900),Vector2i(960,600),Vector2i(1920,1080)]:
		for locale in ["en","es"]:
			root.size=size
			L.select_locale(locale)
			dialog=Tools.rehearse(game)
			await settle()
			enter(dialog,"Begin")
			for index in 3:
				enter(dialog,"Choice_"+data.moments[index].choices[0].id)
				enter(dialog,"Next")
			await settle()
			var screen: Rect2=Rect2(Vector2.ZERO,game.get_viewport().get_visible_rect().size)
			check(screen.encloses(Rect2(dialog.position,dialog.size)),"the rehearsal fits %s %s: %s %s in %s" % [size,locale,dialog.position,dialog.size,screen])
			check(dialog.find_child("Body",true,false).size.x<=dialog.size.x,"nothing is cut at the side at %s %s" % [size,locale])
			if locale=="es": check(shown(dialog).contains("Seis respuestas distintas") and shown(dialog).contains("Montaje. La cola"),"the rehearsal is in Spanish")
			dialog.free()
	if failures.is_empty(): print("PASS: %d rehearsal checks: a pretend class with varied answers, silence, a joke and an argument, and advice afterwards." % checks)
	quit(0 if failures.is_empty() else 1)
