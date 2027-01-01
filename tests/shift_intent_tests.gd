extends "res://tests/test_case.gd"
## ACC-6320 (#1589): a page of intent before a shift, a crew that does what stands on it and nothing else, and which gap led to what.
const Model=preload("res://game/sim/simulation.gd")
const Intent=preload("res://game/sim/shift_intent.gd")
const Log=preload("res://game/sim/intent_log.gd")
const Ui=preload("res://game/ui/intent_ui.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const Daily=preload("res://game/sim/daily_management.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const ScenarioIo=preload("res://game/sim/scenario_io.gd")
const L=preload("res://game/ui/localization.gd")

var game

func settle() -> void:
	for frame in 3: await process_frame

func link(node_name: String) -> Control:
	for b in game.report_links.get_children(): if b.name==node_name and not b.is_queued_for_deletion(): return b
	return null

func text() -> String: return game.report_text.text

func clean() -> void:
	for path in [Journal.PATH,"user://learner_record.json"]: DirAccess.remove_absolute(path)

func choose(key: String, value: String) -> void:
	var pick: OptionButton=link(key)
	for index in pick.item_count:
		if pick.get_item_metadata(index)==value:
			pick.select(index)
			pick.item_selected.emit(index)

func run() -> void:
	L.install()
	L.select_locale("en")
	clean()
	crew()
	money()
	hand()
	asking()
	night()
	bad_entries()
	clean()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	await screen()
	await pages()
	await small()
	clean()
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: %d shift intent checks: the crew follows the page word for word, and each gap is named with what it led to." % checks)
	quit(0 if failures.is_empty() else 1)

## A shop with one broken machine, a page given to the crew, and an hour of work.
func hour(told: Dictionary, limit: int=-1, first: String="") -> Model:
	var made: Dictionary=ScenarioIo.parse(FileAccess.get_file_as_string("res://Training/rush-order.json"))
	var model=made.model
	for index in 2: model.s.workers[index].skills=[0,1]
	model.s.supply.spares=0
	check(Intent.give(model,told,limit,first)=="","the crew takes the page: "+str(told))
	check(Intent.give(model,told,limit,first)=="","which can be given again before the clock runs")
	model.fail_station(0)
	for minute in 60: model.tick()
	check(Intent.fixed(model) and Intent.give(model,told,limit,first)!="","afterwards it holds")
	var state=JSON.parse_string(JSON.stringify(model.s))
	check(Model.broken_system(preload("res://game/sim/save_validation.gd").normalize(state)).is_empty() and model.state_problem().is_empty(),"the game can be saved: %s %s" % [Model.broken_system(state),model.state_problem()])
	return model

func about(model, line: String) -> Dictionary:
	var rows: Array=Intent.review(model).filter(func(row): return row.line==line and row.get("kind","breakdown") in ["breakdown"])
	return {} if rows.is_empty() else rows[0]

func asked(model) -> Array:
	return model.s.event_history.filter(func(event): return str(event.text).begins_with("The crew asks you first") and str(event.text).contains("is broken"))

func crew() -> void:
	var alone=hour({"repair":"alone"},2000)
	check(about(alone,"repair").cause=="done" and (not alone.s.stations[0].get("broken",false) or int(alone.s.stations[0].service_left)>0) and int(alone.s.delegation.roles.floor.limit)==2000,"told to repair, with an amount: it is repaired, and somebody is lead: "+str(Intent.review(alone)))
	var poor=hour({"repair":"alone"})
	check(about(poor,"repair").cause=="no_amount" and poor.s.stations[0].broken and about(poor,"repair").minutes>=55,"without an amount they may spend nothing, and that is the gap: "+str(Intent.review(poor)))
	var silent=hour({})
	check(about(silent,"repair").cause=="empty" and silent.s.stations[0].broken and about(silent,"repair").minutes>=55 and asked(silent).is_empty() and not silent.s.has("delegation"),"nothing written: nothing is done and nobody says so: "+str(Intent.review(silent)))
	var ask=hour({"repair":"ask","other":"ask"})
	check(about(ask,"repair").cause=="ask" and ask.s.stations[0].broken and asked(ask).size()==1,"ask me first: they ask once and wait: "+str(asked(ask)))
	check(Intent.review(silent)[0].minutes>=Intent.review(silent)[-1].minutes,"the longest trouble stands first")
	check(Intent.review(ask).all(func(row): return row.cause!="empty" or row.line in ["service","buy"]),"the last line answers for everything else")
	# A lead who was named before keeps the job, and the limit when no amount is written.
	var made=ScenarioIo.parse(FileAccess.get_file_as_string("res://Training/rush-order.json")).model
	for index in 3: made.s.workers[index].skills=[0,1]
	Delegation.appoint(made,"floor",2,1,300)
	Intent.give(made,{"repair":"alone"},-1,"")
	check(int(made.s.delegation.roles.floor.holder)==2 and int(made.s.delegation.roles.floor.limit)==300,"a named lead stays as they were")
	Intent.give(made,{"repair":"alone"},450,"value")
	check(int(made.s.delegation.roles.floor.holder)==2 and int(made.s.delegation.roles.floor.limit)==450 and made.s.policy=="High value","a written amount is the limit, and the order of work follows the page")
	check(Intent.give(made,{},200000,"")!="" ,"an amount out of range is refused")
	for wrong in [{"told":{"sing":"alone"}},{"told":{"other":"alone"}},{"limit":-2},{"first":"luck"},{"shift":0},{"given":5}]:
		check(not Intent.valid_state(made.s.merged({"intent":made.s.intent.merged(wrong,true)},true)),"a wrong page is refused in a save: "+str(wrong))
	# Trouble that comes back counts only while it is there.
	var twice=hour({})
	var before: int=about(twice,"repair").minutes
	twice.s.stations[0].broken=false
	for minute in 30: twice.tick()
	check(about(twice,"repair").minutes<=before+5,"time without the trouble does not count: %d, then %s" % [before,about(twice,"repair")])

## A campaign shift with two people who can lead the floor.
func business() -> Model:
	var model=Model.new()
	model.start_business(1)
	for index in 3: model.s.workers[index].skills=[0,1]
	return model

func role(model, id: String) -> Dictionary: return model.s.get("delegation",{}).get("roles",{}).get(id,{})

func to_end(model) -> void:
	while not model.shift_ended(): model.tick()

## The same shop after saving and loading.
func again(model) -> Model:
	var state=preload("res://game/sim/save_validation.gd").normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Model.broken_system(state).is_empty() and model.state_problem().is_empty(),"the game can be saved: %s %s" % [Model.broken_system(state),model.state_problem()])
	var loaded=Model.new()
	loaded.s=state
	return loaded

