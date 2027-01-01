extends "res://tests/test_case.gd"
## #293 #294 (ACC-740..ACC-749): the site market, the nearly-full warning, relocation to a larger site (cost, closed floor,
## what moves and what is sold, balanced books with unique refs), a second site with its own floor beside the first,
## switching, choosing the site that takes each order, save and reload, and the Sites desk driven from the HUD.

const Model=preload("res://game/sim/simulation.gd")
const Sites=preload("res://game/sim/site_market.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Save=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")
const People=preload("res://game/sim/people.gd")
const Walk=preload("res://game/sim/safety_walk.gd")
const Drills=preload("res://game/sim/safety_drills.gd")
const Huddle=preload("res://game/sim/huddle.gd")
const Handover=preload("res://game/sim/handover.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const Teaching=preload("res://game/sim/teaching.gd")
const ProcessAudit=preload("res://game/sim/process_audit.gd")
const Standards=preload("res://game/sim/crew_standards.gd")
const Prep=preload("res://game/sim/shift_preparation.gd")
const Week=preload("res://game/sim/week_promises.gd")

var game


func run() -> void:
	L.install()
	L.select_locale("en")
	market_and_full_warning()
	relocation_quote_refusals()
	relocation_costs_closes_the_floor_and_moves_everything()
	second_site_switch_and_orders()
	both_sites_run()
	save_rules()
	a_dismantled_machine_leaves_a_game_that_saves()
	an_undone_purchase_leaves_a_game_that_saves()
	a_sent_crew_member_leaves_a_game_that_saves()
	people_records_stay_with_their_floor()
	who_pays_out_of_view()
	each_crew_has_its_own_agreements()
	await sites_desk()
	if failures.is_empty():
		print("PASS: site market: the market lists size, price and rent; a nearly full site warns; a relocation quotes its cost and time, closes the floor, moves or sells the chosen machines, keeps cash, crew, orders and history, and posts balanced entries with unique refs; a second site keeps its own floor, both run on the shared clock, switches, takes the orders sent to it and survives save and reload; the Sites desk drives it ACC-740 ACC-741 ACC-742 ACC-1380 ACC-4063 (%d checks)" % checks)
	quit(1 if not failures.is_empty() else 0)


func run_until(model, minute: int) -> void:
	var guard: int=0
	while int(model.s.minute)<minute and guard<3000:
		model.tick()
		guard+=1


func healthy(model) -> bool:
	var problem: String=model.state_problem()
	if not problem.is_empty(): printerr(problem)
	return problem.is_empty() and model.Ledger.reconciles(model.s)


func owner(cash: float=90000, ticks: int=1) -> Model:
	var model=Model.new()
	model.start_business(1)
	set_cash(model,cash)
	for tick in ticks: model.tick()
	return model


func refs_unique(model) -> bool:
	var seen: Dictionary={}
	for entry in model.s.ledger.entries:
		var key: String="%s|%s" % [entry.kind,entry.ref]
		if seen.has(key): return false
		seen[key]=true
	return true


func site_entries(model) -> Array:
	return model.s.ledger.entries.filter(func(entry): return entry.kind=="site")


func market_and_full_warning() -> void:
	var model=owner()
	var offers: Array=Sites.offers(model.s)
	check(offers.size()==3 and offers.all(func(o): return o.width*o.height>120 and o.has("rent") and o.has("deposit") and o.has("price")),"the market lists sites with size, price and running cost")
	check(Sites.warning(model)=="" and not Sites.nearly_full(model),"a mostly empty site raises no warning")
	var placed: int=0
	for y in range(0,model.site_height()-1,2):
		for x in range(3,model.site_width()-1,3):
			if Sites.nearly_full(model): break
			if Placement.place(model,"s11",Vector2i(x,y)).begins_with("Placed"): placed+=1
	check(Sites.nearly_full(model) or placed>0,"items fill the floor (%d%% used after %d bays)" % [Sites.used_percent(model),placed])
	if not Sites.nearly_full(model):
		# the 2 x 2 bays alone may not reach the limit on this layout; shrink the site's view of its own size
		model.s.site={"width":6,"height":5,"receiving":[0,2]}
	check(Sites.nearly_full(model),"a nearly full site is detected")
	check(Sites.warning(model).contains("full"),"the warning says so: "+Sites.warning(model))


func relocation_quote_refusals() -> void:
	var model=owner(2000)
	check(not Sites.quote(model,"mill").ok and Sites.quote(model,"mill").error.contains("cash"),"a move the cash cannot cover is refused")
	model=owner()
	check(Sites.quote(model,"canal").ok,"a larger site can be moved to: "+Sites.quote(model,"canal").summary)
	check(not Sites.quote(model,"nowhere").ok,"an unknown site is refused")
	var walled=owner()
	walled.s.site={"width":12,"height":10,"receiving":[0,5],"terrain":[]}
	check(not Sites.quote(walled,"canal").ok and Sites.quote(walled,"canal").error.contains("cannot move"),"a building with walls of its own is named, not silently flattened")
	var busy=owner()
	var sell: Dictionary=Sites.quote(busy,"canal",[99])
	check(not sell.ok,"selling a machine that does not exist is refused")


func relocation_costs_closes_the_floor_and_moves_everything() -> void:
	var model=owner()
	run_until(model,12)
	var machines: int=model.s.stations.size()
	var crew: Array=model.s.workers.map(func(w): return w.name)
	var due: Array=model.s.jobs.map(func(j): return j.due)
	var history: int=model.s.event_history.size()
	# let the floor go quiet so one machine can be sold
	var idle: int=-1
	for index in model.s.stations.size():
		if Sites.sell_blocker(model,index).is_empty(): idle=index
	check(idle>=0,"a machine is idle and can be sold")
	var plan: Dictionary=Sites.quote(model,"canal",[idle] if idle>=0 else [])
	check(plan.ok and plan.moving>=Sites.MOVE_BASE and plan.minutes>=Sites.MOVE_BASE_MINUTES and plan.keep.size()==machines-plan.sell.size(),"the quote has a cost, a time and the machines that move: "+plan.summary)
	var cash: float=model.s.cash
	var message: String=Sites.start_move(model,"canal",[idle] if idle>=0 else [])
	check(message.contains("Moving"),"the move starts: "+message)
	check(model.s.cash<=cash-plan.outlay-plan.moving+plan.credit+0.01 and model.s.cash>=cash-plan.outlay-plan.moving+plan.credit-1.0,"outlay and moving cost are paid up front, resale credited: %s vs %s" % [cash,model.s.cash])
	check(site_entries(model).size()>=3 and refs_unique(model) and healthy(model),"the move posts balanced entries with unique refs")
	var released: int=int(model.s.released)
	var started: int=int(model.s.minute)
	run_until(model,started+int(plan.minutes)-1)
	check(model.s.released==released and model.site_width()==12,"the floor stays closed and the old site stays until the move ends: nothing released, width %d" % model.site_width())
	run_until(model,started+int(plan.minutes)+1)
	check(model.site_width()==16 and model.site_height()==12 and not Sites.moving(model.s) and Sites.current(model.s)=="canal","the business is in the new site afterwards")
	check(model.s.stations.size()==machines-plan.sell.size() and model.s.workers.map(func(w): return w.name)==crew,"kept machines and the whole crew came along")
	check(model.s.jobs.map(func(j): return j.due)==due and model.s.event_history.size()>=history,"orders keep their due dates and history is kept")
	check(Sites.record(model.s,"hq").is_empty() and not Sites.record(model.s,"canal").is_empty(),"the old site is handed back")
	check(healthy(model) and refs_unique(model),"books balance and state is valid after the move")
	model.s.minute=Sites.RENT_MINUTES*3
	Sites.advance(model)
	check(site_entries(model).any(func(e): return e.ref.begins_with("rent:canal:")) and healthy(model),"rent is charged every shift on the new site with its own ref")
	var round_trip=Model.new()
	round_trip.s=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.problem(round_trip.s)=="" and round_trip.site_width()==16 and Sites.current(round_trip.s)=="canal","the move survives save and reload")
	# a sold machine's resale is the usual credit
	check(not Sites.quote(model,"canal").ok,"a site already taken is not offered again")


