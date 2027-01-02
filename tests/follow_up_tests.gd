extends "res://tests/test_case.gd"
## ACC-7100 (#1669): an action agreed with the own manager, kept in the private journal and brought back on its date.
## ACC-7101 (#1672): one measure before a change, after it and sixty days later.
const Journal=preload("res://game/sim/practice_journal.gd")
const FollowUp=preload("res://game/ui/follow_up_ui.gd")
const Lessons=preload("res://game/ui/lesson_list.gd")
const Player=preload("res://game/ui/module_player.gd")
const Modules=preload("res://game/sim/method_modules.gd")
const L=preload("res://game/ui/localization.gd")

var game

func settle() -> void:
	for frame in 4: await process_frame

func find(node: Node, node_name: String) -> Node:
	return node.find_child(node_name,true,false)

func window() -> AcceptDialog:
	for w in root.find_children("FollowUp*","AcceptDialog",true,false):
		if not w.is_queued_for_deletion(): return w
	return null

func from_today(days: int) -> String:
	return Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(Journal.today()))+days*86400)

func due_link() -> Node:
	for b in game.report_links.get_children():
		if b.name=="ActionDue" and not b.is_queued_for_deletion(): return b
	return null

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	DirAccess.remove_absolute(Journal.PATH)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	await settle()
	store_checks()
	await action_checks()
	measure_store_checks()
	await measure_checks()
	if failures.is_empty():
		print("PASS: follow up %d checks: ACC-7100 ACC-7101" % checks)
		quit(0)
	else:
		for failure in failures: printerr(failure)
		print("FAIL: %d follow up checks failed." % failures.size())
		quit(1)

func store_checks() -> void:
	check(Journal.real_day("2028-02-29") and not Journal.real_day("2027-02-29") and not Journal.real_day("2027-13-01") and not Journal.real_day("1/3/2027"),"only a day of the calendar is a date")
	Journal.add("module/x","Old note")
	check(Journal.due_actions().is_empty() and not Journal.read().has("actions"),"a journal from before has no actions and loads")
	check(Journal.agree("","","Kim",from_today(1))!="" and Journal.agree("","Count stops","",from_today(1))!="" and Journal.agree("","Count stops","Kim","soon")!="" and Journal.agree("","Count stops","Kim",from_today(-1))!="","an action needs its words, its person and a date not in the past")
	check(Journal.agree("","Count stops","Kim",from_today(30))=="" and Journal.due_actions().is_empty(),"an action for later is saved and not yet due")
	check(Journal.due_actions(from_today(30)).size()==1 and Journal.due_actions(from_today(45)).size()==1,"it is due on its date and stays due")
	check(Journal.due_actions(from_today(-400)).is_empty(),"a clock set back only makes it wait")
	var data: Dictionary=Journal.read()
	data.actions.append({"what":"broken"})
	FileAccess.open(Journal.PATH,FileAccess.WRITE).store_string(JSON.stringify(data))
	check(Journal.read().actions.size()==1 and Journal.read().notes.size()==1,"one bad action costs neither the others nor the notes")
	DirAccess.remove_absolute(Journal.PATH)
	DirAccess.make_dir_absolute(Journal.PATH)
	check(Journal.agree("","Count stops","Kim",from_today(1))!="","a file that cannot be written is told")
	DirAccess.remove_absolute(Journal.PATH)

func action_checks() -> void:
	var module_id: String="framework-example"
	# From the end of a lesson.
	var dialog: AcceptDialog=Player.open(game,module_id)
	await settle()
	FollowUp.open(dialog,"module/"+module_id)
	await settle()
	var open: AcceptDialog=window()
	check(find(open,"ActionDue").text==from_today(30),"a date thirty days on is offered")
	find(open,"ActionWhat").text="<Ask> who stopped"
	find(open,"ActionWho").text="Kim"
	find(open,"ActionDue").text=from_today(0)
	find(open,"SaveAction").pressed.emit()
	await settle()
	check(find(open,"Action0").text=="<Ask> who stopped" and find(open,"ActionState0").text.begins_with("Due now") and Journal.read().actions[0].about=="module/"+module_id,"the window saves it and shows it as due")
	var page: String=FollowUp.page(Journal.read().actions[0])
	check(page.contains("&lt;Ask&gt; who stopped") and page.contains("Kim") and page.contains(from_today(0)),"the page for the manager has the action, the person and the date, as text")
	open.queue_free()
	dialog.queue_free()
	await settle()
	Lessons.show(game)
	await settle()
	check(due_link()!=null,"the Learn page brings the action back on its date")
	due_link().pressed.emit()
	await settle()
	open=window()
	# 800x600, Spanish, large text: every button is reached by the keyboard and scrolls into view.
	L.select_locale("es")
	root.size=Vector2i(800,600)
	game.shell.settings.set_value("accessibility","menu_text_size",2)
	game.shell.apply_settings()
	FollowUp.render({"dialog":open,"body":find(open,"ActionDue").get_parent(),"about":""})
	await settle()
	var scroll: ScrollContainer=find(open,"ActionDue").get_parent().get_parent()
	for button in scroll.find_children("*","Button",true,false):
		button.grab_focus()
		await settle()
		check(button.has_focus() and scroll.get_global_rect().grow(2).encloses(button.get_global_rect()),"%s is in sight at 800x600: %s in %s" % [button.name,button.get_global_rect(),scroll.get_global_rect()])
	check(open.size.x<=800 and open.size.y<=600,"the window fits: %s" % open.size)
	find(open,"AskedAction0").pressed.emit()
	await settle()
	check(Journal.due_actions().is_empty() and find(open,"AskedAction0")==null,"after the talk it is not due again")
	find(open,"DeleteAction0").pressed.emit()
	check(Journal.read().actions.size()==1,"the first press only asks")
	find(open,"DeleteAction0").pressed.emit()
	await settle()
	check(Journal.read().actions.is_empty(),"the second press deletes")
	open.queue_free()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	game.shell.settings.erase_section_key("accessibility","menu_text_size")
	game.shell.apply_settings()
	Lessons.show(game)
	await settle()
	check(due_link()==null,"nothing due, no link")

