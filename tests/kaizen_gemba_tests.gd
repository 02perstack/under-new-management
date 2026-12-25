extends "res://tests/test_case.gd"
## Kaizen event (#235, ACC-600) and Gemba walk (#243, ACC-601). Hand-worked references on the default bench:
## 5 unused items + 3 loose tools = ceil(5/2)+3 = 6 search min per task; removing the vice 6->5, the boxes 5->5 (no gain), the rags 5->4,
## giving the jig a location 4->3; sorting the needed hammer tags it (+15 missing) so it is reverted and kept as a result.
## Two people x 20 min = 40 person-minutes; observe 1 each, a trial 3, the audit 10.
## Claims (#669, ACC-4960 to 4963): what the walk says is read back from the live floor and compared with the simulation's own reason.
## Gemba: the 7 of 10 expected kits are held for inspection, so the idle Assembly bench is a symptom, not the cause.
const Model=preload("res://game/sim/simulation.gd")
const K=preload("res://game/sim/kaizen_event.gd")
const G=preload("res://game/sim/gemba_walk.gd")
const F=preload("res://game/sim/five_s.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Cases=preload("res://game/sim/name_after_cases.gd")
const L=preload("res://game/ui/localization.gd")
const C=preload("res://game/sim/claim_walk.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")

func load_scenario(file: String):
	var parsed=Scenario.parse(FileAccess.get_file_as_string("res://Training/"+file))
	check(not parsed.has("error"),file+" parses "+str(parsed.get("error","")))
	return parsed.get("model") if parsed.has("model") else null

func run() -> void:
	kaizen()
	gemba()
	inherited()
	claims_from_the_floor()
	each_cause()
	claim_record()
	await desk()
	await claim_on_the_floor()
	await reason_stays_hidden()
	if failures.is_empty(): print("PASS: kaizen and gemba %d checks: ACC-600 ACC-601 team and time-box, measured before and after, sustain follow-up; observation, role-play labelled, ledger check and revisit. ACC-4960 to ACC-4963 a claim checked on the floor." % checks)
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

const FLOORS=["","method-go-and-see.json","wrong-bottleneck.json","machined-pump-parts.json","control-panel-build.json","rush-order.json","sector-fabrication.json","mature-workshop.json","late-kit.json"]
## How simulation.gd:reason() words each cause. A stopped machine with no breakdown reads there as missing capacity.
const REASONS={"busy":["capacity"],"stopped":["capacity","broken down","safety hold"],"person":["qualified, available person"],"material":["Waiting for "],"held":["Waiting for "],"slots":["free WIP slot"]}

## Rules on a claim from the text of the facts alone, as a careful player can: null when no fact speaks about it.
func judged(m):
	var walk: Dictionary=m.s[C.KEY]
	for entry in walk.sheet:
		if int(m.s.stations[int(entry.station)].kind)!=int(walk.claim.kind): continue
		for row in entry.rows:
			var a: Array=row.args
			match [walk.claim.cause,row.key]:
				["stopped","seen.row"]: return a[1]==0 and a[2]==0
				["busy","seen.row"]: return a[1]==0 and a[2]>0
				["person","seen.person"]: return a[2]==0
				["material","seen.stock"]: return a[2]<a[1] and a[3]==0
				["held","seen.stock"]: return a[2]<a[1] and a[3]>0
				["slots","seen.slots"]: return a[0]>=a[1]
			if row.key in ["seen.open","seen.taken","seen.reserved","seen.blocked","seen.stopped"]:
				if walk.claim.cause=="stopped": return row.key=="seen.stopped"
				if walk.claim.cause=="busy": return row.key in ["seen.taken","seen.reserved","seen.blocked"]
	return null

## Walks every machine of the sheet; `how` names the sort for each statement.
func sort_all(m, how: Callable) -> void:
	for entry in m.s[C.KEY].sheet: for row in entry.rows: C.sort(m,int(entry.station),how.call(row))

func claims_from_the_floor() -> void:
	var told: Dictionary={true:0,false:0}
	var causes: Dictionary={}
	var claimed: Dictionary={}
	var mistaken: int=0
	for file in FLOORS:
		var m=Model.new()
		if file=="": m.start_business(1)
		else: m=load_scenario(file)
		var walks: int=FLOORS.find(file)*100 # its own draws: with the same minutes and counts every floor would repeat one row of luck
		for minute in 130:
			m.tick()
			if minute%7!=0: continue
			if file=="wrong-bottleneck.json" and minute==70: for st in m.s.stations: if int(st.kind)==1: st.broken=true
			for job in C.waiting(m):
				var cause: String=C.cause_of(m,job)
				check(REASONS[cause].any(func(part): return m.reason(job).contains(part)),"%s minute %d: %s agrees with the floor's own reason: %s" % [file,minute,cause,m.reason(job)])
			if C.waiting(m).is_empty(): continue
			m.s[C.KEY]={"count":walks,"proven":0,"verdict":"none"}
			walks+=1
			var before: int=m.s.hash()
			check(C.start(m).is_empty() and C.active(m),file+": a walk starts")
			var walk: Dictionary=m.s[C.KEY]
			var so: bool=C.is_true(walk)
			told[so]+=1
			causes[walk.truth.cause]=true
			claimed[walk.claim.cause]=true
			check(judged(m)==so,"%s minute %d: the facts settle it: %s against %s" % [file,minute,walk.claim,walk.truth])
			for entry in walk.sheet:
				var sorts: Array=entry.rows.map(func(row): return row.is)
				check("fact" in sorts and "guess" in sorts and entry.rows.all(C.valid_row),"every machine on the route has something to see and a guess")
				mistaken+=entry.rows.filter(func(row): return row.key=="said."+walk.claim.cause and not so and int(m.s.stations[int(entry.station)].kind)==int(walk.truth.kind)).size()
			var saved: Dictionary=m.s.duplicate(true)
			sort_all(m,func(row): return row.is)
			var good: Dictionary=C.rule(m,"true" if judged(m) else "wrong")
			check(good.right and good.proof and good.found and good.slips.is_empty() and good.missed.is_empty() and m.s[C.KEY].proven==1,file+": careful sorting and ruling proves it, and finds what holds the order")
			check(C.rule(m,"true").is_empty() and not C.sort(m,int(walk.sheet[0].station),"fact"),"a ruling is final")
			# Every ruling without the fact stays unproven, right or not; so does every fact taken for a guess.
			for verdict in ["true","wrong"]:
				for how in [func(_row): return "",func(row): return "guess" if row.is=="fact" else row.is]:
					m.s=saved.duplicate(true)
					sort_all(m,how)
					var bare: Dictionary=C.rule(m,verdict)
					check(bare.right==((verdict=="true")==so) and not bare.proof and m.s[C.KEY].proven==0,"no fact, no proof")
			m.s=saved.duplicate(true)
			sort_all(m,func(_row): return "fact")
			var all_facts: Dictionary=C.rule(m,"true" if so else "wrong")
			check(all_facts.right and all_facts.mixed and not all_facts.slips.is_empty() and m.s[C.KEY].proven==0,"calling everything a fact proves nothing, even with the right ruling")
			m.s.erase(C.KEY)
	check(told[true]>15 and told[false]>15 and absf(float(told[true]-told[false]))<0.35*(told[true]+told[false]),"some claims are true and some wrong, so neither answer is a habit that wins: "+str(told))
	check(causes.size()>=5 and claimed.size()>=5,"many causes really occur and are claimed: %s and %s" % [causes.keys(),claimed.keys()])
	check(mistaken>0,"somebody at the machine can honestly be mistaken")

## Every cause on purpose, on a floor changed by hand: the reason, the claim about that very order and the facts agree.
func each_cause() -> void:
	var m=Model.new()
	m.start_business(1)
	while not m.live_jobs().any(func(job): return job.status=="Waiting" and C.cause_of(m,job)=="busy"): m.tick()
	var id: int=int(m.live_jobs().filter(func(job): return job.status=="Waiting" and C.cause_of(m,job)=="busy")[0].id)
	var floors: Dictionary={"busy":m.s.duplicate(true)}
	var kind: int=int(m.remaining_operations(m.s.jobs[id])[0])
	var at: Array=C.at_kind(m,kind)
	for st in at: st.broken=true
	floors.stopped=m.s.duplicate(true)
	for st in at:
		st.broken=false
		st.busy=-1
		st.erase("blocked_job")
	check(C.cause_of(m,m.s.jobs[id])!="busy","a machine set free is not busy")
	for worker in m.s.workers: worker.skills=worker.skills.filter(func(skill): return int(skill)!=kind)
	floors.person=m.s.duplicate(true)
	m=load_scenario("method-go-and-see.json")
	floors.material=m.s.duplicate(true)
	while not m.Receiving.ready(m.s.supply.receiving.dock,m.s.minute): m.tick()
	m.check_in_delivery(7,0)
	floors.held=m.s.duplicate(true)
	m=Model.new()
	m.start_business(1)
	m.s.cap=m.active_count()
	floors.slots=m.s.duplicate(true)
	for cause in C.CAUSES:
		m.s=floors[cause].duplicate(true)
		var about: int=id if cause in ["busy","stopped","person"] else 0
		var job: Dictionary=m.s.jobs[about]
		check(C.cause_of(m,job)==cause and REASONS[cause].any(func(part): return m.reason(job).contains(part)),"%s: the walk and the floor agree: %s, %s" % [cause,C.cause_of(m,job),m.reason(job)])
		var claims: Dictionary={}
		for count in 12:
			m.s=floors[cause].duplicate(true)
			m.s[C.KEY]={"count":count,"proven":0,"verdict":"none"}
			check(C.start(m,about).is_empty() and m.s[C.KEY].order==m.s.jobs[about].name and m.s[C.KEY].truth.cause==cause and judged(m)==C.is_true(m.s[C.KEY]),"%s: a claim about the chosen order, settled by a fact: %s" % [cause,m.s[C.KEY].claim])
			claims[C.is_true(m.s[C.KEY])]=true
			var rest: Dictionary=m.s.duplicate(true)
			rest.erase(C.KEY)
			check(rest==floors[cause],cause+": the walk changes nothing else")
		check(claims.size()==2,cause+": is claimed truly and wrongly")

func claim_record() -> void:
	# The parts came but are held: "not enough arrived" is half true, and only the count on the floor tells them apart.
	var m=load_scenario("method-go-and-see.json")
	check(C.cause_of(m,m.s.jobs[0])=="material","before the delivery the material is missing")
	while not m.Receiving.ready(m.s.supply.receiving.dock,m.s.minute): m.tick()
	m.check_in_delivery(7,0)
	check(C.cause_of(m,m.s.jobs[0])=="held" and C.stock(m,m.s.jobs[0])=={"name":"Electrical kits","need":4,"usable":0,"held":7},"afterwards it is there and held: "+str(C.stock(m,m.s.jobs[0])))
	check(not C.sort(m,1,"fact") and C.rule(m,"true").is_empty() and C.debrief(m).is_empty(),"nothing to sort or rule on before a walk")
	# A save with the older notebook in progress loads, with and without a claim beside it.
	G.start(m); G.observe(m,"order"); G.observe(m,"dock"); G.hypothesise(m,"machine")
	var old: Dictionary=JSON.parse_string(JSON.stringify(m.s))
	check(SaveValidation.problem(old).is_empty() and not old.has(C.KEY),"an older save with a walk in progress is valid: "+SaveValidation.problem(old))
	check(C.start(m).is_empty() and C.start(m).contains("already") and m.s.gemba_walk.notes.size()==4,"one claim at a time, and the notebook keeps its notes")
	C.sort(m,1,"fact")
	C.sort(m,1,"said")
	check(C.take_back(m,1) and C.notes_at(m,1).size()==1 and not C.take_back(m,2) and not C.sort(m,1,"rumour"),"a note can be taken back")
	var other=Model.new()
	other.s=JSON.parse_string(JSON.stringify(m.s))
	check(SaveValidation.problem(other.s).is_empty() and Model.valid_systems(other.s),"a claim in progress saves and loads: "+SaveValidation.problem(other.s))
	while C.open_row(other,1)>=0: C.sort(other,1,C.rows_at(other,1)[C.open_row(other,1)].is)
	check(C.rule(other,"wrong").keys()==C.debrief(other).keys() and C.valid_state(other.s),"and is finished after loading")
	for harm in [func(w): w.notes[0].row=9,func(w): w.sheet[0].rows[0].key="seen.luck",func(w): w.sheet[0].rows[0].args=["a","b","c","d","e"],func(w): w.verdict="maybe",func(w): w.claim.cause="luck",func(w): w.notes[0].station=99]:
		var bad: Dictionary=m.s.duplicate(true)
		harm.call(bad[C.KEY])
		check(not C.valid_state(bad),"a corrupt claim is rejected")
	C.rule(m,"none")
	check(C.debrief(m).is_empty() and m.s[C.KEY].count==0,"leaving without a ruling counts for nothing")
	# Machines are named by position: a dismantled one takes its notes with it, and the others keep theirs.
	var b=Model.new()
	b.start_business(1)
	for minute in 40: b.tick()
	C.start(b)
	var last: int=b.s.stations.size()-1
	while C.open_row(b,last)>=0: C.sort(b,last,"fact")
	var notes: int=C.notes_at(b,last).size()
	b.renumber_station_records(0,-1)
	check(notes>0 and C.notes_at(b,last-1).size()==notes and not b.s[C.KEY].sheet.any(func(entry): return int(entry.station)==last),"records follow the machines")
	var empty=Model.new()
	empty.start_business(0)
	check(C.start(empty).contains("Run the shift") and C.start(empty,0).contains("Run the shift") and not empty.s.has(C.KEY),"a floor with nothing to check says so")
	var texts: Array=C.CAUSES.values().map(func(row): return row.values()).reduce(func(all,row): return all+row,[])+C.SEEN.values()+C.GUESSES.values().reduce(func(all,row): return all+row,[])+[C.BAR,C.REPORT,C.NOWHERE,C.ELSEWHERE]
	for path in ["res://game/ui/claim_hunt.gd","res://game/sim/claim_walk.gd"]:
		for hit in RegEx.create_from_string("\"([A-Z%][^\"]* [^\"]*)\"").search_all(FileAccess.get_file_as_string(path)): if hit.get_string(1) not in [" · %d/%d"]: texts.append(hit.get_string(1))
	for text in texts: check(L.TABLES.any(func(table): return table.has(text)),"Spanish: "+text)

func press_key(code: int) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.pressed=down
		root.push_input(event)
	for frame in 3: await process_frame

func claim_on_the_floor() -> void:
	var game=root.get_child(root.get_child_count()-1)
	var motion: bool=game.reduced_motion
	game.reduced_motion=true
	var set_floor: Callable=func():
		game.model=load_scenario("method-go-and-see.json")
		game.ghost=game.model.copy_model()
		game.refresh()
		return game.model
	var m=set_floor.call()
	var claims=game.hud.claims
	var select: Callable=func(index: int): game.activate_floor_tile(m.cell_vec(m.s.stations[index].cell))
	game.operations_desk.open_desk()
	var found: Array=game.report_links.get_children().filter(func(n): return n is Button and n.text=="Check a claim on the floor")
	check(found.size()==1,"the desk starts the walk")
	found[0].pressed.emit()
	check(claims.walking() and claims.bar.visible and not game.report_panel.visible and claims.bar_text.text.contains("Priority harness waits."),"it goes to the floor with the claim on the bar: "+claims.bar_text.text)
	game.hud.hunt.start()
	check(not game.hud.hunt.walking() and not game.hud.hunt.bar.visible,"one walk at a time")
	# The answer stays off the screen, and a game loaded in the middle goes on with the same claim.
	check(not game.hud.worker_card.visible,"no order card gives the reason away")
	m=Model.new()
	m.s=SaveValidation.normalize(JSON.parse_string(JSON.stringify(game.model.s)))
	game.model=m
	game.refresh()
	check(claims.walking() and claims.bar.visible and claims.bar_text.text.contains("Priority harness waits."),"a loaded game goes on with the claim")
	var bench: int=1
	select.call(bench)
	var rows: Array=C.rows_at(m,bench)
	check(claims.kinds.is_visible_in_tree() and not game.hud.hunt.section.visible and not game.hud.ask_button.visible and claims.intro.text.contains(claims.say(rows[0])) and not claims.intro.text.contains(claims.say(rows[1])),"a pressed machine says one thing at a time: "+claims.intro.text)
	check(not claims.buttons.undo.visible and claims.buttons.fact.is_visible_in_tree(),"with a button for each sort")
	claims.buttons.guess.pressed.emit()
	claims.buttons.undo.pressed.emit()
	check(C.notes_at(m,bench).is_empty(),"Undo takes a note back")
	for row in rows: claims.buttons[row.is].pressed.emit()
	check(not claims.buttons.fact.visible and claims.intro.text.split("\n").size()==rows.filter(func(row): return row.is=="fact").size() and claims.intro.text.begins_with("Fact · "),"then the card lists the facts: "+claims.intro.text)
	(claims.finish_button if C.is_true(m.s[C.KEY]) else claims.close_button).pressed.emit()
	check(claims.debriefing() and claims.result.right and claims.bar_text.text.contains("Proven so far: ") and claims.finish_button.disabled and claims.close_button.disabled,"a ruling on the bar turns the floor into the debrief: "+claims.bar_text.text)
	check(claims.bar_title.is_visible_in_tree() and claims.bar_title.text.begins_with("The claim is "),"ACC-5736: the answer is a heading above its reasons: "+claims.bar_title.text)
	select.call(bench)
	check(claims.results.has(bench) and claims.bar_text.text.contains("There is not enough material for it: Electrical kits.") and claims.intro.text.contains("Next: find out when the material arrives"),"the machine shows the proof and what to do next: "+claims.intro.text)
	claims.close()
	check(not claims.bar.visible and not claims.section.visible and game.hud.ask_button.visible,"closing gives the card back")
	game.hud.close_inspector()
	# From the page of the order that waits.
	game.report_dialogs.inspect_order(1)
	found=game.report_links.get_children().filter(func(n): return n is Button and n.text=="Go and check a claim about this order")
	check(found.size()==1,"a waiting order's page offers the walk")
	found[0].pressed.emit()
	check(claims.walking() and claims.bar.visible and m.s[C.KEY].order==m.s.jobs[1].name and not game.hud.worker_card.visible,"and it is about that order: "+claims.bar_text.text)
	game.report_dialogs.inspect_order(1)
	check(not game.report_links.get_children().any(func(n): return n is Button and n.text=="Go and check a claim about this order"),"not offered twice")
	game.report_panel.hide()
	claims.toggle()
	# The menu starts a walk and leaves it, and the safety walk still works beside it.
	game.hud.lens_menu.id_pressed.emit(106)
	game.hud.open_lens_menu()
	check(claims.walking() and game.hud.lens_menu.is_item_disabled(game.hud.lens_menu.get_item_index(105)) and game.hud.lens_menu.get_item_text(game.hud.lens_menu.get_item_index(106))=="Stop checking the claim","the Lenses menu starts it")
	game.hud.lens_menu.hide()
	game.hud.lens_menu.id_pressed.emit(106)
	check(not claims.on_floor() and not claims.bar.visible,"and leaves it")
	game.hud.hunt.start()
	check(game.hud.hunt.walking() and not claims.bar.visible,"then a safety walk can start")
	game.hud.hunt.finish()
	claims.start()
	check(claims.walking() and not game.hud.hunt.bar.visible,"a new walk clears the other one's debrief")
	# The whole walk with keys. The buttons rest for a moment after a ruling, and then Tab must find them again.
	await create_timer(0.7).timeout
	game.shell.close_menu()
	game.set_keyboard_floor(true)
	game.hover=m.cell_vec(m.s.stations[bench].cell)
	await press_key(KEY_ENTER)
	check(root.gui_get_focus_owner()==claims.buttons.fact,"Enter on a machine puts the focus on the first sort: "+str(root.gui_get_focus_owner()))
	for row in C.rows_at(m,bench): await press_key(KEY_ENTER)
	check(C.open_row(m,bench)<0 and root.gui_get_focus_owner()==claims.back_button,"Enter sorts, and the focus is not lost with the last statement: "+str(root.gui_get_focus_owner()))
	await press_key(KEY_ESCAPE)
	for step in 60:
		if root.gui_get_focus_owner()==claims.close_button: break
		await press_key(KEY_TAB)
	check(root.gui_get_focus_owner()==claims.close_button,"Tab reaches the ruling")
	await press_key(KEY_ENTER)
	await press_key(KEY_ENTER)
	check(claims.debriefing() and m.s[C.KEY].verdict=="wrong","Enter rules, and a second Enter does not wipe the debrief")
	await create_timer(0.7).timeout
	for step in 60:
		if root.gui_get_focus_owner()==claims.finish_button: break
		await press_key(KEY_TAB)
	check(root.gui_get_focus_owner()==claims.finish_button,"Tab reaches the next claim once its button works again")
	claims.close()
	# Every card and the bar keep clear of the tools and the bottom buttons, in both languages.
	var was: Vector2i=root.size
	for size in [Vector2i(1440,900),Vector2i(844,390)]:
		root.size=size
		for language in ["en","es"]:
			L.select_locale(language)
			for count in 5:
				m=set_floor.call()
				m.s[C.KEY]={"count":count,"proven":0,"verdict":"none"}
				claims.start()
				for step in C.rows_at(m,bench).size()+2:
					if step<=C.rows_at(m,bench).size(): select.call(bench)
					else:
						claims.decide("true")
						select.call(bench)
					for frame in 4: await process_frame
					var card: Rect2=game.hud.worker_card.get_global_rect()
					var bar: Rect2=claims.bar.get_global_rect()
					var where: String="%s %s walk %d step %d" % [size,language,count,step]
					check(card.end.y<game.hud.ghost_button.get_global_rect().position.y,where+": the card ends above the bottom bar: %s, %s" % [card,game.hud.ghost_button.get_global_rect()])
					check(not card.intersects(bar) and bar.position.x>game.hud.rail[0].get_global_rect().end.x and bar.end.y<game.size.y*0.5,where+": the bar keeps clear: %s, %s" % [bar,card])
					if C.active(m): C.sort(m,bench,"fact")
				claims.close()
				game.hud.close_inspector()
	L.select_locale("en")
	root.size=was
	game.reduced_motion=motion

## #669, ACC-5050: every place that prints why an order waits, as {name: text}.
func told(game) -> Dictionary:
	var m=game.model
	var job: Dictionary=m.s.jobs[0]
	var Investigation=preload("res://game/ui/investigation.gd")
	var Insights=preload("res://game/ui/report_insights.gd")
	var out: Dictionary={}
	game.refresh()
	game.refresh_orders()
	out.list=" ".join(game.order_box.get_children().filter(func(b): return b.visible).map(func(b): return b.text+" "+game.atr(b.tooltip_text)))
	out.alerts=" ".join(Investigation.alerts(game).map(Investigation.alert_label))
	out.inbox=" ".join(game.alert_inbox.filtered().map(func(row): return game.alert_inbox.label(row)+str(row.open)))
	game.report_dialogs.show_alert_board()
	out.board=game.report_text.text
	check(game.report_links.find_child("AlertInboxLink",false,false).text==L.f("Alert inbox · %d kept",game.alert_inbox.filtered().size()),"the inbox counts only what it shows")
	var card: Dictionary=Investigation.card(game,"order",0)
	out.card=" ".join([card.status,card.cause,card.promise,card.owner]+card.responses.map(func(row): return row.label))
	out.priorities=str(game.hud_panels.shift_priorities().map(func(row): return L.dynamic(row.reason)+row.flag))
	out.insight=Insights.happening(m).text+Insights.holdup(m,job)+Insights.stopped(m,job)
	out.ticket=preload("res://game/ui/job_ticket.gd").progress_line(m,job)
	out.motion=" ".join(preload("res://game/ui/status_vocabulary.gd").motion_rows(m).map(func(row): return row.text))
	out.meeting=str(m.DailyManagement.meeting(m).items.filter(func(row): return row.kind=="material"))
	out.floor=" ".join(range(m.s.stations.size()).map(func(index): return game.floor_painter.MACHINE_STATES[game.floor_painter.machine_state(index)]))
	game.report_dialogs.inspect_order(0)
	game.refresh()
	out.page=game.report_text.text+" ".join(game.report_links.get_children().filter(func(n): return n is Button).map(func(n): return n.text))
	out.floor_card=game.hud.worker_role.text
	game.report_panel.hide()
	return out

func reason_stays_hidden() -> void:
	var game=root.get_child(root.get_child_count()-1)
	# Words that only an order short of material brings up.
	var words: Dictionary={"en":["Electrical kits","Waiting for","aiting for materials","Materials","purchasing","[>]"],"es":["Kits eléctricos","Esperando","ateriales","compras","[>]"]}
	for language in words:
		L.select_locale(language)
		game.model=load_scenario("method-go-and-see.json")
		game.ghost=game.model.copy_model()
		var m=game.model
		var shows: Callable=func(texts: Dictionary) -> Array: return texts.keys().filter(func(place): return words[language].any(func(word): return str(texts[place]).contains(word)))
		var before: Dictionary=told(game)
		check(shows.call(before).size()>=9,language+": the reason is printed in many places before a claim: "+str(shows.call(before)))
		check(C.start(m,0).is_empty(),"a claim about the order without material")
		var during: Dictionary=told(game)
		check(shows.call(during).is_empty(),"%s: no place gives the reason away during a claim: %s" % [language,shows.call(during).map(func(place): return [place,during[place]])])
		for place in ["list","card","priorities","ticket","motion","page","floor_card"]: check(during[place].contains(L.t(C.HIDDEN)),"%s: %s says when the reason comes back: %s" % [language,place,during[place]])
		check(L.t(C.HIDDEN)!=C.HIDDEN or language=="en","in Spanish too")
		check(G.start(m).is_empty() and G.observe(m,"order")==G.CLAIM_FIRST and G.observe(m,"dock").contains("order first"),"the notebook writes no reason down either")
		C.rule(m,"none" if language=="en" else "wrong")
		check(told(game)==before,language+": and all of it comes back once the claim is settled or left")
		check(G.observe(m,"order").is_empty() and m.s.gemba_walk.notes.back().text.contains("Waiting for"),"the notebook too")
	L.select_locale("en")
	# Every cause, and the orders beside the one in the claim: they stand in the same queue for the same reason.
	var b=Model.new()
	b.start_business(1)
	for minute in 60:
		b.tick()
		if not C.waiting(b).is_empty(): break
	check(C.start(b).is_empty(),"a claim on a busy floor")
	for job in b.s.jobs: check((b.reason(job)==C.HIDDEN)==(job.status in ["Backlog","Waiting"]),"%s: hidden only while it waits: %s" % [job.status,b.reason(job)])
