extends SceneTree
## Build 17C: ACC-291 (PX-094) two authored strategies per campaign origin under identical conditions,
## reported as service, cash and risk, with dominant play flagged and investigated.

const Balance=preload("res://game/sim/economy_balance.gd")
const Chapters=preload("res://game/sim/campaign_chapters.gd")
const FILE="res://Training/cases/strategy-policies.json"
var failures: Array[String]=[]
var checks: int=0

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)

func _initialize() -> void:
	dominance_rule()
	two_policies_per_origin()
	two_histories_per_origin()
	if failures.is_empty(): print("PASS: strategy policies %d checks: ACC-291 two credible plans per origin compared on service, cash and risk, dominant play flagged and investigated." % checks)
	quit(0 if failures.is_empty() else 1)

## Service, cash and risk of one campaign run. Higher is better for every field except shifts.
static func measure(run: Dictionary) -> Dictionary:
	var promised: int=0
	var kept: int=0
	for chapter in run.chapters:
		kept+=int(chapter.on_time)
		promised+=int(chapter.on_time)+int(chapter.open)
	return {"won":bool(run.goal),"shifts":int(run.shifts),"kept":kept,"promised":promised,
		"service":snappedf(float(kept)/maxf(1.0,promised),0.001),"end_cash":int(run.end_cash),"min_cash":int(run.min_cash),
		"bridge":bool(run.bridge),"valid":not run.invalid}

## A plan dominates when it is at least as good on every measure and better on one.
static func dominates(a: Dictionary, b: Dictionary) -> bool:
	var at_least: bool=a.service>=b.service and a.end_cash>=b.end_cash and a.min_cash>=b.min_cash and a.shifts<=b.shifts and (not a.bridge or b.bridge)
	var better: bool=a.service>b.service or a.end_cash>b.end_cash or a.min_cash>b.min_cash or a.shifts<b.shifts or (b.bridge and not a.bridge)
	return at_least and better

func dominance_rule() -> void:
	var base: Dictionary={"service":0.8,"end_cash":1000,"min_cash":100,"shifts":8,"bridge":false}
	var cheaper: Dictionary=base.duplicate()
	cheaper.end_cash=900
	var faster: Dictionary=base.duplicate()
	faster.shifts=7
	faster.min_cash=50
	check(dominates(base,cheaper) and not dominates(cheaper,base),"a plan better on one measure and equal elsewhere dominates")
	check(not dominates(base,faster) and not dominates(faster,base),"a trade-off is not dominance")
	check(not dominates(base,base.duplicate()),"identical plans do not dominate each other")
	var bridged: Dictionary=base.duplicate()
	bridged.bridge=true
	check(dominates(base,bridged),"needing bridge funding counts as a worse risk")

func two_policies_per_origin() -> void:
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(FILE))
	check(parsed is Dictionary and parsed.get("policies") is Array and parsed.get("investigations") is Dictionary,"the strategy file loads")
	if not parsed is Dictionary: return
	var policies: Array=parsed.policies
	check(policies.size()==2 and policies[0].id!=policies[1].id,"two authored policies are compared")
	for policy in policies:
		check(str(policy.get("describes","")).length()>30,"%s is described" % policy.get("id",""))
	var flagged: Dictionary={}
	var report: Array[String]=[]
	for origin in 3:
		for difficulty in 3:
			var cell: String="%d/%d" % [origin,difficulty]
			var results: Array=[]
			for policy in policies:
				var run: Dictionary=Balance.run_campaign(origin,difficulty,str(policy.id))
				var result: Dictionary=measure(run)
				result.id=str(policy.id)
				results.append(result)
				check(result.valid,"%s %s keeps a valid state" % [cell,policy.id])
				check(result.won,"%s %s is a credible plan: it reaches the goal" % [cell,policy.id])
			var first: Dictionary=results[0]
			var second: Dictionary=results[1]
			var winner: String=""
			if dominates(first,second): winner=first.id
			elif dominates(second,first): winner=second.id
			for result in results:
				report.append("STRATEGY %s %-8s | service %.3f (%d/%d) | shifts %d | end cash %d | lowest cash %d | bridge %s" % [cell,result.id,result.service,result.kept,result.promised,result.shifts,result.end_cash,result.min_cash,result.bridge])
			report.append("STRATEGY %s dominance: %s" % [cell,winner if not winner.is_empty() else "none, a real trade-off"])
			if not winner.is_empty(): flagged[cell]=winner
	for line in report: print(line)
	# Every dominant cell needs a written investigation naming the winner; a stale note is a failure too.
	for cell in flagged:
		var note: Dictionary=parsed.investigations.get(cell,{})
		check(not note.is_empty(),"%s: the dominant plan %s has an investigation" % [cell,flagged[cell]])
		if note.is_empty(): continue
		check(note.get("dominant","")==flagged[cell],"%s: the investigation names %s" % [cell,flagged[cell]])
		for key in ["why","verdict","action"]: check(str(note.get(key,"")).length()>30,"%s: the investigation states its %s" % [cell,key])
	for cell in parsed.investigations:
		check(flagged.has(cell),"%s: an investigation exists only for a flagged dominant plan" % cell)
	print("STRATEGY flagged cells: ",flagged)

## One history's opening decisions; `invest` buys a third Assembly machine once cash allows.
static func decide(model, seen: Array, invest: bool) -> void:
	seen.clear()
	seen.append(model)
	if not invest or model.s.cash<6000 or model.s.stations.filter(func(st): return int(st.kind)==1).size()>=3: return
	for cell in [Vector2i(6,3),Vector2i(7,3),Vector2i(7,5),Vector2i(8,3)]:
		if model.place(1,cell).begins_with("Layout updated"): return

## ACC-1001: per origin, a cash-preserving and a capacity history from the same opening end in different finales.
func two_histories_per_origin() -> void:
	for origin in 3:
		var histories: Array=[]
		for invest in [false,true]:
			var seen: Array=[]
			var run: Dictionary=Balance.run_campaign(origin,1,"sensible",false,decide.bind(seen,invest))
			var model=seen[0]
			Chapters.record_close(model)
			var late: int=0
			for record in model.s.business.get("customer_delivery",{}).values(): late+=int(record.delivered)-int(record.on_time)
			var history: Dictionary={"finale":Chapters.finale_summary(model),"unlocks":Chapters.unlock_history(model),"end_cash":run.end_cash,"min_cash":run.min_cash,
				"machines":model.s.stations.size(),"crew":model.s.workers.size(),"late":late,"stock":model.s.supply.stock}
			print("HISTORY %d %s | %s" % [origin,"capacity" if invest else "cash",JSON.stringify(history)])
			check(run.goal and not run.invalid and model.s.business.chapters.finished,"origin %d: the history reaches its finale" % origin)
			check(not history.unlocks.is_empty() and history.unlocks.all(func(entry): return history.finale.contains(entry.why)),"origin %d: the finale traces each unlock to its reason" % origin)
			histories.append(history)
		var lean: Dictionary=histories[0]
		var built: Dictionary=histories[1]
		check(built.machines>lean.machines and built.end_cash!=lean.end_cash,"origin %d: the decision changes capacity and cash" % origin)
		check(lean.finale.contains("2 Assembly machine(s)") and built.finale.contains("3 Assembly machine(s)"),"origin %d: the finale text follows the decision" % origin)
