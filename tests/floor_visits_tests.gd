extends "res://tests/test_case.gd"
## #1597 (ACC-6112): facts that only a visit shows, paid with the minutes of the walk, and an evening list of what stayed unseen.
const Model=preload("res://game/sim/simulation.gd")
const Visits=preload("res://game/sim/floor_visits.gd")
const Standards=preload("res://game/sim/standards_drift.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const L=preload("res://game/ui/localization.gd")
var game

func prepare(model) -> void:
	model.s[Standards.KEY]={"lapses":[{"kind":0,"shift":1},{"kind":1,"shift":1},{"kind":4,"shift":1}],"checks":[],"failures":[]}
	Talk.trust_map(model)["3"]=Talk.state_for(model,3).merged({"voice":20},true)

func shop():
	var model=Model.new()
	model.start_business(1,1)
	prepare(model)
	return model

func visit(model, place: String, announced: bool) -> Dictionary:
	var before: int=int(model.s.minute)
	check(Visits.start(model,place,announced).is_empty(),"the manager sets off: "+place)
	while Visits.book(model).has("now") and int(model.s.minute)<before+60: model.tick()
	check(int(model.s.minute)-before==Visits.WALK[place],"the walk takes its minutes from the running shift: %s %d" % [place,int(model.s.minute)-before])
	return Visits.book(model).visits.back()

func kinds(entry: Dictionary) -> Array: return entry.seen.map(func(fact): return fact.id)

func rules() -> void:
	var model=shop()
	check(Visits.facts(model).size()==4,"four things are there to see: "+str(Visits.facts(model)))
	check(kinds(visit(model,"handover",false))==["lapse:4"],"in the first half hour the handover can be seen")
	check(kinds(visit(model,"crew",false))==["quiet:3"],"a person who has stopped speaking up is noticed on the floor")
	check(kinds(visit(model,"machines",false))==["lapse:1"],"at the machines a skipped measurement is seen")
	var tidy: Dictionary=visit(model,"store",true)
	check(tidy.announced and tidy.seen.is_empty(),"an announced visit finds the store tidied")
	check(Visits.missed(model).map(func(fact): return fact.id)==["lapse:0"],"the evening list names what stayed unseen: "+str(Visits.missed(model)))
	var trust: int=int(Talk.state_for(model,1).trust)
	check(kinds(visit(model,"store",false))==["lapse:0"],"without a word it is there")
	check(int(Talk.state_for(model,1).trust)==trust-Visits.TRUST,"an unannounced visit costs a little trust")
	trust=int(Talk.state_for(model,1).trust)
	visit(model,"dock",true)
	check(int(Talk.state_for(model,1).trust)==trust,"an announced one does not")
	check(Visits.missed(model).is_empty(),"everything has been seen now")
	while int(model.s.minute)-model.shift_start()<60: model.tick()
	var late: Dictionary=visit(model,"handover",false)
	check(not late.there and late.seen.is_empty(),"later nobody is handing over: the fact was there for half an hour only")
	check(Visits.valid_state(model.s) and model.validate_state(),"the record is valid")
	check(Visits.start(model,"moon",false)=="Choose a place on your floor.","only real places")
	Visits.start(model,"dock",false)
	check(Visits.start(model,"crew",false)=="You are already on your way.","one walk at a time")
	model.s[Visits.KEY].erase("now")
	model.s.minute=model.shift_start()+Model.SHIFT_LENGTH-5
	check(Visits.start(model,"dock",false)=="The shift ends before you get there.","no walk past the end of the shift")
	model.s.business.shift=2
	check(Visits.seen_ids(model).is_empty() and Visits.today(model).visits.is_empty(),"the next shift starts with an empty list")

## A machine run past its instruction, and trouble of the next shift, come from the same hidden state the game itself uses.
func hidden_state() -> void:
	var model=shop()
	model.s.stations[1].instruction={"id":1,"rev":1,"drift":true,"by":0,"minute":0}
	check(Visits.facts(model).any(func(fact): return fact.id=="drift:1" and fact.place=="machines"),"a drift from the instruction can be seen at the machine")
	model.s.stations[1].instruction.drift=false
	check(not Visits.facts(model).any(func(fact): return fact.id=="drift:1"),"and not when there is none")
	var campaign=Model.new()
	campaign.start_business(1,1,true)
	campaign.s.business.shift=6
	for station in campaign.s.stations: station.worked=50
	for worker in campaign.s.workers: worker.worked=50
	var trouble: Dictionary=preload("res://game/sim/shift_problems.gd").forecast(campaign)
	var told: Array=Visits.facts(campaign).filter(func(fact): return fact.id=="tomorrow")
	check(not trouble.is_empty() and told.size()==1 and told[0].kind==trouble.kind and told[0].who==str(trouble.name),"the next shift's trouble is known on the floor before the evening: %s %s" % [trouble,told])
	for kind in ["stop","away","late","rush"]: check(Visits.SEEN.has(kind) and Visits.WALK.has(Visits.PLACE_OF[kind]),"each kind has words and a place: "+kind)
	for bad in [{},{"shift":1,"visits":[{}]},{"shift":1,"visits":[],"now":{"place":"moon","announced":true,"arrive":3}}]:
		campaign.s[Visits.KEY]=bad
		check(not Visits.valid_state(campaign.s),"a damaged record is refused: "+str(bad))

func press(text: String) -> void:
	for node in game.report_links.get_children():
		if node is Button and not node.is_queued_for_deletion() and node.text==text:
			node.pressed.emit()
			return
	check(false,"no button: "+text)

func on_screen(locale: String, size: Vector2i) -> void:
	game.shell.settings.set_value("accessibility","locale",locale)
	game.shell.apply_settings()
	root.size=size
	game.model.s.erase(Visits.KEY)
	prepare(game.model)
	game.running=false
	game.operations_desk.open_desk()
	press(L.t("Go and see"))
	for frame in 3: await process_frame
	check(root.gui_get_focus_owner() is Button and game.report_back.visible,"the keyboard starts on a button, and Back is there")
	var before: int=int(game.model.s.minute)
	for node in game.report_links.get_children():
		if node is Button and node.get_meta("place","")=="machines" and node.text==L.f("Go now without a word (%d minutes)",[Visits.WALK.machines]):
			node.pressed.emit()
			break
	check(game.running and not game.report_panel.visible,"the clock runs while the manager walks")
	for frame in 3000:
		await process_frame
		if game.report_panel.visible: break
	check(not game.running and game.report_panel.visible and int(game.model.s.minute)-before==Visits.WALK.machines,"on arrival the clock stops and the page is back: %d" % (int(game.model.s.minute)-before))
	check(game.report_text.text.contains(L.t(Standards.LAPSES[1][1])),"it shows what was seen: "+game.report_text.text)
	press(L.f("Put it right with the crew: %s",[L.t(Standards.LAPSES[1][1])]))
	check(not Standards.open_lapses(game.model).any(func(lapse): return int(lapse.kind)==1),"what was seen can be put right")
	game.operations_desk.go_and_see.open_evening()
	await process_frame
	check(game.report_text.text.contains(L.t(Standards.LAPSES[0][1])) and not game.report_text.text.contains(L.t(Standards.LAPSES[1][1])),"the evening list names only what stayed unseen")
	if locale=="es": check(not game.report_text.text.contains("report") and not game.report_text.text.contains("shift"),"no English is left")

func run() -> void:
	L.install()
	L.select_locale("en")
	rules()
	hidden_state()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 4: await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	await on_screen("en",Vector2i(1440,900))
	await on_screen("es",Vector2i(960,600))
	await on_screen("en",Vector2i(1920,1080))
	for failure in failures: printerr(failure)
	print(("PASS: floor visits %d checks: ACC-6112" % checks) if failures.is_empty() else ("FAIL: floor visits %d of %d checks failed" % [failures.size(),checks]))
	quit(0 if failures.is_empty() else 1)
