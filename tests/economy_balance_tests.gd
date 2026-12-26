extends "res://tests/test_case.gd"
## ACC-016: economy balance for the $150-$23,750 machine catalogue.
## Every campaign origin and difficulty must be winnable with a sensible build and not trivial;
## every Training scenario must be funded for one sensible upgrade without buying the premium line,
## stay solvent under the generic operating policy, and keep a valid state to its horizon.

const Model=preload("res://game/sim/simulation.gd")
const Balance=preload("res://game/sim/economy_balance.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")

## Scenarios whose lesson is a deliberately tight budget; they are exempt from the upgrade floor only.
const CASH_LESSONS={"cash-commitment.json":"The lesson is committing scarce cash to the right order."}
## Scenarios that are reference data, not playable scenario files.
const NOT_SCENARIOS=["reference-catalogue.json","glossary.json","concepts.json","course-rule.json","calibration-reference.json","curriculum-catalogue.json"]

var sensible_runs: Dictionary={}
var demand_seen: Array=[]

func run() -> void:
	constants_follow_the_catalogue()
	turnaround_catalogue_preserves_working_cash()
	campaign_is_winnable_and_not_trivial()
	check(demand_seen.has("strong"),"a sensible business earns strong demand (a ninth order and better prices) in real play")
	catalogue_campaigns_are_winnable_but_not_trivial()
	scenarios_are_funded_and_solvent()
	scenarios_complete_under_authored_policy()
	sandbox_is_generous_and_target_free()
	if failures.is_empty():
		print("PASS: campaign winnable for every origin and difficulty, passive play never wins, capital and carrying cost bind; median catalogue line wins everywhere, premium line wins only some and never faster; every Training scenario funded for one upgrade but not the premium line and completed by its authored policy.")
	quit(1 if not failures.is_empty() else 0)

func constants_follow_the_catalogue() -> void:
	var mid_line: int=Balance.line_cost([0,1,2],"mid")
	var premium_line: int=Balance.line_cost([0,1,2],"high")
	print("BALANCE catalogue core line: cheapest $%d, median $%d, premium $%d" % [Balance.line_cost([0,1,2],"low"),mid_line,premium_line])
	for difficulty in Model.DIFFICULTIES.size():
		var empty_site: int=Model.START_CASH[0]+Model.DIFFICULTY_CASH[difficulty]
		check(empty_site>=mid_line,"empty site at %s can buy the median catalogue line" % Model.DIFFICULTIES[difficulty])
		for origin in Model.START_CASH.size():
			check(Model.START_CASH[origin]+Model.DIFFICULTY_CASH[difficulty]<premium_line,"origin %d at %s cannot buy the premium line outright" % [origin,Model.DIFFICULTIES[difficulty]])
	check(Model.BRIDGE_AMOUNT>=Balance.price_band(2).mid+Model.SHIFT_LENGTH*0.5*4,"bridge replaces the dearest median core machine and a shift of wages")
	check(Model.BRIDGE_RESERVE<Model.BRIDGE_AMOUNT,"bridge repayment leaves a reserve")
	var model=Model.new()
	model.start_business(0)
	var station_count_before: int=model.s.stations.size()
	var cash_before: float=model.s.cash
	model.place(0,Vector2i(1,4))
	check(model.s.cash==cash_before-Model.PRICES[0] and model.s.stations.size()==station_count_before+1 and int(model.s.stations.back().get("cost",Model.PRICES[0]))==Model.PRICES[0],"plain placement is charged and carried at the stage price")
	check(model.machine_carrying_cost()==roundi(Model.PRICES[0]*Model.CARRY_PERCENT/100.0),"carrying cost is a share of the purchase price")

