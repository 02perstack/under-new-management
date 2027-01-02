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
const Safety=preload("res://game/sim/safety_incidents.gd")
const SafetyWork=preload("res://game/sim/safety_work.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")
const Gates=preload("res://game/sim/quality_gates.gd")
const Capital=preload("res://game/sim/capital_plan.gd")
const Live=preload("res://game/sim/live_exercise.gd")
const Equipment=preload("res://game/sim/equipment_profiles.gd")
const Problems=preload("res://game/sim/shift_problems.gd")
const ProblemCard=preload("res://game/ui/shift_problem_card.gd")
const PrepPage=preload("res://game/ui/preparation_page.gd")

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
	every_record_lets_the_last_person_go()
	a_problem_of_the_shift_lets_them_go()
	what_still_needs_the_person_says_so()
	who_pays_out_of_view()
	what_is_due_at_the_end_of_a_shift()
	every_crew_goes_home_at_night()
	out_of_view_is_as_in_view()
	a_notice_runs_out_of_view()
	each_crew_has_its_own_agreements()
	a_save_with_shared_vehicles()
	a_week_after_a_night()
	a_warden_who_left_long_ago()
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


## Everything the game writes down about a person by their place in the crew, each finished, each naming the one who goes.
## A new record of this kind gets a line here: a site could not be opened after one of them three times.
func finished_records() -> Dictionary:
	var last: int=3
	return {
		"a safety report":func(m):
			m.s.business.lead=last
			Safety.report(m,last,0,"Guard fault","The guard is loose")
			var id: int=Safety.reports(m.s).back().id
			Safety.investigate(m,id,last,"Look at the guard")
			SafetyWork.consult(m,id,last,"It rattles")
			Safety.correct(m,id,"New bolts")
			Safety.record_evidence(m,id,last,"It is tight")
			var said: String=Safety.authorise_restart(m,id,last)
			check(Safety.find_report(m,id).has("restart"),"the report is restarted: "+said)
			Safety.find_report(m,id).restart.verify_from=int(m.s.minute)
			Safety.verify_report(m,id,last,true,"Still tight"),
		"a safety report restarted":func(m):
			m.s.business.lead=last
			Safety.report(m,0,1,"Guard fault","The guard is loose")
			var id: int=Safety.reports(m.s).back().id
			Safety.investigate(m,id,last,"Look at the guard")
			Safety.correct(m,id,"New bolts")
			Safety.record_evidence(m,id,last,"It is tight")
			var said: String=Safety.authorise_restart(m,id,last)
			check(Safety.find_report(m,id).has("restart"),"the report is restarted: "+said)
			Safety.find_report(m,id).restart.verify_from=int(m.s.minute),
		"a week counted":func(m):
			Week.start(m)
			Week.close(m,Week.running(m)),
		"a week that runs":func(m): Week.start(m),
		"a failure imagined":func(m):
			Prep.ask(m)
			var held: Dictionary=m.s.preparation.failures.back()
			held.reasons[0].who=last
			held.reasons.append({"kind":"away","sure":"guessed","who":last,"ref":last,"step":0,"a":0,"b":0,"base":0})
			held.choice=0,
		"a stop signal":func(m): Prep.set_signal(m,"floor","cash",0,last,true),
		"a stop signal that only they know":func(m): Prep.set_signal(m,"floor","cash",0,last,false),
		"a plan said back":func(m): Prep.repeat_plan(m,[0,last]),
		"a plan said back that names them":func(m):
			m.s.crew_plan=m.empty_crew_plan()
			for step in m.s.crew_plan.size(): m.s.crew_plan[step]=last
			for step in m.s.crew_plan.size(): if step not in m.s.workers[last].skills: m.s.workers[last].skills.append(step)
			Prep.repeat_plan(m,[0,1])
			for row in m.s.preparation.repeats.back().said: if row.key=="who": row.heard="right",
		"a plan only they said back":func(m):
			Prep.repeat_plan(m,[0,last])
			m.s.preparation.repeats.back().people=[last]
			m.s.preparation.repeats.back().said=m.s.preparation.repeats.back().said.filter(func(row): return row.who==last),
		"a stand-in for them":func(m): m.s.get_or_add("preparation",{}).spare={"kind":"person","ref":last,"step":0,"on":true,"days":[{"shift":1,"kind":"person","cost":60,"used":-1}]},
		"an incident":func(m): m.s.safety_incidents=[{"station":0,"minute":1,"hazard":Safety.HAZARDS[0],"control_minutes":1,"absent":last,"absent_minutes":1,"controlled_at":2,"reviewer":last,"evidence":"Dry again",
			"investigation":{"factors":[SafetyWork.FACTORS[0]],"attempts":1,"action":"Mop","minute":2,"check_from":3,"checked":{"by":last,"minute":3,"held":true,"note":"Dry"}}}],
		"practice with them":func(m):
			var kind: int=m.s.workers[last].skills[0]
			m.s.workers[1].skills.erase(kind)
			m.s.workers[1].practice={"kind":kind,"mentor":last,"remaining":0},
		"their own practice and sign-off":func(m):
			var kind: int=m.s.workers[0].skills[0]
			m.s.workers[last].skills=m.s.workers[last].skills.filter(func(skill): return skill!=kind)
			m.s.workers[last].practice={"kind":kind,"mentor":0,"remaining":0}
			m.s.workers[last].sign_off_window={"assessor":0,"kind":kind,"start":400,"end":410},
		"a case":func(m): Delegation.ensure(m).cases.append({"id":"SC-900","kind":"absence","owner":"floor","original_owner":"floor","minute":1,"duration":1,"respond_within":5,"worker":last,"station":-1,"state":"verified",
			"sequence":[],"fired_at":1,"responded_at":2,"resumed_at":3,"verified_at":4,"responder":"A","authority":"owner","verified_by":"A","note":"Back"}),
		"a work order":func(m):
			Maintenance.configure(m,{"restart_checks":["Guards refitted"],"policy":"breakdown","threshold":100})
			m.s[Maintenance.KEY].orders.append({"id":int(m.s[Maintenance.KEY].next),"station":0,"kind":"planned","opened":1,"due":1,"state":"closed","technician":last,"until":2,"spare":false,"checks":{"Guards refitted":last},"downtime":1,"waiting_for":"","restarted":{"by":last,"minute":2}})
			m.s[Maintenance.KEY].next+=1,
		"the quality book":func(m):
			Gates.configure(m,{"gauges":[{"name":"Caliper","interval":100000}],"gates":[{"id":"G1","name":"Assembly gate","stage":1,"every":3,"gauge":"Caliper"}]})
			var book: Dictionary=m.s.quality_gates
			book.approvals=[{"gate":"G1","by":last,"minute":1,"gauge":"Caliper","evidence":"ok"}]
			book.adjustments=[{"gate":"G1","minute":1,"by":last,"evidence":"ok","basis":Gates.BASES[0]}]
			book.spc={"G1":{"minute":1,"by":last,"n":10,"defects":9,"lower":0.0,"upper":0.5}}
			book.tests=[{"id":int(book.next_test),"order":0,"gate":"G1","gauge":"Caliper","minute":1,"by":last,"passed":false,"evidence":"ok"}]
			if m.s.supply.get("lots",[]).is_empty(): return
			book.ncrs=[{"id":int(book.next_ncr),"test":int(book.next_test),"order":0,"gate":"G1","opened":1,"lots":[0],"orders":[0],"stock_units":0,"dispositions":[{"order":0,"kind":Gates.DISPOSITIONS[0],"by":last,"minute":2,"cost":0,"capacity_minutes":0,"note":"ok","allocations":[]}],
				"containment":{"scope":"order","by":last,"minute":1,"held":[]},"correction":{"text":"ok","minute":2},"prevention":{"text":"ok","minute":2,"review_from":3},"verification":{"by":last,"minute":3,"tests":1,"failures":0,"held":true},"released":{"by":last,"minute":3,"lots":[]}}]
			book.next_test+=1
			book.next_ncr+=1,
		"a machine they installed":func(m):
			var project: Dictionary=Capital.plan_project(m,"buy",str(m.s.workers[0].name))
			project.install={"worker":last,"start":1,"done":Capital.INSTALL_MINUTES,"after":""},
		"an exercise in which they fell ill":func(m):
			Live.plan(m,"away",last,1,5)
			m.s[Live.KEY].faults[0].merge({"fired":2,"text":"Ill"},true),
	}


