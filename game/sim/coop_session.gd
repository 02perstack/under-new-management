extends RefCounted

## #209: the one authority of a shared factory. Two to six players run one company: each has a duty of their own, and
## what concerns everybody (starting the clock, the next shift, the expansion) needs a second player who agrees.
## No network here: game/coop_host.gd carries requests to handle(). Every request is untrusted, a refusal changes
## nothing, and a command that is sent again after a lost reply has no second effect.

const Model=preload("res://game/sim/simulation.gd")
const Units=preload("res://game/sim/units.gd")
const People=preload("res://game/sim/people.gd")
const Problems=preload("res://game/sim/shift_problems.gd")
const Store=preload("res://game/sim/market_session.gd")
const VERSION=1
const MAX_PLAYERS=6
const MAX_ID=40
const KEPT_RECEIPTS=200
const KEPT_LINES=12
## What each duty may do. More than three players share the duties, fewer take more than one.
const DUTIES={"floor":["build","move","sell"],"supply":["buy","spare","service"],"crew":["hire","train","limit"]}
## What needs a second player.
const SHARED=["start","next","expand","bridge","answer"]
const MINUTES_PER_SECOND=2.0
## The clock stops when no player has looked for this long.
const AWAY_MS=15000

var model
var codes: Array=[]
var watch_code: String=""
var running: bool=false
## The open question to the others: {n, by, what, answer}; empty without one.
var proposal: Dictionary={}
var proposals: int=0
var receipts: Dictionary={}
## What was done and by whom, the newest first: {by, text}. `text` is the simulation's own sentence, or the id of a shared decision.
var done: Array=[]
var store:=Store.new()
var seen: Dictionary={}
var owed: float=0.0

## Opens the factory saved in `path`, or starts one there. Returns the session, or why it could not (a String).
static func open(path: String, players: int=2, difficulty: int=1):
	var session=new()
	session.store.folder=path
	if FileAccess.file_exists(path.path_join("factory.save")):
		return session if session.restore() else "The saved session cannot be read. Choose another folder to start a new one."
	if players<2 or players>MAX_PLAYERS: return "A shared factory needs 2 to 6 players."
	if difficulty<0 or difficulty>2: return "The difficulty is 0, 1 or 2."
	if DirAccess.make_dir_recursive_absolute(path)!=OK: return "The session folder cannot be made."
	session.model=Model.new()
	session.model.start_business(0,difficulty,true)
	for i in players: session.codes.append(Store.new_code(5))
	session.watch_code=Store.new_code(5)
	return session if session.save() else session.store.save_problem

func duties(player: int) -> Array:
	var names: Array=DUTIES.keys()
	if codes.size()>=names.size(): return [names[player%names.size()]]
	return range(names.size()).filter(func(i): return i%codes.size()==player).map(func(i): return names[i])

func here(player: int) -> bool: return seen.has(player) and Time.get_ticks_msec()-int(seen[player])<AWAY_MS

static func refuse(reason: String) -> Dictionary: return {"ok":false,"reason":reason}

## A request is {"code", "action": "view" | "do" | "propose" | "reply" | "stop", "id", ...}.
func handle(request) -> Dictionary:
	if not request is Dictionary or not request.get("code") is String or not request.get("action") is String:
		return refuse("The request needs a code and an action.")
	if request.code==watch_code:
		return view(-1) if request.action=="view" else refuse("You are watching. Only players can change the factory.")
	var player: int=codes.find(request.code)
	if player<0: return refuse("This join code is not in this session.")
	seen[player]=Time.get_ticks_msec()
	if request.action=="view": return view(player)
	var id=request.get("id")
	if not id is String or id.is_empty() or id.length()>MAX_ID: return refuse("A command needs an id.")
	var key: String="%d:%s" % [player,id]
	var asked: String=JSON.stringify(request)
	if receipts.has(key): return receipts[key].reply if receipts[key].asked==asked else refuse("This command id was already used for another change.")
	var before: Array=[model.s.duplicate(true),running,proposal,proposals,done.duplicate()]
	var problem: String=""
	match request.action:
		"do": problem=act(player,request)
		"propose": problem=propose(player,request)
		"reply": problem=reply(player,request)
		"stop":
			problem="" if running else "The clock is not running."
			running=false
		_: problem="A player can look, act, propose, answer and stop the clock."
	if not problem.is_empty(): return refuse(problem)
	var answer: Dictionary={"ok":true}
	receipts[key]={"asked":asked,"reply":answer}
	while receipts.size()>KEPT_RECEIPTS: receipts.erase(receipts.keys()[0])
	if save(): return answer
	receipts.erase(key)
	model.s=before[0]
	running=before[1]
	proposal=before[2]
	proposals=before[3]
	done=before[4]
	return refuse("The host could not save this. Nothing was changed.")

