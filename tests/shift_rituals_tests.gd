extends "res://tests/test_case.gd"
## ACC-420 (#108) and ACC-421 (#110): the shift huddle and shift handover screens in the real game
## (main.tscn), driven only by their link buttons. The huddle takes three people off the floor for five minutes
## (15 person-minutes) and files one owned action; repeating it adds nothing. The handover checklist writes two of
## three live facts: an omitted machine fault is repaired later (minute 35 against 26), inspecting it removes the
## delay, and a new shift starts on the handover page when one is waiting. Spanish pages render.
## Fixture: Business 1; Inspection (station 2) broken for the huddle; for the handover Assembly (1) is broken,
## Inspection (2) is stopped for safety, 8 sheet stock arrives at minute 28, Jules (1) is floor lead with Ren (2) backup.

const Model=preload("res://game/sim/simulation.gd")
const Huddle=preload("res://game/sim/huddle.gd")
const Handover=preload("res://game/sim/handover.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const People=preload("res://game/sim/people.gd")
const L=preload("res://game/ui/localization.gd")

var game

func links() -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion())

## Presses the first link whose text contains `part`; a missing link is a failure.
func press(part: String) -> bool:
	for button in links():
		if button.text.contains(part):
			button.pressed.emit()
			return true
	check(false,"link '%s' is offered; have %s" % [part,str(links().map(func(button): return button.text))])
	return false

func page() -> String:
	return game.report_text.text

func install(model) -> void:
	game.model=model
	game.ghost=model.copy_model()
	game.refresh()

func huddle_fixture() -> Model:
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=true
	model.s.stations[2].broken=true
	return model

func handover_fixture() -> Model:
	var model=Model.new()
	model.start_business(1)
	Delegation.appoint(model,"floor",1,2,500)
	model.s.supply.spares=1
	model.s.stations[1].broken=true
	Safety.stop_work(model,1,2,"Guard fault","Guard loose")
	model.buy_material(0)
	return model

func run() -> void:
	L.install()
	L.select_locale("en")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	huddle()
	briefing()
	adjusted_window()
	handover("full")
	handover("omit")
	handover("inspect")
	pending_on_new_shift()
	spanish()
	if failures.is_empty(): print("PASS: shift rituals %d checks: ACC-420 ACC-421 huddle screen with person-minute cost and owned action, handover checklist with omission consequence, new-shift handover prompt, Spanish." % checks)
	quit(0 if failures.is_empty() else 1)

func huddle() -> void:
	var model=huddle_fixture()
	install(model)
	game.shift_rituals.show_huddle()
	check(page().contains("SHIFT HUDDLE") and page().contains("[ ] ") and model.s.business.get("daily_actions",[]).is_empty(),"the huddle page lists the real problem and opening it records nothing")
	press("Share:")
	check(page().contains("[x] "),"sharing an item ticks it")
	press("Owner of")
	check(links().any(func(b): return b.text=="Owner of Inspection: Mara"),"the owner link cycles to a crew member: "+str(links().map(func(b): return b.text)))
	press("Hold the huddle")
	var actions: Array=model.s.business.daily_actions
	var rec: Dictionary=Huddle.section(model).records[0]
	check(rec.person_minutes==15 and rec.minutes==5 and actions.size()==1 and actions[0].owner=="Mara" and actions[0].state=="open","five minutes with three people is 15 person-minutes and one owned action")
	check(not model.within_worker_calendar(model.s.workers[0]) and model.within_worker_calendar(model.s.workers[3]),"the attendees are off the floor, the others are not")
	check(page().contains("15 person-minutes"),"the page shows the cost")
	press("Hold the huddle")
	check(Huddle.section(model).records.size()==1 and actions.size()==1,"pressing hold again records no second huddle or action")

