extends "res://tests/test_case.gd"
## #1678: a content pack attaches a company's own text to a decision of a built-in role day or dilemma. It is shown after the
## answer, marked as the company's, exactly as typed, and it changes neither the day nor what is recorded.

const Packs=preload("res://game/sim/content_pack.gd")
const Campaign=preload("res://game/sim/player_campaign.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const Place=preload("res://game/sim/lesson_place.gd")
const Record=preload("res://game/sim/learner_record.gd")
const Days=preload("res://game/ui/role_day_ui.gd")
const L=preload("res://game/ui/localization.gd")
const DAY="team_leader"
const DILEMMA="a-suppliers-gift"
const TEXT="At $50 or more, or after 90 minutes, call the floor lead. Continue" # holds what the game rewrites in its own lines
const SECOND="Write every handover in the blue book."

var game

func run() -> void:
	L.install()
	L.select_locale("en")
	DirAccess.remove_absolute(Packs.STORAGE_PATH)
	rules()
	refusals()
	after_a_change()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.launch_business(1)
	await settle()
	for locale in ["en","es"]:
		game.shell.settings.set_value("accessibility","locale",locale)
		game.shell.store_settings()
		game.shell.apply_settings()
		played_day()
		other_ways()
		await library()
	await small_windows()
	DirAccess.remove_absolute(Packs.STORAGE_PATH)
	game.queue_free()
	await settle()
	print(("PASS: company notes %d checks" % checks) if failures.is_empty() else ("FAIL: %d of %d company notes checks" % [failures.size(),checks]))
	quit(int(not failures.is_empty()))

func settle() -> void:
	for frame in 4: await process_frame

func moment(day: String, decision: int) -> Dictionary:
	return RoleDay.entry_for(day).moments[decision-1]

func note(day: String=DAY, decision: int=1, text: String=TEXT) -> Dictionary:
	return {"day":day,"decision":decision,"mark":Packs.decision_mark(moment(day,decision)),"text":text}

func pack(notes: Array, id: String="our-company") -> Dictionary:
	var made: Dictionary={"format":Packs.FORMAT,"version":1,"id":id,"name":"Our company","scenarios":[{"id":"case","name":"Case","scenario":JSON.parse_string(Scenario.template())}]}
	if not notes.is_empty(): made.notes=notes
	return made

func error(notes: Array) -> String:
	return str(Packs.parse(JSON.stringify(pack(notes))).get("error",""))

func shown(day: String, decision: int, pick: int) -> Array:
	return Packs.notes_after(day,decision-1,moment(day,decision),pick).map(func(row): return row.text)

func rules() -> void:
	check(error([]).is_empty(),"a pack without notes stays valid")
	check(Packs.install(JSON.stringify(pack([]))).get("installed",false) and Packs.load_installed().errors.is_empty() and shown(DAY,1,0).is_empty(),"and shows none")
	var for_one: Dictionary=note(DAY,2,SECOND)
	for_one.option=2
	var written: Dictionary=pack([note(),for_one,note(DILEMMA)])
	check(Packs.install(JSON.stringify(written)).get("installed",false),"a pack with notes is installed")
	check(Packs.load_installed().packs[0].notes.size()==3,"and read again with its notes")
	check(shown(DAY,1,0)==[TEXT] and shown(DAY,1,2)==[TEXT],"a note stands beside its decision, whatever the answer")
	check(shown(DAY,2,1)==[SECOND] and shown(DAY,2,0).is_empty(),"a note on one option only after that answer")
	check(shown(DAY,3,0).is_empty() and shown("plant_manager",1,0).is_empty() and shown(DILEMMA,1,0)==[TEXT],"no other decision and no other day shows it")
	check(Packs.remove("our-company").is_empty() and shown(DAY,1,0).is_empty() and shown(DILEMMA,1,0).is_empty(),"removing the pack removes its notes")
	var entries: Array=[{"name":"One","scenario":written.scenarios[0].scenario},{"name":"Two","scenario":written.scenarios[0].scenario}]
	var campaign: Dictionary=Campaign.make("Two days",entries,[])
	campaign.notes=[note()]
	check(Packs.parse(JSON.stringify(campaign)).has("pack"),"a campaign can hold notes")
	check(Campaign.edited(campaign,"Two days",entries).get("notes",[])==[note()],"editing it keeps them")
	check(not Campaign.edited(campaign,"Two days",entries,["two-days"]).has("notes"),"a copy does not show them twice")

func refusals() -> void:
	var wrong: Dictionary=note()
	wrong.day="no_such_day"
	check(error([note(),wrong])=="Company note 2 names a day that this game does not have: no_such_day","an unknown day: "+error([note(),wrong]))
	wrong=note()
	wrong.decision=6
	check(error([wrong])=="Company note 1 names decision 6, but the day team_leader has decisions 1 to 5.","an unknown decision: "+error([wrong]))
	wrong=note()
	wrong.option=4
	check(error([wrong])=="Company note 1 names option 4, but decision 1 of team_leader has options 1 to 3.","an unknown option: "+error([wrong]))
	wrong=note()
	var mark: String=wrong.mark
	wrong.erase("mark")
	check(error([wrong]).contains("needs the mark "+mark+","),"without a mark the refusal names it: "+error([wrong]))
	wrong.mark=note(DAY,2).mark
	check(wrong.mark!=mark and error([wrong]).contains("needs the mark "+mark+","),"the mark of another decision does not fit")
	for day in ["pile_at_the_bench","assessed/team_leader"]:
		wrong=note()
		wrong.day=day
		check(not error([wrong]).is_empty(),"not a built-in role day or dilemma: "+day)
	for change in [{"decision":0},{"decision":1.5},{"decision":"1"},{"option":0},{"mark":7},{"day":3},{"script":"x"}]:
		check(error([note().merged(change,true)]).begins_with("Company note 1 holds only"),"refused: "+str(change))
	for text in [""," ","a".repeat(601),"Two\nlines","See https://example.org","res://main.tscn",7,{"en":"Two languages"}]:
		check(error([note().merged({"text":text},true)]).begins_with("The text of company note 1"),"refused as a text: "+str(text).left(40))
	check(error([note().merged({"text":"a".repeat(600)},true)]).is_empty(),"600 characters fit")
	var many: Array=[]
	for index in Packs.MAX_NOTES+1: many.append(note())
	check(error(many)=="A pack holds 1 to 64 company notes." and error(many.slice(1)).is_empty(),"64 notes and no more")
	var broken: Dictionary=pack([])
	broken.notes=[]
	check(Packs.parse(JSON.stringify(broken)).has("error"),"an empty list is refused")
	check(not FileAccess.file_exists(Packs.STORAGE_PATH) or Packs.load_installed().packs.is_empty(),"nothing refused was installed")
	L.select_locale("es")
	wrong=note()
	wrong.decision=6
	check(L.dynamic(error([wrong]))=="La nota 1 de la empresa nombra la decisión 6, pero el día team_leader tiene las decisiones 1 a 5.","the refusal in Spanish: "+L.dynamic(error([wrong])))
	L.select_locale("en")

## A new version of the game may change a day. The note is then not shown, and the library still opens.
func after_a_change() -> void:
	var before: Dictionary=moment(DAY,1)
	var later: Dictionary=before.duplicate(true)
	later.options[0].text.en+=" Now."
	check(Packs.decision_mark(later)!=Packs.decision_mark(before),"other words of an answer give another mark")
	later=before.duplicate(true)
	later.at=int(later.at)+1
	check(Packs.decision_mark(later)==Packs.decision_mark(before),"the minute of a decision does not")
	var moved: Dictionary=note(DAY,2)
	moved.decision=1
	var gone: Dictionary=note()
	gone.day="a_day_that_left"
	write_library([pack([moved,gone])])
	check(Packs.load_installed().errors.is_empty() and Packs.load_installed().packs.size()==1,"a library with old notes still opens")
	check(shown(DAY,1,0).is_empty() and shown(DAY,2,0).is_empty(),"and an old note stands beside no decision")
	DirAccess.remove_absolute(Packs.STORAGE_PATH)

func write_library(packs: Array) -> void:
	var file:=FileAccess.open(Packs.STORAGE_PATH,FileAccess.WRITE)
	file.store_string(JSON.stringify({"version":1,"packs":packs}))
	file.close()

func install(notes: Array) -> void:
	check(Packs.install(JSON.stringify(pack(notes))).get("installed",false),"installed for the screen")

func cards(parent: Node) -> Array:
	if not parent.visible: return []
	return parent.get_children().filter(func(node): return str(node.name).begins_with("CompanyNote")).map(func(node): return node.text)

func above() -> Array: return cards(game.session_panels.briefing)
func below() -> Array: return cards(game.session_panels.story)

func card(decision: int, text: String) -> String:
	return L.f("Your company's own text on decision %d. The game did not write it and has not checked it.",[decision])+"\n"+text+"\n"+L.t("From the pack:")+" Our company"

func press(text: String) -> void:
	for node in game.report_links.get_children():
		if node is Button and not node.is_queued_for_deletion() and node.text==text:
			node.pressed.emit()
			return
	check(false,"no button: "+text)

func played_day() -> void:
	var picks: Array=RoleDay.roles()[DAY].play_best.map(func(pick): return int(pick))
	var result: Dictionary=RoleDay.play(DAY,picks)
	install([note(),note(DAY,5,SECOND)])
	Days.show_day(game,DAY,[])
	check(above().is_empty() and below().is_empty() and not game.report_text.text.contains(TEXT),"before the answer nothing of the company is shown")
	for index in picks.size():
		press(RoleDay.text(moment(DAY,index+1).options[picks[index]].text,L.spanish()))
		if index==0:
			check(above()==[card(1,TEXT)],"after the answer the company's text is shown, marked and as typed: "+str(above()))
			check(not JSON.stringify(Place.read()).contains(TEXT),"the place in the day does not hold it")
		elif index<picks.size()-1: check(above().is_empty(),"decision %d has no note" % (index+1))
	check(below()==[card(1,TEXT),card(5,SECOND)],"the result has both, each with its decision: "+str(below()))
	press(L.t("Skip this question"))
	check(below()==[card(1,TEXT),card(5,SECOND)],"and so has the explanation")
	var record=Record.new()
	record.load_record()
	check(not JSON.stringify(record.data).contains("blue book") and not JSON.stringify(game.model.s).contains("blue book"),"neither the learner record nor the save holds it")
	var again: Dictionary=RoleDay.play(DAY,picks)
	check(again.goals==result.goals and again.log==result.log and again.counts==result.counts,"the day and its goals are the same")

## A dilemma and a career day show notes. An assessed day does not: it is a trainer's file with an id of its own.
func other_ways() -> void:
	install([note(),note(DILEMMA)])
	Days.show_day(game,DILEMMA,[0],func(): pass)
	check(above()==[card(1,TEXT)],"a dilemma shows its note")
	Days.show_day(game,DAY,[0],Callable(),"",{"back":func(): Days.show_list(game),"done":func(_picks,_day): pass})
	check(above()==[card(1,TEXT)],"a day of the career too")
	RoleDay.assessed["assessed/ours"]={"day":RoleDay.entry_for(DAY),"goals_shown":true}
	Days.show_day(game,"assessed/ours",[0])
	check(above().is_empty(),"an assessed day shows none")
	RoleDay.assessed.erase("assessed/ours")
	check(Packs.remove("our-company").is_empty(),"the pack is removed")
	Days.show_day(game,DAY,[0])
	check(above().is_empty(),"and its notes are gone")

## Both dialogs of the library say that the pack holds notes.
func library() -> void:
	var holder:=Window.new()
	root.add_child(holder)
	var said:=Label.new()
	holder.add_child(said)
	var made: Dictionary=pack([note()])
	game.casual_mode.confirm_pack_install(holder,JSON.stringify(made),made,said)
	check(dialog_text(holder).contains(L.f("Company notes in this file, shown after an answer in role days and dilemmas: %d",[1])),"installing tells of the notes: "+dialog_text(holder))
	holder.get_children().back().hide() # only one exclusive dialog at a time
	install([note()])
	game.casual_mode.confirm_pack_removal(holder,made,said)
	check(dialog_text(holder).contains(L.t("Its company notes go with it.")),"removing too: "+dialog_text(holder))
	check(Packs.remove("our-company").is_empty(),"cleared")
	holder.queue_free()
	await settle()

func dialog_text(holder: Window) -> String:
	return holder.get_children().filter(func(node): return node is ConfirmationDialog).back().dialog_text

## The longest note on a phone held sideways and in a small window, in Spanish with the largest text.
func small_windows() -> void:
	var before: int=int(game.shell.settings.get_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES[0]))
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	game.shell.apply_settings()
	install([note(DAY,1,"Llama. ".repeat(85).strip_edges())])
	for window in [Vector2i(844,390),Vector2i(800,600)]:
		root.size=window
		await settle()
		Days.show_day(game,DAY,[0])
		await settle()
		var panel: Rect2=game.report_panel.get_global_rect().grow(1)
		var found: Array=game.session_panels.briefing.get_children().filter(func(node): return str(node.name).begins_with("CompanyNote"))
		check(found.size()==1 and found[0].get_global_rect().position.x>=panel.position.x and found[0].get_global_rect().end.x<=panel.end.x,"the note is as wide as the page at %s" % window)
		for choice in moment(DAY,2).options:
			var text: String=RoleDay.text(choice.text,true)
			var buttons: Array=game.report_links.get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion() and node.text==text)
			check(buttons.size()==1,"the answer is there: "+text)
			if buttons.is_empty(): continue
			buttons[0].grab_focus()
			await settle()
			check(buttons[0].has_focus() and panel.intersects(buttons[0].get_global_rect()),"the keys reach each answer under the note at %s" % window)
	check(Packs.remove("our-company").is_empty(),"cleared after the small windows")
	game.shell.settings.set_value("accessibility","menu_text_size",before)
	game.shell.apply_settings()
	root.size=Vector2i(1440,900)
