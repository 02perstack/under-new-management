extends RefCounted
## Plain readings of the live model for the shift report and the floor: the on-time headline and Ghost bar (#58),
## one experiment for the biggest delay, the arithmetic behind each figure (#70) and "what is happening" (#71).
## Reads the model only; it never changes it.

const L=preload("res://game/ui/localization.gd")
const WaitCauses=preload("res://game/sim/wait_causes.gd")

## Customer orders that count towards "N of M on time": delivered ones and open ones already past due.
static func totals(model) -> Dictionary:
	var overdue: int=model.s.jobs.filter(func(job): return not job.has("component_for") and job.status!="Delivered" and job.due<model.s.minute).size()
	return {"on_time":model.on_time(),"late":int(model.s.late),"overdue":overdue,"due":int(model.s.completed)+overdue}

## #1221: a customer order this shift's figures count: not a part, and not delivered in an earlier shift.
static func counted(model, job: Dictionary) -> bool:
	if job.has("component_for"): return false
	var start: int=model.shift_start()
	return job.status!="Delivered" or start==0 or int(job.finished)>start

static func headline(model) -> String:
	var t: Dictionary=totals(model)
	if t.due==0: return L.t("No order has been delivered or passed its due time yet.")
	return L.f("%d of %d orders on time · %d delivered late · %d still open past due",[t.on_time,t.due,t.late,t.overdue])

## The kinds of machine that these orders still need and the floor does not have.
static func missing_stations(model, jobs: Array) -> Array[String]:
	var missing: Array[String]=[]
	for job in jobs:
		if job.status in ["Delivered","In transit","Consumed"]: continue
		for kind in job.route.slice(int(job.get("route_index",0))) if job.has("route") else range(int(job.stage),model.CORE_STAGES):
			var needed: String=L.t(model.TYPES[int(kind)])
			if needed not in missing and not model.s.stations.any(func(station): return int(station.kind)==int(kind)): missing.append(needed)
	return missing

## True when the saved copy ran exactly as the floor did, so that comparing the two says nothing.
static func same_run(model, ghost) -> bool:
	if ghost==null or ghost.s.minute!=model.s.minute or ghost.s.cash!=model.s.cash or ghost.s.travel!=model.s.travel or ghost.s.jobs.size()!=model.s.jobs.size(): return false
	return range(model.s.jobs.size()).all(func(index): return ghost.s.jobs[index].status==model.s.jobs[index].status and ghost.s.jobs[index].finished==model.s.jobs[index].finished)

## The finished shift in one sentence, for the top of the report; "" when no order was due.
static func verdict(model, ghost) -> String:
	var now: Dictionary=attempt(model)
	var kept: int=int(now.kept_count)
	var total: int=kept+int(now.late)
	if total==0: return ""
	var line: String=L.f("You kept %d of %d promises.",[kept,total])
	if kept==total: line=L.f("You kept all %d promises.",[total]) if total>1 else L.t("You kept your promise.")
	if ghost==null or ghost.s.minute!=model.s.minute or ghost.s.stations.is_empty() or same_run(model,ghost): return line
	return line+" "+L.f("The Ghost kept %d.",[int(attempt(ghost).kept_count)])

## G-225: a shop that kept few promises in the last shift and most of them in this one hears about it; "" otherwise.
static func turned_round(model) -> String:
	var history: Array=model.s.get("business",{}).get("history",[])
	if history.is_empty(): return ""
	var before: int=int(history[0].on_time)
	var now: Dictionary=totals(model)
	if now.on_time*2<now.due or now.on_time<before+3 or before*2>now.on_time: return ""
	return L.f("The shop has turned round: promises kept in the last shift %d, in this one %d.",[before,now.on_time])

## Why the late orders were late and one thing to try, for the top of a finished shift; "" when no order was late or the record does not say.
static func cause(model) -> String:
	var worst: Dictionary=worst_late(model)
	if worst.is_empty(): return ""
	var starved: Array=without_material(model)
	if not starved.is_empty():
		return L.f("%d of %d missed orders had no material.",[starved.size(),late_orders(model).size()])+" "+L.dynamic(model.reason(starved[0]))+"\n"+L.f("Try next: %s",L.t("Save a Ghost, buy the missing material earlier and compare." if before_next_shift(model).is_empty() else "Order what the next shift needs"))
	var open: String="" if worst.status=="Delivered" else suggestion(model)
	if open.contains("\n"): return open
	var known: String=told(model)
	if not known.is_empty(): return known
	var waits: Dictionary=late_waits(model)
	var longest: int=longest_wait(waits)
	if longest<0: return open
	return L.f("Late orders lost most time before %s: %s in all, compared with the quickest order.",[L.t(model.TYPES[longest]),L.duration(waits[longest])])+" "+L.t("The record does not say why.")

## Walking gets the advice when it is at least this share of the time a machine was taken by other orders. A chosen value.
const WALK_SHARE=1.0/3.0

