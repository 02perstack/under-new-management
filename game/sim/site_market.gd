extends RefCounted
## #293 #294 (owner path; #121 shares this site model): a site market, relocation to a larger site, and a second
## (or third) site that runs beside the first.
##
## s.sites = {current, seq, list [{id, name, width, height, tenure, rent, deposit, price, opened}],
##            parked {site id: {floor: {key: value}}}, move {offer, start, finish, ...}?}
## The live floor is always the current site. Another owned site is parked: its layout, crew, stock and floor systems
## (FLOOR_KEYS) are set aside whole and swapped in by switch(), so each site keeps its own. Cash, the ledger, the order
## book and the business record are shared. Every order carries an optional `site`, stamped on release; a floor only
## works its own orders. #371: a parked site runs on the shared clock (run_parked): each minute its floor is swapped in,
## takes the same floor steps as the one in view, and is set aside again. An unrouted order waits for the site in view.
##
## `apart` is missing in saves from before every FLOOR_KEY was one: site_split.gd brings them up to date. A key that moves into FLOOR_KEYS
## after a release needs the same, with a mark of its own.
##
## Money moves through Ledger.move with unique refs (kind "site", ref "<what>:<site>:<minute>"): deposits, prices and
## fit-out are capitalised to `equipment`; moving costs, agent fees and rent are expenses. Returned deposits and sale
## proceeds credit `equipment` back. A relocation closes the floor for its minutes (no order released, nobody assigned)
## and swaps the building at the finish: kept machines, crew, stock, placed items and rooms keep their tiles (the new
## site is at least as wide and as tall); machines the owner chose to sell are dismantled (the usual resale credit) when
## the move starts. A building with walls, zones or terrain of its own cannot move yet: the quote says so.