func note(player: int, text: String) -> void:
	done.push_front({"by":player+1,"text":text})
	if done.size()>KEPT_LINES: done.resize(KEPT_LINES)

static func tile(value) -> bool: return value is Array and value.size()==2 and value.all(func(part): return Units.whole(part,0,999))

## The machine that stands on this tile. Players name a machine by its place, so a list that moved on cannot hit another one.
func machine_at(value) -> int:
	if not tile(value): return -1
	return model.s.stations.find_custom(func(station): return Vector2i(int(value[0]),int(value[1])) in model.station_cells(station))

## One player's own change. The simulation's rules decide; what it says without changing anything is the refusal.
func act(player: int, request: Dictionary) -> String:
	var what=request.get("what")
	if not what is String or not duties(player).any(func(duty): return what in DUTIES[duty]): return "That is another player's duty."
	var machine: int=machine_at(request.get("at"))
	if what in ["move","sell","service"] and machine<0: return "There is no machine on that tile any more. Look again."
	var before: Dictionary=model.s.duplicate(true)
	var said: String=""
	match what:
		"build","move":
			var to=request.get("to")
			if not tile(to) or not Units.whole(request.get("turn",0),0,3): return "Choose a tile on the floor."
			var kind=model.s.stations[machine].kind if what=="move" else request.get("kind")
			if not Units.whole(kind,0,Model.PRICES.size()-1): return "Choose a machine from the list."
			said=model.place(int(kind),Vector2i(int(to[0]),int(to[1])),machine if what=="move" else -1,int(request.get("turn",0)))
		"sell": said=model.dismantle_station(machine)
		"service": said=model.service_station(machine)
		"spare": said=model.buy_spare()
		"buy":
			if not Units.whole(request.get("kind"),0,Model.MATERIALS.size()-1) or not Units.whole(request.get("supplier"),0,Model.SUPPLIERS.size()-1): return "Choose a valid material and supplier."
			said=model.buy_material(int(request.kind),int(request.supplier))
		"hire": said=People.hire(model)
		"train":
			if not Units.whole(request.get("person"),0,model.s.workers.size()-1): return "Choose a person."
			said=model.train(int(request.person))
		"limit":
			if not Units.whole(request.get("to"),Model.MIN_WIP_CAP,Model.MAX_WIP_CAP): return "Choose a limit from the list."
			model.set_wip_cap(int(request.to))
			said="Orders on the floor at once: %d." % int(request.to)
	if model.s==before: return said if what!="limit" else "That is the limit already."
	note(player,said if not said.begins_with("Layout updated") else str(model.s.events[0]).get_slice("  ",1))
	return ""

func fits(what: String) -> String:
	match what:
		"start": return "The clock is running." if running else ("The shift is over. Propose the next one." if model.shift_ended() else "")
		"next": return "" if model.shift_ended() else "Finish the current shift first."
	return ""

func propose(player: int, request: Dictionary) -> String:
	var what=request.get("what")
	var answer=request.get("answer","")
	if not what is String or not what in SHARED or not answer is String or answer.length()>MAX_ID: return "Choose a shared decision from the list."
	if not proposal.is_empty(): return "Answer the open question first."
	var problem: String=fits(what)
	if not problem.is_empty(): return problem
	proposals+=1
	proposal={"n":proposals,"by":player+1,"what":what,"answer":answer}
	return ""

## The others say yes or no; whoever asked can take the question back. One yes carries it out.
func reply(player: int, request: Dictionary) -> String:
	if proposal.is_empty() or not Units.whole(request.get("proposal"),proposal.n,proposal.n) or not request.get("yes") is bool: return "That question is closed. Look again."
	if request.yes and proposal.by==player+1: return "Another player has to agree."
	var asked: Dictionary=proposal
	proposal={}
	if not request.yes: return ""
	var problem: String=carry_out(asked)
	# What the rules refuse closes the question too, and everybody can read why.
	note(asked.by-1,problem if not problem.is_empty() else "agreed:"+asked.what)
	return ""

func carry_out(asked: Dictionary) -> String:
	var problem: String=fits(asked.what)
	if not problem.is_empty(): return problem
	if asked.what=="start":
		running=true
		return ""
	var before: Dictionary=model.s.duplicate(true)
	var said: String=""
	match asked.what:
		"next": said=model.next_business_shift()
		"expand": said=model.fund_expansion()
		"bridge": said=model.request_bridge_funding()
		"answer": said=Problems.choose(model,asked.answer)
	return said if model.s==before else ""