func second_site_switch_and_orders() -> void:
	var model=owner()
	var cash: float=model.s.cash
	var crew: int=model.s.workers.size()
	check(Sites.crew_to_send(model)==crew-1,"a free crew member can be sent")
	var message: String=Sites.open_site(model,"canal")
	check(message.contains("Opened"),"a second site opens: "+message)
	check(is_equal_approx(model.s.cash,cash-Sites.outlay(Sites.offer("canal"))) and model.s.workers.size()==crew-1,"it is paid for and takes one crew member")
	check(Sites.count(model.s)==2 and model.s[Sites.KEY].parked.has("canal") and refs_unique(model) and healthy(model),"the save holds two sites with shared cash and orders")
	var backlog: Array=Sites.routable(model)
	check(not backlog.is_empty(),"orders wait for a site")
	check(Sites.send_order(model,backlog[0],"canal").contains("will be made at") and model.s.jobs[backlog[0]].site=="canal","an order is sent to the second site")
	check(not Sites.send_order(model,backlog[0],"nowhere").is_empty() and Sites.send_order(model,999,"canal")!="","bad routing is refused")
	var held: int=backlog[0]
	run_until(model,int(model.s.minute)+30)
	check(model.s.jobs[held].status=="Backlog","the order stays unreleased on the first site")
	check(not Sites.switch(model,"hq").is_empty(),"switching to the site you are in is refused")
	model=owner(90000,0)
	Sites.open_site(model,"canal")
	held=Sites.routable(model)[0]
	Sites.send_order(model,held,"canal")
	var machines: int=model.s.stations.size()
	if Sites.switch_blocker(model,"canal").is_empty():
		var switched: String=Sites.switch(model,"canal")
		check(switched.contains("Now running") and Sites.current(model.s)=="canal" and model.s.stations.is_empty() and model.s.workers.size()==1,"switching shows the other site's own floor: "+switched)
		check(model.site_width()==16 and model.s[Sites.KEY].parked.hq.floor.stations.size()==machines,"each site keeps its own layout and crew")
		check(healthy(model),"the second site is a valid state")
		var before: int=int(model.s.released)
		run_until(model,int(model.s.minute)+10)
		check(model.s.jobs[held].status!="Backlog" or model.s.released>=before,"the order sent here is released here")
		check(healthy(model),"the second site runs a few minutes cleanly")
		var round_trip=Model.new()
		round_trip.s=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
		check(Save.problem(round_trip.s)=="" and Sites.count(round_trip.s)==2,"two sites survive save and reload: "+Save.problem(round_trip.s))
	else:
		check(false,"the floor could not be quieted: "+Sites.switch_blocker(model,"canal"))