## What the late orders themselves noted while they waited (wait_causes.gd): {"step","kind","minutes","walk"}, {} when that explains
## nothing. A machine is taken while its person walks to it and while it works, so those two count as one wait. A fault comes before the normal queue when it held a late order for at least as long as that order was late.
static func story(model, orders: Array) -> Dictionary:
	var minutes: Dictionary={}
	var explained: Dictionary={}
	var walks: Dictionary={}
	for job in orders:
		var late_by: int=(int(job.finished) if job.status=="Delivered" else int(model.s.minute))-int(job.due)
		for key in job.get("held",{}):
			var taken: String=key.replace("walk","queue")
			if taken!=key: walks[taken]=int(walks.get(taken,0))+int(job.held[key])
			minutes[taken]=int(minutes.get(taken,0))+int(job.held[key])
			if key.get_slice(":",1) in WaitCauses.FAULTS and int(job.held[key])>=late_by: explained[key]=int(explained.get(key,0))+1
	var best: String=""
	for key in minutes:
		if best=="" or [explained.get(key,0),minutes[key]]>[explained.get(best,0),minutes[best]]: best=key
	if best=="" or minutes[best]<LATE_WAIT_MINUTES: return {}
	var walk: int=int(walks.get(best,0))
	return {"step":int(best.get_slice(":",0)),"kind":"walk" if walk>=minutes[best]*WALK_SHARE else best.get_slice(":",1),"minutes":minutes[best],"walk":walk}

## Each cause in a sentence, and one thing to try against it. %s is the step, then the time.
const STORIES={
	"broken":["Late orders waited for %s while it was broken down: %s in all.","Service %s before it wears out, and keep a spare part in stock."],
	"stopped":["Late orders waited for %s while it was stopped: %s in all.","Plan the work around the next stop of %s, or add a second machine there."],
	"away":["Late orders waited for %s while nobody who can run it was there: %s in all.","Train a second person for %s."],
	"material":["Late orders waited for material before %s: %s in all.","Save a Ghost, buy the missing material earlier and compare."],
	"missing":["Late orders waited for %s, which the floor does not have: %s in all.","Place the missing machines in Build, then run the shift."],
	"people":["Late orders waited for %s while everyone who can run it was busy: %s in all.","Save a Ghost, give %s another qualified person and compare."],
	"queue":["Late orders waited for %s while other orders had it: %s in all.","Save a Ghost, add a machine for %s, and compare."],
	"walk":["Late orders waited for %s while other orders had it: %s in all, %s of it while its person was still walking there.","Save a Ghost, shorten the walk to %s, and compare."],
	"buffer":["Late orders waited for %s while its output was full: %s in all.","Save a Ghost, give the full buffer more space and compare."]}

static func told(model) -> String:
	var found: Dictionary=story(model,late_orders(model))
	if found.is_empty(): return ""
	var step: String=L.t(model.TYPES[found.step])
	var next: String=STORIES[found.kind][1]
	return L.f(STORIES[found.kind][0],[step,L.duration(found.minutes)]+([L.duration(found.walk)] if found.kind=="walk" else []))+"\n"+L.f("Try next: %s",L.f(next,step) if next.contains("%s") else L.t(next))

## What cause() names, in one word: a word of holdup(), "stopped", "wait" for time lost to walking, "" for no known cause.
static func cause_kind(model) -> String:
	var worst: Dictionary=worst_late(model)
	if worst.is_empty(): return ""
	if not without_material(model).is_empty(): return "material"
	var kind: String="" if worst.status=="Delivered" else holdup(model,worst)
	if kind in ["missing","breakdown"]: return kind
	var found: Dictionary=story(model,late_orders(model))
	return kind if found.is_empty() else str({"broken":"breakdown","away":"people","queue":"capacity","walk":"wait"}.get(found.kind,found.kind))

## Shorter than this, the time lost before a step does not explain a late order.
const LATE_WAIT_MINUTES=10

## The kind of machine the late orders lost most time before, -1 when that explains nothing.
static func longest_wait(waits: Dictionary) -> int:
	var longest: int=-1
	for kind in waits:
		if longest<0 or waits[kind]>waits[longest]: longest=kind
	return longest if longest>=0 and waits[longest]>=LATE_WAIT_MINUTES else -1

## Minutes the late orders took to get a place at each kind of machine, beyond the quickest order of this shift: {kind: minutes}.
## Read from the orders' own records, so a step only one order reached counts nothing. `only` names one late order's id.
static func late_waits(model, only: int=-1) -> Dictionary:
	var quickest: Dictionary={}
	var rows: Array=[]
	for job in model.s.jobs:
		if not counted(model,job): continue
		var late: bool=(job.finished if job.status=="Delivered" else model.s.minute)>job.due
		var before: String=""
		var since: int=-1
		for line in job.get("trace",[]):
			var minute: int=int(str(line).get_slice("m",0))
			var detail: String=str(line).get_slice("   ",1)
			if detail.contains(" for this batch.") and since>=0:
				var kind: int=model.TYPES.find(detail.get_slice(" for this batch.",0).get_slice(" reserved ",1))
				if kind<0: continue
				var key: String="%s>%d" % [before,kind]
				var minutes: int=minute-since
				quickest[key]=mini(quickest.get(key,minutes),minutes)
				if late and only in [-1,int(job.id)]: rows.append([key,kind,minutes])
				since=-1
			elif detail=="Released to production." or detail.contains(" began "):
				before=detail.get_slice(" began ",1)
				since=minute
	var waits: Dictionary={}
	for row in rows: waits[row[1]]=int(waits.get(row[1],0))+row[2]-quickest[row[0]]
	return waits

static func bar(count: int, of: int) -> String:
	var filled: int=roundi(20.0*count/maxi(1,of))
	# The UI font has no block glyphs.
	return "|".repeat(filled)+"·".repeat(20-filled)

## Plan and Ghost on one scale, only when both have run the same number of minutes.
static func comparison(model, ghost) -> String:
	if ghost==null: return L.t("No Ghost is saved, so there is nothing to compare.")
	if ghost.s.stations.is_empty(): return L.t("The Ghost has no machines, so it cannot make an order and there is nothing to compare yet.")
	if ghost.s.minute!=model.s.minute: return L.f("Ghost is at minute %d and the plan at minute %d, so they are not compared.",[ghost.s.minute,model.s.minute])
	var scale: int=maxi(totals(model).due,totals(ghost).due)
	return L.f("Plan   %s  %d on time",[bar(model.on_time(),scale),model.on_time()])+"\n"+L.f("Ghost  %s  %d on time",[bar(ghost.on_time(),scale),ghost.on_time()])