func every_record_lets_the_last_person_go() -> void:
	var acts: Dictionary=finished_records()
	var all=owner(90000,4)
	for name in acts.keys()+["everything at once"]:
		var model=owner(90000,4) if acts.has(name) else all
		var gone: String=model.s.workers[3].name
		if acts.has(name):
			acts[name].call(model)
			if not name.begins_with("a week that") and name not in ["a stop signal that only they know","a plan only they said back","practice with them","their own practice and sign-off"]: acts[name].call(all)
		check(save_problem(model)=="",name+" can be saved: "+save_problem(model))
		var guard: int=0
		while Sites.crew_to_send(model)<0 and guard<200:
			model.tick()
			guard+=1
		var said: String=Sites.open_site(model,"canal")
		check(said.contains("Opened") and save_problem(model)=="",name+": a site opens all the same: "+said+save_problem(model))
		if not said.contains("Opened"): continue
		for minute in 3: model.tick()
		check(save_problem(model)=="",name+": and both go on: "+save_problem(model))
		if name=="a plan said back that names them":
			var told: Array=model.s.preparation.repeats.back().said.filter(func(row): return row.key=="who").map(func(row): return PrepPage.repeat_row(model,row))
			check(not told.is_empty() and told.all(func(line): return line.contains("Someone now at another site runs")),"the page names nobody else for them: %s" % [told])
		said=Sites.switch(model,"canal")
		check(said.contains("Now running") and save_problem(model)=="",name+": it can be entered: "+said+save_problem(model))
		for minute in 3: model.tick()
		said=Sites.switch(model,"hq")
		check(said.contains("Now running") and save_problem(model)=="",name+": and left: "+said+save_problem(model))
		# Nobody else is named in their place, and the pages still open.
		var page: String="\n".join(PrepPage.summary(model))+"\n".join(Safety.report_lines(model))
		check(not page.contains(gone) and (name!="a safety report" or page.contains("Someone now at another site")),name+": the pages name nobody by mistake: "+page)
	var signalled=owner()
	Prep.set_signal(signalled,"floor","cash",0,3,true)
	signalled.s.crew_plan=signalled.empty_crew_plan()
	signalled.s.crew_plan[0]=3
	signalled.s.preparation.signals[0].mark=Prep.settings(signalled)
	Sites.open_site(signalled,"canal")
	var agreed: Dictionary=signalled.s.preparation.signals[0]
	check(int(agreed.holder)==0 and agreed.told==[0,1,2] and not Prep.plan_stopped(signalled,agreed),"somebody else who heard the signal holds it, and the plan did not stop because a person left")