## The last page counts, and after the shift everything is as it was before the first one.
func money() -> void:
	var model=business()
	check(Intent.give(model,{"repair":"alone"},500,"value")=="","the first page is given")
	check(int(role(model,"floor").limit)==500 and model.s.policy=="High value","and counts")
	model=again(model)
	model.s.delegation.roles.floor.spent=100
	Intent.give(model,{"repair":"alone"},-1,"")
	check(int(role(model,"floor").limit)==0 and int(role(model,"floor").spent)==100 and model.s.policy=="Due date","without an amount and an order the last page takes both back: %s %s" % [role(model,"floor"),model.s.policy])
	Intent.give(model,{},-1,"")
	check(role(model,"floor").is_empty(),"and a page without the line takes the lead back: "+str(role(model,"floor")))
	Delegation.appoint(model,"floor",2,1,300)
	Delegation.appoint(model,"dock",2,1,900)
	Intent.give(model,{"repair":"alone"},450,"value")
	Intent.give(model,{"repair":"alone"},700,"value")
	check(int(role(model,"floor").limit)==700 and int(role(model,"dock").limit)==700,"an amount is the limit of the one who decides alone, and nobody else gets more: %s" % str(model.s.delegation.roles))
	for minute in 30: model.tick()
	model=again(model)
	check(int(role(model,"floor").limit)==700,"the limit holds in the shift")
	to_end(model)
	check(int(role(model,"floor").limit)==300 and int(role(model,"floor").holder)==2 and int(role(model,"dock").limit)==900 and model.s.policy=="Due date","after the shift the limits and the rule are back: %s %s" % [model.s.delegation.roles,model.s.policy])
	check(model.s.event_history.any(func(event): return str(event.text).begins_with("The shift is over. What your page changed")),"and the log says so")
	again(model)
	var fresh=business()
	Intent.give(fresh,{"repair":"alone","buy":"alone"},500,"")
	check(not role(fresh,"dock").is_empty(),"the page names leads")
	fresh.tick()
	to_end(again(fresh))
	to_end(fresh)
	check(role(fresh,"dock").is_empty() and role(fresh,"floor").is_empty(),"who was no lead before is none afterwards: "+str(fresh.s.delegation.roles))
	# A lead who used up a limit of their own.
	var spent=hour({"repair":"ask"})
	Delegation.appoint(spent,"floor",0,1,300)
	spent.s.delegation.roles.floor.spent=300
	spent.s.intent.told={"repair":"alone"}
	spent.s.intent.given=[{"kind":"order","id":"repair","times":1,"note":"","waiting":""}]
	spent.s.intent.given[0].erase("waiting")
	for minute in 10: spent.tick()
	check(about(spent,"repair").cause=="used_up" and about(spent,"repair").times==1,"a lead with a limit of their own had something to spend: "+str(about(spent,"repair")))
	# The first version of this page kept no state from before it.
	var old=business()
	old.s.intent={"shift":1,"first":"","told":{"repair":"alone"},"limit":-1,"from":0,"until":220,"given":[{"kind":"order","id":"repair","times":0,"note":""}],"seen":{}}
	old=again(old)
	to_end(old)
	again(old)