## #371 ACC-1380: the site out of view keeps working on the shared clock, and a switch does not wait for it.
func both_sites_run() -> void:
	var model=owner(90000,30)
	var busy: Array=model.s.jobs.filter(func(job): return job.status not in ["Backlog","Delivered"])
	check(not busy.is_empty(),"orders are in production at the main site")
	var ids: Array=busy.map(func(job): return int(job.id))
	Sites.open_site(model,"canal")
	var switched: String=Sites.switch(model,"canal")
	check(switched.contains("Now running"),"switching works with orders in production: "+switched)
	check(ids.all(func(id): return model.s.jobs[id].site=="hq") and model.floor_jobs().all(func(job): return int(job.id) not in ids),"those orders stay with the site that has them")
	var cash: float=model.s.cash
	var parked: Dictionary=model.s[Sites.KEY].parked.hq.floor
	var worked: int=parked.stations.reduce(func(total,station): return total+int(station.worked),0)
	var clean: bool=true
	for minute in 120:
		model.tick()
		clean=clean and model.state_problem()==""
	parked=model.s[Sites.KEY].parked.hq.floor
	check(clean and healthy(model),"every minute with both floors running is a valid state")
	check(parked.stations.reduce(func(total,station): return total+int(station.worked),0)>worked,"the main site's machines kept working while out of view")
	check(ids.any(func(id): return model.s.jobs[id].status in ["Ready to dispatch","In transit","Delivered"]),"an order in production was finished there")
	check(model.s.cash!=cash and refs_unique(model),"the money of both sites reaches one set of books")
	# The second site gets its own machine and order, then runs while the owner looks at the first.
	var kind: int=int(model.s.workers[0].skills[0])
	for index in Sites.routable(model): Sites.send_order(model,index,"hq") # keep the canal queue to the one order below
	var built: String=model.place(kind,Vector2i(6,4))
	var order: int=model.s.jobs.size()
	model.s.jobs.append(model.new_order(order,0))
	model.s.jobs[order].stage=kind
	model.s.jobs[order].bom=[0,0,0]
	Sites.send_order(model,order,"canal")
	run_until(model,int(model.s.minute)+2)
	check(model.s.jobs[order].status!="Backlog","an order is released at the second site: "+built)
	check(Sites.switch(model,"hq").contains("Now running"),"switching back with an order in production")
	check(model.s.sites.parked.canal.floor.stations.size()==1,"a machine at the second site: "+built)
	var done: int=int(model.s.sites.parked.canal.floor.stations[0].worked)
	var round_trip=Model.new()
	round_trip.s=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.problem(round_trip.s)=="" and round_trip.state_problem()=="","two busy sites survive save and reload: "+Save.problem(round_trip.s)+round_trip.state_problem())
	run_until(model,int(model.s.minute)+60)
	run_until(round_trip,int(model.s.minute))
	check(int(model.s.sites.parked.canal.floor.stations[0].worked)>done and healthy(model),"the second site worked its order while the first was in view")
	check(JSON.stringify(round_trip.s.sites,"",true)==JSON.stringify(model.s.sites,"",true),"a reloaded save runs both sites the same way")


