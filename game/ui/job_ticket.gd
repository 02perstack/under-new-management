extends RefCounted
## #317: the one list of what the player is trying to do now. Guided steps, the Casual Factory challenge, a workshop
## case's objective and the shift goals all become goal dictionaries of the shape ShiftGoals uses
## ({id,text,args,progress,target,state}) plus an optional short `reason` for a missed goal. Read-only: it never
## writes to the model, so it cannot change balance, saves or determinism.

const Stars=preload("res://game/sim/scenario_stars.gd")
const ShiftGoals=preload("res://game/sim/shift_goals.gd")
const IndustryCampaign=preload("res://game/sim/industry_campaign.gd")
const TeachingNotes=preload("res://game/sim/teaching_notes.gd")
const L=preload("res://game/ui/localization.gd")
const Investigation=preload("res://game/ui/investigation.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const SmallFloor=preload("res://game/ui/small_floor_ui.gd")

## #432 Stage 57: the recorded reason an order waits, as the end of "is waiting for ...".
const WAITING_FOR={"Output blocked":"space for its finished output","Material held":"its held material to be released","Waiting for materials":"materials"}

## The guided steps in the player's words (the foreman says the same on the floor), by the step each one finishes.
const GUIDE_GOALS={0:"Click a machine to see how it is doing",2:"Move Assembly closer to Cutting",3:"Run the shift",4:"Compare the results"}

static var case_files: Dictionary={}

## G-166: things to try in the sandbox. Each one ticks itself off, in any order.
static var SANDBOX_IDEAS: Array=[
	["try_upgrade","Try it: upgrade a machine to Mk 2",func(model): return model.s.stations.any(func(station): return model.station_level(station)>=2)],
	["try_room","Try it: draw a break room",func(model): return model.s.get("site",{}).get("rooms",[]).any(func(room): return room.kind=="r00")],
	["try_belt","Try it: join two machines with a belt",func(model): return not model.s.get("links",[]).is_empty()]]

static func goal(id: String, text: String, args: Array, progress: int, target: int, state: String, reason: String="") -> Dictionary:
	var made: Dictionary=ShiftGoals.goal(id,text,args,progress,target,state)
	if not reason.is_empty(): made.reason=reason
	return made

## Workshop scenario file for a workplace name (cached): the case's teaching note is keyed by that file.
static func case_file(name: String) -> String:
	if case_files.is_empty():
		for file in DirAccess.get_files_at("res://Training"):
			if not file.ends_with(".json"): continue
			var data=JSON.parse_string(FileAccess.get_file_as_string("res://Training/"+file))
			if data is Dictionary and data.get("name") is String and not case_files.has(data.name): case_files[data.name]=file
	return str(case_files.get(name,""))

## `guide_step` is -1 outside the guided shift; the callbacks take a Casual Factory challenge name; `plain` replaces the objective of a case.
static func objectives(model, guide_step: int, casual_goal: Callable, casual_goal_met: Callable, plain: String="") -> Array:
	var out: Array=[]
	if guide_step>=0:
		for step in GUIDE_GOALS:
			out.append(goal("guide_%d" % step,GUIDE_GOALS[step],[],0,0,"met" if guide_step>step else "active"))
	var workplace: String=str(model.s.get("workplace",{}).get("name",""))
	if model.s.get("casual_factory",false):
		var challenge: String="First Workshop" if workplace=="Casual Factory" else workplace.trim_prefix("Casual Factory / ")
		var done: bool=casual_goal_met.call(challenge)
		# The goal stays open until it is met: another delivery can still reach it.
		var steps: Array=Stars.goal_steps(model,challenge)
		out.append(goal("casual","%s"%casual_goal.call(challenge),[],steps[0],steps[1],"met" if done else "active"))
	elif model.s.get("workplace",{}).has("seeded_challenge") or model.s.get("workplace",{}).has("crew_race"):
		var orders: int=Stars.target_orders(model)
		var reached: int=mini(orders,model.on_time())
		out.append(goal("seeded","Deliver all %d orders on time.",[orders],reached,orders,"met" if reached>=orders else ("missed" if model.shift_ended() else "active")))
	elif SmallFloor.on(model):
		var order: Dictionary=model.s.jobs[0]
		out.append(goal("small_floor","Deliver the order by %s.",[model.clock_at(int(order.due))],0,0,"active" if order.status!="Delivered" else ("met" if int(order.finished)<=int(order.due) else "missed")))
	elif model.s.has("industry_circuit"):
		# G-164: the district's commitment stays in sight until the shift has ended, and then says what became of it.
		var district: Dictionary=IndustryCampaign.STAGES[int(model.s.industry_circuit.stage)]
		var result: Dictionary=IndustryCampaign.eligibility(model)
		out.append(goal("circuit",str(district.commitment),[],mini(model.on_time(),int(district.on_time)),int(district.on_time),"met" if result.passed else ("missed" if model.shift_ended() else "active")))
	elif model.is_sandbox():
		for idea in SANDBOX_IDEAS: out.append(goal(idea[0],idea[1],[],0,0,"met" if idea[2].call(model) else "active"))
	elif not workplace.is_empty():
		var file: String=case_file(workplace)
		var note: Dictionary=TeachingNotes.for_scenario(file) if not file.is_empty() else {}
		if not note.is_empty(): out.append(goal("case",str(note.objective) if plain.is_empty() else plain,[],0,0,"active"))
	out.append_array(ShiftGoals.goals(model))
	for entry in out:
		if entry.state=="missed" and not entry.has("reason"): entry.reason=missed_reason(entry)
	return out

## A few words on why a shift goal was missed.
static func missed_reason(entry: Dictionary) -> String:
	if entry.id=="no_late_after_mid": return L.f("%d late",entry.progress)
	return L.f("%d of %d done",[entry.progress,entry.target])

## One ticket line: a tick box, then the goal, a stamp when met, the reason when missed.
static func line(entry: Dictionary) -> String:
	var text: String=L.f(entry.text,entry.args) if not entry.args.is_empty() else L.dynamic(entry.text)
	match entry.state:
		"met": return "[x] "+L.f("DONE · %s",text)
		"missed": return "[!] "+L.f("MISSED · %s",text)+(" — %s" % L.dynamic(entry.reason) if entry.has("reason") else "")
	return "[ ] "+text+(" · %d/%d" % [entry.progress,entry.target] if entry.target>1 else "")

## #432 Stage 57: one line on where the followed order stands, read only from what the model recorded.
## Custody words follow the status: dispatch and the carrier never say the customer has it, and money is
## only said to be invoiced or received once the ledger fields exist. "" for a component or consumed order.
static func progress_line(model, job: Dictionary) -> String:
	if job.has("component_for") or job.status in ["Consumed","Component ready"]: return ""
	var order: int=int(job.id)+1
	if job.status=="Delivered":
		var late: int=int(job.finished)-int(job.due)
		var reached: String=L.f("Order %02d reached the customer %d minutes late.",[order,late]) if late>0 else L.f("Order %02d reached the customer on time.",order)
		# A returned order's money is the return's story, not this line's.
		var money: String="" if job.has("returned_at") else payment_words(job)
		if money.is_empty() and not job.has("returned_at"): money=L.f("%s received.",L.money(int(job.price)))
		return reached+(" "+money if not money.is_empty() else "")
	var shipped: String=payment_words(job)
	if not shipped.is_empty(): shipped=" "+L.f("%d of %d units shipped.",[model.shipped_units(job),int(job.ordered_units)])+" "+shipped
	if job.status=="In transit": return L.f("Order %02d released to carrier.",order)+shipped
	if job.status=="Ready to dispatch" and int(model.s.get("hand_send",-1))==int(job.id): return L.f("Order %02d is finished and checked. Open it and send it to the customer.",order)
	if job.status=="Ready to dispatch": return L.f("Order %02d sent to dispatch.",order)+shipped
	var missing: Array[String]=Investigation.Insights.missing_stations(model,[job])
	if not missing.is_empty(): return L.f("Order %02d needs a machine you do not have: %s.",[order,missing[0]])+shipped
	var reason: String=Investigation.blocked_reason(model,job)
	if reason==model.ClaimWalk.HIDDEN: return L.t(reason)+shipped
	if not reason.is_empty(): return L.f("Order %02d is waiting for %s.",[order,L.t(WAITING_FOR.get(reason,reason))])+shipped
	var step: int=int(job.get("route_index",job.stage))
	if OrderStatus.is_unreleased(job) or step<=0:
		var quantity: int=int(job.get("ordered_units",job.get("product",{}).get("quantity",1)))
		return L.f("Your customer is waiting for Order %02d, %d units by minute %d.",[order,quantity,int(job.due)])+shipped
	var done: int=int(job.route[step-1]) if job.has("route") else step-1
	var route_size: int=job.route.size() if job.has("route") else model.CORE_STAGES
	var next: String=L.t(model.TYPES[int(job.stage)]) if step<route_size and int(job.stage)<model.TYPES.size() else L.t("dispatch")
	return L.f("%s complete. Next: %s.",[L.t(model.TYPES[done]),next])+shipped

## What the ledger says about the order's money: invoiced with the earliest unpaid due minute, or received in full.
static func payment_words(job: Dictionary) -> String:
	var bills: Array=job.get("shipments",[]).duplicate()
	if job.has("payment_due"): bills.append({"amount":int(job.price),"payment_due":int(job.payment_due),"paid":job.has("paid_at")})
	if bills.is_empty(): return ""
	var total: int=0
	var due: int=-1
	for bill in bills:
		total+=int(bill.amount)
		if not (bill.get("paid",false) or bill.has("paid_at")) and (due<0 or int(bill.payment_due)<due): due=int(bill.payment_due)
	if due<0: return L.f("%s received.",L.money(total))
	return L.f("%s invoiced; payment due at minute %d.",[L.money(total),due])