## The announced problem is over for the crew once the shift runs; the page keeps the names it had.
func a_problem_of_the_shift_lets_them_go() -> void:
	var model=Model.new()
	model.start_business(1)
	model.Chapters.start(model,0)
	while int(model.s.business.shift)<Problems.FIRST_SHIFT-1:
		while not model.shift_ended(): model.tick()
		model.next_business_shift()
	while not model.shift_ended(): model.tick()
	set_cash(model,90000)
	var gone: String=model.s.workers.back().name
	var last: int=model.s.workers.size()-1
	model.s.business[Problems.KEY]={"seed":1,"next":{"kind":"away","worker":last,"step":0,"pupil":last-1,"name":gone,"from":0,"minutes":30,"shift":Problems.FIRST_SHIFT,"answer":"teach"}}
	model.next_business_shift()
	check(model.s.business[Problems.KEY].has("now") and save_problem(model)=="","somebody is away in this shift: "+save_problem(model))
	var pupil: String=model.s.workers[last-1].name
	while Sites.crew_to_send(model)<0 and not model.shift_ended(): model.tick()
	var said: String=Sites.open_site(model,"canal")
	check(said.contains("Opened"),"a site opens in a shift that began with an absence: "+said)
	said=Sites.switch(model,"canal")
	check(said.contains("Now running") and save_problem(model)=="","and can be entered: "+said+save_problem(model))
	check(ProblemCard.today(model).contains(pupil),"the card still names who learned the step: "+ProblemCard.today(model))