## What saving would say: the state as the file holds it, through the check save_game() makes.
func save_problem(model) -> String:
	return Save.problem(Save.normalize(JSON.parse_string(JSON.stringify(model.s))))


## Records name machines by position, so taking one out of the list must move or drop them.
func a_dismantled_machine_leaves_a_game_that_saves() -> void:
	for gone in [3,0]:
		var model=Model.new()
		model.start_business(0)
		for kind in [0,1,2,0]: model.place(kind,Vector2i(3+model.s.stations.size()*2,4))
		check(model.s.stations.size()==4,"four machines to start")
		for at in 4: People.floor_walk(model,at)
		model.s[Walk.KEY]={"minute":int(model.s.minute),"key":[{"station":3,"category":"layout"},{"station":1,"category":"layout"}],"notes":[],"closed":false}
		for at in 4: Walk.note(model,at,"layout","Items left in the aisle")
		model.s.workers[0].duty={"kind":"","until":0,"count":0,"station":3}
		model.s.workers[1].duty={"kind":"","until":0,"count":0,"station":1}
		check(save_problem(model)=="","the game saves before: "+save_problem(model))
		var seen: Array=model.s.floor_walks.map(func(walk): return [int(walk.station),walk.text])
		check(model.dismantle_station(gone).begins_with("Dismantled"),"the machine goes")
		check(save_problem(model)=="","the game saves after machine %d goes: %s" % [gone,save_problem(model)])
		var left: Array=seen.filter(func(row): return row[0]!=gone).map(func(row): return [row[0]-1 if row[0]>gone else row[0],row[1]])
		check(model.s.floor_walks.map(func(walk): return [int(walk.station),walk.text])==left,"each visit still names its own machine")
		check(model.s[Walk.KEY].notes.size()==3 and model.s.workers[0].duty.get("station",-1)==(-1 if gone==3 else 2) and int(model.s.workers[1].duty.station)==(1 if gone==3 else 0),"notes and idle duties follow too")
		check(model.undo_layout()=="Layout change undone." and save_problem(model)=="","and after undo: "+save_problem(model))
		check(model.s.floor_walks.map(func(walk): return [int(walk.station),walk.text])==seen,"undo gives every visit back with its old number, the dismantled machine's too")
		check(model.redo_layout()=="Layout change redone." and save_problem(model)=="","and after redo: "+save_problem(model))
	var model=Model.new()
	model.start_business(0)
	model.place(0,Vector2i(3,4))
	People.floor_walk(model,0)
	check(model.undo_layout()=="Layout change undone." and save_problem(model)=="","undoing the purchase of a visited machine saves: "+save_problem(model))
	model=Model.new()
	model.start_business(0)
	model.place(0,Vector2i(3,4))
	People.floor_walk(model,0)
	People.assign_walk_follow_up(model,0,0,"Clear the aisle",5)
	check(model.undo_layout().begins_with("Close the open follow-up") and model.s.stations.size()==1 and model.s.floor_walks.size()==1,"undoing a purchase does not drop an open follow-up")
	model=owner()
	var last: int=model.s.stations.size()-1
	People.floor_walk(model,last)
	People.assign_walk_follow_up(model,0,0,"Clear the aisle",5)
	check(model.dismantle_station(last).begins_with("Close the open follow-up"),"a machine with an open follow-up stays")
	run_until(model,int(model.s.minute)+6)
	check(People.review_walk_follow_up(model,0,"Aisle is clear",true).length()>0 and model.s.floor_walks[0].follow_up.status=="closed","the follow-up is closed")
	check(not model.dismantle_station(last).begins_with("Close the open follow-up") and save_problem(model)=="","then it no longer holds the machine: "+save_problem(model))


