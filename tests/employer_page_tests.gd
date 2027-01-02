extends "res://tests/test_case.gd"
## ACC-7111 (#1754): one page on one decision, changed or emptied by the player before it is saved, with its limits.
const Page=preload("res://game/ui/employer_page_ui.gd")
const Career=preload("res://game/ui/career_ui.gd")
const Log=preload("res://game/sim/decision_log.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const L=preload("res://game/ui/localization.gd")

var game

func settle() -> void:
	for frame in 4: await process_frame

func find(node: Node, node_name: String) -> Node:
	return node.find_child(node_name,true,false)

func pick(button: OptionButton, at: int) -> void:
	button.select(at)
	button.item_selected.emit(at)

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
	var settings: ConfigFile=game.shell.settings
	for section in ["role_days","career"]: if settings.has_section(section): settings.erase_section(section)
	check(Page.decisions(game).is_empty(),"with nothing played there is still the own text")
	Log.explain("run","first",{"minute":7,"at":"2027-01-01T10:00:00","did":["Held the order"]},"The guard came first <b>")
	settings.set_value("role_days","new_starter",1)
	var found: Array=Page.decisions(game)
	var moments: Array=RoleDay.roles().new_starter.moments
	check(found.size()==1+moments.size() and found[0].Reason=="The guard came first <b>","the shift decision with its reason, then the moments of the played day")
	Career.show_career(game)
	await settle()
	var links: Array=game.report_links.get_children().filter(func(b): return b.name=="EmployerPageLink" and not b.is_queued_for_deletion())
	check(links.size()==1,"the career page leads to it")
	links[0].pressed.emit()
	await settle()
	var dialog: Node=find(game,"EmployerPage")
	check("not proof of skill" in find(dialog,"Limits").text and not find(dialog,"Chose").visible,"the limits are shown before saving")
	find(dialog,"SavePage").pressed.emit()
	check(find(dialog,"Feedback").text=="Write something first." and dialog.get_children().all(func(child): return child.get_script()!=Exchange),"an empty page is not saved")
	pick(find(dialog,"Which"),1)
	check(find(dialog,"Reason").text=="The guard came first <b>" and find(dialog,"Choice").text=="Held the order","a shift decision fills the boxes")
	pick(find(dialog,"Which"),2)
	check(find(dialog,"Chose").visible and find(dialog,"Choice").text=="" and find(dialog,"Reason").text=="" and find(dialog,"Situation").text==found[1].Situation,"a role day moment fills the situation and asks what was chosen")
	pick(find(dialog,"Chose"),1)
	check(find(dialog,"Choice").text==found[1].options[0],"the choice is filled in")
	find(dialog,"Reason").text="My own words"
	pick(find(dialog,"Which"),1)
	check(find(dialog,"Reason").text=="My own words","what the player wrote is not overwritten")
	find(dialog,"Change").text="x".repeat(Page.MOST+1)
	find(dialog,"SavePage").pressed.emit()
	check("600" in find(dialog,"Feedback").text,"too long for one page is told")
	find(dialog,"Change").text="Ask <first> & wait"
	find(dialog,"Situation").text=""
	var written: Dictionary={}
	for field in Page.FIELDS: written[field[0]]=find(dialog,field[0]).text
	var html: String=Page.page(written)
	check("The situation" not in html and "Ask &lt;first&gt; &amp; wait" in html and "My own words" in html and "not proof of skill" in html,"a removed part is gone, own words are escaped, the limits are on the page")
	find(dialog,"SavePage").pressed.emit()
	await settle()
	var exchange: Array=dialog.get_children().filter(func(child): return child.get_script()==Exchange)
	check(exchange.size()==1,"saving asks where")
	exchange[0].finish({"saved":false})
	check(find(dialog,"Feedback").text=="The file could not be saved.","a file that cannot be written is told")
	dialog.queue_free()
	await settle()
	# 800x600, Spanish, large text: every control is reached by the keyboard and is in sight.
	settings.set_value("accessibility","locale","es")
	settings.set_value("accessibility","menu_text_size",2)
	game.shell.apply_settings()
	var open: AcceptDialog=Page.open(game)
	await settle()
	pick(find(open,"Which"),2)
	await settle()
	var scroll: ScrollContainer=open.find_children("*","ScrollContainer",true,false)[0]
	for name in ["Which","Chose","Where","Change","SavePage"]:
		var control: Control=find(open,name)
		control.grab_focus()
		await settle()
		check(control.has_focus() and scroll.get_global_rect().grow(2).encloses(control.get_global_rect()),"%s is in sight at 800x600: %s in %s" % [name,control.get_global_rect(),scroll.get_global_rect()])
	check(L.spanish() and open.size.x<=800 and open.size.y<=600,"the Spanish window fits: %s" % open.size)
	check('lang="es"' in Page.page({"Reason":"Porque sí"}) and "Por qué" in Page.page({"Reason":"Porque sí"}),"the page is in Spanish and keeps own words")
	open.queue_free()
	settings.erase_section_key("accessibility","menu_text_size")
	settings.erase_section_key("accessibility","locale")
	game.shell.apply_settings()
	DirAccess.remove_absolute(Journal.PATH)
	if failures.is_empty():
		print("PASS: employer page %d checks: ACC-7111" % checks)
		quit(0)
	else:
		for failure in failures: printerr(failure)
		quit(1)