## A planned machine that is individually affordable must still be deferred when the purchase
## would consume the turnaround's working cash. The original campaign matrix checks that all
## deferred median machines are eventually bought and every contract is still won.
func turnaround_catalogue_preserves_working_cash() -> void:
	var model=Model.new()
	model.start_business(2,2,true)
	var result: Dictionary={"catalogue_bought":[],"catalogue_spend":0,"premium_bought":0,"catalogue_skipped":0,"catalogue_deferred":[]}
	check(Balance.build(model,1,Vector2i(4,4),0,"median",result),"turnaround can buy its first median Assembly machine")
	var cash: float=model.s.cash
	var machines: int=model.s.stations.size()
	var price: int=Balance.price_band(0).mid
	check(cash>=price and cash-price<Balance.TURNAROUND_CATALOGUE_RESERVE,"second purchase is affordable but consumes working cash")
	check(not Balance.build(model,0,Vector2i(2,3),0,"median",result),"turnaround defers an equipment purchase that would consume operating cash")
	check(model.s.cash==cash and model.s.stations.size()==machines and result.catalogue_deferred.size()==1 and model.validate_state(),"deferral leaves the journal and layout unchanged and queues the planned machine")

func campaign_is_winnable_and_not_trivial() -> void:
	for origin in Model.START_CASH.size():
		for difficulty in Model.DIFFICULTIES.size():
			var label: String="origin %d %s" % [origin,Model.DIFFICULTIES[difficulty]]
			var sensible: Dictionary=Balance.run_campaign(origin,difficulty,"sensible")
			var passive: Dictionary=Balance.run_campaign(origin,difficulty,"passive")
			sensible_runs[label]=sensible
			print("BALANCE campaign %s: start $%d, sensible goal %s in %d shifts, low $%d, close $%d; passive goal %s, chapters %d/%d" % [
				label,sensible.start_cash,sensible.goal,sensible.shifts,sensible.min_cash,sensible.end_cash,passive.goal,
				passive.chapters.filter(func(c): return c.complete).size(),passive.chapters.size()])
			check(not sensible.invalid and not passive.invalid,label+": states stay valid")
			check(sensible.goal and sensible.shifts<=10,label+": a sensible build fulfils the district contract within 10 shifts")
			for kind in ["fabrication","electrical","industrial","finale"]:
				check(sensible.chapters.any(func(c): return c.id==kind and c.complete),label+": sensible build completes the %s chapter" % kind)
			check(not passive.goal,label+": keeping the opening line and never expanding does not win")
			for kind in ["electrical","industrial","finale"]:
				check(not passive.chapters.any(func(c): return c.id==kind),label+": passive play never reaches the %s chapter" % kind)
			check(sensible.min_cash<=sensible.start_cash*0.6,label+": the opening build commits at least 40% of starting cash")
			var carried: int=0
			for chapter in sensible.chapters: carried+=int(chapter.get("carrying",0))
			check(carried>0,label+": machine carrying cost is charged every shift")
			# ACC-075: demand follows reputation in real play; the sweep stays winnable (checked above).
			var levels: Array=sensible.chapters.map(func(c): return str(c.demand))
			print("BALANCE demand %s: sensible %s; passive %s" % [label,",".join(levels),",".join(passive.chapters.map(func(c): return str(c.demand)))])
			demand_seen.append_array(levels)

