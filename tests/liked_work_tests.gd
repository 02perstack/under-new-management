extends "res://tests/test_case.gd"
## ACC-7110 (#1751): after a few role days the player ticks the moments they liked, and gets roles to try with what is hard.
const Career=preload("res://game/sim/career.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const Liked=preload("res://game/ui/liked_work_ui.gd")
const Page=preload("res://game/ui/career_ui.gd")
const L=preload("res://game/ui/localization.gd")

var game

func settle() -> void:
	for frame in 4: await process_frame

func find(node: Node, node_name: String) -> Node:
	return node.find_child(node_name,true,false)

func link() -> Node:
	for b in game.report_links.get_children():
		if b.name=="LikedWork" and not b.is_queued_for_deletion(): return b
	return null

func data_checks() -> void:
	var file: Dictionary=RoleDay._file(Career.LIKED)
	var roles: Dictionary=RoleDay.roles()
	var playable: Array=roles.keys().filter(func(id): return roles[id].has("moments"))
	check(playable.all(func(id): return file.roles.has(id)) and file.roles.keys().all(func(id): return id in playable),"every playable role, and no other, has what is hard about it")
	for id in file.roles:
		var row: Dictionary=file.roles[id]
		check(RoleDay._both(row.hard) and not row.kinds.is_empty() and row.kinds.all(func(kind): return file.kinds.has(kind) and RoleDay._both(file.kinds[kind])),id+" says what is hard and what it is about, in both languages")
	for id in playable:
		for moment in roles[id].moments:
			for spanish in [false,true]:
				var said: String=Liked.question(moment,spanish)
				check(not "{" in said and not "|" in said,"%s: no open placeholder in '%s'" % [id,said])
	check(Liked.question({"prompt":{"en":"{sent} {sent|order has|orders have} gone out.","es":"x"}},false)=="… orders have gone out.","a number of a day that is over is left open")
	var found: Array=Career.suggest({"new_starter":[0,2]},["new_starter","team_leader"])
	check(found.size()==3 and found.all(func(idea): return idea.id not in ["new_starter","team_leader"] and idea.from=="new_starter" and idea.moment==0 and idea.kind in file.roles[idea.id].kinds and idea.kind in file.roles.new_starter.kinds),"three unplayed roles, each linked to a liked moment by a shared kind of work: %s" % [found])
	check(Career.suggest({"new_starter":[]},[]).is_empty() and Career.suggest({"gone":[0]},[]).is_empty(),"no tick or a role that has gone suggests nothing")

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	data_checks()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	await settle()
	var settings: ConfigFile=game.shell.settings
	for section in ["role_days",Liked.SECTION,"career"]: if settings.has_section(section): settings.erase_section(section)
	settings.set_value("role_days","new_starter",0)
	settings.set_value("role_days","storeperson",3)
	Page.show_career(game)
	await settle()
	check(link()==null and "3 role days" in game.report_text.text and "2." in game.report_text.text,"before three days the page says when the question comes")
	settings.set_value("role_days","estimator",1)
	settings.set_value(Liked.SECTION,"estimator",[99,"x"]) # from data that has changed
	Page.show_career(game)
	await settle()
	check(link()!=null,"after three days the question is offered")
	link().pressed.emit()
	await settle()
	var dialog: Node=game.find_child("LikedWork",false,false)
	var shown: String=" ".join(dialog.find_children("*","Label",true,false).map(func(label): return label.text))
	var list: ScrollContainer=dialog.find_children("*","ScrollContainer",true,false)[0]
	check(list.scroll_vertical==0 and list.follow_focus and dialog.find_children("Liked_*","CheckBox",true,false)[0].has_focus(),"it opens at its first line, with the first moment in focus")
	check("scored" in shown and "goals" not in shown and "best" not in shown,"it asks about enjoyment and shows no score")
	find(dialog,"ShowJobs").pressed.emit()
	check(find(dialog,"NoJobs")!=null,"without a tick it asks for one")
	var box: CheckBox=find(dialog,"Liked_storeperson_1")
	box.button_pressed=true
	var saved:=ConfigFile.new()
	saved.load(game.shell.SETTINGS_PATH)
	check(saved.get_value(Liked.SECTION,"storeperson",[])==[1],"a tick is kept on this device")
	box.button_pressed=false
	box.button_pressed=true
	check(Liked.liked(game).storeperson==[1],"ticked twice, kept once")
	find(dialog,"ShowJobs").pressed.emit()
	find(dialog,"ShowJobs").pressed.emit()
	await settle()
	check(find(dialog,"Suggestions").find_children("Hard*","Label",true,false).size()==3,"three jobs, each with what is hard, also after a second click")
	check("not a judgement" in find(dialog,"Limits").text and "not a study" in find(dialog,"Limits").text,"the limits are said")
	# 800x600, Spanish, large text: every button is reached by the keyboard and is in sight.
	dialog.queue_free()
	await settle()
	settings.set_value("accessibility","locale","es")
	root.size=Vector2i(800,600)
	settings.set_value("accessibility","menu_text_size",2)
	game.shell.apply_settings()
	check(L.spanish(),"the page is in Spanish")
	var open: AcceptDialog=Liked.open(game)
	await settle()
	find(open,"ShowJobs").pressed.emit()
	await settle()
	var scroll: ScrollContainer=open.find_children("*","ScrollContainer",true,false)[0]
	for button in find(open,"Suggestions").find_children("*","Button",true,false)+[find(open,"ShowJobs"),find(open,"Liked_storeperson_1")]:
		button.grab_focus()
		await settle()
		check(button.has_focus() and scroll.get_global_rect().grow(2).encloses(button.get_global_rect()),"%s is in sight at 800x600: %s in %s" % [button.name,button.get_global_rect(),scroll.get_global_rect()])
	check(open.size.x<=800 and open.size.y<=600,"the window fits: %s" % open.size)
	var wanted: String=Career.suggest(Liked.liked(game),Liked.played(game))[0].id
	find(open,"TryRole0").pressed.emit()
	await settle()
	check(game.session_panels.report_header.text==RoleDay.text(RoleDay.roles()[wanted].title,true).to_upper(),"the suggested day opens: "+game.session_panels.report_header.text)
	settings.erase_section_key("accessibility","menu_text_size")
	settings.erase_section_key("accessibility","locale")
	game.shell.apply_settings()
	if failures.is_empty():
		print("PASS: liked work %d checks: ACC-7110" % checks)
		quit(0)
	else:
		for failure in failures: printerr(failure)
		quit(1)