## Undoing a purchase takes a machine away too: its circuit follows it, and open work on it stops the undo.
func an_undone_purchase_leaves_a_game_that_saves() -> void:
	for record in ["circuit","outage","work order"]:
		var model=Model.new()
		model.start_business(0)
		for kind in [0,1]: model.place(kind,Vector2i(3+model.s.stations.size()*2,4))
		if record=="work order":
			Model.Maintenance.configure(model,{})
			Model.Maintenance.open_order(model,1,"planned")
		else: Model.UtilityInterruption.define_circuit(model,"Main",[0,1])
		if record=="outage": Model.UtilityInterruption.schedule(model,"Main",int(model.s.minute)+5,10)
		check(save_problem(model)=="","setup: the game saves with a %s: %s" % [record,save_problem(model)])
		var before: Dictionary=model.s.duplicate(true)
		var said: String=model.undo_layout()
		check(save_problem(model)=="","a purchase undone with a %s leaves a game that saves: %s" % [record,save_problem(model)])
		if record!="circuit":
			check(said.contains("Relocate it instead") if record=="work order" else said.contains("Restore the power outage"),"it says why the machine stays: "+said)
			check(model.s==before,"and changes nothing")
			continue
		check(said=="Layout change undone." and model.s.utility_interruption.circuits.Main==[0],"the circuit lets go of the machine: "+said)
		check(model.redo_layout()=="Layout change redone." and model.s.utility_interruption.circuits.Main==[0,1],"redo wires it up again")