## What the player changes by hand during the shift stays.
func hand() -> void:
	var model=business()
	Delegation.appoint(model,"floor",2,1,300)
	Intent.give(model,{"repair":"alone","buy":"alone"},450,"value")
	model.tick()
	Delegation.appoint(model,"floor",2,1,800)
	Delegation.appoint(model,"dock",1,2,450)
	model.set_dispatch_policy("Due date")
	to_end(model)
	check(int(role(model,"floor").limit)==800 and int(role(model,"dock").get("holder",-1))==1 and model.s.policy=="Due date","what was changed by hand stays: %s" % str(model.s.delegation.roles))

	# The shift ends while another site is in view: the leads of the first one still come back.
	var away=business()
	Delegation.appoint(away,"floor",2,1,300)
	Intent.give(away,{"repair":"alone","buy":"alone"},450,"")
	var market: Dictionary=away.SiteMarket.ensure(away)
	var home: String=away.SiteMarket.current(away.s)
	market.parked.canal={"floor":{"workers":away.s.workers.duplicate(true),"stations":[]}}
	away.SiteMarket.swap(away,"canal")
	Intent.end(away)
	away.SiteMarket.swap(away,home)
	check(int(role(away,"floor").limit)==300 and role(away,"dock").is_empty(),"on the site where the page was given: "+str(away.s.delegation.roles))

func bought(model) -> int: return model.s.supply.incoming.size()

## A shop with little sheet stock and a standing rule, or a dispatch lead, that would order it.
func low(told: Dictionary, limit: int, lead: bool) -> Model:
	var model=business()
	model.s.supply.incoming=[]
	if lead:
		model.s.business.lead=2
		model.s.business.purchase_limit=3200
		model.ensure_material_lots()
		for kind in 3: Intent.Live.count_short(model,{"target":kind,"size":1000})
	else:
		Delegation.appoint(model,"dock",2,1,5000)
		model.OperatingRules.set_rule(model,0,1000,5000)
	check(Intent.give(model,told,limit,"")=="","the page is given")
	return model