## ACC-042: build with catalogue machines at their own prices. The median line must win every origin
## and difficulty without being a shortcut; the premium ("lavish") line must not be a dominant strategy.
func catalogue_campaigns_are_winnable_but_not_trivial() -> void:
	var median_wins: int=0
	var lavish_wins: int=0
	for origin in Model.START_CASH.size():
		for difficulty in Model.DIFFICULTIES.size():
			var label: String="origin %d %s" % [origin,Model.DIFFICULTIES[difficulty]]
			var sensible: Dictionary=sensible_runs.get(label,{})
			for policy in ["median","lavish"]:
				var run_entry: Dictionary=Balance.run_campaign(origin,difficulty,policy)
				print("BALANCE catalogue %s %s: start $%d, goal %s in %d shifts, low $%d, close $%d, spent $%d on %s, premium %d, unbought %d, bridge %s" % [
					policy,label,run_entry.start_cash,run_entry.goal,run_entry.shifts,run_entry.min_cash,run_entry.end_cash,run_entry.catalogue_spend,", ".join(run_entry.catalogue_bought),run_entry.premium_bought,run_entry.catalogue_deferred.size(),run_entry.bridge])
				check(not run_entry.invalid,"%s %s: states stay valid" % [policy,label])
				check(run_entry.catalogue_spend>0,"%s %s: buys catalogue machines at their own prices" % [policy,label])
				if run_entry.goal and not sensible.is_empty():
					check(run_entry.shifts>=int(sensible.shifts) or typical_shifts(origin,difficulty,policy)>=typical_shifts(origin,difficulty,"sensible"),"%s %s: catalogue machines are not a shortcut (%d shifts vs %d sensible)" % [policy,label,run_entry.shifts,sensible.shifts])
				if policy=="median":
					if run_entry.goal: median_wins+=1
					check(run_entry.goal and (run_entry.shifts<=12 or typical_shifts(origin,difficulty)<=12),"median %s: the median catalogue line fulfils the contract within 12 shifts" % label)
					check(run_entry.premium_bought==0 and run_entry.catalogue_deferred.is_empty(),"median %s: buys only median machines and eventually every planned one" % label)
					check(run_entry.min_cash<=run_entry.start_cash*0.6,"median %s: the median line commits at least 40%% of starting cash" % label)
				else:
					if run_entry.goal: lavish_wins+=1
					check(run_entry.premium_bought>=1 or typical_premium(origin,difficulty)>=1,"lavish %s: buys at least one premium machine" % label)
					if difficulty==0: check(run_entry.goal,"lavish %s: Supported forgives a premium purchase" % label)
	print("BALANCE catalogue wins: median %d/9, lavish %d/9" % [median_wins,lavish_wins])
	check(median_wins==9,"the median catalogue line wins every origin and difficulty")
	check(lavish_wins<median_wins,"buying the premium line first is riskier than the median line")
	for difficulty in [1,2]:
		var empty_site: Dictionary=Balance.run_campaign(0,difficulty,"lavish")
		check(not empty_site.goal and empty_site.min_cash<0,"lavish empty site %s: a $6,500 premium cutter on day one leaves the business short of cash" % Model.DIFFICULTIES[difficulty])

## One campaign is one draw of daily problems, and any small change to the rules deals another. When that draw takes longer than
## the limit, or a comparison turns on it, the middle one of seven seeded campaigns decides; a lost campaign counts as longer than any.
func typical_shifts(origin: int, difficulty: int, policy: String="median") -> int:
	var shifts: Array=range(1,8).map(func(run_seed):
		var run_entry: Dictionary=Balance.run_campaign(origin,difficulty,policy,false,Callable(),Callable(),0,run_seed)
		return int(run_entry.shifts) if run_entry.goal else 99)
	print("BALANCE seeded %s origin %d %s: shifts %s" % [policy,origin,Model.DIFFICULTIES[difficulty],str(shifts)])
	shifts.sort()
	return shifts[3]

## Premium machines of the lavish line in the middle one of the same seven campaigns: whether the cash is there on the day it shops is one draw too.
func typical_premium(origin: int, difficulty: int) -> int:
	var bought: Array=range(1,8).map(func(run_seed): return int(Balance.run_campaign(origin,difficulty,"lavish",false,Callable(),Callable(),0,run_seed).premium_bought))
	print("BALANCE seeded lavish origin %d %s: premium %s" % [origin,Model.DIFFICULTIES[difficulty],str(bought)])
	bought.sort()
	return bought[3]