## PX-010: what one run closed with, kept outside the shift state so a replay still opens exactly as before.
static func attempt(model) -> Dictionary:
	var kept: Array=[]
	var missed: Array=[]
	var value: int=0
	for job in model.s.jobs:
		if not counted(model,job): continue
		if job.status=="Delivered" and job.finished<=job.due:
			kept.append(job.name)
			value+=int(job.price)
		elif job.status=="Delivered" or job.due<model.s.minute: missed.append(job.name)
	return {"shift":int(model.s.get("business",{}).get("shift",0)),"minute":int(model.s.minute),"on_time":model.on_time(),
		"late":missed.size(),"cash":int(model.s.cash),"on_time_value":value,"kept":kept.slice(0,4),"missed":missed.slice(0,4),"kept_count":kept.size()}

## #1215: what lateness cost, in the prices already on the orders. No fee is invented: modes without one say so.
static func lateness(model, ghost=null, previous: Dictionary={}) -> String:
	var late: int=0
	var lost: int=0
	for job in model.s.jobs:
		if not counted(model,job): continue
		if (job.finished>job.due if job.status=="Delivered" else job.due<model.s.minute):
			late+=1
			lost+=int(job.price)
	var now: int=int(attempt(model).on_time_value)
	var lines: Array[String]=[L.t("WHAT LATENESS COST")]
	if late==0: lines.append(L.f("No order missed its promise. %s of work reached customers on time.",L.money(now)))
	else: lines.append(L.f("%s of work missed its promise (orders late: %d). %s of work reached customers on time.",[L.money(lost),late,L.money(now)]))
	var other: Dictionary=previous
	var against: String="your previous attempt"
	if not other.has("on_time_value") and ghost!=null and ghost.s.minute==model.s.minute and not ghost.s.stations.is_empty():
		other=attempt(ghost)
		against="Ghost"
	if other.has("on_time_value"):
		var gap: int=now-int(other.on_time_value)
		if gap>0: lines.append(L.f("This plan got %s more work to customers on time than %s.",[L.money(gap),L.t(against)]))
		elif gap<0: lines.append(L.f("This plan got %s less work to customers on time than %s.",[L.money(-gap),L.t(against)]))
		else: lines.append(L.f("This plan got the same value of work to customers on time as %s.",L.t(against)))
	if model.s.has("business") and not model.is_workplace() and not model.is_sandbox() and not model.Chapters.enabled(model):
		if model.on_time()<model.delivery_target():
			var next_demand: String="leaving" if model.is_campaign() and model.missed_in_a_row()+1>=model.LEAVING_AFTER else "weak"
			# next_business_shift clamps trust at 0, so there may be no point left to lose.
			var template: String="You needed %d orders on time and kept %d. Closing the shift like this costs one point of customer trust, and next shift customers send %d orders instead of %d, with bid prices %d%% lower."
			if int(model.s.business.get("trust",0))<=0: template="You needed %d orders on time and kept %d. Customer trust is already 0/6, so it cannot fall further. Next shift customers send %d orders instead of %d, with bid prices %d%% lower."
			lines.append(L.f(template,
				[model.delivery_target(),model.on_time(),model.demand_orders(next_demand),int(model.DEMAND_LEVELS.steady.orders),-int(model.DEMAND_LEVELS[next_demand].bid_percent)]))
	elif late>0 and not model.is_campaign() and not model.s.jobs.any(func(job): return job.has("market")):
		lines.append(L.t("This exercise charges no late fee, so closing cash does not fall. Judge the plan by the work that arrived on time."))
	if late>0 and model.is_campaign(): lines.append(L.f("An order that arrives late pays %d%% of its price.",[model.MARKET_LATE_PERCENT]))
	return "\n".join(lines)

## At most four names are kept, so the rest of the count is said.
static func names(jobs: Array, count: int=0) -> String:
	if jobs.is_empty(): return L.t("none")
	var listed: String=", ".join(jobs.map(func(job): return L.job(str(job))))
	return listed if count<=jobs.size() else L.f("%s and %d more",[listed,count-jobs.size()])

static func promises(result: Dictionary) -> String:
	return L.f("Promises kept: %s. Missed: %s.",[names(result.kept,int(result.get("kept_count",0))),names(result.missed,int(result.late))])

## Which attempts count as the same shift: mode, case, business origin and shift number.
static func attempt_key(model) -> String:
	var business: Dictionary=model.s.get("business",{})
	return "%s|%s|%d|%d" % [model.mode(),str(model.s.get("workplace",{}).get("name",""))+"".join(model.s.get("changed_rule",{}).values().map(func(part): return "/"+str(part))),int(business.get("origin",0)),int(business.get("shift",0))]

## What this run gained and gave up against the previous attempt, or else against Ghost at the same minute.
static func trade_off(model, ghost, previous: Dictionary={}) -> String:
	var other: Dictionary=previous
	if other.is_empty() and ghost!=null and ghost.s.minute==model.s.minute and not ghost.s.stations.is_empty(): other=attempt(ghost)
	if other.is_empty(): return ""
	var now: Dictionary=attempt(model)
	# shortcut: the sign reading is English-only until the Spanish entry is added (reported in the PR).
	var line: String=L.f("Trade-off against %s: %+d on time, %+d missed, %s cash. A plus means this plan has more; for missed orders, more is worse.",[
		L.t("your previous attempt") if not previous.is_empty() else L.t("Ghost"),
		now.on_time-int(other.on_time),now.late-int(other.late),L.signed_money(now.cash-int(other.cash))])
	if previous.is_empty(): return line
	return L.f("PREVIOUS ATTEMPT (minute %d): %d on time, %d missed, %s cash.",[int(previous.minute),int(previous.on_time),int(previous.late),L.money(int(previous.cash))])+" "+promises(previous)+"\n"+line