## "Ask me first" for a repair or a service stops what a daily meeting handed over as well, in this shift or in an earlier one.
func meeting_work() -> void:
	for line in ["repair","service"]:
		for earlier in [false,true]:
			for ask in [false,true]:
				var name: String="%s, earlier shift %s, ask %s" % [line,earlier,ask]
				var model=business()
				model.s.release_paused=true
				model.s.supply.spares=1
				if line=="repair": model.fail_station(0)
				else: model.s.stations[0].wear=model.SERVICE_INTERVAL+5
				var told: Dictionary={line:"ask"} if ask else {}
				if not earlier: check(Intent.give(model,told,-1,"")=="",name+": the page is given")
				model.s.workers[0].role="maintenance"
				Daily.set_limit(model,5000)
				if earlier: model.s.stations[0].busy=0 # nobody can start on it, so the work stays open
				Daily.hold_meeting(model)
				if earlier:
					model.s.stations[0].busy=-1
					for action in model.s.business.daily_actions: action.erase("done_at")
					model.s.stations[0].service_left=0
					model.s.supply.spares=1
					if line=="repair": model.s.stations[0].broken=true
					else: model.s.stations[0].wear=model.SERVICE_INTERVAL+5
					model.s.minute=model.shift_limit()
					model.next_business_shift()
					model.s.release_paused=true
					check(Intent.give(model,told,-1,"")=="",name+": the page is given")
				var work: Array=model.s.business.daily_actions.filter(func(action): return action.kind==("breakdown" if line=="repair" else "service_due") and action.get("auto",false))
				check(work.size()==1,name+": the meeting handed the work over: "+str(model.s.business.daily_actions))
				if work.is_empty(): continue
				for minute in 60: model.tick()
				check(work[0].has("done_at")!=ask,"%s: ask me first stops it, nothing written does not: %s" % [name,work[0]])
				if not ask: continue
				check(Intent.review(model).any(func(row): return row.line==line and row.cause=="ask"),name+": afterwards the page says that they waited: "+str(Intent.review(model)))
				Daily.carry_out(model,work[0].id)
				check(work[0].has("done_at"),name+": the player can still say yes on the page of the meeting")

func asking() -> void:
	for lead in [false,true]:
		var free=low({},-1,lead)
		for minute in 20: free.tick()
		check(bought(free)>0,"with nothing written the standing rule goes on (lead: %s): %s %s %s" % [lead,free.s.supply.stock,free.s.supply.incoming,free.s.jobs.map(func(job): return job.status)])
		var capped=low({},10,lead)
		for minute in 20: capped.tick()
		check(bought(capped)==0,"an amount limits it too (lead: %s): %s" % [lead,capped.s.supply.incoming])
		var held=low({"buy":"ask"},-1,lead)
		for minute in 10: held.tick()
		held=again(held)
		for minute in 10: held.tick()
		check(bought(held)==0,"ask me first stops it (lead: %s): %s" % [lead,held.s.supply.incoming])
		var asks: Array=held.s.event_history.filter(func(event): return str(event.text).contains("Order more Sheet stock?"))
		check(asks.size()==1 and Intent.requests(held).has(0),"and asks once (lead: %s): %s" % [lead,asks])
		held.buy_material(0)
		held.tick()
		check(not Intent.requests(held).has(0),"an order answers it")
	for ask in [false,true]: # what a daily meeting handed over to an owner
		var met=business()
		met.s.supply.incoming=[]
		met.ensure_material_lots()
		for kind in 3: Intent.Live.count_short(met,{"target":kind,"size":1000})
		check(Intent.give(met,{"buy":"ask"} if ask else {},-1,"")=="","the page is given")
		met.s.workers[0].role="logistics"
		Daily.set_limit(met,5000)
		Daily.hold_meeting(met)
		var work: Array=met.s.business.daily_actions.filter(func(action): return action.kind=="material" and action.get("auto",false))
		check(work.size()==1,"the meeting handed a material order over: "+str(met.s.business.daily_actions))
		var ref: int=met.material_kind(met.s.jobs[str(work[0].ref).get_slice(":",1).to_int()])
		for minute in 7: met.tick()
		check((bought(met)==0)==ask,"ask me first stops it, nothing written does not (ask: %s): %s" % [ask,met.s.supply.incoming])
		check(Intent.requests(met).has(ref)==ask,"with the same alert, at every minute (ask: %s): %s" % [ask,Intent.data(met.s).asked])
		if not ask: continue
		check(Daily.carry_out(met,work[0].id).contains("Arrival") and bought(met)==1,"the player can say yes on the page of the meeting")
		var after=business()
		after.s=met.s.duplicate(true)
		after.s.supply.incoming=[]
		after.s.business.daily_actions=work.map(func(action): var open: Dictionary=action.duplicate(); open.erase("done_at"); return open)
		after.s.erase(Intent.KEY)
		for minute in 7: after.tick()
		check(bought(after)>0,"and without the page the owner goes on")
	meeting_work()
	var later=low({"buy":"ask"},-1,false)
	to_end(later)
	check(Intent.requests(later).is_empty() and bought(later)==0,"the request ends with the shift")
	later.next_business_shift()
	for minute in 5: later.tick()
	check(later.s.delegation.rules["0"].firings.size()>0,"then the rule goes on")
	var refused=low({},10,false)
	to_end(refused)
	refused.next_business_shift()
	for minute in 5: refused.tick()
	check(refused.s.delegation.rules["0"].firings.any(func(row): return row.result=="ordered"),"and a rule that only the amount stopped orders again: "+str(refused.s.delegation.rules))