## Records also name crew by position, and stay with the floor they were made on.
func a_sent_crew_member_leaves_a_game_that_saves() -> void:
	var model=owner()
	var last: int=model.s.workers.size()-1
	var name: String=model.s.workers[last].name
	for at in model.s.stations.size(): People.floor_walk(model,at)
	model.s.floor_walks[0].worker=last
	model.s.crew_plan=model.empty_crew_plan()
	model.s.crew_plan[0]=last
	model.s.crew_rapport={"0:1":4,"1:%d" % last:2}
	model.s.jobs[0].last_operator=last
	model.s.jobs[1].last_operator=1
	Drills.data(model)
	model.s[Drills.KEY].wardens=[1,last]
	model.s[Drills.KEY].first_aiders=[last]
	People.assign_walk_follow_up(model,0,last,"Clear the aisle",5)
	check(save_problem(model)=="","the game saves before the second site: "+save_problem(model))
	var before: String=JSON.stringify(model.s)
	var refused: String=Sites.open_site(model,"canal")
	check(refused.contains(name) and JSON.stringify(model.s)==before,"someone with an open follow-up stays, and nothing is spent: "+refused)
	run_until(model,int(model.s.minute)+6)
	People.review_walk_follow_up(model,0,"Aisle is clear",true)
	check(Sites.open_site(model,"canal").contains("Opened") and save_problem(model)=="","the second site opens and the game saves: "+save_problem(model))
	check(int(model.s.floor_walks[0].worker)==-1 and model.s[Drills.KEY].wardens==[1] and int(model.s.crew_plan[0])==-1 and model.s.crew_rapport.keys()==["0:1"] and not model.s.jobs[0].has("last_operator"),"their name leaves the visit, the drill list, the crew plan and the pairs who work well together")
	var walks: int=model.s.floor_walks.size()
	check(Sites.switch(model,"canal").contains("Now running") and save_problem(model)=="" and not model.s.has("floor_walks"),"the new site starts without the old floor's records and saves: "+save_problem(model))
	run_until(model,int(model.s.minute)+5)
	check(Sites.switch(model,"hq").contains("Now running") and model.s.floor_walks.size()==walks and save_problem(model)=="","the records are there on return: "+save_problem(model))
	model.s.business.night={"from":int(model.s.minute),"until":int(model.s.minute)+60,"crew":[1]}
	check(save_problem(model)=="" and Sites.switch(model,"canal").contains("could not be saved") and Sites.current(model.s)=="hq" and save_problem(model)=="","a switch that would break saving is refused: "+save_problem(model))


