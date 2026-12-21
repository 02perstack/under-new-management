extends "res://tests/test_case.gd"
## Kaizen event (#235, ACC-600) and Gemba walk (#243, ACC-601). Hand-worked references on the default bench:
## 5 unused items + 3 loose tools = ceil(5/2)+3 = 6 search min per task; removing the vice 6->5, the boxes 5->5 (no gain), the rags 5->4,
## giving the jig a location 4->3; sorting the needed hammer tags it (+15 missing) so it is reverted and kept as a result.
## Two people x 20 min = 40 person-minutes; observe 1 each, a trial 3, the audit 10.
## Gemba: the 7 of 10 expected kits are held for inspection, so the idle Assembly bench is a symptom, not the cause.
const Model=preload("res://game/sim/simulation.gd")
const K=preload("res://game/sim/kaizen_event.gd")
const G=preload("res://game/sim/gemba_walk.gd")
const F=preload("res://game/sim/five_s.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Cases=preload("res://game/sim/name_after_cases.gd")
const L=preload("res://game/ui/localization.gd")

func load_scenario(file: String):
	var parsed=Scenario.parse(FileAccess.get_file_as_string("res://Training/"+file))
	check(not parsed.has("error"),file+" parses "+str(parsed.get("error","")))
	return parsed.get("model") if parsed.has("model") else null

func run() -> void:
	kaizen()
	gemba()
	inherited()
	await desk()
	if failures.is_empty(): print("PASS: kaizen and gemba %d checks: ACC-600 ACC-601 team and time-box, measured before and after, sustain follow-up; observation, role-play labelled, ledger check and revisit." % checks)
	quit(1 if not failures.is_empty() else 0)

func kaizen() -> void:
	var m=load_scenario("method-the-kaizen-event.json")
	check(Cases.active(m)==["kaizen"] and K.assessment(m).total==0 and not K.assessment(m).passed,"an untouched floor (or buying equipment alone) earns nothing")
	check(K.open(m).contains("at least 2") and K.observe(m,"old_vice").contains("Open the event"),"no event without a team")
	m.s.workers[2].job=0
	check(K.join(m,2).contains("production task"),"someone doing production cannot attend")
	m.s.workers[2].job=-1
	check(K.join(m,0).is_empty() and K.join(m,0).contains("already") and K.join(m,1).is_empty() and K.join(m,2).is_empty() and K.join(m,3).contains("above 3"),"team of at most three")
	m.s.workers.resize(3)
	var cover=load_scenario("method-the-kaizen-event.json")
	cover.s.workers.resize(3)
	check(K.join(cover,0).is_empty() and K.join(cover,1).is_empty() and K.join(cover,2).contains("stay on the floor"),"one person must cover the floor")
	m=load_scenario("method-the-kaizen-event.json")
	K.join(m,0)
	K.join(m,1)
	check(K.open(m).is_empty() and K.budget(m.s.kaizen_event)==40 and K.join(m,2).contains("fixed"),"two people x 20 min = 40 person-minutes")
	check(K.plan(m,"old_vice","sort",1).contains("Observe") and K.trial(m).contains("Plan"),"plan only what was observed; trial only what was planned")
	for id in ["old_vice","boxes","rags","hammer","jig"]: check(K.observe(m,id).is_empty(),"observe "+id)
	check(K.plan(m,"old_vice","sort",0).contains("expected") and K.plan(m,"old_vice","fly",1).contains("sort or set"),"a specific action and an expected gain are required")
	var steps: Array=[["old_vice","sort",6,5],["boxes","sort",5,5],["rags","sort",5,4],["jig","set",4,3]]
	for row in steps:
		check(K.plan(m,row[0],row[1],1).is_empty(),"plan "+row[0])
		check(K.plan(m,"boxes","sort",1).contains("first"),"one open plan at a time")
		K.trial(m)
		var t: Dictionary=m.s.kaizen_event.trials.back()
		check(t.before==row[2] and t.after==row[3] and not t.reverted,"%s measured %d -> %d" % [row[0],row[2],row[3]])
	check(K.plan(m,"hammer","sort",1).is_empty() and K.trial(m).contains("worse") and m.s.kaizen_event.trials.back().reverted and F.find_item(m,"bench","hammer").item.state=="floor","a failed experiment is reverted and kept as a result")
	check(K.standardise(m,"Nobody").contains("owner") and K.report_out(m).contains("standard"),"report-out needs the standard and a real owner")
	check(K.standardise(m,"Ren").is_empty() and K.spent(m)==5+5*3+10 and K.remaining(m)==40-30,"5 observations + 5 trials of 3 + audit 10 = 30 of 40")
	check(K.report_out(m).is_empty() and K.follow_up(m).contains("later shift") and not K.assessment(m).passed,"closed, but not passed until the sustain check is done")
	for i in 20: F.charge(m.s)
	m.s.minute=int(m.s.kaizen_event.closed)+480
	F.audit(m,"bench")
	check(K.follow_up(m).is_empty() and m.s.kaizen_event.follow.held,"audited a shift later: the gain held")
	var a: Dictionary=K.assessment(m)
	check(a.scores==[2,2,2,2] and a.passed,"plan, evidence, trade-off, follow-up all 2: "+str(a))
	check(Cases.submit(m,"kaizen").contains("Kaizen event") and Cases.done(m,"kaizen"),"named only after the practice")
	check(Cases.valid_state(m.s) and Model.broken_system(m.s)=="","record validates")
	# The time-box refuses what it cannot pay for.
	var tight=Model.new()
	tight.start_business(1)
	check(K.configure(tight,{"box_minutes":5}).is_empty() and K.join(tight,0).is_empty() and K.join(tight,1).is_empty() and K.open(tight).is_empty(),"a 5-minute box is 10 person-minutes")
	for id in ["old_vice","boxes","rags"]: K.observe(tight,id)
	K.plan(tight,"old_vice","sort",1)
	K.trial(tight)
	K.plan(tight,"boxes","sort",1)
	K.trial(tight)
	K.plan(tight,"rags","sort",1)
	check(K.trial(tight).contains("time-box") and K.standardise(tight,"Ren").contains("time-box"),"over the budget is refused")
	var bad=tight.copy_model()
	bad.s.kaizen_event.team=[9]
	check(not K.valid_state(bad.s) and K.valid_state(tight.s),"a corrupt record is rejected")

func gemba() -> void:
	var m=load_scenario("method-go-and-see.json")
	check(Cases.active(m)==["gemba"] and not G.assessment(m).passed,"scenario activates the Gemba case only")
	check(G.observe(m,"order").contains("Start at") and G.ask(m,"need").contains("Start at") and G.hypothesise(m,"machine").contains("Observe"),"start at the customer promise before anything else")
	check(G.start(m).is_empty() and G.observe(m,"dock").contains("order first") and G.hypothesise(m,"machine").contains("Observe"),"customer first, then upstream; no hypothesis without a fact")
	check(G.observe(m,"order").is_empty() and G.observe(m,"dock").is_empty() and m.s.gemba_walk.notes.back().text.contains("nothing checked in"),"before the delivery the dock shows nothing, and says so")
	var guard: int=0
	while guard<200 and not m.Receiving.ready(m.s.supply.receiving.dock,m.s.minute):
		m.tick()
		guard+=1
	check(m.check_in_delivery(7,0).contains("7 of 10"),"seven of ten expected kits are checked in and held")
	check(G.observe(m,"dock").is_empty() and m.s.gemba_walk.notes.back().text.contains("7 of 10 expected units received, 7 on quality hold, 0 usable"),"observed count and hold, from the real receipts")
	check(G.observe(m,"machine").is_empty() and m.s.gemba_walk.notes.back().text.contains("idle"),"the bench looks idle")
	check(G.ask(m,"slow").is_empty() and G.blame_asked(m) and G.ask(m,"need").is_empty() and m.s.gemba_walk.notes.back().text.contains("Authored role-play, not live testimony") and m.s.gemba_walk.notes.back().text.contains("7 of 10") and m.s.gemba_walk.notes.back().kind=="testimony","operator replies are labelled authored, carry the real count and stay separate from facts")
	check(G.agree(m,"release","Ren",60).contains("Verify") and G.verify(m).contains("hypothesis"),"no action before a verified hypothesis")
	check(G.hypothesise(m,"machine").is_empty() and G.verify(m).is_empty() and not m.s.gemba_walk.verified.supported,"the idle-machine hypothesis is not supported by the ledger")
	check(G.hypothesise(m,"materials").is_empty() and G.verify(m).is_empty() and m.s.gemba_walk.verified.supported and m.s.gemba_walk.hypotheses.size()==2,"short and held kits are supported; the earlier hypothesis is kept")
	check(G.agree(m,"release","Nobody",60).contains("owner") and G.agree(m,"release","Ren",600).contains("shift"),"owner from the crew and a due time within a shift")
	check(G.agree(m,"release","Ren",60).is_empty() and G.revisit(m).contains("due") and m.s.gemba_walk.action.fits,"agreed feasible action fits the verified cause")
	m.s.minute=int(m.s.gemba_walk.action.due)
	check(G.revisit(m).is_empty() and m.s.gemba_walk.notes.back().text.contains("earlier hypothesis"),"revisit preserves the earlier hypothesis")
	var a: Dictionary=G.assessment(m)
	check(a.scores==[2,2,1,2] and a.passed,"a blame question costs trade-off credit but the walk still passes: "+str(a))
	check(Cases.submit(m,"gemba").contains("Gemba walk") and Cases.valid_state(m.s) and G.valid_state(m.s),"named after the walk")
	# The wrong action is allowed but scores nothing for follow-up fit.
	var w=load_scenario("method-go-and-see.json")
	G.start(w); G.observe(w,"order"); G.hypothesise(w,"person"); G.verify(w)
	check(not w.s.gemba_walk.verified.supported and G.agree(w,"faster","Ren",30).is_empty() and not w.s.gemba_walk.action.fits and not G.assessment(w).passed,"blaming the operator or buying a machine does not fit the evidence")
	var bad=w.copy_model()
	bad.s.gemba_walk.notes.append({"minute":0,"place":"x","kind":"rumour","text":"x"})
	check(not G.valid_state(bad.s),"an unknown note kind is rejected")

func desk() -> void:
	L.install()
	L.select_locale("en")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.model=load_scenario("method-the-kaizen-event.json")
	game.ghost=game.model.copy_model()
	game.refresh()
	game.operations_desk.open_desk()
	var press=func(text: String) -> bool:
		var found: Array=game.report_links.get_children().filter(func(n): return n is Button and n.text==text)
		if found.is_empty(): return false
		found[0].pressed.emit()
		return true
	check(press.call("Kaizen event"),"the desk links to the Kaizen board")
	check(press.call("Add Mara to the team") and press.call("Add Jules to the team") and press.call("Open the time-boxed event"),"team chosen and event opened from the board")
	check(press.call("Observe old vice at the bench") and press.call("Plan: remove old vice if unused") and press.call("Run the planned trial and measure"),"observe, plan, trial from the board")
	check(game.report_text.text.contains("search 6 to 5 min per task") and game.report_text.text.contains("not a literal five-day workshop"),"the board shows the measured before and after and the label")
	game.model=load_scenario("method-go-and-see.json")
	game.ghost=game.model.copy_model()
	game.refresh()
	game.operations_desk.open_desk()
	check(press.call("Gemba walk") and press.call("Start at the customer promise") and press.call("Go to the waiting order"),"the Gemba notebook starts at the customer promise")
	check(game.report_text.text.contains("FACT") and game.report_text.text.contains("Priority harness"),"the notebook records the observation as a fact")
	game.model=load_scenario("inherited-opening.json")
	game.ghost=game.model.copy_model()
	game.refresh()
	game.operations_desk.open_desk()
	check(press.call("Inherited opening") and press.call("Inspect the workaround") and game.report_text.text.contains("guide rail wanders") and press.call("Remove the workaround"),"the desk inspects and then removes the workaround")
	check(game.report_text.text.contains("The workaround is gone.") and game.report_text.text.contains("cause was handled first"),"the page records the informed removal")
	game.operations_desk.open_desk()
	check(press.call("View the desk as: Maintenance") and game.report_text.text.contains("VIEWING AS Maintenance · horizon: The next three shifts") and game.report_text.text.contains("is outside this responsibility"),"the desk can be viewed by responsibility, with a horizon and escalation")
	check(game.report_text.text.find("open work order")<game.report_text.text.find("open safety report"),"the maintenance view lists work orders before safety reports")

## #1307: an inherited shop. Removing the workaround blind brings back a long stop; inspecting first reveals the cause and costs a short one.
func inherited() -> void:
	var I=load("res://game/sim/inherited_opening.gd")
	var blind=load_scenario("inherited-opening.json")
	check(blind.s.has(I.KEY) and blind.s.stations[0].get("outages",[]).is_empty() and blind.s.jobs.size()==2,"the inherited shop opens with its promised order and no stop")
	var informed=blind.copy_model()
	var said: String=I.remove(blind)
	var down: Array=blind.s.stations[0].outages
	check(said.contains("problem it prevented is back") and down.size()==1 and down[0][1]-down[0][0]==I.BLIND_STOP and blind.s.inherited.history.back().event=="blind","removing it without looking costs a long stop")
	check(I.inspect(informed).contains("guide rail wanders") and I.inspect(informed).contains("clamp") and not informed.s.inherited.history.any(func(row): return row.event=="blind"),"inspecting first shows the cause")
	check(I.remove(informed).contains("planned 10 minute stop") and informed.s.stations[0].outages[0][1]-informed.s.stations[0].outages[0][0]==I.PLANNED_STOP and informed.s.inherited.history.map(func(row): return row.event)==["opening","inspected","informed"],"removing it after inspecting costs a short planned stop")
	check(I.remove(informed).contains("no workaround") and I.valid_state(JSON.parse_string(JSON.stringify(informed.s))) and I.valid_state(blind.s),"a second removal is refused and both paths survive a save round-trip")
	var rows: Array=Model.Chapters.history(blind).filter(func(row): return row.kind=="inherited")
	check(rows.map(func(row): return row.tag)==["open","setback"] and Model.Chapters.history(informed).filter(func(row): return row.kind=="inherited").map(func(row): return row.tag)==["open","achieved","achieved"],"the history page shows which path happened")
	var bad: Dictionary=JSON.parse_string(JSON.stringify(blind.s))
	bad.inherited.history.append({"shift":1,"minute":0,"event":"praised"})
	check(not I.valid_state(bad),"an unknown event in a save is rejected")