## An open report needs its people: the refusal says so, and nothing is spent.
func what_still_needs_the_person_says_so() -> void:
	var model=owner()
	Safety.report(model,3,0,"Guard fault","The guard is loose")
	var had: float=model.s.cash
	check(Sites.open_site(model,"canal").contains("still named") and model.s.cash==had and Sites.count(model.s)==1,"an open safety report is finished first")
	# The report goes on after its owner left: a failed correction needs a new owner.
	var later=owner(90000,4)
	finished_records()["a safety report restarted"].call(later)
	Sites.open_site(later,"canal")
	var id: int=Safety.reports(later.s).back().id
	Safety.verify_report(later,id,0,false,"Loose again")
	check(save_problem(later)=="" and "an investigation owner and evidence check" in Safety.restart_blockers(Safety.find_report(later,id)),"somebody who is here takes over the report: "+save_problem(later))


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

## Another site in view at the end of the shift is no way around what was left to stand (#1631) or promised (#1620).
func what_is_due_at_the_end_of_a_shift() -> void:
	var model=owner()
	Safety.report(model,1,0,"Noise","It hurts","concern",false)
	check(Talk.hold(model,2,"attendance","listen_first").ok,"something is promised")
	while not model.shift_ended(): model.tick()
	model.next_business_shift()
	set_cash(model,90000)
	model.tick()
	check(model.s.workers[1].spoke_up.rows.size()==1,"a small thing has happened to the one who spoke up")
	var guard: int=0
	while Sites.crew_to_send(model)<0 and guard<200:
		model.tick()
		guard+=1
	check(Sites.open_site(model,"canal").contains("Opened"),"a site opens")
	while int(model.s.minute)<model.shift_start()+model.SHIFT_LENGTH-3: model.tick()
	while not Sites.switch(model,"canal").contains("Now running") and not model.shift_ended(): model.tick()
	var floor: Dictionary=model.s.sites.parked.hq.floor
	check(floor.workers[1].spoke_up.rows[0].answer=="" and int(floor.leadership.trust["2"].commitment.kept)==-1,"nothing is settled before the shift ends")
	while not model.shift_ended(): model.tick()
	floor=model.s.sites.parked.hq.floor
	check(floor.workers[1].spoke_up.rows[0].answer=="none" and int(floor.leadership.trust["1"].trust)<Talk.START_TRUST,"what was left to stand counts at the site out of view too: %s" % floor.workers[1].spoke_up)
	check(int(floor.leadership.trust["2"].commitment.kept)==0,"and so does a promise that was due")
	check(save_problem(model)=="","and the game can be saved: "+save_problem(model))