func scenarios_are_funded_and_solvent() -> void:
	var count: int=0
	for file in DirAccess.get_files_at("res://Training"):
		if not file.ends_with(".json") or file in NOT_SCENARIOS: continue
		var path: String="res://Training/"+file
		var parsed=Scenario.parse(FileAccess.get_file_as_string(path))
		check(not parsed.has("error"),file+" parses: "+str(parsed.get("error","")))
		if parsed.has("error"): continue
		count+=1
		var model=parsed.model
		var run_minutes: int=int(model.s.workplace.get("run_minutes",Model.SHIFT_LENGTH))
		var payroll: float=0.0
		for minute in run_minutes: payroll+=model.wage_per_minute(minute)
		var result: Dictionary=Balance.run_scenario(path)
		var upgrade: int=0
		for kind in result.stages: upgrade=maxi(upgrade,int(Balance.price_band(int(kind)).mid))
		var floor_cash: int=int(ceil(payroll))+upgrade
		print("BALANCE scenario %s: budget $%d, payroll $%d, upgrade $%d, premium line $%d, delivered %d/%d (%d on time), close $%d, low $%d" % [
			file,result.start_cash,int(payroll),upgrade,result.premium_line,result.delivered,result.orders,result.on_time,result.end_cash,result.min_cash])
		check(result.valid,file+": state stays valid to its horizon")
		check(result.min_cash>=0,file+": the generic operating policy never runs out of cash")
		check(result.start_cash<result.premium_line,file+": the budget cannot buy the premium catalogue line")
		if not CASH_LESSONS.has(file):
			check(result.start_cash>=floor_cash,file+": the budget covers payroll and one median machine for its dearest stage ($%d)" % floor_cash)
	check(count>=32,"every Training scenario is checked")

func sandbox_is_generous_and_target_free() -> void:
	var model=Model.new()
	model.start_sandbox(0)
	check(model.s.business.sandbox and model.s.cash==Model.SANDBOX_CASH and model.s.finance.opening_cash==Model.SANDBOX_CASH,"sandbox opens with sandbox cash")
	check(not Model.Chapters.enabled(model) and model.validate_state(),"sandbox has no chapters and validates")
	var campaign=Model.new()
	campaign.start_business(0,1,false)
	check(model.s.jobs.size()==campaign.s.jobs.size() and range(model.s.jobs.size()).all(func(index): return model.s.jobs[index].due==campaign.s.jobs[index].due+Model.SHIFT_LENGTH),"G-166 every sandbox order has a shift more")
	var tries: Array=load("res://game/ui/job_ticket.gd").objectives(model,-1,Callable(),Callable()).filter(func(entry): return entry.id.begins_with("try_"))
	check(tries.size()==3 and tries.all(func(entry): return entry.state=="active"),"G-166 the sandbox names three things to try")
	check(Model.SANDBOX_CASH>=Balance.line_cost([0,1,2],"high"),"sandbox can try the premium line")

## ACC-043: every Training scenario can be completed. The authored policy uses only player actions
## (receiving, sampling, putaway, safety sign-off, training, purchasing, handover) plus the named
## intervention for lessons that need a decision. Completed means every customer order delivered.
func scenarios_complete_under_authored_policy() -> void:
	var count: int=0
	for file in DirAccess.get_files_at("res://Training"):
		if not file.ends_with(".json") or file in NOT_SCENARIOS: continue
		count+=1
		var path: String="res://Training/"+file
		var steps: Dictionary=Balance.authored_steps(file)
		var authored: Dictionary=Balance.run_authored(path,steps)
		check(not authored.has("error"),file+" runs under the authored policy")
		if authored.has("error"): continue
		var generic: Dictionary=Balance.run_scenario(path)
		print("BALANCE authored %s: delivered %d/%d (%d on time), cash $%d -> $%d (low $%d)%s; generic policy %d/%d" % [
			file,authored.delivered,authored.orders,authored.on_time,authored.start_cash,authored.end_cash,authored.min_cash,
			"" if authored.opening.is_empty() else ", steps: "+", ".join(authored.opening.map(func(step): return step.step)),generic.delivered,generic.orders])
		check(authored.valid,file+": authored run keeps a valid state")
		check(authored.delivered==authored.orders,file+": the authored policy delivers every order, missing "+str(authored.undelivered))
		for step in authored.opening:
			check(step.ok,"%s: authored step '%s' succeeds: %s" % [file,step.step,step.result])
		if file.begins_with("two-loads-"):
			# The generic policy never checks in, samples, puts away or signs off safety holds; the 0/3
			# result is that policy's limit, and leaving inbound work undone must cost deliveries.
			check(generic.delivered<authored.delivered,file+": leaving inbound tasks undone costs deliveries")
	check(count>=36,"every playable Training scenario is completed by an authored policy (%d)" % count)