## #1217: what the next shift will run short of, said while there is still time to buy it; "" when nothing is.
static func before_next_shift(model) -> String:
	var lines: Array=shortages(model).get("lines",[])
	if lines.is_empty(): return ""
	return "\n".join([L.t("BEFORE THE NEXT SHIFT")]+lines+[L.t("Order from Materials and purchasing before you continue.")])

## The same as {lines, kinds: materials still to order}; {} outside the evening of a campaign shift.
## Demand is read by opening the next shift on a copy, so it is the real order book, not an estimate.
static func shortages(model) -> Dictionary:
	if not model.shift_ended() or not model.is_campaign() or model.is_workplace() or not model.s.has("supply"): return {}
	var supply: Dictionary=model.s.supply
	var next=model.copy_model()
	next.next_business_shift()
	var need: Array=[0,0,0]
	for job in next.s.jobs:
		if model.OrderStatus.is_unreleased(job):
			var bill: Array=next.order_bill(job)
			for kind in need.size(): need[kind]+=int(bill[kind])
	var lines: Array[String]=[]
	var kinds: Array[int]=[]
	var none: Array[String]=[] # G-102: needed, and not one unit here or on its way
	var cost: int=0
	for kind in need.size():
		var coming: int=0
		for delivery in supply.incoming:
			if int(delivery.kind)==kind: coming+=int(delivery.units)
		var have: int=model.usable_stock(kind)
		if need[kind]>have+coming:
			kinds.append(kind)
			cost+=ceili(float(need[kind]-have-coming)/model.SUPPLY_LOT)*model.material_quote(kind,model.supplier_for(kind))
			if have+coming==0: none.append(L.t(model.MATERIALS[kind]))
			var line: String=L.f("%s: next shift's orders need %d. You have %d and %d on order.",[L.t(model.MATERIALS[kind]),need[kind],have,coming])
			if int(next.s.business.sector)>int(model.s.business.sector) and kind==int(next.s.business.sector): line+=" "+L.f("%s opens next shift, and its orders use them.",L.t(model.SECTORS[kind])) # G-067
			lines.append(line)
	if int(supply.get("spares",0))==0 and int(supply.get("spare_due",0))==0:
		cost+=model.SPARE_COST*mini(1,model.s.stations.filter(func(station): return station.get("broken",false) and int(station.get("service_left",0))==0).size())
		var said: Dictionary={} # G-099: one line for each sort of machine, however many there are
		for index in model.s.stations.size():
			var station: Dictionary=model.s.stations[index]
			var wear: int=int(next.s.stations[index].get("wear",0)) if index<next.s.stations.size() else 0 # tonight's service is done by then
			var usual: int=int(station.get("worked",0))/maxi(1,int(model.s.business.shift))
			# A repair underway has used the spare, and a service resets wear.
			if int(station.get("service_left",0))>0: continue
			var name: String=L.dynamic(model.station_name(station))
			if station.get("broken",false):
				var same: int=model.s.stations.filter(func(other): return other.get("broken",false) and int(other.get("service_left",0))==0 and model.station_name(other)==model.station_name(station)).size()
				if same==1: lines.append(L.f("%s has broken down and you have no spare part. It stays stopped until you order one and repair it.",name))
				elif not said.has(name): lines.append(L.f("%d × %s have broken down and you have no spare part. Each stays stopped until you order a part and repair it.",[same,name]))
				said[name]=true
			elif maxi(wear*2,wear+usual)>=model.FAILURE_WEAR and not model.s.has(model.Maintenance.KEY):
				lines.append(L.f("%s has run %d of the %d minutes after which it can break down, and you have no spare part.",[name,wear,model.FAILURE_WEAR]))
	elif int(supply.get("spare_due",0))==0:
		# One part repairs one machine; the next one that is down needs its own.
		var down: Array=model.s.stations.filter(func(station): return station.get("broken",false) and int(station.get("service_left",0))==0)
		if down.size()>int(supply.spares): lines.append(L.f("%d machines have broken down and you have %d of the spare parts they need.",[down.size(),int(supply.spares)]))
	var dead: int=model.s.stations.filter(func(station): return station.get("broken",false) and int(station.get("service_left",0))==0).size()
	if dead>0 and not lines.is_empty(): lines.append( # with a spare on the shelf there is nothing to order
		L.f("One broken machine stands on the floor. It costs %s a shift in floor space until you repair it or have it taken away for %s.",[L.money(model.DEAD_FLOOR_COST),L.money(model.REMOVAL_COST)]) if dead==1
		else L.f("%d broken machines stand on the floor. Each costs %s a shift in floor space until you repair it or have it taken away for %s.",[dead,L.money(model.DEAD_FLOOR_COST),L.money(model.REMOVAL_COST)]))
	# G-099: a machine that only waits for somebody to press Repair needs no purchase, but it is not what the shift needs either.
	var waiting: Array=model.s.stations.filter(func(station): return station.get("broken",false) and int(station.get("service_left",0))==0).map(func(station): return L.dynamic(model.station_name(station)))
	var ready: String="" if waiting.is_empty() or int(supply.get("spares",0))==0 else L.f("Still broken: %s. You have %d spare part(s): press Repair when the shift opens.",[", ".join(waiting.slice(0,3))+(" …" if waiting.size()>3 else ""),int(supply.spares)])
	return {"lines":lines,"kinds":kinds,"none":none,"cost":cost,"ready":ready}

