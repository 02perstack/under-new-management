extends "res://tests/test_case.gd"
## #445: authorised work. Attendance, competence and authorisation stay separate for employees and
## contractors; work missing any of them is blocked with the reason; the record survives save and load.
const Model=preload("res://game/sim/simulation.gd")
const Authority=preload("res://game/sim/safety_authority.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	var m=Model.new()
	m.start_business(1)
	var station: int=0
	var kind: int=int(m.s.stations[station].kind)
	var skilled: int=-1
	var unskilled: int=-1
	for index in m.s.workers.size():
		if Model.qualified_for(m.s.workers[index],kind): skilled=index if skilled<0 else skilled
		else: unskilled=index if unskilled<0 else unskilled
	check(skilled>=0,"a worker holds the machine's process skill")
	if unskilled<0:
		unskilled=m.s.workers.size()-1 if skilled==0 else 0
		m.s.workers[unskilled].skills=[]
	var signer: int=[0,1,2].filter(func(i): return i!=skilled and i<m.s.workers.size())[0]
	var worker: Dictionary={"type":"worker","index":skilled}
	var row: Dictionary=Authority.check(m,worker,station,"hot_work")
	check(row.has("attending") and row.has("competent") and row.has("authorised"),"three answers shown separately")
	check(row.competent and not row.authorised and not row.allowed and row.reason.contains("not authorised"),"competent is not the same as authorised")
	var snapshot: String=JSON.stringify(m.s)
	check(Authority.start_work(m,worker,station,"hot_work").begins_with("Work blocked") and JSON.stringify(m.s)==snapshot,"unauthorised work is blocked with a reason and changes nothing")
	check(Authority.authorise(m,{"type":"worker","index":unskilled},station,"hot_work",signer).contains("no recorded competence"),"competence comes before authorisation")
	check(Authority.authorise(m,worker,station,"hot_work",skilled).contains("Another employee"),"nobody signs their own authorisation")
	check(Authority.authorise(m,worker,station,"hot_work",signer).contains("is authorised"),"a colleague authorises the competent worker")
	check(Authority.start_work(m,worker,station,"hot_work").begins_with("Work may start"),"present, competent and authorised work may start")
	check(not Authority.check(m,worker,station,"stored_energy").authorised,"authorisation is per work kind")
	# Contractors: same three answers; on site is their attendance.
	check(Authority.add_contractor(m,"Ola","Brightline Electrical",[kind]).contains("added"),"contractor added")
	var c: Dictionary={"type":"contractor","index":0}
	check(Authority.check(m,c,station,"hot_work").reason.contains("not signed in"),"a contractor not signed in is blocked for attendance")
	Authority.sign(m,0,true)
	check(Authority.check(m,c,station,"hot_work").reason.contains("not authorised"),"signed in and competent, still not authorised")
	check(Authority.authorise(m,c,station,"hot_work",signer).contains("is authorised") and Authority.check(m,c,station,"hot_work").allowed,"contractor authorised and allowed")
	var names: Array=Authority.board(m,station,"hot_work").map(func(r): return r.type)
	check(names.has("worker") and names.has("contractor"),"the board lists employees and contractors")
	check(Authority.revoke(m,c,station,"hot_work").contains("withdrawn") and not Authority.check(m,c,station,"hot_work").allowed,"withdrawn authorisation blocks again")
	# Save and load.
	check(Authority.valid_state(m.s) and Model.valid_systems(m.s),"state valid and registered")
	var copy=Model.new()
	copy.s=JSON.parse_string(JSON.stringify(m.s))
	check(Authority.valid_state(copy.s) and Authority.check(copy,worker,station,"hot_work").authorised,"authorisation survives save and load")
	copy.s[Authority.KEY].permits[0].kind="anything"
	check(not Authority.valid_state(copy.s) and not Model.valid_systems(copy.s),"corrupt authorisation rejected on load")
	repairs()
	planned_service()
	work_orders()
	var source: String=FileAccess.get_file_as_string("res://game/sim/safety_authority.gd")
	for banned in ["randf","randi","RandomNumberGenerator","shuffle"]: check(not source.contains(banned),"no random source: "+banned)
	for text in english(source): check(L.TABLES.any(func(t): return t.has(text)),"Spanish: "+text)
	if failures.is_empty(): print("Safety authority: %d checks, 0 failures." % checks)
	quit(1 if not failures.is_empty() else 0)

func broken_shop() -> Model:
	var m=Model.new()
	m.start_business(1)
	m.s.supply.spares=2
	m.s.stations[0].broken=true
	return m

## ACC-4043 (#445): a business that keeps authorisation records repairs a machine it signed for only with an authorised person here.
func repairs() -> void:
	var plain=broken_shop()
	var page_opened=broken_shop()
	Authority.data(page_opened)
	Authority.add_contractor(page_opened,"Ola","Brightline Electrical",[0])
	for m in [plain,page_opened]:
		check(m.service_station(0).begins_with("Repair started") and m.s.supply.spares==1,"without signed authorisations a repair starts as before")
	var m=broken_shop()
	var worker: Dictionary={"type":"worker","index":0}
	check(Authority.authorise(m,worker,1,"stored_energy",2).contains("is authorised") or Authority.authorise(m,{"type":"worker","index":1},1,"stored_energy",2).contains("is authorised"),"the record starts on another machine")
	Authority.authorise(m,worker,0,"hot_work",2)
	check(m.copy_model().service_station(0).begins_with("Repair started"),"a signature for another machine or another kind of work does not hold this repair")
	Authority.authorise(m,worker,0,"stored_energy",2)
	Authority.revoke(m,worker,0,"stored_energy")
	var before: String=JSON.stringify(m.s)
	var refused: String=m.service_station(0)
	check(refused.contains("nobody is authorised for it") and refused.contains("Authorised work") and JSON.stringify(m.s)==before,"the refusal names the way out and spends nothing: "+refused)
	check(m.service_station(0)==refused,"a hot work signature does not cover a repair")
	Authority.authorise(m,worker,0,"stored_energy",2)
	m.s.workers[0].personal_leave=[[0,220]]
	refused=m.service_station(0)
	check(refused.contains("yet. Mara is not signed in or not on shift."),"an authorised person who is away cannot take it: "+refused)
	m.s.workers[0].erase("personal_leave")
	var saved=Model.new()
	saved.s=JSON.parse_string(JSON.stringify(m.s))
	check(Model.valid_systems(saved.s) and saved.service_station(0).begins_with("Repair started"),"an authorised person lets the repair start, also after a load")
	# The last signature withdrawn does not bring back repairs by anyone; a save from before the rule keeps working as it did.
	var emptied=m.copy_model()
	for p in Authority.data(emptied).permits.duplicate(): Authority.revoke(emptied,{"type":p.type,"index":int(p.index)},int(p.station),str(p.kind))
	check(emptied.service_station(0).contains("nobody is authorised"),"withdrawing the last authorisation keeps the rule")
	var older=m.copy_model()
	for machine in older.s.stations: machine.erase("authorised_service")
	older.s.workers[0].skills=[1]
	check(Model.valid_systems(older.s) and older.service_station(0).begins_with("Repair started"),"an older save with permits repairs as before")
	older.s.stations[0].authorised_service="yes"
	check(not Authority.valid_state(older.s),"a damaged record is rejected")
	L.install()
	L.select_locale("es")
	for line in [refused,emptied.service_station(0),"Work order 3 waits for an authorised person."]: check(L.untranslated_parts(line).is_empty() and L.dynamic(line)!=line,"Spanish: "+L.dynamic(line))
	L.select_locale("en")

## A service planned ahead waits at its minute, says why once and starts when someone is authorised.
func planned_service() -> void:
	var m=Model.new()
	m.start_business(1)
	m.s.release_paused=true
	m.s.stations[0].authorised_service=true
	m.schedule_station_service(0,3)
	for minute in 6: m.tick()
	var said: Array=m.s.events.filter(func(line): return line.contains("nobody is authorised for it"))
	check(m.s.stations[0].has("planned_service") and int(m.s.stations[0].get("service_left",0))==0 and said.size()==1,"the planned service waits and says so once: "+str(m.s.events))
	Authority.authorise(m,{"type":"worker","index":0},0,"stored_energy",2)
	m.tick()
	check(int(m.s.stations[0].service_left)>0 and not m.s.stations[0].has("planned_service"),"it starts once someone is authorised")

## A maintenance work order: a service leaves the machine running while it waits; a breakdown repair waits before it spends.
func work_orders() -> void:
	var m=Model.new()
	m.start_business(1)
	m.s.release_paused=true
	m.s.supply.spares=1
	m.s.workers[3].role="maintenance"
	Maintenance.configure(m,{"restart_checks":["Guards closed"]})
	for at in [0,1]: m.s.stations[at].authorised_service=true
	Maintenance.plan(m,0,int(m.s.minute))
	m.s.stations[1].broken=true
	for minute in 3: m.tick()
	var orders: Array=m.s.maintenance.orders
	check(orders.size()==2 and orders.all(func(order): return order.waiting_for=="an authorised person" and order.state!="repair"),"both orders wait for an authorised person: "+str(orders))
	check(not m.s.stations[0].get("holds",{}).has("maintenance") and int(m.s.supply.spares)==1,"the working machine keeps running and no spare is used")
	check(m.service_station(0).contains("nobody is authorised") and m.validate_state(),"the machine button gives the same reason and the state is valid")
	for station in [0,1]:
		for index in m.s.workers.size():
			var person: Dictionary={"type":"worker","index":index}
			if Authority.competent(m,person,station): Authority.authorise(m,person,station,"stored_energy",3 if index!=3 else 0)
	for minute in 40: m.tick()
	check(orders.all(func(order): return order.waiting_for.is_empty() and order.state in ["repair","restart","closed"]),"authorised, both orders go ahead: "+str(orders))

## Player-visible sentences in a source: double-quoted literals that start with a capital and hold a space.
static func english(source: String) -> Array:
	var found: Array=[]
	var re:=RegEx.create_from_string("\"([A-Z%][^\"]* [^\"]*)\"")
	for hit in re.search_all(source):
		var text: String=hit.get_string(1)
		if not text.begins_with("res://") and text not in found: found.append(text)
	return found