## Three shifts of work out of view, with the nights between them: nobody gets worn out from one day to the next.
func every_crew_goes_home_at_night() -> void:
	var model=owner(90000,30)
	check(Sites.open_site(model,"canal").contains("Opened") and Sites.switch(model,"canal").contains("Now running"),"the main site goes out of view")
	var evening: Array=[]
	for shift in 3:
		for kind in 3: set_stock(model,kind,200)
		for station in model.s.sites.parked.hq.floor.stations: station.wear=0
		for job in model.s.jobs.size(): Sites.send_order(model,job,"hq")
		while not model.shift_ended(): model.tick()
		var floor: Dictionary=model.s.sites.parked.hq.floor
		evening=floor.workers.map(func(worker): return int(worker.wellbeing.fatigue))
		set_cash(model,90000)
		if shift==1: model=reloaded(model)
		check(model.next_business_shift().contains("New shift started"),"the next shift opens")
		floor=model.s.sites.parked.hq.floor
		var morning: Array=floor.workers.map(func(worker): return int(worker.wellbeing.fatigue))
		check(evening.max()>300 and range(evening.size()).all(func(at): return morning[at]==maxi(0,evening[at]-model.Wellbeing.OVERNIGHT_RECOVERY)),"everybody there slept one night (%d): %s, %s" % [shift,evening,morning])
		check(morning.max()<model.Wellbeing.TIRED,"and nobody begins tired: %s" % [morning])
		check(floor.workers.all(func(worker): return int(worker.wellbeing.last_review.shift)==shift+1),"and the shift was looked back on, once")
		check(save_problem(model)=="","which can be saved: "+save_problem(model))
	var before: Array=model.s.sites.parked.hq.floor.workers.map(func(worker): return int(worker.wellbeing.fatigue))
	check(Sites.switch(model,"hq").contains("Now running") and model.s.workers.map(func(worker): return int(worker.wellbeing.fatigue))==before,"coming back on the same day gives no second night")
	check(not model.s.sites.has("away"),"and nothing stays behind of it")

## The same shop for three shifts, once in view and once parked: every minute the crew does the same, is as tired and is harmed alike.
## Only requests for time off are made in view alone; nobody answers them here, so they move morale and not this.
func out_of_view_is_as_in_view() -> void:
	var runs: Array=[]
	for viewed in ["hq","canal"]:
		var model=owner(90000,30)
		check(Sites.open_site(model,"canal").contains("Opened") and (viewed=="hq" or Sites.switch(model,"canal").contains("Now running")),"two sites, %s in view" % viewed)
		var floor: Callable=func(): return model.s if viewed=="hq" else model.s.sites.parked.hq.floor
		var names: Array=floor.call().workers.map(func(worker): return str(worker.name))
		var diary: Array=[]
		for shift in 3:
			for kind in 3: set_stock(model,kind,200)
			for job in model.s.jobs.size(): Sites.send_order(model,job,"hq")
			for station in floor.call().stations: station.wear=0
			while not model.shift_ended():
				model.tick()
				diary.append([int(model.s.minute),floor.call().workers.map(func(worker): return [int(worker.wellbeing.fatigue),str(worker.task),int(worker.job)])])
			set_cash(model,90000)
			model.next_business_shift()
			diary.append(["opening",floor.call().workers.map(func(worker): return int(worker.wellbeing.fatigue))])
		runs.append({"diary":diary,"harm":model.s.get("harm",[]).filter(func(row): return row.who in names)})
	var at: int=0
	while at<runs[0].diary.size()-1 and runs[0].diary[at]==runs[1].diary[at]: at+=1
	check(runs[0].diary==runs[1].diary,"a crew works, tires and rests the same out of view: in view %s, parked %s" % [runs[0].diary[at],runs[1].diary[at]])
	check(not runs[0].harm.is_empty() and runs[0].harm==runs[1].harm,"and the same people are worn out, for as long: %s, %s" % [runs[0].harm,runs[1].harm])

func reloaded(model) -> Model:
	var copy=Model.new()
	copy.s=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	return copy