## The factory's clock. It stops by itself at the end of the shift and when nobody is looking.
func step(seconds: float) -> void:
	if not running: return
	if not range(codes.size()).any(here): running=false
	owed=minf(owed+seconds*MINUTES_PER_SECOND,10.0)
	while running and owed>=1.0:
		owed-=1.0
		model.tick()
		if model.shift_ended(): running=false
		elif model.s.minute%30==0: save()
	if not running: save()

func save() -> bool:
	return store.write("factory.save",{"version":Store.VERSION,"coop":VERSION,"codes":codes,"watch":watch_code,"state":model.s,"proposal":proposal,"proposals":proposals,"receipts":receipts,"done":done})

## A factory reopens with its clock stopped, its codes and its open question.
func restore() -> bool:
	var saved=Store.read(store.folder.path_join("factory.save"))
	if saved==null or saved.get("coop")!=VERSION or not saved.has_all(["codes","watch","state","proposal","proposals","receipts","done"]): return false
	model=Model.new()
	model.s=Model.migrate_state(saved.state)
	if not model.validate_state(): return false
	codes=saved.codes
	watch_code=saved.watch
	proposal=saved.proposal
	proposals=saved.proposals
	receipts=saved.receipts
	done=saved.done
	return true

## What everybody sees, players and watchers alike; `player` is -1 for a watcher. No code is ever part of it.
func view(player: int) -> Dictionary:
	var s: Dictionary=model.s
	var business: Dictionary=s.business
	var rows: Array=[]
	for y in model.site_height(): rows.append("".join(range(model.site_width()).map(func(x): return "." if model.floor_has(Vector2i(x,y)) else "#")))
	var stock: Array=[]
	for kind in Model.MATERIALS.size():
		var coming: int=0
		for lot in s.supply.incoming: coming+=int(lot.units) if int(lot.kind)==kind else 0
		stock.append({"name":Model.MATERIALS[kind],"have":int(s.supply.stock[kind]),"coming":coming,"costs":range(Model.SUPPLIERS.size()).map(func(i): return model.material_quote(kind,i))})
	return {"ok":true,"player":player+1,"duties":duties(player) if player>=0 else [],
		"players":range(codes.size()).map(func(i): return {"here":here(i),"duties":duties(i)}),
		"running":running,"clock":Model.clock_at(int(s.minute)),"shift":int(business.shift),"ended":model.shift_ended(),"cash":int(s.cash),
		"on_time":model.on_time(),"target":model.delivery_target(),"won":model.business_goal_met() and Model.HarmCheck.paid(model).is_empty(),"limit":int(s.cap),
		"rows":rows,"receiving":[model.receiving_cell().x,model.receiving_cell().y],"dispatch":[model.dispatch_cell().x,model.dispatch_cell().y],
		"machines":s.stations.map(func(station): return {"kind":int(station.kind),"broken":station.get("broken",false),"name":model.station_name(station),"cells":model.station_cells(station).map(func(cell): return [cell.x,cell.y]),
			"state":"Broken" if station.get("broken",false) else ("Service" if int(station.get("service_left",0))>0 else ("Working" if int(station.busy)>=0 else "Idle")),"wear":int(station.get("wear",0))}),
		"crew":range(s.workers.size()).filter(func(i): return not s.workers[i].has("departed")).map(func(i): return {"i":i,"name":s.workers[i].name,"at":[int(s.workers[i].cell[0]),int(s.workers[i].cell[1])],
			"task":str(s.workers[i].task),"skills":s.workers[i].skills.map(func(kind): return Model.TYPES[int(kind)])}),
		"orders":s.jobs.filter(func(job): return job.status!="Delivered").map(func(job): return {"name":job.name,"due":Model.clock_at(int(job.due)),"late":int(job.due)<int(s.minute),"status":job.status}),
		"stock":stock,"spares":int(s.supply.get("spares",0)),"suppliers":Model.SUPPLIERS.map(func(row): return row.name),
		"kinds":range(Model.PRICES.size()).map(func(i): return {"name":Model.TYPES[i],"cost":int(Model.PRICES[i])}),
		"hire_cost":People.hire_cost(model),"service_cost":Model.SERVICE_COST,"expand":not running and int(business.sector)<Model.SECTORS.size()-1 and int(business.project)==0 and int(business.trust)>=2 and int(s.cash)>=Model.EXPANSION_COST,
		"bridge":model.campaign_cash_blocker()=="bridge","proposal":proposal,"done":done,"save_problem":store.save_problem}