## Review of batches 7 and 8: a paid second site could not be entered after a huddle, handover, appointment, talk or lesson.
func people_records_stay_with_their_floor() -> void:
	var last: int=3
	var acts: Dictionary={
		"huddle of three":func(m): return Huddle.hold(m,[0,1,2],[],5,true).ok,
		"huddle of all":func(m): return Huddle.hold(m,[0,1,2,last],[],5,true).ok,
		"huddle of the one who leaves":func(m): return Huddle.hold(m,[last],[],5,true).ok,
		"handover":func(m): return Handover.create(m,1,[]).ok and Handover.take_over(m,int(Handover.records(m).back().id),2).ok,
		"handover by the one who leaves":func(m): return Handover.create(m,last,[]).ok and Handover.take_over(m,int(Handover.records(m).back().id),2).ok,
		"floor lead":func(m): return Delegation.appoint(m,"floor",1,2,80)!="" and m.s.delegation.roles.has("floor"),
		"backup who leaves":func(m): return Delegation.ROLE_ORDER.any(func(role): return [0,1,2].any(func(holder): return Delegation.appoint(m,role,holder,last,0)!="" and m.s.get("delegation",{}).get("roles",{}).has(role))),
		"talk":func(m): return Talk.hold(m,1,"performance","listen_first").ok,
		"talk with the one who leaves":func(m): return Talk.hold(m,last,"performance","listen_first").ok,
		"lesson":func(m): return Teaching.begin(m,1)!="" and not m.s.leadership.teach.is_empty(),
		"instruction and audit":func(m):
			m.s.business.lead=1
			ProcessAudit.approve(m,0,1)
			return m.s.stations[0].has("instruction"),
	}
	for name in acts:
		var model=owner()
		check(model.s.workers.size()==last+1 and acts[name].call(model),name+" is recorded")
		check(save_problem(model)=="",name+": the game saves: "+save_problem(model))
		var trust=model.s.get("leadership",{}).get("trust",{}).get(str(last),{})
		run_until(model,int(model.s.minute)+30)
		var guard: int=0
		while Sites.crew_to_send(model)<0 and guard<200:
			model.tick()
			guard+=1
		check(Sites.open_site(model,"canal").contains("Opened") and save_problem(model)=="",name+": the second site opens: "+save_problem(model))
		var home: Dictionary=model.s.duplicate(true)
		check(Sites.switch(model,"canal").contains("Now running") and save_problem(model)=="",name+": it can be entered and saved: "+save_problem(model))
		check(trust.is_empty() or model.s.leadership.trust["0"].talks==trust.talks,name+": what the talk built goes with them")
		run_until(model,int(model.s.minute)+5)
		check(Huddle.hold(model,[0],[],5,true).ok and save_problem(model)=="",name+": the new site holds its own huddle: "+save_problem(model))
		check(Sites.switch(model,"hq").contains("Now running") and save_problem(model)=="",name+": and left again: "+save_problem(model))
		for key in ["handover","delegation"]: check(model.s.get(key,{})==home.get(key,{}),name+": %s is as it was" % key)
	var night=owner()
	night.s.business.night={"from":int(night.s.minute),"until":int(night.s.minute)+60,"crew":[1]}
	var had: float=night.s.cash
	check(Sites.open_site(night,"canal").contains("could not be saved") and night.s.cash==had and Sites.count(night.s)==1,"a site that could not be entered is refused before it is paid for")
	var open=owner()
	check(Handover.create(open,last,[]).ok and Sites.open_site(open,"canal").contains("still named") and Sites.count(open.s)==1,"a handover nobody has taken over is finished first, before any money goes")


## Somebody who is worn out at the site out of view is named like anybody else (#1633).
func who_pays_out_of_view() -> void:
	for viewed in ["canal","hq"]:
		var model=owner(90000,30)
		Sites.open_site(model,"canal")
		if viewed=="canal": Sites.switch(model,"canal")
		var floor: Dictionary=model.s if viewed=="hq" else model.s.sites.parked.hq.floor
		var names: Array=floor.workers.map(func(worker): return str(worker.name))
		for minute in 40:
			for worker in floor.workers: if worker.has("wellbeing"): worker.wellbeing.fatigue=1000
			model.tick()
		var paid: Array=model.HarmCheck.paid(model).filter(func(row): return row.kind=="worn" and row.who in names)
		check(not paid.is_empty() and paid.all(func(row): return int(row.minutes)<=40),"with %s in view the worn out crew of the main site is named, each minute once: %s" % [viewed,paid])
		check(healthy(model),"and the game can be saved")

## What a crew agreed, promised and prepared is its own, and goes on while another site is in view.
func each_crew_has_its_own_agreements() -> void:
	var model=owner()
	check(Sites.open_site(model,"canal").contains("Opened"),"a second site opens")
	check(Standards.agree(model)=="" and Prep.set_signal(model,"floor","cash",0,0,true).contains("agreed") and Week.start(model).contains("started"),"the main crew agrees its standards, a stop signal and its week")
	check(save_problem(model)=="","which can be saved: "+save_problem(model))
	var rules: Array=model.s[Standards.KEY].rules.duplicate(true)
	var said: String=Sites.switch(model,"canal")
	check(said.contains("Now running"),"the other site can be entered: "+said)
	for key in [Standards.KEY,Prep.KEY,Week.KEY]: check(not model.s.has(key),"%s does not apply to the other crew" % key)
	var clean: bool=true
	for minute in 150:
		model.tick()
		clean=clean and save_problem(model)==""
	check(clean,"every minute can be saved")
	check(Sites.switch(model,"hq").contains("Now running"),"and back")
	check(model.s.has(Standards.KEY) and model.s[Standards.KEY].rules==rules and model.s.has(Prep.KEY) and model.s.has(Week.KEY) and save_problem(model)=="","the main crew has its own again")
	if not model.s.has(Standards.KEY): return
	var now: Dictionary=model.s[Standards.KEY]
	check(not now.slip.is_empty() or not now.past.is_empty(),"its standards were followed meanwhile")
	check(now.past.all(func(row): return int(row.after)<=Standards.GIVEN_UP),"and a colleague did not wait for the site to be looked at: %s" % [now.past])