## The page goes through the unattended night, and ends with it.
func night() -> void:
	var model=business()
	model.s.supply.spares=3
	Intent.give(model,{"repair":"alone"},600,"value")
	to_end(model)
	check(role(model,"floor").is_empty(),"the shift is over")
	model=again(model)
	var refusal: String=model.start_night()
	check(refusal=="" and int(role(model,"floor").limit)==600 and model.s.policy=="High value","the lead of the page can take the night: "+refusal)
	model.fail_station(0)
	for minute in 60: model.tick()
	check(Intent.review(model).any(func(row): return row.line=="repair" and row.get("times",0)>0),"and the crew follows the page there: "+str(Intent.review(model)))
	model=again(model)
	to_end(model)
	check(role(model,"floor").is_empty() and model.s.policy=="Due date","in the morning everything is as before")
	var alone=business()
	Intent.give(alone,{"repair":"ask"},-1,"value")
	to_end(alone)
	check(alone.start_night().begins_with("Appoint a floor lead") and alone.s.policy=="Due date","a night that cannot begin brings nothing back")

func bad_entries() -> void:
	var page: Dictionary={"purpose":"x".repeat(3000),"result":"","amount":"","first":"","told":{"repair":"ask"}}
	for shift in range(1,260): check(Log.put("run",shift,page)=="","page %d is kept" % shift)
	check(Log.rows().size()==259 and Log.mine("run",1).purpose==page.purpose,"no page makes room for a new one, whatever its length")
	var data: Dictionary=Journal.read()
	data.intents=[data.intents[0],{"run":5}]
	FileAccess.open(Journal.PATH,FileAccess.WRITE).store_string(JSON.stringify(data))
	check(Log.rows().size()==1 and Log.mine("run",1).purpose==page.purpose,"a bad entry costs only itself")
	DirAccess.remove_absolute("user://"+Journal.kept_aside)
	Journal.kept_aside=""

func write_page(purpose: String) -> void:
	link("Purpose").text=purpose
	link("GiveIntent").pressed.emit()
	await settle()