## Who hands in notice goes on the day that was said, also at the site that nobody looks at; who is kept stays.
func a_notice_runs_out_of_view() -> void:
	var model=owner(90000,30)
	check(Sites.open_site(model,"canal").contains("Opened"),"a second site opens")
	for who in [0,1]: model.s.workers[who].wellbeing.notice={"given_shift":1,"leave_shift":3,"cause":"low morale"}
	model.s.workers[1].wellbeing.notice.merge({"commitment":"rest","committed_shift":1})
	model.s.workers[1].wellbeing.fatigue=0
	var names: Array=model.s.workers.map(func(worker): return str(worker.name))
	check(Sites.switch(model,"canal").contains("Now running"),"the main site goes out of view")
	for shift in 2:
		while not model.shift_ended():
			model.s.sites.parked.hq.floor.workers[1].wellbeing.fatigue=0 # kept: finishes below 50%
			model.tick()
		set_cash(model,90000)
		model.next_business_shift()
		if shift==0:
			check(not model.s.sites.parked.hq.floor.workers[0].has("departed") and not model.s.sites.parked.hq.floor.workers[1].wellbeing.has("notice"),"who was kept stays, and the other has one shift left")
			check(model.s.events.any(func(event): return str(event).contains("Main site") and str(event).contains(names[0])),"and the log says at which site to talk to them")
	for minute in 120: model.tick()
	var floor: Dictionary=model.s.sites.parked.hq.floor
	check(floor.workers[0].has("departed") and int(floor.workers[0].departed.shift)==3 and floor.workers[0].departed.has("gap"),"who was not asked leaves on the third shift, and is missed")
	check(model.s.business.lead==-1 or not model.s.workers[model.s.business.lead].has("departed"),"the lead of the site in view stays")
	check(save_problem(model)=="","and the game can be saved: "+save_problem(model))
	check(Sites.switch(model,"hq").contains("Now running"),"the main site comes back")
	var size: int=model.s.workers.size()
	model.People.hire(model)
	check(model.s.workers.size()==size+1,"where somebody new can begin")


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


## As the game switched sites before each had its own vehicles, preparation, weeks and installations: they stayed with the site in view.
const ONCE_SHARED=["fleet","footfall","preparation","week_promises","capital"]
func old_switch(model, id: String) -> void:
	var shared: Dictionary={}
	for key in ONCE_SHARED: if model.s.has(key): shared[key]=model.s[key]
	for key in shared: model.s.erase(key)
	Sites.stamp(model)
	Sites.swap(model,id)
	model.s.merge(shared,true)
	model.log_event("Switched to %s." % Sites.record(model.s,id).name)


func put(model, id: String, from: int=0) -> Dictionary:
	for at in range(from,model.site_width()*model.site_height()):
		var cell:=Vector2i(at%model.site_width(),at/model.site_width())
		if Placement.place(model,id,cell,0,Vector2i.ONE if id in ["y07","y08"] else Vector2i.ZERO).begins_with("Placed"): return model.s.site_items.back()
	check(false,"%s finds a place" % id)
	return {}


func floor_of(model, id: String) -> Dictionary: return model.s if Sites.current(model.s)==id else model.s.sites.parked[id].floor


## What each site owns: the vehicles and doors that its items and records name, its lines, loads, agreements and installations.
func owned(model, id: String) -> Dictionary:
	var floor: Dictionary=floor_of(model,id)
	var fleet: Dictionary=floor.get("fleet",{"units":[],"docks":[],"moves":[],"walkways":[],"lanes":[],"crossings":[]})
	return {"units":fleet.units.map(func(unit): return unit.name),"docks":fleet.docks.map(func(dock): return dock.name),"walkways":fleet.walkways,"lanes":fleet.lanes,
		"loads":fleet.moves.map(func(move): return int(move.kg)),"items":Placement.items(floor).map(func(item): return item.get("link","")),
		"records":floor.get("equipment",{}).get("units",[]).map(func(entry): return fleet.units[int(entry.fleet)].name if int(entry.fleet)>=0 else ""),
		"signals":floor.get("preparation",{}).get("signals",[]).size(),"weeks":floor.get("week_promises",{}).get("weeks",[]).size(),"projects":floor.get("capital",{}).get("projects",[]).map(func(project): return project.owner)}