## The late customer order (delivered late or open past due) that waited longest; {} when none is late.
static func worst_late(model) -> Dictionary:
	var worst: Dictionary={}
	for job in late_orders(model):
		if worst.is_empty() or job.wait>worst.wait: worst=job
	return worst

static func late_orders(model) -> Array:
	return model.s.jobs.filter(func(job): return counted(model,job) and (job.finished>job.due if job.status=="Delivered" else job.due<model.s.minute))

## The late orders that cannot start for want of material, when they are most of the late ones; else none. They have no waiting
## time on record, so a few delivered orders would otherwise name the cause for all of them.
static func without_material(model) -> Array:
	var late: Array=late_orders(model)
	var starved: Array=late.filter(func(job): return job.status!="Delivered" and holdup(model,job)=="material")
	return starved if starved.size()*2>late.size() else []

## The order that has just arrived late and the step it lost most time before; "" when none has.
static func arrived_late(model) -> String:
	var last: Dictionary={}
	for job in late_orders(model):
		if job.status=="Delivered" and (last.is_empty() or job.finished>last.finished): last=job
	if last.is_empty(): return ""
	var line: String=L.f("Order %02d arrived %s late.",[int(last.id)+1,L.duration(int(last.finished-last.due))])
	var step: int=int(story(model,[last]).get("step",longest_wait(late_waits(model,int(last.id)))))
	return line if step<0 else line+" "+L.f("It lost most time before %s.",[L.t(model.TYPES[step])])

## #431: the missed promise traced to what its record holds, then two responses with what each keeps.
## Neither is presented as the only answer; the original due minute is never rewritten.
static func recovery(model, can_replay: bool, opening: Dictionary={}) -> String:
	var job: Dictionary=worst_late(model)
	if job.is_empty(): return ""
	var lines: Array[String]=[L.t("A MISSED PROMISE AND TWO WAYS ON")]
	if job.status=="Delivered": lines.append(L.f("%s was due at minute %d and was delivered at minute %d.",[L.job(job.name),int(job.due),int(job.finished)]))
	else: lines.append(L.f("%s was due at minute %d and is still open at minute %d.",[L.job(job.name),int(job.due),int(model.s.minute)]))
	lines.append(L.f("Recorded wait: %s in queues or blocked.",L.duration(int(job.wait))))
	var record: Array=job.get("trace",[])
	if record.is_empty(): lines.append(L.t("No step-by-step record was kept for this order."))
	else:
		lines.append(L.t("Order record:"))
		for line in record.slice(-4): lines.append("  "+L.dynamic(str(line)))
	if job.status!="Delivered": lines.append(L.f("Waiting now: %s",L.dynamic(model.reason(job))))
	lines.append(L.t("Continue with this plan: the floor, cash and order book stay as they are. The order keeps its original due minute on record."))
	var result: Dictionary=attempt(model)
	lines.append(L.f("On record for this option: %d on time, %d missed, %s cash at minute %d.",[int(result.on_time),int(result.late),L.money(int(result.cash)),int(result.minute)]))
	if can_replay:
		lines.append(L.t("Try another plan: Replay this shift starts again from the shift's opening state. Layout, people, cash and orders go back to that state; this attempt's result is kept as your previous attempt."))
		lines.append(L.f("On record for this option: %s waited %s. A replay is where you can change what it waited for.",[L.job(job.name),L.duration(int(job.wait))]))
		# Without a snapshot, restart() starts the scenario again; Friday Rush opens at minute 24.
		var from: int=int(opening.get("minute",24 if model.s.get("friday",false) else 0))
		if opening.is_empty(): lines.append(L.f("RETRY POINT: the start of this scenario, minute %d.",from))
		else: lines.append(L.f("RETRY POINT: the opening of this shift, minute %d, with %s cash.",[int(opening.minute),L.money(int(opening.cash))]))
		lines.append(L.f("Kept: this attempt's result (%d on time, %d missed) as your previous attempt, its entry in your learner record, and your saves in slots 1 to 3. The autosave is replaced as you play the replay.",[int(result.on_time),int(result.late)]))
		lines.append(L.f("Lost: everything after minute %d, including layout and staffing changes, purchases, deliveries, cash earned or spent, and this attempt's order records. Save first if you want to come back to them.",from))
	else: lines.append(L.t("Try another plan: this save has no shift opening snapshot, so it cannot be replayed from here. Load an earlier save or plan the change for the next shift."))
	lines.append(L.t("These are two reasonable options, not the only ones."))
	return "\n".join(lines)

## What holds this open order now: "missing" machine, "breakdown", "wip", "people", "capacity", "buffer" or "material"; "" for anything else.
static func holdup(model, order: Dictionary) -> String:
	# More of what is there cannot help an order whose machine is not there at all.
	if not missing_stations(model,[order]).is_empty(): return "missing"
	if not stopped(model,order).is_empty(): return "breakdown"
	var reason: String=model.reason(order)
	if reason.contains("WIP slot"): return "wip"
	if reason.contains("qualified, available person"): return "people"
	if reason.contains("capacity"): return "capacity"
	if reason.contains("buffer"): return "buffer"
	return "material" if reason.begins_with("Waiting for ") and model.s.has("supply") and not model.material_shortage(order).is_empty() else ""