const Ledger=preload("res://game/sim/ledger.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Units=preload("res://game/sim/units.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")
const Outage=preload("res://game/sim/utility_interruption.gd")
const Equipment=preload("res://game/sim/equipment_profiles.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const RoomWorks=preload("res://game/sim/room_works.gd")
const Practice=preload("res://game/sim/supervised_practice.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const L=preload("res://game/ui/localization.gd")

const KEY="sites"
const HOME="hq"
const MAX_SITES=4
const FULL_PERCENT=70
const RENT_MINUTES=220
const FIT_OUT_PER_TILE=25
const MOVE_BASE=500
const MOVE_ITEM=100
const MOVE_MACHINE_MIN=150
const MOVE_MACHINE_PERCENT=5
const MOVE_BASE_MINUTES=60
const MOVE_MACHINE_MINUTES=15
const OWNED_RESALE_PERCENT=90
const BUILDING_KEYS=["mask","terrain","zones","structure"]
const BLOCKING_EFFECTS=["dock","wall","leveller"]
## Raw material stock and its lots are held centrally for the whole business (one receiving, shared lots), so every site
## draws on the same stock; a racked warehouse is per site and is refused for now (shared_stock_blocker).
## Per-site state set aside whole while a site is parked. Limit: a floor system not listed here stays shared and
## is not checked by switch(); add its key here (and to the test) when a system binds to stations or workers.
const FLOOR_KEYS=["stations","workers","site","site_items","site_item_next","site_base","links","shipping",
	"equipment","five_s","hazards","maintenance","continuity","public_crisis","neighbours","quality_gates","poka_yoke","outbound","utility_interruption",
	"safety_incidents","safety_reports","safety_authority","safety_ergonomics","safety_psychosocial","room_works","packaging","item_store_cell","crew_plan","roles",
	"floor_walks","safety_walk","claim_walk","energy_walk","safety_drills","emergency_rehearsal","kaizen_event","inherited","crew_rapport",
	"huddle","handover","leadership","delegation","process_audit","weekly_review","passed_on","standards","floor_visits","messages","slow_change","crew_standards","preparation","week_promises","manual_work","capital","fleet","footfall"]
const NAMED_HERE="A record on this floor names its crew or machines, so the game could not be saved from the other site. Finish the night run or the open record, then switch."
## Business fields that are crew numbers on one floor; they travel with it as its "roles".
const ROLES=["lead","purchasing_backup"]
const MARKET=[
	{"id":"canal","name":"Unit 4, Canal Road","width":16,"height":12,"tenure":"lease","deposit":4000,"price":0,"rent":450},
	{"id":"mill","name":"Mill Lane Hall","width":20,"height":14,"tenure":"lease","deposit":8000,"price":0,"rent":900},
	{"id":"dock","name":"Dockside Warehouse","width":24,"height":16,"tenure":"own","deposit":0,"price":60000,"rent":150}]


static func data(state: Dictionary) -> Dictionary:
	var section=state.get(KEY,{})
	return section if section is Dictionary else {}


static func ensure(model) -> Dictionary:
	if not model.s.has(KEY):
		if not model.s.has("site"): model.s.site={"width":model.site_width(),"height":model.site_height(),"receiving":[0,5]}
		model.s[KEY]={"current":HOME,"seq":0,"apart":true,"parked":{},"list":[{"id":HOME,"name":"Main site","width":model.site_width(),"height":model.site_height(),
			"tenure":"owned","rent":0,"deposit":0,"price":0,"opened":0}]}
	return model.s[KEY]


static func current(state: Dictionary) -> String:
	return str(data(state).get("current",HOME))


static func record(state: Dictionary, id: String) -> Dictionary:
	for entry in data(state).get("list",[]):
		if entry is Dictionary and str(entry.get("id",""))==id: return entry
	return {}


static func site_ids(state: Dictionary) -> Array:
	var ids: Array=[HOME]
	for entry in data(state).get("list",[]): ids.append(str(entry.get("id","")))
	return ids


static func count(state: Dictionary) -> int:
	return data(state).get("list",[]).size() if state.has(KEY) else 1


static func moving(state: Dictionary) -> bool:
	return data(state).has("move")


## True when `job` belongs to the floor in view: it names this site, or none (never true for a parked floor mid-step).
static func takes(state: Dictionary, job: Dictionary) -> bool:
	return str(job.site)==current(state) if job.has("site") else not data(state).has("away")


## The floor record that holds `job`: the live state, or its parked site's floor.
static func floor_of(state: Dictionary, job: Dictionary) -> Dictionary:
	var parked: Dictionary=data(state).get("parked",{})
	var id: String=str(job.get("site",""))
	return parked[id].get("floor",{}) if parked.get(id) is Dictionary else state


## Orders already on the floor in view belong to it from now on.
static func stamp(model) -> void:
	for job in model.s.jobs:
		if not job.has("site") and not OrderStatus.is_unreleased(job): job.site=current(model.s)


## Sets the floor in view aside and brings in parked site `id`.
static func swap(model, id: String) -> void:
	var section: Dictionary=model.s[KEY]
	var leaving: String=str(section.current)
	var set_aside: Dictionary={}
	var business: Dictionary=model.s.get("business",{})
	var roles: Dictionary={}
	for role in ROLES:
		if business.has(role): roles[role]=business[role]
	if not roles.is_empty(): model.s.roles=roles
	for key in FLOOR_KEYS:
		if model.s.has(key): set_aside[key]=model.s[key]
		model.s.erase(key)
	var incoming: Dictionary=section.parked[id].floor
	for key in incoming: model.s[key]=incoming[key]
	for role in ROLES:
		if business.has(role): business[role]=int(model.s.get("roles",{}).get(role,-1))
	model.s.erase("roles")
	section.parked.erase(id)
	section.parked[leaving]={"floor":set_aside}
	section.current=id


static func out_of_view(state: Dictionary) -> bool: return data(state).has("away")


## Runs `step` for the crew in view and then for the crew of every other site, each with its own floor in place.
static func each_crew(model, step: Callable) -> void:
	step.call(model)
	var section: Dictionary=data(model.s)
	var home: String=current(model.s)
	for id in section.get("parked",{}).keys():
		swap(model,id)
		section.away=true
		step.call(model)
		section.erase("away")
		swap(model,home)


## #371: one minute on every parked floor, in the order the viewed floor takes its own (Simulation.tick).
## Limit: orders, dispatch bay and cash are shared; scripted cases, delegation and routed work orders stay with the floor in view.
static func run_parked(model) -> void:
	var section: Dictionary=model.s[KEY]
	var home: String=str(section.current)
	for id in section.parked.keys():
		swap(model,id)
		section.away=true
		if model.s.has(Safety.REPORTS): Safety.advance_reports(model)
		if model.s.has(Maintenance.CONTINUITY): Maintenance.advance_continuity(model)
		if model.s.has(Outage.KEY): Outage.advance(model)
		if model.s.has("safety_incidents"): model.advance_incidents()
		for index in model.s.stations.size(): model.advance_station_service(index)
		if model.s.has(model.CapitalPlan.KEY): model.CapitalPlan.advance(model)
		if model.s.has(Maintenance.KEY): Maintenance.advance(model)
		model.pay_crew()
		Wellbeing.advance(model)
		if model.s.has("finance"): model.advance_logistics()
		model.unload_blocked_batches()
		Vehicles.advance(model)
		Practice.advance(model)
		var rules: Dictionary=model.advance_crew()
		model.release_work()
		model.assign_work(rules.restrictions,rules.room_tiles,rules.routes)
		if model.s.has(Equipment.KEY): Equipment.advance(model)
		if model.s.has(RoomWorks.KEY): RoomWorks.advance(model)
		if model.s.has(model.ShiftPreparation.KEY): model.ShiftPreparation.advance(model)
		model.HarmCheck.advance(model) # the record is one for the whole business, so the result names everybody
		model.CrewStandards.advance(model)
		if model.s.has(model.WeekPromises.KEY): model.WeekPromises.advance(model)
		if model.shift_ended(): # nothing new begins out of view, but what is open falls due as it does in view
			model.SpokeUp.advance(model)
			model.DifficultConversation.advance(model)
		section.erase("away")
		swap(model,home)


static func offer(id: String) -> Dictionary:
	for entry in MARKET:
		if entry.id==id: return entry
	return {}


static func tiles(entry: Dictionary) -> int:
	return int(entry.width)*int(entry.height)


## The outlay to take a market site: deposit or price, plus the fit-out of its floor.
static func outlay(entry: Dictionary) -> int:
	return int(entry.deposit)+int(entry.price)+FIT_OUT_PER_TILE*tiles(entry)


static func offers(state: Dictionary) -> Array:
	return MARKET.filter(func(entry): return record(state,str(entry.id)).is_empty())


## Floor tiles under machines and placed items, as a percentage of the site (rooms and floor markings do not count).
static func used_tiles(model) -> int:
	var taken: Dictionary={}
	for station in model.s.stations:
		for cell in model.station_cells(station): taken[cell]=true
	for item in Placement.items(model.s):
		if Placement.layer(str(item.id)) in ["zone","floor","overhead"]: continue
		for cell in Placement.item_cells(item): taken[cell]=true
	return taken.size()


static func used_percent(model) -> int:
	return int(100*used_tiles(model)/maxi(1,model.site_width()*model.site_height()))


static func nearly_full(model) -> bool:
	return used_percent(model)>=FULL_PERCENT


static func warning(model) -> String:
	if not nearly_full(model): return ""
	return L.f("The site is %d%% full. Relocate to a larger site or open a second one.",[used_percent(model)])


## Station numbers that can be sold before a move: reasons a machine cannot be dismantled right now.
static func sell_blocker(model, index: int) -> String:
	if index<0 or index>=model.s.stations.size(): return L.t("Select a station first.")
	var station: Dictionary=model.s.stations[index]
	if not model.s.get("safety_incidents",[]).is_empty() or station.has("planned_service") or station.busy>=0 or station.has("blocked_job") \
			or model.station_output_count(index)>0 or station.get("service_left",0)>0 or station.get("fixture_ready",0)>model.s.minute:
		return L.f("%s is still busy or under service.",[L.dynamic(model.station_name(station))])
	for entry in model.routed_tasks():
		if model.routed_station_index(str(entry.machine))==index: return L.f("%s is still busy or under service.",[L.dynamic(model.station_name(station))])
	return ""


static func post(model, amount: float, debit: String, credit: String, what: String, id: String) -> void:
	if absf(amount)<0.005: return
	if model.s.has("finance"): model.s.finance.expenses+=amount
	var ref: String="%s:%s:%d" % [what,id,int(model.s.minute)]
	Ledger.move(model,amount,debit,credit,"site",ref)


static func move_cost(model, kept: Array) -> int:
	var cost: int=MOVE_BASE+MOVE_ITEM*Placement.items(model.s).size()
	for index in kept: cost+=maxi(MOVE_MACHINE_MIN,int(model.station_invested(model.s.stations[index]))*MOVE_MACHINE_PERCENT/100)
	return cost


## Quote to relocate to market site `offer_id` selling the stations in `sell` (the rest move).
## {ok, error, blockers, outlay, moving, credit, minutes, rent, refund, keep, sell, summary}
static func quote(model, offer_id: String, sell: Array=[]) -> Dictionary:
	var result: Dictionary={"ok":false,"error":"","blockers":[],"outlay":0,"moving":0,"credit":0,"minutes":0,"rent":0,"refund":0,"keep":[],"sell":[],"summary":""}
	var entry: Dictionary=offer(offer_id)
	var state: Dictionary=model.s
	if entry.is_empty() or not record(state,offer_id).is_empty(): result.error=L.t("Choose a site from the market."); return result
	if model.shift_ended(): result.error=L.t("Start a new shift to change the layout."); return result
	if moving(state): result.error=L.t("A move is already under way."); return result
	var site: Dictionary=state.get("site",{})
	if int(entry.width)<model.site_width() or int(entry.height)<model.site_height() or tiles(entry)<=model.site_width()*model.site_height():
		result.error=L.t("A move needs a larger site: the new one must be at least as wide and as tall."); return result
	for key in BUILDING_KEYS:
		if site.has(key): result.error=L.t("This building has walls, zones or terrain of its own that cannot move yet."); return result
	for item in Placement.items(state):
		if str(item.effect) in BLOCKING_EFFECTS: result.blockers.append(Placement.label(item))
	if not result.blockers.is_empty():
		result.error=L.f("Dismantle these first, they are part of the old walls: %s.",[", ".join(PackedStringArray(result.blockers))]); return result
	for index in sell:
		if not index is int or sell.count(index)!=1: result.error=L.t("Choose machines to sell from the list."); return result
		var reason: String=sell_blocker(model,index)
		if not reason.is_empty(): result.error=reason; return result
	var kept: Array=[]
	for index in model.s.stations.size():
		if index in sell:
			var station: Dictionary=model.s.stations[index]
			result.credit+=model.resale(station)
		else: kept.append(index)
	result.keep=kept
	result.sell=sell.duplicate()
	result.outlay=outlay(entry)
	result.moving=move_cost(model,kept)
	result.minutes=MOVE_BASE_MINUTES+MOVE_MACHINE_MINUTES*kept.size()
	result.rent=int(entry.rent)
	var leaving: Dictionary=record(state,current(state)) if state.has(KEY) else {}
	result.refund=int(leaving.get("deposit",0))+int(leaving.get("price",0))*OWNED_RESALE_PERCENT/100
	if model.s.cash+result.credit<result.outlay+result.moving: result.error=L.t("Insufficient cash for this move. Wait for customer payments or choose a cheaper option.")
	result.ok=result.error.is_empty()
	var parts: Array=[L.f("Takes %d minutes with the floor closed",result.minutes),L.f("costs %s to take the site and fit it out",L.money(result.outlay)),
		L.f("%s to move %d machine(s)",[L.money(result.moving),kept.size()])]
	if int(result.credit)<0: parts.append(L.f("%s to take broken machines away",L.money(-int(result.credit))))
	if int(result.credit)>0: parts.append(L.f("%s resale for %d machine(s) sold",[L.money(result.credit),sell.size()]))
	if int(result.refund)>0: parts.append(L.f("%s returned for the old site",L.money(result.refund)))
	if int(result.rent)>0: parts.append(L.f("%s rent a shift afterwards",L.money(result.rent)))
	result.summary=", ".join(PackedStringArray(parts))+"."
	return result


static func start_move(model, offer_id: String, sell: Array=[]) -> String:
	var plan: Dictionary=quote(model,offer_id,sell)
	if not plan.ok: return str(plan.error)
	var section: Dictionary=ensure(model)
	var entry: Dictionary=offer(offer_id)
	var sold: Array=sell.duplicate()
	sold.sort()
	sold.reverse()
	for index in sold:
		var message: String=model.dismantle_station(index)
		if not message.begins_with("Dismantled"): return message
	post(model,float(plan.outlay-FIT_OUT_PER_TILE*tiles(entry)),"equipment","cash","take",offer_id)
	post(model,float(FIT_OUT_PER_TILE*tiles(entry)),"equipment","cash","fitout",offer_id)
	post(model,float(plan.moving),"site_items","cash","moving",offer_id)
	section.move={"offer":offer_id,"start":int(model.s.minute),"finish":int(model.s.minute)+int(plan.minutes),"cost":int(plan.outlay)+int(plan.moving),
		"machines":plan.keep.size(),"sold":sold.size()}
	model.log_event("Moving to %s: the floor is closed until minute %d ($%d)." % [entry.name,int(section.move.finish),int(section.move.cost)])
	return L.f("Moving to %s. The floor reopens at minute %d.",[str(entry.name),int(section.move.finish)])


## Per-minute step (registered in Simulation.systems): rent, the nearly-full warning and the end of a move.
static func advance(model) -> void:
	if model.s.has(KEY):
		var section: Dictionary=model.s[KEY]
		if section.has("move") and int(model.s.minute)>=int(section.move.finish): finish_move(model,section)
		var minute: int=int(model.s.minute)
		if minute>0 and minute%RENT_MINUTES==0:
			for entry in section.list:
				if int(entry.rent)>0: post(model,float(entry.rent),"upkeep","cash","rent",str(entry.id))
		run_parked(model)
	if int(model.s.minute)%30==0 and not moving(model.s):
		var full: bool=nearly_full(model)
		if full and not model.s.get("site_full_warned",false): model.log_event(warning(model))
		if full: model.s.site_full_warned=true
		else: model.s.erase("site_full_warned")


static func finish_move(model, section: Dictionary) -> void:
	var move: Dictionary=section.move
	if model.s.stations.any(func(station): return int(station.busy)>=0):
		move.finish=int(model.s.minute)+1
		return
	var entry: Dictionary=offer(str(move.offer))
	var leaving: Dictionary=record(model.s,str(section.current))
	var site: Dictionary=model.s.get("site",{}).duplicate(true)
	site.width=int(entry.width)
	site.height=int(entry.height)
	if not site.has("receiving"): site.receiving=[0,5]
	site.erase("windows") # #1935: windows in the outer walls stay with the old building
	model.s.site=site
	section.list.erase(leaving)
	if int(leaving.deposit)>0: post(model,-float(leaving.deposit),"equipment","cash","deposit",str(leaving.id))
	if int(leaving.price)>0:
		var back: int=int(leaving.price)*OWNED_RESALE_PERCENT/100
		post(model,-float(back),"equipment","cash","sale",str(leaving.id))
		post(model,-float(int(leaving.price)-back),"equipment","site_items","fee",str(leaving.id))
	var fresh: Dictionary=entry.duplicate()
	fresh.opened=int(model.s.minute)
	section.list.append(fresh)
	for job in model.s.jobs:
		if str(job.get("site",""))==str(leaving.id): job.site=str(entry.id)
	section.current=str(entry.id)
	section.erase("move")
	model.replan_travel()
	model.log_event("The business has moved to %s (%d × %d tiles)." % [entry.name,int(entry.width),int(entry.height)])


## ------------------------------------------------------------------ a second site

static func open_quote(model, offer_id: String) -> Dictionary:
	var result: Dictionary={"ok":false,"error":"","outlay":0,"rent":0,"summary":""}
	var entry: Dictionary=offer(offer_id)
	if entry.is_empty() or not record(model.s,offer_id).is_empty(): result.error=L.t("Choose a site from the market."); return result
	if model.shift_ended(): result.error=L.t("Start a new shift to change the layout."); return result
	if moving(model.s): result.error=L.t("A move is already under way."); return result
	if count(model.s)>=MAX_SITES: result.error=L.f("A business runs at most %d sites.",MAX_SITES); return result
	if not stock_blocker(model).is_empty(): result.error=stock_blocker(model); return result
	if crew_to_send(model)<0: result.error=L.t("Keep at least one crew member here and have another one idle to send to the new site."); return result
	result.outlay=outlay(entry)
	result.rent=int(entry.rent)
	if model.s.cash<result.outlay: result.error=L.t("Insufficient cash for this site. Wait for customer payments or choose a cheaper option.")
	result.ok=result.error.is_empty()
	result.summary=L.f("%s to take it and fit it out, %s rent a shift, one crew member goes with it",[L.money(result.outlay),L.money(result.rent)])
	return result


## The last crew member, when the floor keeps someone else and that person is free to go.
static func crew_to_send(model) -> int:
	var last: int=model.s.workers.size()-1
	if last<1: return -1
	var worker: Dictionary=model.s.workers[last]
	return last if worker.job<0 and worker.station<0 and not worker.has("departed") and not model.s.workers.slice(0,last).all(func(w): return w.has("departed")) else -1


static func stock_blocker(model) -> String:
	if model.s.get("supply",{}).has("warehouse") or model.s.has("warehouse"): return L.t("Racked warehouse stock is held per site and cannot be split between sites yet.")
	if model.s.has("shipping"): return L.t("Physical freight is wired to one building and cannot run beside a second site yet.")
	return ""


## The rule a save must pass, asked before an action that could break it.
static func unsaveable(state: Dictionary) -> String:
	return load("res://game/sim/save_validation.gd").problem(state)


## Takes the last crew member off this floor, with every record that names them by position.
static func take_last_worker(state: Dictionary) -> Dictionary:
	var worker: Dictionary=state.workers.pop_back()
	var index: int=state.workers.size()
	preload("res://game/sim/safety_authority.gd").drop_worker(state,index)
	preload("res://game/sim/people.gd").drop_walk_worker(state,index)
	preload("res://game/sim/public_crisis.gd").drop_worker(state,index)
	for role in ROLES:
		if int(state.get("business",{}).get(role,-1))==index: state.business[role]=-1
	for list in ["wardens","first_aiders"]:
		if state.has("safety_drills"): state.safety_drills[list]=state.safety_drills[list].filter(func(at): return int(at)!=index)
	if state.has("kaizen_event"): state.kaizen_event.team=state.kaizen_event.team.filter(func(at): return int(at)!=index)
	if state.has("crew_plan"): state.crew_plan=state.crew_plan.map(func(at): return -1 if int(at)==index else at)
	for pair in state.get("crew_rapport",{}).keys():
		if int(str(pair).get_slice(":",1))==index: state.crew_rapport.erase(pair)
	for job in state.jobs:
		if int(job.get("last_operator",-1))==index and is_same(floor_of(state,job),state): job.erase("last_operator")
	drop_finished_records(state,index)
	for field in ["mentoring_partner","duty","sign_off_window"]: worker.erase(field)
	if worker.has("practice") and int(worker.practice.remaining)==0: worker.practice.mentor=-1
	for other in state.workers:
		if other.get("mentoring_partner",-1)==index: other.erase("mentoring_partner")
		drop_career_peer(other,func(peer): return peer==index)
	drop_career_peer(worker,func(peer): return peer>=0) # their colleagues stay here
	return worker


## Every finished record names crew by position. Where the record means something without the person, -1 takes their place
## (the pages say "Someone now at another site"). What still needs them stays, so the site cannot open until it is closed:
## a handover nobody has taken over, a safety report before its restart, a repair, an open case or installation.
## A new record with crew numbers needs a line here and one in site_market_tests.gd:finished_records.
static func drop_finished_records(state: Dictionary, index: int) -> void:
	preload("res://game/sim/shift_preparation.gd").drop_worker(state,index)
	preload("res://game/sim/week_promises.gd").drop_worker(state,index)
	for incident in state.get("safety_incidents",[]):
		if int(incident.minute)<=int(state.minute): forget(incident,["reviewer","absent"],index)
		forget(incident.get("investigation",{}).get("checked",{}),["by"],index)
	for report in state.get(Safety.REPORTS,{}).get("reports",[]):
		for entry in report.get("consulted",[]): forget(entry,["worker"],index)
		var rounds: Array=report.history.duplicate()
		if report.has("restart"):
			rounds.append(report)
			forget(report,["by"],index)
			forget(report.get("worker_improvement",{}),["worker"],index)
		forget(report.get("worker_improvement",{}),["approved_by"],index)
		for entry in rounds:
			for step in Safety.STEP_KEYS: forget(entry.get(step,{}),["by","owner"],index)
	for order in state.get(Maintenance.KEY,{}).get("orders",[]):
		forget(order.checks,order.checks.keys(),index)
		if order.state=="closed":
			forget(order,["technician"],index)
			forget(order.get("restarted",{}),["by"],index)
	var quality: Dictionary=state.get("quality_gates",{})
	for entry in quality.get("approvals",[])+quality.get("adjustments",[])+quality.get("tests",[])+quality.get("spc",{}).values(): forget(entry,["by"],index)
	for entry in quality.get("ncrs",[]):
		for part in entry.dispositions+[entry.get("containment",{}),entry.get("verification",{}),entry.get("released",{})]: forget(part,["by"],index)
	for entry in state.get("delegation",{}).get("cases",[]):
		if entry.state=="verified": forget(entry,["worker"],index)
	for project in state.get("capital",{}).get("projects",[]):
		if project.has("install") and not preload("res://game/sim/capital_plan.gd").install_open(project): forget(project.install,["worker"],index)
	for other in state.workers:
		if other.has("practice") and int(other.practice.remaining)==0: forget(other.practice,["mentor"],index)
	for held in state.get("huddle",{}).get("records",[]):
		held.participants=held.participants.filter(func(at): return int(at)!=index)
		held.person_minutes=int(held.minutes)*held.participants.size()
		if held.has("access"):
			held.access=held.access.filter(func(answer): return int(answer.worker)!=index)
			held.needed=int(held.needed)-held.shared.size()
	if state.has("huddle"): state.huddle.records=state.huddle.records.filter(func(held): return not held.participants.is_empty())
	if state.has("handover"): state.handover.records=state.handover.records.filter(func(note): return not note.has("ack") or index not in [int(note.author),int(note.ack.by)])
	var taught: Dictionary=state.get("leadership",{}).get("teach",{})
	for key in taught.keys():
		if index in [int(taught[key].learner),int(taught[key].mentor)]: taught.erase(key)
	state.get("leadership",{}).get("trust",{}).erase(str(index))
	var duties: Dictionary=state.get("delegation",{}).get("roles",{})
	for role in duties.keys():
		if index in [int(duties[role].holder),int(duties[role].backup)]: duties.erase(role)
		elif int(duties[role].get("successor",{}).get("worker",-1))==index: duties[role].erase("successor")
	for entry in state.get("delegation",{}).get("audit",[]):
		if int(entry.actor_index)==index: entry.actor_index=-1
	for truck in state.get("outbound",{}).get("shipments",[]):
		if truck.state!="loading" and int(truck.get("handler",-1))==index: truck.erase("handler")
	for entry in state.get("process_audit",{}).get("audits",[])+state.stations.filter(func(machine): return machine.has("instruction")).map(func(machine): return machine.instruction):
		if int(entry.by)==index: entry.by=-1


static func forget(entry: Dictionary, fields: Array, index: int) -> void:
	for field in fields:
		if entry.has(field) and int(entry[field])==index: entry[field]=-1


static func drop_career_peer(worker: Dictionary, gone: Callable) -> void:
	var state: Dictionary=worker.get("wellbeing",{})
	if state.has("career"): state.career=state.career.filter(func(item): return not gone.call(int(item.peer)))


static func open_site(model, offer_id: String) -> String:
	var plan: Dictionary=open_quote(model,offer_id)
	if not plan.ok: return str(plan.error)
	var entry: Dictionary=offer(offer_id)
	var named: String=str(model.s.workers.back().name)
	# Tried on a copy first, there and back: no money goes to a site that could not be entered or left.
	if unsaveable(model.s).is_empty():
		var trial=model.copy_model()
		settle(trial,entry)
		if not unsaveable(trial.s).is_empty(): return L.f("%s is still named in this floor's records. Close their follow-ups and sign-offs, then try again.",named)
		swap(trial,offer_id)
		if not unsaveable(trial.s).is_empty(): return L.t(NAMED_HERE)
	settle(model,entry)
	post(model,float(int(entry.deposit)+int(entry.price)),"equipment","cash","take",offer_id)
	post(model,float(FIT_OUT_PER_TILE*tiles(entry)),"equipment","cash","fitout",offer_id)
	model.log_event("Opened %s as a second site ($%d); %s went with it." % [entry.name,int(plan.outlay),named])
	return L.f("Opened %s. Switch to it from Sites.",str(entry.name))


## Adds the site with the last crew member on its empty floor.
static func settle(model, entry: Dictionary) -> void:
	var section: Dictionary=ensure(model)
	var trust: Dictionary=model.s.get("leadership",{}).get("trust",{}).get(str(model.s.workers.size()-1),{})
	var worker: Dictionary=take_last_worker(model.s)
	var receiving: Array=[0,int(entry.height)/2]
	for key in ["cell","previous"]: worker[key]=receiving.duplicate()
	worker.path=[]
	var floor: Dictionary={"stations":[],"workers":[worker],"site":{"width":int(entry.width),"height":int(entry.height),"receiving":receiving}}
	if not trust.is_empty(): floor.leadership={"trust":{"0":trust}} # what earlier talks built goes with them
	stamp(model)
	section.parked[str(entry.id)]={"floor":floor}
	var fresh: Dictionary=entry.duplicate()
	fresh.opened=int(model.s.minute)
	section.list.append(fresh)


## ------------------------------------------------------------------ switching and orders

static func switch_blocker(model, id: String) -> String:
	if not model.s.has(KEY) or record(model.s,id).is_empty() or id==current(model.s): return L.t("Choose another site.")
	if moving(model.s): return L.t("A move is already under way.")
	if model.shift_ended(): return L.t("Start a new shift to change the layout.")
	if not stock_blocker(model).is_empty(): return stock_blocker(model)
	if not model.routed_tasks().is_empty(): return L.t("Wait for the machines to finish before switching site.")
	return ""


static func switch(model, id: String) -> String:
	var refused: String=switch_blocker(model,id)
	if not refused.is_empty(): return refused
	var sound: bool=unsaveable(model.s).is_empty()
	var here: String=current(model.s)
	stamp(model)
	swap(model,id)
	if sound and not unsaveable(model.s).is_empty():
		swap(model,here)
		return L.t(NAMED_HERE)
	model.layout_history.clear()
	model.layout_redo.clear()
	for meta in ["site_history","site_redo"]: model.remove_meta(meta)
	model.replan_travel()
	var name: String=str(record(model.s,id).name)
	model.log_event("Switched to %s." % name)
	return L.f("Now running %s.",name)


## Orders that wait for a site: not yet released, so they can still go to another one.
static func routable(model) -> Array:
	var found: Array=[]
	for index in model.s.jobs.size():
		var job: Dictionary=model.s.jobs[index]
		if job.status=="Backlog" and not job.has("component_for"): found.append(index)
	return found


static func order_site(model, index: int) -> String:
	return str(model.s.jobs[index].get("site",current(model.s)))


static func send_order(model, index: int, id: String) -> String:
	if not model.s.has(KEY) or record(model.s,id).is_empty(): return L.t("Choose another site.")
	if index<0 or index>=model.s.jobs.size() or index not in routable(model): return L.t("Only an order that has not been released can change site.")
	var job: Dictionary=model.s.jobs[index]
	job.site=id
	model.log_event("%s will be made at %s." % [job.name,str(record(model.s,id).name)])
	return L.f("%s will be made at %s.",[str(job.name),str(record(model.s,id).name)])


## ------------------------------------------------------------------ save rule

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return not state.has("site_full_warned") or state.site_full_warned is bool
	var section=state[KEY]
	if not section is Dictionary or not section.get("list") is Array or not section.get("parked") is Dictionary: return false
	var ids: Dictionary={}
	for entry in section.list:
		if not entry is Dictionary or not entry.get("id") is String or entry.id.is_empty() or ids.has(entry.id) or not entry.get("name") is String: return false
		if not Units.whole(entry.get("width"),4,24) or not Units.whole(entry.get("height"),4,24) or entry.get("tenure") not in ["owned","lease","own"]: return false
		for field in ["rent","deposit","price","opened"]:
			if not Units.whole(entry.get(field),0,100000000): return false
		ids[entry.id]=true
	if section.list.is_empty() or section.list.size()>MAX_SITES or not section.get("current") is String or not ids.has(section.current): return false
	if section.parked.size()!=section.list.size()-1 or section.parked.has(section.current): return false
	var live: Dictionary=record(state,section.current)
	var site: Dictionary=state.get("site",{})
	if int(live.width)!=int(site.get("width",12)) or int(live.height)!=int(site.get("height",10)): return false
	for id in section.parked:
		if not ids.has(id) or not section.parked[id] is Dictionary or not section.parked[id].get("floor") is Dictionary: return false
		var floor: Dictionary=section.parked[id].floor
		for key in floor:
			if key not in FLOOR_KEYS: return false
		if not floor.get("stations") is Array or not floor.get("workers") is Array or floor.workers.is_empty() or not floor.get("site") is Dictionary: return false
		var parked_site: Dictionary=record(state,id)
		if int(floor.site.get("width",0))!=int(parked_site.width) or int(floor.site.get("height",0))!=int(parked_site.height): return false
	if section.has("move"):
		var move=section.move
		if not move is Dictionary or offer(str(move.get("offer",""))).is_empty() or not record(state,str(move.offer)).is_empty(): return false
		if not Units.whole(move.get("start"),0,int(state.get("minute",0))) or not Units.whole(move.get("finish"),int(move.start)+1,2147483647): return false
		for field in ["cost","machines","sold"]:
			if not Units.whole(move.get(field),0,100000000): return false
	var jobs: Array=state.get("jobs",[])
	for job in jobs:
		if job.has("site") and (not job.site is String or not ids.has(job.site)): return false
	for id in section.parked:
		var floor: Dictionary=section.parked[id].floor
		for index in floor.workers.size():
			var worker=floor.workers[index]
			if not worker is Dictionary or not Units.whole(worker.get("job"),-1,jobs.size()-1) or not Units.whole(worker.get("station"),-1,floor.stations.size()-1): return false
			if int(worker.job)>=0 and (int(worker.station)<0 or int(floor.stations[int(worker.station)].busy)!=index or str(jobs[int(worker.job)].get("site",""))!=id): return false
	return true