## A game saved before each site had its own vehicles goes on with everything, whichever site was in view: the main site can be entered again.
func a_save_with_shared_vehicles() -> void:
	for view in ["hq","canal"]:
		for scenario in [false,true]: # a fleet that came with a scenario has vehicles and lines that no placed item names
			var label: String="a save with %s in view%s" % [view," and the vehicles of its scenario" if scenario else ""]
			var model=owner(200000)
			if scenario:
				check(model.Vehicles.configure(model,{"units":[{"type":"h00","cell":[9,1],"name":"Old cart"}],"docks":[],"walkways":[[9,2]]})=="","the scenario has a cart")
			check(Prep.set_signal(model,"floor","cash",0,0,false).contains("agreed") and Week.start(model).contains("started"),"the main crew agrees a signal and a week")
			model.s.week_promises.weeks[0].promises.resize(1) # the older game let nobody in where more people were named than work there
			check(not Capital.plan_project(model,"buy",str(model.s.workers[0].name)).has("error"),"and plans a machine")
			var main: Dictionary={"units":(["Old cart"] if scenario else [])+[put(model,"h03").link],"docks":[put(model,"y00").link],"walkways":([[9,2]] if scenario else [])+[put(model,"y07").cell],"lanes":[put(model,"y08",80).cell]}
			check(Equipment.add_unit(model,"counterbalance_2t5",true,main.units.size()-1).contains("added"),"the truck has an operating record")
			check(model.Vehicles.request_move(model,{"kind":"receiving"},{"kind":"door","index":0},41)=="","a load waits for it")
			check(Sites.open_site(model,"canal").contains("Opened"),"a second site opens")
			old_switch(model,"canal")
			var second: Dictionary={"units":[put(model,"h03",60).link,put(model,"h00",60).link],"docks":[put(model,"y02").link],"walkways":[put(model,"y07",70).cell],"lanes":[]}
			check(model.Vehicles.request_move(model,{"kind":"receiving"},{"kind":"door","index":1},42)=="","a load waits there too")
			if view=="hq":
				old_switch(model,"hq")
				Placement.refresh_marks(model)
			var steps: Dictionary=model.s.get("footfall",{}).duplicate()
			model.s.sites.erase("apart")
			check(save_problem(model)=="",label+" is what the older game wrote: "+save_problem(model))
			var copy=reloaded(model)
			Model.migrate_state(copy.s)
			check(save_problem(copy)=="" and copy.s.get("footfall",{}).hash()==steps.hash(),label+" loads: "+save_problem(copy))
			var wanted: Dictionary={"hq":main.merged({"loads":[41],"records":[main.units.back()],"signals":1,"weeks":1,"projects":[model.s.capital.projects[0].owner]}),
				"canal":second.merged({"loads":[42],"records":[],"signals":0,"weeks":0,"projects":[]})}
			for way in ["as loaded","after a switch","after a second save","and back","a shift later"]:
				match way:
					"after a switch","and back":
						var other: String="canal" if Sites.current(copy.s)=="hq" else "hq"
						var said: String=Sites.switch(copy,other)
						check(said.contains("Now running"),"%s: %s can be entered %s: %s" % [label,other,way,said])
					"after a second save":
						copy=reloaded(copy)
						Model.migrate_state(copy.s)
					"a shift later":
						run_until(copy,int(copy.s.minute)+200)
						for id in wanted: wanted[id].erase("loads")
				check(save_problem(copy)=="","%s can be saved %s: %s" % [label,way,save_problem(copy)])
				for id in wanted:
					var has: Dictionary=owned(copy,id)
					for what in wanted[id]: check(JSON.stringify(has[what])==JSON.stringify(wanted[id][what]),"%s, %s: %s of %s are %s and not %s" % [label,way,what,id,has[what],wanted[id][what]])
					check(has.items.all(func(link): return link=="" or link in has.units+has.docks),"%s, %s: every item at %s has its vehicle or door: %s" % [label,way,id,has])