## The breakdown on this order's route, "" when there is none. A stopped machine later on the route outranks whatever the order
## is queueing for now (#1212), unless it still lacks its material.
static func stopped(model, order: Dictionary) -> String:
	if model.ClaimWalk.hides(model,order): return ""
	if order.status=="Backlog" and model.s.has("supply") and not model.material_shortage(order).is_empty(): return ""
	for kind in model.remaining_operations(order):
		var breakdown: String=model.breakdown_reason(int(kind))
		if not breakdown.is_empty(): return breakdown
	return ""

## One experiment for the order that has waited longest among the late ones, only when the cause is known now.
static func suggestion(model) -> String:
	var worst: Dictionary=worst_late(model)
	if worst.is_empty(): return L.t("No order is late, so there is no delay to experiment on.")
	var lead: String=L.f("Biggest delay: %s, %s waiting.",[L.job(worst.name),L.duration(int(worst.wait))])
	var known: String=told(model)
	if worst.status=="Delivered": return lead+" "+known if not known.is_empty() else lead+" "+L.t("It has been delivered and the cause of its wait was not recorded, so no experiment is suggested.")
	if not known.is_empty() and holdup(model,worst) not in ["missing","breakdown"]: return lead+" "+known
	var reason: String=model.reason(worst)
	var stage: String=L.t(model.TYPES[worst.stage]) if worst.stage<model.TYPES.size() else ""
	var advice: String=""
	match holdup(model,worst):
		"missing": return lead+" "+L.f("The floor has no machine for: %s.",[", ".join(missing_stations(model,[worst]))])+"\n"+L.f("Try next: %s",L.t("Go on to the next shift and place the missing machines in Build." if model.shift_ended() and model.is_campaign() and model.campaign_cash_blocker()!="closed" else "Place the missing machines in Build, then run the shift."))
		"breakdown": return lead+" "+L.dynamic(stopped(model,worst))+"\n"+L.f("Try next: %s",L.t("Keep a spare part in stock and repair the machine as soon as it fails. More capacity will not help while it is down."))
		"wip": advice=L.t("Save a Ghost, raise the work-in-progress limit and compare.")
		"people": advice=L.f("Save a Ghost, give %s another qualified person and compare.",stage)
		"capacity": advice=L.f("Save a Ghost, shorten the walk to %s or add a machine there, and compare.",stage)
		"buffer": advice=L.t("Save a Ghost, give the full buffer more space and compare.")
		"material": advice=L.t("Save a Ghost, buy the missing material earlier and compare.")
	if advice.is_empty(): return lead+" "+L.dynamic(reason)+" "+L.t("No experiment is suggested for this cause.")
	return lead+" "+L.dynamic(reason)+"\n"+L.f("Try next: %s",advice)

## Every report figure with its value, how it is worked out, its units, its period and where it comes from.
static func arithmetic(model, ghost) -> String:
	return "\n\n".join(figures(model,ghost).values())