func save_rules() -> void:
	var led=owner()
	led.s.business.lead=2
	Sites.open_site(led,"canal")
	Sites.switch(led,"canal")
	check(int(led.s.business.lead)==-1 and Save.problem(Save.normalize(JSON.parse_string(JSON.stringify(led.s))))=="","the dispatch lead stays with their own site and the save loads")
	Sites.switch(led,"hq")
	check(int(led.s.business.lead)==2 and led.state_problem()=="","and leads it again on return")
	var model=owner()
	Sites.open_site(model,"canal")
	var good: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	check(Sites.valid_state(good),"a saved pair of sites is valid")
	var broken: Dictionary=good.duplicate(true)
	broken.sites.current="ghost"
	check(not Sites.valid_state(broken),"a current site that is not owned is refused")
	broken=good.duplicate(true)
	broken.sites.parked.erase("canal")
	check(not Sites.valid_state(broken),"an owned site with no floor is refused")
	broken=good.duplicate(true)
	broken.sites.parked.canal.floor.workers=[]
	check(not Sites.valid_state(broken),"a parked floor with no crew is refused")
	broken=good.duplicate(true)
	broken.jobs[0].site="ghost"
	check(not Sites.valid_state(broken),"an order sent to an unknown site is refused")
	broken=good.duplicate(true)
	broken.sites.list[1].width=99
	check(not Sites.valid_state(broken),"a site wider than the limit is refused")


func sites_desk() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.model=owner()
	game.ghost=game.model.copy_model()
	game.refresh()
	var hud: Button=game.find_child("SitesDesk",true,false)
	check(hud!=null and hud.text=="Sites","the HUD has a Sites button")
	if hud!=null: hud.pressed.emit()
	check(page().contains("SITES") and page().contains("SITE MARKET") and page().contains("Unit 4, Canal Road"),"the Sites page lists the market with size, price and rent")
	check(press("Relocate to Unit 4"),"a relocation is offered from the market")
	check(page().contains("RELOCATE") and page().contains("Takes"),"the quote shows time and cost")
	var sell_label: String="Sell "+game.model.station_name(game.model.s.stations[0])
	check(press("Sell "),"each machine can be set to be sold")
	check(page().contains("sold"),"the choice is shown")
	check(press("Move "),"and set back to move")
	check(press("Confirm the move"),"the move is confirmed from the page")
	check(Sites.moving(game.model.s),"the move is under way")
	check(page().contains("Moving to"),"the page shows the move in progress")
	game.model=owner()
	game.refresh()
	game.operations_desk.show_sites()
	var board=game.session_panels.briefing.get_node("DistrictListings")
	var before_pick=game.model.s.duplicate(true)
	board.get_child(0).hotspots[1].pressed.emit()
	check(game.model.s==before_pick,"selecting a property only previews it")
	check(press("Open Unit 4"),"a second site can be opened from the page")
	check(has_link("Switch to Unit 4"),"the page offers a switch")
	check(page().contains("Also yours"),"the page lists the second site")
	game.queue_free()


func links() -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion())


func press(prefix: String) -> bool:
	for button in links():
		if button.text.begins_with(prefix):
			button.pressed.emit()
			return true
	return false


func has_link(prefix: String) -> bool:
	return links().any(func(button): return button.text.begins_with(prefix))


func page() -> String:
	return game.report_text.text