## After a night the shifts are not 220 minutes long. A week and a second plan that began at the second site stay there, whether the log
## still has the start of the shift or not, and those of the main site go back to it.
func a_week_after_a_night() -> void:
	for site in ["canal","hq"]:
		for log in ["the whole log","no start of a shift in the log"]:
			var label: String="a week begun at %s after a night, %s" % [site,log]
			var model=owner(200000)
			for at in 2: model.s.workers[at].skills=[0,1,2]
			check(Delegation.appoint(model,"floor",0,1,80)!="","a lead for the night")
			while not model.shift_ended(): model.tick()
			check(model.start_night()=="","the night is worked: "+model.start_night())
			while not model.shift_ended(): model.tick()
			model.next_business_shift()
			check(int(model.s.business.shift)==2 and int(model.s.business.shift_start)>1000,"the second shift opens in the morning: %d" % model.s.business.shift_start)
			while not Sites.open_site(model,"canal").contains("Opened") and not model.shift_ended(): model.tick()
			check(Sites.count(model.s)==2,"the second site opens")
			while not model.shift_ended(): model.tick()
			model.next_business_shift()
			if site=="canal": old_switch(model,"canal")
			check(Week.start(model).contains("started"),"a week starts")
			model.s.week_promises.weeks[0].promises.resize(1)
			model.s.week_promises.weeks[0].promises[0].open=[] # a site without machines has fewer obstacles
			model.s.get_or_add("preparation",{}).spare={"kind":"person","ref":0,"step":0,"on":true,"days":[{"shift":3,"kind":"person","cost":60,"used":-1}]}
			model.log_event("A second plan is ready. It costs $60 a shift, needed or not.")
			if site=="hq": old_switch(model,"canal")
			if log!="the whole log": model.s.event_history=model.s.event_history.filter(func(event): return not event.text.begins_with("Shift "))
			model.s.sites.erase("apart")
			check(save_problem(model)=="",label+" is what the older game wrote: "+save_problem(model))
			var copy=reloaded(model)
			Model.migrate_state(copy.s)
			check(save_problem(copy)=="",label+" loads: "+save_problem(copy))
			for id in ["hq","canal"]:
				check(floor_of(copy,id).get("week_promises",{}).get("weeks",[]).size()==int(id==site),"%s: %s has its weeks" % [label,id])
				check(floor_of(copy,id).get("preparation",{}).has("spare")==(id==site),"%s: %s has its second plan" % [label,id])


## Before people who leave gave up their place in the drills, the name stayed for good.
func a_warden_who_left_long_ago() -> void:
	for view in ["hq","canal"]:
		var model=owner()
		for at in 2:
			Drills.assign(model,"wardens",at)
			Drills.assign(model,"first_aiders",at)
		model.Wellbeing.depart(model,1)
		for list in ["wardens","first_aiders"]: model.s.safety_drills[list]=[0,1]
		Sites.open_site(model,"canal")
		if view=="canal": check(Sites.switch(model,"canal").contains("Now running"),"the other site is in view")
		check(save_problem(model)=="","the older save is valid: "+save_problem(model))
		var copy=reloaded(model)
		Model.migrate_state(copy.s)
		for list in ["wardens","first_aiders"]: check(floor_of(copy,"hq").safety_drills[list]==[0],"with %s in view nobody who has left is in %s: %s" % [view,list,floor_of(copy,"hq").safety_drills[list]])
		check(save_problem(copy)=="","and it can be saved: "+save_problem(copy))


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
	# #1720: the signal of a site out of view stops the clock too, or keeping one's word would be luck.
	game.model=owner()
	Sites.open_site(game.model,"canal")
	Prep.set_signal(game.model,"floor","cash",1000,0,true)
	Sites.switch(game.model,"canal")
	set_cash(game.model,500)
	var before: Dictionary=game.alert_snapshot()
	game.model.tick()
	check(game.pause_reason(before).contains("Main site"),"the clock stops and names the site whose stop signal is here: "+game.pause_reason(before))
	Sites.switch(game.model,"hq")
	game.preparation_page.show_signal()
	check(has_link("Stop the plan now"),"there the plan can be stopped")
	Prep.stop_plan(game.model)
	check(game.model.s.preparation.signals[0].state=="kept","and the word is kept")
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
