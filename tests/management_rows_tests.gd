extends "res://tests/test_case.gd"
## ACC-1540 (HF-30): one project record joins effort, approval, trial, adoption and a later review.
## ACC-1541 (MF-042): the later-shift review checks the local gain against safety, quality and service.
## ACC-1542 (AUD-09): two strategies from the same minute are read from the same shift ledger on the finance desk.
## ACC-1543 (MF-041): the lower-scrap route wastes less and changes time and cost, with assumptions and exceptions.
## ACC-1545 (AUD-09): the cash page ages unpaid invoices, and the ages add up to the receivable.
## ACC-1544 (PX-055): a visible need prompts the capability and offers the way to act on it; nothing is locked.

const Model=preload("res://game/sim/simulation.gd")
const R=preload("res://game/sim/project_record.gd")
const Standard=preload("res://game/sim/standard_change.gd")
const Strategies=preload("res://game/sim/strategy_ledger.gd")
const Resources=preload("res://game/sim/route_resources.gd")
const CashOutlook=preload("res://game/sim/cash_outlook.gd")
const Chapters=preload("res://game/sim/campaign_chapters.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")

var game

func run() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 3: await process_frame
	if game.shell.is_open(): game.shell.enter_session()
	standard_change()
	whole_system()
	two_strategies()
	receivables_age()
	await route_resources()
	await capability_prompt()
	if failures.is_empty(): print("PASS: management rows %d checks." % checks)
	quit(0 if failures.is_empty() else 1)

func press(label: String) -> bool:
	for child in game.report_links.get_children():
		if child is Button and child.text==label and not child.is_queued_for_deletion():
			child.pressed.emit()
			return true
	check(false,"button "+label)
	return false

func enter(values: Dictionary) -> void:
	for key in values:
		var input=null
		for child in game.report_links.get_children():
			if child.name==key and not child.is_queued_for_deletion(): input=child
		check(input!=null,"input "+key)
		if input is LineEdit: input.text=str(values[key])
		elif input is OptionButton:
			for index in input.item_count:
				if str(input.get_item_metadata(index))==str(values[key]): input.select(index)

func next_shift() -> void:
	while not game.model.shift_ended(): game.model.tick()
	if game.model.campaign_cash_blocker()=="bridge": game.model.request_bridge_funding()
	if game.model.s.cash<0 and game.model.campaign_cash_blocker()=="recovery": game.model.agree_recovery_plan()
	game.model.next_business_shift()

func run_until_delivery() -> void:
	while game.model.s.completed==0 and not game.model.shift_ended(): game.model.tick()
	check(game.model.s.completed>0,"the floor delivers within the shift")

func standard_change() -> void:
	game.launch_business(1)
	game.report_dialogs.show_report()
	press("Improvement projects")
	press("Start Standard work change project")
	press("Open 1 · "+L.dynamic(game.model.s[R.KEY][0].title))
	var baseline: Dictionary={"kind":"lean_flow","department":"assembly","standard":"Release three orders at a time","change_owner":"Floor lead","effort":"45"}
	enter(baseline)
	press("Record baseline")
	check(game.model.s[R.KEY][0].steps.is_empty() and game.report_text.text.begins_with("Run the floor"),"ACC-1540 no baseline before anything is measured")
	run_until_delivery()
	press("Record baseline")
	enter({"approver":"General manager"})
	press("Record approve")
	check(game.model.set_wip_cap(3).is_empty(),"the lean choice is made on the floor")
	enter({"note":"WIP limit 4 to 3"})
	press("Record trial")
	game.model.tick()
	enter({"note":"Written on the release board"})
	press("Record adopt")
	enter({"decision":"keep"})
	press("Record review")
	var p: Dictionary=game.model.s[R.KEY][0]
	check(p.steps.size()==4 and game.report_text.text.begins_with("Review in a later shift"),"ACC-1541 a review in the adoption shift is refused")
	next_shift()
	run_until_delivery()
	enter({"decision":"keep"})
	press("Record review")
	p=game.model.s[R.KEY][0]
	check(p.closed and Standard.changed(p),"ACC-1540 the record closes with the method's own choice changed: "+game.report_text.text)
	check(Standard.measured(p,"review").shift>Standard.measured(p,"baseline").shift and int(p.steps[0].data.effort)==45 and p.steps[1].data.approver=="General manager","ACC-1540 effort, approval and both shifts are kept")
	check(game.report_text.text.contains("Later review: ") and game.report_text.text.contains("work in progress"),"ACC-1541 the screen shows the verdict and the measures")
	var saved: Dictionary=SaveValidation.normalize(JSON.parse_string(JSON.stringify(game.model.s)))
	check(R.valid_state(saved) and saved[R.KEY][0].closed,"ACC-1540 the record survives a save")

## A local gain bought with late orders and a safety concern is called a system loss, department by department.
func whole_system() -> void:
	var before: Dictionary={"shift":1,"wip":4,"due":4,"missed":0,"checks":10,"passes":10,"safety":0,"levers":{"cap":4}}
	var after: Dictionary=before.merged({"shift":2,"wip":2,"missed":2,"passes":8,"safety":1,"levers":{"cap":2}},true)
	var p: Dictionary={"steps":[{"step":"baseline","data":{"kind":"lean_flow","measured":before}},{"step":"adopt","data":{"measured":after}},
		{"step":"review","data":{"decision":"keep","measured":after}}]}
	var result: Dictionary=Standard.verdict(p)
	check(result.verdict=="local gain, system loss" and result.problems==["safety","quality","service"],"ACC-1541 "+str(result))
	check(Standard.score(p)[3]==0 and Standard.outcome(p)==1,"ACC-1541 keeping a system loss fails the decision criterion")
	p.steps[2].data.measured=before.merged({"shift":2,"wip":2},true)
	check(Standard.verdict(p).verdict=="gain held" and Standard.outcome(p)==2,"ACC-1541 a clean gain that persists is held")

