extends "res://tests/test_case.gd"
## ACC-6350 (#1696): a web address with ?lesson=<id> opens that lesson in place of the title screen and ends with one next
## step. ACC-6351: whatever else the address says, no save is started, changed or deleted.
const L=preload("res://game/ui/localization.gd")
const Link=preload("res://game/ui/lesson_link.gd")
const Scorm=preload("res://game/ui/scorm.gd")
const Hazards=preload("res://game/ui/plant_hazard_ui.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const Player=preload("res://game/ui/module_player.gd")
var address=""

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func arrive(game, id) -> void:
	address=id
	game.report_panel.hide()
	game.shell.open_title()
	Link.launch(game)
	await settle()

func saves(game) -> Dictionary:
	var out: Dictionary={}
	for slot in 4:
		for path in game.slot_paths(slot): out[path]=FileAccess.get_md5(path) if FileAccess.file_exists(path) else ""
	return out

func run() -> void:
	L.install()
	L.select_locale("en")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	Scorm.fake=func(code: String): return address if code==Link.ADDRESS else null
	game.shell.launch(1,true)
	check(game.save_game(3) and game.save_game(1,"Mine"),"the player has an autosave and a save")
	var before: Dictionary=saves(game)
	game.reset_shift(false)
	await every_kind(game)
	await nothing_else(game)
	check(saves(game)==before,"no address changed, added or deleted a save")
	await last_page(game)
	Scorm.fake=Callable() # a lambda left in a static variable crashes the engine on exit
	Link.opened=""
	if failures.is_empty(): print("PASS: lesson link %d checks: ACC-6350 ACC-6351" % checks)
	quit(0 if failures.is_empty() else 1)

func every_kind(game) -> void:
	await arrive(game,"machine-guarding")
	check(not game.shell.is_open() and game.report_panel.is_visible_in_tree() and game.report_text.text.contains("Which response would you choose?"),"a hazard lesson opens without the title screen")
	check(not game.session_panels.primary_action.visible,"the next step waits for the end of the lesson")
	check(game.save_game(3),"an autosave of the shop behind the lesson is passed over without an error")
	game.inspector_history.leave(game,game.report_panel)
	await settle()
	check(game.shell.screen=="door_Learn" and not game.shell.session_open,"closing the lesson leads to Learn")
	await arrive(game,"the_faster_machine")
	check(not game.shell.is_open() and game.report_text.text.contains("Question 1 of 4"),"a case file opens")
	await arrive(game,"ma12-mtbf-mttr")
	var dialog: Node=game.find_child("ModulePlayer",true,false)
	check(dialog!=null and dialog.visible and not game.shell.is_open(),"a method module opens")
	if dialog!=null: dialog.free()

## Every one of these comes from a stranger: only the list of lessons answers, and the page shows nothing of it.
func nothing_else(game) -> void:
	for id in ["no-such-lesson","../../game/main","res://Training/rush-order.json","user://save_1.json","The Rush Order","machine-guarding ","MACHINE-GUARDING","note","[b]x[/b]","{\"hazard_lesson\":\"machine-guarding\"}","x".repeat(100000)]:
		await arrive(game,id)
		check(game.shell.screen=="door_Learn" and game.shell.message.text==Link.UNKNOWN and Link.opened=="" and not game.report_panel.visible,"not a lesson: "+str(id).left(40))
	for id in ["",null,7]:
		await arrive(game,id)
		check(game.shell.screen=="title" and Link.opened=="","no lesson in the address leaves the title screen")
	for path in DirAccess.get_files_at(Player.Module.DIR):
		if not path.ends_with(".json"): continue
		var loaded: Dictionary=Player.Module.load_file(Player.Module.DIR+path)
		if not loaded.has("error") and loaded.module.kind=="framework_example": check(Link.key(path.get_basename())=="","the example for authors is no lesson")
	L.select_locale("es")
	check(L.t(Link.UNKNOWN)!=Link.UNKNOWN and Link.next_caption()!="Next: design a small floor","the notices are in Spanish too")
	L.select_locale("en")

func step(game) -> Button:
	var button: Button=game.session_panels.primary_action
	check(button.visible and button.text==Link.next_caption(),"the last page has one next step: "+button.text)
	return button

func last_page(game) -> void:
	var before: Dictionary=saves(game)
	await arrive(game,"ma12-mtbf-mttr")
	var dialog: Node=game.find_child("ModulePlayer",true,false)
	var m: Dictionary=Player.Module.load_file(Player.Module.DIR+"ma12-mtbf-mttr.json").module
	game.model.s[Player.Modules.KEY]={m.id:{"attempts":(m.scenarios+[m.follow_up_case]).map(func(s): return {"scenario":str(s.id),"metrics":{"done":true,"all_right":true}})}}
	var scroll:=ScrollContainer.new()
	dialog.add_child(scroll)
	var page:=VBoxContainer.new()
	scroll.add_child(page)
	var feedback:=VBoxContainer.new()
	page.add_child(feedback)
	Player.result_card({"game":game,"module":m,"scenario":str(m.follow_up_case.id),"body":page},feedback,{"metrics":{"all_right":true},"not_done":"","passed":false,"items":[]})
	check(feedback.find_child("NextLesson",true,false).text==Link.next_caption(),"a finished module leads to the same step")
	await settle()
	dialog.free()
	await arrive(game,"the_faster_machine")
	for question in 4: CasesUi.Cases.answer(game.model,"the_faster_machine",0)
	CasesUi.show_case(game,"the_faster_machine")
	step(game)
	await arrive(game,"machine-guarding")
	Hazards.show_case(game,"stored-energy",0)
	check(not game.session_panels.primary_action.visible,"another lesson ends as it always did")
	Hazards.show_case(game,"machine-guarding",0)
	var next: Button=step(game)
	check(next.focus_mode==Control.FOCUS_ALL,"the keyboard reaches it")
	next.pressed.emit()
	await settle()
	check(load("res://game/ui/small_floor_ui.gd").on(game.model) and game.build_mode and not game.report_panel.visible,"it opens the small floor")
	check(saves(game)==before,"and that changes no save either")
	game.shell.start_guide()
	check(not is_same(game.model,game.scratch),"the first shift after it is saved as usual")