## ACC-4040 (#543): from the huddle page, one item told to three people who share no first language. It is refused
## until each has the support they asked for and there is time to say it back; then it is recorded and paid once.
func briefing() -> void:
	var model=huddle_fixture()
	install(model)
	game.shift_rituals.show_huddle()
	press("Brief a team with several first languages")
	var state: String=JSON.stringify(model.s)
	press("Hold the briefing")
	check(page().contains("Choose at least one item") and JSON.stringify(model.s)==state,"nothing shared is refused: "+page())
	press("Share:")
	check(page().contains("Mara asks for an interpreter.") and page().contains("Jules asks for a demonstration at the machine.") and page().contains("Ren asks for notes in their own language.") and page().contains("Cannot say the action back yet.") and page().contains("a little faster for the next 6 batches"),"each person asks for their own support: "+page())
	press("Hold the briefing")
	check(page().contains("Someone has no support yet.") and JSON.stringify(model.s)==state,"no support arranged is refused")
	for name in ["Mara","Jules","Ren"]: press("Support for "+name)
	press("Hold the briefing")
	check(page().contains("Someone cannot say the action back yet.") and JSON.stringify(model.s)==state,"support nobody asked for does not get the message across")
	press("Support for Jules")
	for turn in 2: press("Support for Ren")
	check(not page().contains("Cannot say the action back yet.") and page().count("Says back: ")==3,"everyone says the action back")
	check(page().contains("1 item(s) with 3 people need at least 6 minutes"),"the page adds the time to say it back")
	press("Hold the briefing")
	check(page().contains("That is too short") and JSON.stringify(model.s)==state,"five minutes are refused")
	press("Duration: 5 minutes")
	press("Hold the briefing")
	var records: Array=Huddle.section(model).records
	check(records.size()==1 and records[0].access.size()==3 and records[0].person_minutes==30 and model.s.business.daily_actions.size()==1,"the briefing is recorded with its cost and one owned action")
	check(page().contains("BRIEFINGS HELD") and page().contains("Mara: an interpreter"),"the page lists who had which support")
	check(model.s.stations[2].broken and model.validate_state(),"the machine stays broken and the state is valid")
	press("Hold the briefing")
	check(records.size()==1,"pressing again records nothing more")

## ACC-4041 (#543): the page from the roster board reserves a colleague's time only when both people agree and next
## shift's work stays covered.
func adjusted_window() -> void:
	var model=huddle_fixture()
	install(model)
	game.people_surface.demand=0
	game.people_surface.show_roster()
	press("Agree an adjusted work window")
	var state: String=JSON.stringify(model.s)
	check(page().contains("Asked for, 11:40–12:20") and page().contains("Other time, 13:40–14:20") and page().contains("Mara can still work 3h 0m"),"both times are planned against next shift's work: "+page())
	press("Reserve the agreed time")
	check(page().contains("Both people must agree first.") and JSON.stringify(model.s)==state,"nobody asked, nothing reserved")
	press("Mara: not asked yet")
	press("Jules: not asked yet")
	press("Jules: agrees")
	press("Reserve the agreed time")
	check(JSON.stringify(model.s)==state,"a representative who does not agree keeps it open")
	press("Ask both about: the time asked for")
	check(links().any(func(b): return b.text.begins_with("Mara: not asked yet")) and links().any(func(b): return b.text.begins_with("Jules: not asked yet")),"a new proposal is asked again")
	press("Mara: not asked yet")
	press("Jules: not asked yet")
	press("Reserve the agreed time")
	check(People.reserved_at(model.s.workers[0],340)=="Consulted protected time" and People.reserved_at(model.s.workers[0],220).is_empty(),"the agreed time is reserved: "+page())
	check(page().contains("Agreed: Mara has protected time 13:40–14:20. Jules spoke for the crew.") and model.validate_state(),"the page confirms it")
	check(links().any(func(b): return b.text.begins_with("Practise it first")),"ACC-4725: the page offers the talks as a practice")
	press("Representative: Jules")
	check(not links().any(func(b): return b.text.begins_with("Representative: Mara")),"nobody represents themselves")
	# Work the crew cannot cover without the colleague: both agree and it is still refused with the reason.
	model=huddle_fixture()
	for index in [2,3]: model.s.workers[index].departed={"minute":0,"shift":1,"cause":"resigned"}
	model.s.workers[1].personal_leave=[[220,440]]
	model.s.workers[1].onboarding={"until_shift":2}
	model.s.workers[0].personal_leave=[[420,440]]
	install(model)
	game.people_surface.show_roster()
	press("Agree an adjusted work window")
	for turn in 2: press("Asked for: lasts")
	press("Mara: not asked yet")
	press("Jules: not asked yet")
	state=JSON.stringify(model.s)
	press("Reserve the agreed time")
	check(page().contains("cannot cover next shift's work") and JSON.stringify(model.s)==state,"uncovered work refuses the time: "+page())
	game.people_surface.demand=1
	press("Reserve the agreed time")
	press("Back to roster board")
	press("Agree an adjusted work window")
	press("Mara: not asked yet")
	press("Jules: not asked yet")
	press("Reserve the agreed time")
	check(page().contains("not covered even without this"),"a gap that was already there is named as such: "+page())
	game.people_surface.demand=0

