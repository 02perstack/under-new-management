extends "res://tests/test_case.gd"
## #434: three connected practice shifts. Each shift fails untouched and has two sound answers, the first shift's
## answers fail the later shifts, and the sequence, history, skip and help work on the real floor. Every outcome
## here is a run of the simulation.

const Track=preload("res://game/sim/shift_track.gd")
const Ladder=preload("res://game/sim/guidance_ladder.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const People=preload("res://game/sim/people.gd")
const Strategies=preload("res://game/sim/strategy_ledger.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")
const Spanish=preload("res://game/ui/localization_es.gd")

func act(m, move: String) -> void:
	match move:
		"none": pass
		"machine choice": check(Strategies.apply(m,"machine")=="","the machine choice buys a machine")
		"second assembly": check(m.place(1,Vector2i(5,6)).begins_with("Layout updated"),"second Assembly machine is placed")
		"press-fit":
			var machine: Array=Catalogue.machines(1).filter(func(c): return c.name=="Press-fit station")
			check(m.place_catalogue_machine(machine[0],Vector2i(5,6)).begins_with("Layout updated"),"catalogue Assembly machine is placed")
		"standard kits":
			for lot in 3: m.buy_material(1,0)
		"express kits":
			for lot in 3: m.buy_material(1,1)
		"train": check(m.train(1).begins_with("Training started"),"training starts")
		"hire": check(m.s.workers.size()+1>0 and People.hire(m).contains("joined"),"hire succeeds")

func on_time(index: int, move: String, hints: int=0) -> int:
	var source: String=FileAccess.get_file_as_string(Track.path(index))
	var parsed: Dictionary=Scenario.parse(source)
	check(not parsed.has("error"),"shift %d parses: %s" % [index,parsed.get("error","")])
	var m=parsed.model
	m.set_record(Ladder.KEY,Ladder.from_case(JSON.parse_string(source)))
	for i in hints: check(not m.take_guidance_hint().is_empty(),"shift %d gives hint %d" % [index,i+1])
	act(m,move)
	while not m.shift_ended(): m.tick()
	print("  shift %d · %-15s · %d of %d on time" % [index,move,m.on_time(),m.s.jobs.size()])
	return m.on_time()

func content() -> void:
	for index in range(1,4):
		var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Track.path(index)))
		var record: Dictionary=Track.from_case(data)
		check(not record.is_empty() and int(record.index)==index,"shift %d names its place" % index)
		for key in Track.TEXTS: check(not str(record.get(key,"")).is_empty(),"shift %d names its %s" % [index,key])
		var guidance: Dictionary=Ladder.from_case(data)
		check(int(guidance.get("level",0))==index,"shift %d has guidance level %d" % [index,index])
		check(Ladder.hints_left({"guidance":guidance})==3,"shift %d offers help on request" % index)
		var texts: Array=[data.brief,guidance.evidence,guidance.question]+guidance.hints+Track.TEXTS.map(func(k): return data.shift[k])
		for text in texts:
			check(text.is_empty() or Spanish.UI.has(text),"Spanish for: "+str(text))

func outcomes() -> void:
	var answers={1:["second assembly","press-fit"],2:["standard kits","express kits"],3:["train","hire"]}
	for index in answers:
		var target: int=JSON.parse_string(FileAccess.get_file_as_string(Track.path(index))).shift.target
		check(on_time(index,"none")<target,"shift %d is missed untouched" % index)
		for move in answers[index]:
			check(on_time(index,move)>=target,"shift %d is met by %s" % [index,move])
		for earlier in range(1,index):
			for move in answers[earlier]:
				check(on_time(index,move)<target,"shift %d is not solved by shift %d's answer, %s" % [index,earlier,move])
	# #1342: the game's own "buy another machine" choice has to place it where it helps.
	check(on_time(1,"machine choice")>=int(JSON.parse_string(FileAccess.get_file_as_string(Track.path(1))).shift.target),"shift 1 is met by the machine choice")
	check(on_time(3,"none",3)==on_time(3,"none"),"taking every hint does not change the simulation")

func link(game, text: String) -> Button:
	for node in game.report_panel.find_children("*","Button",true,false):
		if node.text==text and not node.is_queued_for_deletion(): return node
	return null