## The same rows keyed by figure name, so one can be asked about (#71).
static func figures(model, ghost) -> Dictionary:
	var t: Dictionary=totals(model)
	var flow: Dictionary=model.FlowMetrics.capture(model)
	var period: String=L.f("this shift, minute %d to %d",[flow.start,flow.minute])
	var all: String=L.f("the whole session up to minute %d",model.s.minute)
	# Completed and late deliveries are reset at every business shift.
	var counted_over: String=period if model.s.has("business") else all
	var now: String=L.f("minute %d only",model.s.minute)
	var rows: Dictionary={}
	var add=func(name: String, sum: String, units: String, when: String, source: String):
		rows[name]=(L.t(name)+"\n  "+sum+"\n  "+L.f("Units: %s · Period: %s · From: %s",[L.t(units),when,L.t(source)]))
	add.call("On time",L.f("%d on time = %d delivered − %d late. %d due = %d delivered + %d open past due.",[t.on_time,model.s.completed,t.late,t.due,model.s.completed,t.overdue]),"orders",counted_over,"order book")
	add.call("Cash",L.f("%s now: every payment in minus every payment out.",L.money(int(model.s.cash))),"dollars",now,"cash ledger")
	add.call("Tiles walked",L.f("%d = one for each tile each person stepped onto.",model.s.travel),"tiles",all,"people's walking")
	add.call("Floor now",L.f("%d in production, %d queued, %d blocked, %d awaiting dispatch, %d in transit: one count per order in that state.",[flow.current.wip,flow.current.queued,flow.current.blocked,flow.current.dispatch,flow.current.in_transit]),"orders",now,"order states")
	add.call("Deliveries",L.f("%d = %d released this shift + %d carried in + %d with no release time.",[flow.deliveries,flow.released_this_shift,flow.released_before_shift,flow.release_unknown]),"orders",period,"order delivery times")
	if flow.deliveries_per_hour!=null: add.call("Throughput",L.f("%.2f = %d deliveries × 60 ÷ %d minutes.",[flow.deliveries_per_hour,flow.deliveries,flow.elapsed]),"deliveries per simulated hour",period,"order delivery times")
	if flow.lead_count>0: add.call("Release to delivery",L.f("%.1f = total minutes from release to delivery ÷ %d deliveries with a release time.",[flow.release_to_delivery_mean,flow.lead_count]),"minutes",period,"order release and delivery times")
	if flow.queue_wait_mean!=null: add.call("Wait per delivered order",L.f("%.1f = waiting and blocked minutes of delivered orders ÷ %d deliveries.",[flow.queue_wait_mean,flow.deliveries]),"minutes",L.t("each order's whole life"),"order wait counters")
	if flow.open_customer_work>0: add.call("Open commitments",L.f("%d orders not delivered; %d released; oldest %d minutes = now minus its release; %d waiting minutes added up.",[flow.open_customer_work,flow.released_open_customer_work,flow.oldest_open_minutes,flow.open_customer_wait_minutes]),"orders and minutes",now,"order book")
	if flow.sample_count>0: add.call("End-of-minute averages",L.f("%.1f in production, %.1f queued, %.1f blocked = the sum of each minute's count ÷ %d sampled minutes.",[flow.average_wip,flow.average_queue,flow.average_blocked,flow.sample_count]),"orders",L.f("minute %d to %d",[flow.sample_from,flow.sample_to]),"one sample at the end of each minute")
	var quality: Dictionary=model.quality_metrics()
	if quality.first_checks>0: add.call("First-pass quality",L.f("%d of %d = passes at first inspection ÷ first inspections. %d rework minutes added up.",[quality.first_passes,quality.first_checks,quality.rework_minutes]),"orders and minutes",all,"inspection results")
	if model.s.has("business"): add.call("Batches sent to rework",L.f("%d = one for each batch that failed inspection.",model.s.business.defects),"batches",L.t("this business"),"inspection results")
	if model.s.has("shipping"): add.call("Outbound staging",L.f("%d of %d slots = loads staged now ÷ slots.",[model.Shipping.staging_used(model),model.s.shipping.staging_slots]),"slots",now,"shipping records")
	if model.s.has("finance"):
		var ledger: Dictionary=model.shift_finances()
		add.call("Receivable",L.f("%s = invoiced but not yet paid.",L.money(int(model.s.finance.receivables))),"dollars",now,"invoices")
		if not ledger.is_empty(): add.call("Operating result",L.f("%s = %s invoiced − %s materials − %s wages − %s upkeep − %s carrying. Cash movement %s = cash now − cash at shift start.",[L.signed_money(int(ledger.operating_result)),L.money(int(ledger.invoiced)),L.money(int(ledger.materials)),L.money(int(ledger.labor)),L.money(int(ledger.upkeep)),L.money(int(ledger.carrying)),L.signed_money(int(ledger.cash_change))]),"dollars",period,"cash ledger")
	if model.s.has("supply"): add.call("Purchasing",L.f("%s = the price of every purchase added up. Stock counts the units on hand now.",L.money(int(model.s.supply.spend))),"dollars and units",all,"purchase records")
	if not model.s.get("business",{}).get("customer_delivery",{}).is_empty(): add.call("Customer delivery history",L.t("For each customer: orders delivered by their due time ÷ orders delivered."),"orders",L.t("this business"),"delivery records")
	if model.s.has("supply") and model.s.supply.has("receiving"):
		var receiving: Dictionary=model.s.supply.receiving
		var outside: int=model.s.supply.incoming.filter(func(delivery): return delivery.arrival<=model.s.minute).size()
		add.call("Receiving",L.f("%d checked in = receipts recorded. %d at dock = the delivery in the dock now. %d waiting outside = arrived deliveries not yet docked.",[receiving.receipts.size(),int(not receiving.dock.is_empty()),outside]),"deliveries",now,"receiving records")
	var history: Array=model.s.get("business",{}).get("history",[])
	if not history.is_empty():
		var last: Dictionary=history[0]
		add.call("Previous shift",L.f("%d on time, %d shipped, %s cash: copied when shift %d closed.",[last.on_time,last.shipped,L.money(int(last.cash)),last.shift]),"orders and dollars",L.t("the close of the previous shift"),"shift history")
	var adoption: Dictionary=model.s.get("plan_adoption",{})
	if adoption.has("observed_on_time"):
		add.call("Adopted plan follow-up",L.f("On time %d seen against %d forecast; cash %s seen against %s forecast. Seen is read at the review minute; forecast is the trial's result.",[adoption.observed_on_time,adoption.expected_on_time,L.money(int(adoption.observed_cash)),L.money(int(adoption.expected_cash))]),"orders and dollars",L.f("minute %d to %d",[adoption.minute,adoption.review_at]),"the trial and the live floor")
	if model.s.get("friday",false):
		add.call("Rush",L.f("On time means finished by minute %d. %d sent to rework = one for each failed check. %s spent on changes = the cost of each intervention added up.",[int(model.s.jobs[model.RUSH_ORDER].due),model.s.rework,L.money(int(model.s.interventions))]),"minutes, batches and dollars",all,"rush order and interventions")
	if model.is_campaign():
		add.call("Customer promise",L.f("%d of %d = orders delivered on time ÷ the on-time deliveries this difficulty asks for. Each closed shift line repeats that shift's on-time count and closing cash.",[model.on_time(),model.delivery_target()]),"orders",counted_over,"order book and shift history")
	if String(model.s.get("workplace",{}).get("name",""))=="The Rush Order" and model.s.jobs.size()>4:
		add.call("Rush promises",L.f("Control module is due at minute %d and the guard batch at minute %d. A promise is kept when the order finishes by its due minute.",[int(model.s.jobs[0].due),int(model.s.jobs[4].due)]),"minutes",all,"order book")
	if ghost!=null: add.call("Against Ghost",L.f("On time %d − %d; tiles walked %d − %d; cash %s − %s. Plan minus Ghost.",[model.on_time(),ghost.on_time(),model.s.travel,ghost.s.travel,L.money(int(model.s.cash)),L.money(int(ghost.s.cash))]),"orders, tiles and dollars",L.f("plan at minute %d, Ghost at minute %d",[model.s.minute,ghost.s.minute]),"the Ghost")
	return rows