## Sentences are found again after the shift, on another computer it says that they are not here, and no page is written over.
func pages() -> void:
	clean()
	game.launch_business(0)
	game.model=business()
	Ui.open(game)
	await settle()
	check(text().contains("everybody who uses the game here can read them"),"the notice stands above the form before the first page: "+text())
	check(text().contains("your stock rules, the dispatch lead and the orders that a daily meeting handed over go on as before"),"and what the standing rules do")
	choose("Tell_repair","alone")
	await write_page("Page A")
	check(text().contains("The crew has this page."),"page A is given: "+text())
	choose("Tell_repair","ask")
	check(text().contains("The crew does not have the changes yet") and not text().contains("The crew has this page."),"changed choices are not given: "+text())
	choose("Tell_repair","alone")
	check(text().contains("The crew has this page."),"and taken back they are as given")
	link("Result").text="never given"
	link("Result").text_changed.emit("never given")
	check(text().contains("The crew does not have the changes yet"),"a changed sentence is not given either")
	var early: Dictionary=game.parse_save_text(game.portable_save_text())
	for minute in 30: game.model.tick()
	Ui.show(game)
	await settle()
	check(text().contains("Page A") and not text().contains("never given") and text().contains("You wrote no result"),"the result shows what was given: "+text())
	# Everything that one empty line led to stands under one gap.
	game.model.s.intent.seen={"a":{"kind":"breakdown","text":"Saw is broken","first":1,"last":30,"looks":5},"b":{"kind":"quality_hold","text":"Held","first":1,"last":30,"looks":6},"c":{"kind":"cash","text":"Short","first":1,"last":30,"looks":4}}
	for locale in [["en","GAP · "],["es","HUECO · "]]:
		L.select_locale(locale[0])
		Ui.show(game)
		await settle()
		check(text().count(locale[1])==1 and text().contains(": 1.") and text().count("\n• ")==2,"one gap with its two results: "+text())
	L.select_locale("en")
	to_end(game.model)
	Ui.show(game)
	await settle()
	check(text().contains("as they were before the page") and not text().contains("It holds until"),"the page says that the shift is over: "+text())
	game.business_action("next_business_shift")
	await settle()
	game.run_started="2031-01-01T00:00:00" # a new run begins with every shift
	Ui.open(game)
	await settle()
	check(text().contains("The purpose you wrote: Page A") and link("Purpose").text=="","after Next shift the sentences are there, and the next page is empty: "+text())
	var given: Array=Log.rows().filter(func(row): return not row.get("draft",false))
	check(given.size()==1,"one page was given: "+str(given))
	# The same shift again from a save that was made before page A.
	var run: String=given[0].run
	game.model=business()
	game.run_started=run
	Ui.open(game)
	await settle()
	await write_page("Page B")
	given=Log.rows().filter(func(row): return not row.get("draft",false)).map(func(row): return row.purpose)
	check(given==["Page A","Page B"],"both pages are kept: "+str(given))
	# Page A's own save still knows page A.
	game.restore_save_data(early)
	for minute in 2: game.model.tick()
	Ui.show(game)
	await settle()
	check(text().contains("The purpose you wrote: Page A") and not text().contains("The purpose you wrote: Page B"),"each game knows its own page: "+text())
	# Delete, pressed twice.
	var count: int=Log.rows().size()
	var mine: int=range(count).filter(func(index): return Log.rows()[count-1-index].purpose=="Page A" and not Log.rows()[count-1-index].get("draft",false))[0]
	link("DeleteIntent%d" % mine).pressed.emit()
	check(Log.rows().size()==count and link("DeleteIntent%d" % mine).text.contains("again"),"one press asks")
	link("DeleteIntent%d" % mine).pressed.emit()
	await settle()
	check(Log.rows().size()==count-1 and Log.rows().any(func(row): return row.purpose=="Page B"),"the second deletes that page alone: "+str(Log.rows()))
	check(text().contains("are not on this computer") and not text().contains("You wrote no purpose"),"and the result says that the sentences are gone: "+text())
	# A page that is deleted while its form is open does not come back.
	game.model=business()
	game.run_started="2032-01-01T00:00:00"
	Ui.open(game)
	await settle()
	link("Purpose").text="Gone"
	game.inspector_history.leave(game,game.report_panel)
	Ui.open(game)
	await settle()
	link("Purpose").text="Gone soon"
	link("DeleteIntent0").pressed.emit()
	link("DeleteIntent0").pressed.emit()
	await settle()
	check(not JSON.stringify(Log.rows()).contains("Gone"),"a deleted draft stays deleted: "+str(Log.rows()))
	# A page of the first version: no time in the save, no mark in the journal.
	clean()
	var data: Dictionary=Journal.read()
	data.intents=[{"by":"x","run":"old","shift":1,"at":"2026-12-31T10:00:00","purpose":"Old words","result":"","amount":"","first":"","told":{"repair":"alone"}}]
	Journal.store(data)
	game.run_started="old"
	game.model=business()
	game.model.s.intent={"shift":1,"first":"","told":{"repair":"alone"},"limit":-1,"from":0,"until":220,"given":[],"seen":{}}
	game.model.tick()
	Ui.show(game)
	await settle()
	check(text().contains("Old words"),"a page of the first version is found: "+text())
	# Ask me first: the request is an alert that leads to the purchases.
	game.model=low({"buy":"ask"},-1,false)
	game.model.tick()
	var found: Array=game.report_dialogs.Investigation.alerts(game).filter(func(alert): return alert.entity=="request")
	check(found.size()==1 and game.report_dialogs.Investigation.alert_label(found[0]).contains("Sheet stock"),"the request is an alert: "+str(found))
	game.report_dialogs.investigate("request",0)
	await settle()
	check(game.inventory_panel.visible,"and leads to the purchases")
	clean()