func floor_flow() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(game.start_workplace_case(FileAccess.get_file_as_string(Track.path(1))).is_empty(),"shift 1 loads")
	await process_frame
	var guide=game.workshop_guide
	check(guide.visible and guide.heading.text==L.f("Shift %d of 3 · practice",1),"shift 1 card shows its place")
	check(guide.instruction.text.contains("Run 40 minutes") and guide.instruction.text.contains(L.t("Help never changes the simulation. This is practice, not an assessment.")),"level 1 shows the evidence and says it is practice")
	check(guide.note_button.visible,"help can be asked for on the supported shift")
	check(guide.evidence_button.visible and guide.evidence_button.text==L.t("Skip the introduction"),"the introduction can be skipped")
	guide.dismiss_button.pressed.emit()
	await process_frame
	check(guide.visible and not guide.instruction.visible and guide.dismiss_button.text==L.t("Show help"),"hiding the help leaves a way back")
	guide.dismiss_button.pressed.emit()
	await process_frame
	check(guide.instruction.visible,"help opens again")
	guide.note_button.pressed.emit()
	await process_frame
	check(Ladder.hints_used(game.model.s)==1,"a hint on shift 1 is counted")
	act(game.model,"second assembly")
	while not game.model.shift_ended(): game.model.tick()
	game.show_report()
	await process_frame
	check(game.report_text.text.contains(L.t(game.model.s.shift_track.capability)),"the report names what the shift asked for")
	var next: Button=link(game,L.f("Continue to shift %d",2))
	check(next!=null,"the report offers shift 2")
	if next==null: game.queue_free(); return
	next.pressed.emit()
	await process_frame
	await process_frame
	check(game.model.s.workplace.name=="Shift 2: The same late orders" and game.model.s.minute==0,"shift 2 follows shift 1")
	var history: Array=game.model.s.shift_track.history
	check(history.size()==1 and int(history[0].index)==1 and int(history[0].hints)==1 and history[0].did==["Bought a machine"] and int(history[0].on_time)>=6,"shift 1's result and decision carry")
	check(guide.visible and guide.instruction.text.contains(L.t("Bought a machine")),"the card shows the earlier decision")
	check(game.opening_shift.shift_track.history.size()==1,"a restart keeps the history")
	check(not guide.evidence_button.visible,"only the introduction can be skipped")
	var stored=JSON.parse_string(JSON.stringify(game.model.s))
	check(SaveValidation.check_state(stored),"the sequence survives save validation")
	stored.shift_track.history[0].did=["Won"]
	check(not SaveValidation.check_state(stored),"a forged history is refused")
	while not game.model.shift_ended(): game.model.tick()
	game.show_report()
	await process_frame
	check(link(game,L.f("Continue to shift %d",3))!=null,"a missed target does not block shift 3")
	link(game,L.f("Continue to shift %d",3)).pressed.emit()
	await process_frame
	await process_frame
	check(int(game.model.s.shift_track.index)==3 and game.model.s.shift_track.history.size()==2,"shift 3 follows with both earlier shifts")
	check(not guide.instruction.text.contains("Mara") and guide.note_button.visible,"shift 3 shows no diagnosis until asked")
	for hint in 3:
		guide.note_button.pressed.emit()
		for frame in 4: await process_frame
	check(Ladder.hints_used(game.model.s)==3 and game.model.s.minute==0,"all three hints can be read before the shift runs")
	check(guide.size.y<700,"the card with every hint still leaves Hide help on a 900px screen (%d px)" % guide.size.y)
	var window: Vector2i=root.size
	for small in [Vector2i(1280,720),Vector2i(960,600),Vector2i(800,600),Vector2i(844,390)]:
		root.size=small
		for frame in 8: await process_frame
		check(guide.dismiss_button.get_global_rect().end.y<850.0,"%s: Hide help is on screen under every hint (%d)" % [small,guide.dismiss_button.get_global_rect().end.y])
	root.size=window
	while not game.model.shift_ended(): game.model.tick()
	game.show_report()
	await process_frame
	check(link(game,L.f("Continue to shift %d",4))==null and game.report_text.text.contains(L.t("That was the last shift. Finishing the three shifts is not proof that you can do this at work.")),"the sequence ends without claiming learning")
	check(game.start_workplace_case(FileAccess.get_file_as_string(Track.path(1))).is_empty(),"shift 1 loads again")
	await process_frame
	guide.evidence_button.pressed.emit()
	await process_frame
	await process_frame
	check(int(game.model.s.shift_track.index)==2 and game.model.s.shift_track.history[0].skipped,"skipping the introduction opens shift 2 and records the skip")
	game.open_workshop_library()
	await process_frame
	var picker=game.find_child("CasePicker",true,false)
	var titles: Array=range(picker.item_count).map(func(i): return picker.get_item_text(i).get_slice("\n",0))
	check("Three shifts: find what limits the work" in titles,"the sequence is in the workshop library")
	game.queue_free()

func run() -> void:
	content()
	outcomes()
	await floor_flow()
	if failures.is_empty():
		print("PASS: three connected shifts, each with two sound answers, earlier answers failing later shifts, history, skip and help (%d checks)" % checks)
		quit(0)
	else:
		quit(1)