func two_strategies() -> void:
	game.launch_business(1)
	var before: Dictionary=game.model.s.duplicate(true)
	var result: Dictionary=Strategies.run(game.model,"hold","machine")
	check(not result.has("error"),"ACC-1542 "+str(result.get("error","")))
	if result.has("error"): return
	check(game.model.s==before,"ACC-1542 the live floor is untouched")
	check(result.rows[0].agrees and result.rows[1].agrees,"ACC-1542 each branch's ledger cash matches its floor cash")
	check(result.rows[1].cash_cents!=result.rows[0].cash_cents and result.rows[1].moved!=result.rows[0].moved,"ACC-1542 the capital decision shows in the ledger: "+str(result.rows))
	check(Strategies.run(game.model,"hold","hold").rows[0]==result.rows[0],"ACC-1542 identical conditions give identical figures")
	game.finance_surface.open_desk()
	press("Compare two strategies")
	check(game.report_text.text.contains("Buy another machine") and game.report_text.text.contains("The ledger and the floor cash agree."),"ACC-1542 the desk page: "+game.report_text.text)
	press("Compare Keep the current plan and Highest value first")
	check(game.report_text.text.contains("Highest value first"),"ACC-1542 the next pair")

func receivables_age() -> void:
	game.launch_business(1)
	run_until_delivery()
	var rows: Array=CashOutlook.ageing(game.model)
	var total: int=rows.reduce(func(sum,row): return sum+row.amount,0)
	check(total==int(game.model.s.finance.receivables) and total>0 and rows[0].count>0,"ACC-1545 %s against %s" % [rows,game.model.s.finance.receivables])
	game.finance_surface.show_cash()
	check(game.report_text.text.contains("RECEIVABLES BY AGE") and game.report_text.text.contains("under 60m"),"ACC-1545 the cash page")

func route_resources() -> void:
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/revisioned-parts.json")).is_empty(),"Revisioned Parts starts")
	await process_frame
	var definition: Dictionary=game.model.s[Resources.Routes.KEY]
	var priced: Dictionary=game.model.s.inventory_ledger.items
	var old: Dictionary=Resources.footprint(definition,priced,"module",1)
	var new: Dictionary=Resources.footprint(definition,priced,"module",2)
	check(old.scrap==6 and new.scrap==0 and new.scrap_kg<old.scrap_kg,"ACC-1543 less waste: %s / %s" % [old,new])
	check(new.machine_minutes<old.machine_minutes and new.material_cost>old.material_cost,"ACC-1543 time and cost change")
	check(not old.assumed.is_empty() and Resources.footprint(definition,{},"module",1).exceptions.size()==2,"ACC-1543 unmeasured times and unpriced parts are surfaced")
	var wet: Dictionary=definition.duplicate(true)
	wet.routes[0].ops[0].water_l=2
	wet.routes[0].ops[1].outside={"supplier":"Outside lab","lead_minutes":60}
	var sent: Dictionary=Resources.footprint(wet,priced,"module",1)
	check(sent.water_l==112.0 and sent.outsourced_minutes==60 and sent.exceptions.size()==1 and old.parts_stored==168,"ACC-1543 water, storage and outsourced work: "+str(sent))
	game.production_surface.open(-1)
	press("Compare waste and resources for Drive module")
	check(game.report_text.text.contains("Assumptions:") and game.report_text.text.contains("-6 scrapped pieces") and game.report_text.text.contains("Times not measured"),"ACC-1543 the screen: "+game.report_text.text)

func capability_prompt() -> void:
	game.launch_business(1)
	var model=game.model
	model.s.jobs[0].reworked=true
	while not model.shift_ended(): model.tick()
	Chapters.record_close(model)
	var prompts: Array=model.s.event_history.filter(func(event): return str(event).contains("Now useful: Assembly fixture"))
	check(prompts.size()==1,"ACC-1544 the need is announced once: "+str(model.s.events))
	L.install()
	L.select_locale("es")
	check(L.untranslated_parts("Now useful: Assembly fixture. 1 order(s) needed fit rework.").is_empty(),"ACC-1544 the prompt reads in Spanish")
	L.select_locale("en")
	if model.campaign_cash_blocker()=="bridge": model.request_bridge_funding()
	model.next_business_shift()
	model.s.jobs.back().reworked=true
	Model.Chapters.record_unlocks(model)
	preload("res://game/ui/campaign_progress_ui.gd").show_board(game)
	await process_frame
	press("Everything about this campaign")
	await process_frame
	check(game.report_text.text.contains("Nothing here is locked"),"ACC-1544 the board says nothing is locked")
	while not model.shift_ended() and not model.s.stations.any(func(station): return station.kind==Model.ASSEMBLY and model.station_available(station)): model.tick()
	press("Fit the Assembly fixture now")
	check(model.s.stations.any(func(station): return station.get("fixture",false)),"ACC-1544 the player acts on the need from the board: "+game.status.text)
