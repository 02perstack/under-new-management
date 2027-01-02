extends "res://tests/test_case.gd"
## ACC-6319 (#1586): one person writes a method on one page, another follows it step by step, and the writer reads where it stopped them.
const Own=preload("res://game/sim/own_method.gd")
const Ui=preload("res://game/ui/own_method_ui.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const Record=preload("res://game/sim/learner_record.gd")
const L=preload("res://game/ui/localization.gd")
const PAGE={"task":"Set the work limit to 3","need":"A running shift","steps":["Open Manage","Press the limit","Choose 3 at minute 90 for $5"],"result":"The limit shows 3"}

var game

func settle() -> void:
	for frame in 3: await process_frame

func link(node_name: String) -> Control:
	for b in game.report_links.get_children(): if b.name==node_name and not b.is_queued_for_deletion(): return b
	return null

func press(node_name: String) -> void:
	var b: Control=link(node_name)
	check(b!=null,"there is a button "+node_name)
	if b!=null: b.pressed.emit()
	await settle()

func text() -> String: return game.report_text.text

func clean() -> void:
	for path in [Journal.PATH,"user://learner_record.json"]: DirAccess.remove_absolute(path)

func run() -> void:
	L.install()
	L.select_locale("en")
	clean()
	logic()
	clean()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	await write_it()
	await follow_it()
	await read_it()
	await others()
	await small()
	clean()
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: %d own method checks: a method is written, followed step by step, and the stops come back to the writer." % checks)
	quit(0 if failures.is_empty() else 1)

func logic() -> void:
	check(Own.put("",{"task":"","need":"","steps":[],"result":""})=={"id":"","problem":""} and Own.list().is_empty(),"an empty page is no method")
	check(Own.steps_of(" one \n\n two\n")==["one","two"],"a line is a step, an empty line is none")
	var long: String="x".repeat(5000)
	var id: String=Own.put("",{"task":long}).id
	check(Own.found(id).task==long,"nothing that was typed is refused for its length")
	check(Own.missing(Own.found(id))!="" and Own.missing(PAGE)=="" and Own.missing(PAGE.merged({"steps":["a"]},true))!="" and Own.missing(PAGE.merged({"steps":range(13).map(str)},true)).contains("12 steps") and Own.missing(PAGE.merged({"result":""},true))!="","the page says what is missing before somebody follows it")
	for i in 60: Own.put("",{"task":"T%d" % i})
	check(Own.list().size()==61 and Own.found(id).task==long,"no old method makes room for a new one")
	# One bad entry, and one bad try, cost only themselves.
	Own.put(id,PAGE.duplicate(true))
	Own.begin(id)
	var data: Dictionary=Journal.read()
	data.methods=data.methods.slice(0,2)
	data.methods[0].tries.append({"at":5})
	data.methods.append({"id":7})
	check(not Journal.valid(data),"a wrong method is refused")
	FileAccess.open(Journal.PATH,FileAccess.WRITE).store_string(JSON.stringify(data))
	check(Own.list().size()==2 and Own.found(id).tries.size()==1 and Own.found(id).steps==PAGE.steps,"a bad entry costs only itself: "+str(Own.list()))
	DirAccess.remove_absolute("user://"+Journal.kept_aside)
	Journal.kept_aside=""

func write_it() -> void:
	game.shell.open_door("Learn")
	await settle()
	game.shell.menu_box.find_child("OwnMethod",false,false).pressed.emit()
	await settle()
	await press("NewMethod")
	check(link("Follow").alignment==HORIZONTAL_ALIGNMENT_LEFT,"the buttons stand left")
	link("Task").grab_focus()
	check(link("Task").has_focus() and not link("Steps").tab_input_mode,"the keys reach the form and Tab leaves the steps")
	link("Task").text="Half a method"
	link("Steps").text="First\nSecond"
	game.inspector_history.leave(game,game.report_panel)
	await settle()
	check(Own.list().size()==1 and Own.list()[0].task=="Half a method" and Own.list()[0].steps==["First","Second"],"what was typed stays when the page is closed, as one method: "+str(Own.list()))
	var id: String=Own.list()[0].id
	Ui.page(game,id)
	await settle()
	check(link("Steps").text=="First\nSecond","and stands in the form again")
	await press("Follow")
	check(text().contains("needs the result") and link("Steps")!=null and Own.found(id).tries.is_empty(),"a page without a result cannot be followed yet: "+text())
	link("Task").text=PAGE.task
	link("Need").text=PAGE.need
	link("Steps").text="\n".join(PAGE.steps)
	link("Result").text=PAGE.result
	await press("SaveMethod")
	check(Own.PAGE.all(func(part): return Own.found(id)[part]==PAGE[part]) and Own.list().size()==1,"Save keeps the four parts: "+str(Own.list()))
	link("Need").text="A running shift, and the mouse"
	await press("Follow")
	check(Own.found(id).need=="A running shift, and the mouse" and Own.found(id).tries.size()==1,"what was typed last is part of the page that is followed")

func follow_it() -> void:
	var id: String=Own.list()[0].id
	check(text().contains("Step 1 of 3") and text().contains("Open Manage") and not text().contains("Press the limit"),"the follower sees one step and nothing of the next: "+text())
	check(text().contains("You need: A running shift, and the mouse") and text().contains("say nothing"),"and what they need and how it goes")
	await press("NextStep")
	check(text().contains("Step 2 of 3") and text().contains("Press the limit"),"the next step follows")
	link("Why").text="Which limit?"
	await press("CannotGoOn")
	check(text().contains("The stop is noted") and link("CannotGoOn")==null and link("Why").text=="Which limit?","a stop is noted with their words")
	await press("NextStep")
	check(text().contains("Choose 3 at minute 90 for $5"),"a step stays word for word as it was typed: "+text())
	link("Why").text="I guess the left one"
	game.inspector_history.leave(game,game.report_panel)
	await settle()
	check(Own.note_at(Own.found(id).tries[0],2)=={"step":2.0,"why":"I guess the left one","stopped":false},"words at a step stay when the page is closed: "+str(Own.found(id).tries))
	Ui.page(game,id)
	await settle()
	check(text().contains("not finished") and link("GoOnFollowing").text=="Go on at step 3","the try waits where it was left: "+text())
	await press("GoOnFollowing")
	check(link("Why").text=="I guess the left one","with the words")
	await press("NextStep")
	check(text().contains("It worked when: The limit shows 3") and link("NextStep")==null,"after the last step comes the question for the result")
	await press("Missed")

func read_it() -> void:
	var id: String=Own.list()[0].id
	for part in ["the result was not there","Stopped at step 2, “Press the limit”. Their words: Which limit?","Went on, but wrote at step 3, “Choose 3 at minute 90 for $5”. Their words: I guess the left one","Stopped at the result."]:
		check(text().contains(part),"the writer reads: "+part+" in "+text())
	check(not text().contains("You have changed the page"),"and it is the page as it stands")
	link("Steps").text="Open Manage\nPress Work limit, at the top\nChoose 3"
	await press("SaveMethod")
	check(text().contains("You have changed the page since then.") and text().contains("“Press the limit”"),"after a change the old try keeps the old words")
	await press("Follow")
	for i in 3: await press("NextStep")
	await press("Reached")
	check(text().find("they reached the result")<text().find("the result was not there") and text().contains("No step stopped them."),"the newest try stands first: "+text())
	await press("Follow")
	await press("Follow") if link("Follow")!=null else await press("EndTry")
	check(Own.found(id).tries.size()==3 and Own.found(id).tries[2].end=="left" and text().contains("they ended it at step 1"),"a try can be ended early: "+text())
	L.select_locale("es")
	Ui.page(game,id)
	await settle()
	check(text().contains("Dónde les detuvo la página") and text().contains("Se detuvo en el paso 2, «Press the limit».") and link("Follow").text=="Que alguien lo siga","in Spanish too: "+text())
	Ui.show(game)
	await settle()
	check(link("Method_"+id).text.contains("Intentos hasta ahora: 3") and not link("Method_"+id).can_auto_translate(),"and in the list: "+link("Method_"+id).text)
	L.select_locale("en")

## The next learner of this computer may follow the page, but not change it.
func others() -> void:
	var id: String=Own.list()[0].id
	var record=Record.new()
	record.load_record()
	check(record.start_next_learner("user://cohort_m"),"another learner takes over")
	check(Own.put(id,{"task":"Mine now"}).problem!="" and Own.found(id).task==PAGE.task,"who did not write it cannot change it")
	Ui.page(game,id)
	await settle()
	check(link("Steps")==null and text().contains("3. Choose 3") and text().contains("another learner record"),"they read it: "+text())
	await press("Follow")
	check(text().contains("Step 1 of 3"),"and can follow it")
	await press("EndTry")
	await press("DeleteMethod")
	check(Own.list().size()==1,"one press deletes nothing")
	await press("DeleteMethod")
	check(Own.list().is_empty() and link("NewMethod")!=null,"the second press does")
	for name in DirAccess.get_files_at("user://cohort_m"): DirAccess.remove_absolute("user://cohort_m/"+name)

## The longest pages in the smallest window, with the largest text, in Spanish: every control is whole once it is scrolled to, and no wider than the page.
func small() -> void:
	L.select_locale("es")
	root.size=Vector2i(800,600)
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	game.shell.apply_settings()
	game.layout_floor_toolbar()
	var id: String=Own.put("",PAGE.merged({"task":"Una tarea con un nombre largo para ver si cabe entera en la ventana más pequeña"},true)).id
	Own.begin(id)
	for page in [Ui.show,func(host): Ui.page(host,id),func(host): Ui.follow(host,id)]:
		page.call(game)
		await settle()
		for control in game.report_links.get_children():
			game.report_scroll.ensure_control_visible(control)
			await process_frame
			if control is LineEdit or control is TextEdit: check(control.get_theme_font_size("font_size")>=game.report_links.get_children().filter(func(node): return node is Label)[0].get_theme_font_size("font_size"),"%s: what is typed is as large as its question: %d" % [control.name,control.get_theme_font_size("font_size")])
			var room: Rect2=game.report_scroll.get_global_rect()
			var seen: Rect2=control.get_global_rect()
			check(room.grow(1).encloses(seen) or (seen.size.y>room.size.y and seen.position.x>=room.position.x-1 and seen.end.x<=room.end.x+1),"%s is reached and whole at 800x600: %s in %s" % [control.name,seen,room])
	L.select_locale("en")