func screen() -> void:
	game.launch_business(0)
	game.model=ScenarioIo.parse(FileAccess.get_file_as_string("res://Training/rush-order.json")).model # a shop with machines
	await settle()
	var plan: AcceptDialog=game.get_children().filter(func(child): return child is AcceptDialog and child.get_script()==game.ShiftPlanUi)[0]
	plan.open_plan()
	await settle()
	plan.custom_action.emit("intent")
	await settle()
	check(not plan.visible and link("Purpose")!=null and text().contains("they do nothing") and text().contains("cannot read your two sentences"),"the shift plan opens the page: "+text())
	check(link("Tell_repair").item_count==3 and link("Tell_other").item_count==2 and link("GiveIntent").alignment==HORIZONTAL_ALIGNMENT_LEFT,"each line can be left empty, and nobody is told that the crew can settle everything")
	link("Purpose").grab_focus()
	check(link("Purpose").has_focus(),"the keys reach the page")
	link("Purpose").text="Keep the pump customer for $5"
	choose("Tell_repair","ask")
	link("Amount").text="a lot"
	game.inspector_history.leave(game,game.report_panel)
	await settle()
	var run: String=game.run_started
	check(Log.mine(run,1).purpose=="Keep the pump customer for $5" and Log.mine(run,1).amount=="a lot" and Log.mine(run,1).told=={"repair":"ask"},"what was filled in stays when the page is closed: "+str(Log.rows()))
	Ui.open(game)
	await settle()
	check(link("Amount").text=="a lot" and link("Tell_repair").get_selected_metadata()=="ask","and stands there again")
	link("GiveIntent").pressed.emit()
	await settle()
	check(Intent.data(game.model.s).is_empty() and text().contains("Enter a number") and link("Amount").text=="a lot","an amount that is no number is refused, and stays as typed: "+text())
	link("Amount").text="250"
	link("GiveIntent").pressed.emit()
	await settle()
	check(Intent.data(game.model.s).limit==250 and text().contains("The crew has this page.") and link("GiveIntent")!=null,"the crew has it: "+text())
	check(not JSON.stringify(game.model.s).contains("pump customer"),"no sentence goes into the save")
	game.model.fail_station(0)
	for minute in 40: game.model.tick()
	Ui.show(game)
	await settle()
	for part in ["Keep the pump customer for $5","You wrote no result","Repair a machine that breaks. You wrote “Ask me first”. They told you and waited.","nothing was written. They kept the queue rule"]:
		check(text().contains(part),"the page says: "+part+" in "+text())
	check(link("Purpose")==null,"and cannot be changed while the crew works with it")
	game.show_report()
	await settle()
	check(game.report_links.get_children().any(func(b): return b is Button and b.text=="What came of my intent"),"the shift report leads to it")
	L.select_locale("es")
	Ui.show(game)
	await settle()
	check(text().contains("Reparar una máquina que se avería. Escribiste «Preguntarme antes»") and not text().contains("GAP") and not text().contains("is broken"),"in Spanish too: "+text())
	for event in game.model.s.event_history.filter(func(event): return str(event.text).begins_with("The crew asks")): check(L.dynamic(str(event.text)).begins_with("El equipo te pregunta antes") and not L.dynamic(str(event.text)).contains(" is "),"and in the log: "+L.dynamic(str(event.text)))
	L.select_locale("en")

## The form in the smallest window, with the largest text, in Spanish: every control is whole once it is scrolled to.
func small() -> void:
	Log.hand("before",1,{"purpose":"An earlier page with a sentence that is longer than one line of a small window","result":"","amount":"","first":"","told":{}})
	game.launch_business(0)
	L.select_locale("es")
	root.size=Vector2i(800,600)
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	game.shell.apply_settings()
	game.layout_floor_toolbar()
	var plan: AcceptDialog=game.get_children().filter(func(child): return child is AcceptDialog and child.get_script()==game.ShiftPlanUi)[0]
	plan.open_plan()
	await settle()
	check(plan.size.x<=root.get_visible_rect().size.x,"the shift plan with its new button fits the window: %s in %s" % [plan.size,root.get_visible_rect().size])
	plan.hide()
	Ui.open(game)
	await settle()
	check(link("GiveIntent")!=null,"the form is there")
	for control in game.report_links.get_children():
		game.report_scroll.ensure_control_visible(control)
		await process_frame
		var room: Rect2=game.report_scroll.get_global_rect()
		check(room.grow(1).encloses(control.get_global_rect()),"%s is reached and whole at 800x600: %s in %s" % [control.name,control.get_global_rect(),room])
	L.select_locale("en")