func measure_store_checks() -> void:
	DirAccess.remove_absolute(Journal.PATH)
	check(Journal.measure({},"","","less",4.0,from_today(0))!="" and Journal.measure({},"","Minutes","less",null,from_today(0))!="" \
		and Journal.measure({},"","Minutes","less",-1.0,from_today(0))!="" and Journal.measure({},"","Minutes","less",4.0,from_today(1))!="","a measure needs a name, a number and a day that has come")
	check(Journal.measure({},"","Minutes","less",40.0,from_today(-100))=="","the figure before is kept")
	var row: Dictionary=Journal.read().checks[0]
	check(Journal.measure(row,"","","less",20.0,from_today(-101))!="","the second figure is not older than the first")
	check(Journal.measure(row,"","","less",20.0,from_today(-70))=="","the figure after is kept")
	check(Journal.measure(row,"","","less",20.0,from_today(0))!="","a second click on the old row adds nothing")
	row=Journal.read().checks[0]
	check(Journal.measure(row,"","","less",30.0,from_today(-11))!="","the third figure is not before sixty days")
	check(Journal.due_checks(from_today(-11)).is_empty() and Journal.due_checks(from_today(-10)).size()==1 and Journal.due_checks(from_today(-400)).is_empty(),"it is due from the sixtieth day, and a clock set back only makes it wait")
	var told:=func(better: String, values: Array) -> String: return FollowUp.verdict({"better":better,"readings":values.map(func(v): return {"value":v})})
	check(told.call("less",[40.0,20.0,20.0]).begins_with("The gain held") and told.call("less",[40.0,20.0,30.0])=="Part of the gain faded: 10 of the 20 gained is left." \
		and told.call("less",[40.0,20.0,45.0]).begins_with("The gain is gone") and told.call("more",[5.0,9.0,5.0]).begins_with("The gain is gone") and told.call("less",[40.0,50.0,20.0]).begins_with("The change did not"),"the page is honest about a gain that faded")

func measure_checks() -> void:
	Lessons.show(game)
	await settle()
	var link: Button=null
	for b in game.report_links.get_children(): if b.name=="CheckDue" and not b.is_queued_for_deletion(): link=b
	check(link!=null,"the Learn page brings the sixty-day check back")
	L.select_locale("es")
	root.size=Vector2i(800,600)
	game.shell.settings.set_value("accessibility","menu_text_size",2)
	game.shell.apply_settings()
	link.pressed.emit()
	await settle()
	var open: AcceptDialog=window()
	find(open,"NextValue0").text="30,5"
	find(open,"SaveNext0").pressed.emit()
	await settle()
	check(Journal.read().checks[0].readings.size()==3 and find(open,"Bar0_2").value==30.5 and find(open,"Bar0_0").max_value==40.0,"three figures are drawn to one scale, a Spanish comma read")
	find(open,"WhyText0").text="Nobody owned it"
	find(open,"SaveWhy0").pressed.emit()
	await settle()
	check(find(open,"Why0").text.ends_with("Nobody owned it") and Journal.due_checks().is_empty(),"what lost the gain is asked and kept, and nothing is due")
	var scroll: ScrollContainer=find(open,"MeasureWhat").get_parent().get_parent()
	for button in scroll.find_children("*","Button",true,false):
		button.grab_focus()
		await settle()
		check(button.has_focus() and scroll.get_global_rect().grow(2).encloses(button.get_global_rect()),"%s is in sight at 800x600" % button.name)
	check(open.size.x<=800 and open.size.y<=600,"the window fits with a measure: %s" % open.size)
	open.queue_free()