## What holds up open orders now, the cause with the most promises first (G-038): [{"kind","step","jobs"}]. Ordinary queues are not here.
static func held_up(model) -> Array:
	var found: Dictionary={}
	var blocked: Dictionary={} # step -> cause, worked out once
	for job in model.s.jobs:
		if job.has("component_for") or not job.status in ["Backlog","Waiting","Assigned"] or model.ClaimWalk.hides(model,job): continue
		var causes: Array=[]
		if job.status=="Backlog" and model.s.has("supply") and not model.material_shortage(job).is_empty(): causes.append([-1,"material"])
		for step in model.remaining_operations(job):
			if not blocked.has(step): blocked[step]=blockage(model,int(step))
			if blocked[step]!="": causes.append([int(step),blocked[step]])
		for cause in causes: found.get_or_add(cause,{"kind":cause[1],"step":cause[0],"jobs":[]}).jobs.append(job)
	var rows: Array=found.values()
	for row in rows: row.jobs.sort_custom(func(a,b): return a.due<b.due if a.due!=b.due else a.id<b.id)
	rows.sort_custom(func(a,b): return a.jobs.size()>b.jobs.size() if a.jobs.size()!=b.jobs.size() else a.jobs[0].due<b.jobs[0].due)
	return rows

static func blockage(model, step: int) -> String:
	var cause: String=WaitCauses.cause(model,step)
	if cause in ["missing","broken","stopped","away"]: return cause
	var machines: Array=range(model.s.stations.size()).filter(func(index): return int(model.s.stations[index].kind)==step)
	var from: Vector2i=model.receiving_cell()
	return "route" if machines.all(func(index): return from!=model.service_cell(index) and model.operational_path(from,model.service_cell(index)).is_empty()) else ""

static func held_line(model, row: Dictionary) -> String:
	var step: String="" if row.step<0 else L.t(model.TYPES[row.step])
	var why: String=""
	match row.kind:
		"material": why=L.dynamic(model.reason(row.jobs[0]))
		"missing": why=L.f("The floor has no machine for: %s.",[step])
		"broken": why=L.dynamic(model.breakdown_reason(row.step))
		"away": why=L.f("Nobody who can run %s is here now.",[step])
		"route": why=L.f("Nobody can walk from Receiving to %s: something blocks the way.",[step])
		"stopped": why=L.dynamic(model.outage_text(model.s.stations.filter(func(station): return int(station.kind)==row.step and model.station_outage_active(station))[0]))
	return why+" "+L.f("Open orders held up by this: %d of %d. The first one due is %s.",[row.jobs.size(),model.open_orders(),L.job(row.jobs[0].name)])

## Two sentences about the floor now: where most work waits, and the recorded reason the first of it waits.
## A long queue is reported as a queue; it is not called the bottleneck.
static func happening(model) -> Dictionary:
	var orders: int=model.s.jobs.reduce(func(count,job): return count+int(not job.has("component_for")),0)
	# A finished shift answers how it went, not what is waiting.
	if model.shift_ended() or (orders>0 and model.open_orders()==0 and not model.s.get("casual_factory",false)):
		var result: Dictionary=totals(model)
		var late: Dictionary=worst_late(model)
		var next: String=""
		if not late.is_empty(): next=" "+L.f("Look into this late order first: %s.",L.job(late.name))
		elif int(result.due)>0 and int(result.on_time)==int(result.due): next=" "+L.t("Every promise was kept. The shift report shows what to improve next.")
		return {"text":L.f("The shift is over. %d of %d orders were delivered on time.",[model.on_time(),result.due])+next,"station":-1,"job":int(late.get("id",-1)),"over":true}
	var held: Array=held_up(model)
	if not held.is_empty():
		var worst: Dictionary=held[0]
		return {"text":(L.t("The clock has not started.")+" " if int(model.s.minute)==0 else "")+"\n".join(held.slice(0,3).map(func(row): return held_line(model,row))),
			"station":model.s.stations.find_custom(func(station): return int(station.kind)==worst.step),"job":int(worst.jobs[0].id)}
	var queues: Dictionary={}
	var waiting: Array=model.s.jobs.filter(func(job): return job.status in ["Waiting","Blocked output"])
	if waiting.is_empty(): waiting=model.s.jobs.filter(func(job): return job.status=="Backlog" and not job.has("component_for"))
	waiting.sort_custom(func(a,b): return a.due<b.due if a.due!=b.due else a.id<b.id)
	for job in waiting: queues.get_or_add(int(job.stage),[]).append(job)
	if queues.is_empty():
		var wip: int=model.FlowMetrics.floor_counts(model).wip
		return {"text":L.f("Nothing is waiting in a queue. Orders in production: %d.",wip),"station":-1,"job":-1}
	var stage: int=-1
	for kind in queues:
		if stage<0 or queues[kind].size()>queues[stage].size(): stage=kind
	var first: Dictionary=queues[stage][0]
	var station: int=-1
	for index in model.s.stations.size():
		if int(model.s.stations[index].kind)==stage:
			station=index
			break
	var where: String=L.t(model.TYPES[stage]) if stage<model.TYPES.size() else L.t("the next step")
	var text: String=L.f("Most waiting orders need %s next: %d of %d.",[where,queues[stage].size(),waiting.size()])
	if int(model.s.minute)==0: text=L.t("The clock has not started.")+" "+text
	elif not model.s.jobs.any(func(job): return job.status in ["Assigned","Automated transfer"]): text=L.t("Nothing is being worked on.")+" "+text
	return {"text":text+" "+L.f("First in line is %s: %s",[L.job(first.name),L.dynamic(model.reason(first))]),"station":station,"job":int(first.id)}