## mode: "full" writes the fault (repaired at minute 26), "omit" leaves it out (found on the walk at 10, back at 35),
## "inspect" leaves it out but the incoming lead inspects it from the page (26).
func handover(mode: String) -> void:
	var omit_fault: bool=mode!="full"
	var model=handover_fixture()
	install(model)
	game.shift_rituals.show_handover()
	check(page().contains("SHIFT HANDOVER") and page().contains("[ ] "),"the checklist lists the live facts")
	var physical=func(): return JSON.stringify([model.s.stations.map(func(s): return [s.get("broken",false),s.get("holds",{})]),model.s.supply.stock,model.s.supply.incoming,model.s.cash])
	var before: String=physical.call()
	press("Write: 8 ")
	press("Write: Inspection")
	if not omit_fault: press("Write: Assembly")
	press("Write the handover")
	var rec: Dictionary=Handover.records(model)[0]
	check(rec.author==3 and rec.written.size()==(2 if omit_fault else 3),"the outgoing lead's ticked facts are written")
	check(before==physical.call(),"writing the handover changes no physical fact")
	check(page().contains("NOT written")==omit_fault,"the page marks what was left out")
	press("Take over as Mara")
	check(Handover.records(model)[0].has("ack"),"the incoming lead takes over")
	if mode=="inspect": press("Inspect now: Assembly")
	var fixed: int=-1
	for i in 60:
		model.tick()
		if fixed<0 and not model.s.stations[1].broken: fixed=int(model.s.minute)
	var expected: int=35 if mode=="omit" else 26
	check(fixed==expected,"%s: the fault is back at minute %d, got %d" % [mode,expected,fixed])
	check(model.s.stations[2].holds.has("report"),"%s: the safety stop is still in force" % mode)

func pending_on_new_shift() -> void:
	var model=handover_fixture()
	install(model)
	game.shift_rituals.show_handover()
	press("Write: Inspection")
	press("Write the handover")
	check(game.shift_rituals.pending().size()>0,"the handover waits for the next shift")
	var guard: int=0
	while not model.shift_ended() and guard<3000:
		model.tick()
		guard+=1
	game.business_action("next_business_shift")
	check(int(model.s.business.shift)==2 and page().contains("SHIFT HANDOVER") and links().any(func(b): return b.text.begins_with("Take over as")),"a new shift opens on the waiting handover")
	press("Take over as")
	check(Handover.records(model)[0].has("ack"),"the handover is taken over from that page")

func spanish() -> void:
	L.select_locale("es")
	install(huddle_fixture())
	game.shift_rituals.show_huddle()
	check(page().contains("REUNIÓN DE ARRANQUE") and links().any(func(b): return b.text=="Celebrar la reunión"),"the huddle page renders in Spanish")
	press("Compartir")
	press("Informar a un equipo")
	check(L.dynamic("Order 08 waits: Sheet stock")=="El pedido 08 espera: "+L.t("Sheet stock"),"a waiting order on the board reads in Spanish: "+L.dynamic("Order 08 waits: Sheet stock"))
	for material in game.model.MATERIALS: check(L.dynamic("Waiting for %s." % material)=="Esperando "+L.t(material)+"." and L.t(material)!=material,"the report names a missing material in Spanish: "+L.dynamic("Waiting for %s." % material))
	check(page().contains("REUNIÓN EN VARIOS IDIOMAS") and page().contains("Mara pide un intérprete."),"the briefing renders in Spanish: "+page())
	game.people_surface.show_roster()
	press("Acordar un horario adaptado")
	check(page().contains("HORARIO ADAPTADO") and page().contains("dentro de la cobertura cualificada") and links().any(func(b): return b.text=="Mara: sin preguntar (cambiar)"),"the adjusted window renders in Spanish: "+page())
	install(handover_fixture())
	game.shift_rituals.show_handover()
	check(page().contains("TRASPASO DE TURNO") and page().contains("averiada y sin reparar"),"the handover page and its facts render in Spanish")
	L.select_locale("en")
