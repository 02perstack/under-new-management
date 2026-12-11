extends RefCounted

## #132: the one authority of a class market. Teams send decisions for their firm, the instructor runs the
## round, and the market is saved to disk. No network here: game/market_host.gd carries requests to handle().
## Every request is untrusted: a refusal changes nothing, and nothing is decoded but plain JSON values.
## A firm that sends nothing keeps its last price, markets and supplier; machine purchases happen once.

const Market=preload("res://game/sim/market.gd")
const Rivals=preload("res://game/sim/market_rivals.gd")
const Round=preload("res://game/sim/market_round.gd")
const Standings=preload("res://game/sim/market_standings.gd")
const Model=preload("res://game/sim/simulation.gd")
const Units=preload("res://game/sim/units.gd")
const VERSION=1
const MAX_FIRMS=30
const MAX_ID=40
const KEPT_RECEIPTS=100
## shortcut: a fixed split of the decisions; change it when a course asks for other roles.
const ROLES={"sales":["price","markets"],"operations":["fixture","upgrade"],"purchasing":["supplier"]}

var folder: String
var market: Market
var teams: int=0
var shifts: int=Round.QUARTER_SHIFTS
var rounds: int=0
var host_code: String=""
## Join code to [firm, role].
var codes: Dictionary={}
## Per team firm: the decision the team is building, its revision, accepted command ids and the last refusal.
var drafts: Array=[]
var revisions: Array=[]
var receipts: Array=[]
var notes: Array=[]
var last: Dictionary={}
## The round being run: empty between rounds.
var running: Dictionary={}
## Why the last write to disk failed, or "".
var save_problem: String=""
var table: Array=[]
var table_step: int=-1

## shortcut: one folder holds one class; two hosts must not share it (the second fails to open the same port).
## Opens the session saved in `path`, or starts one there. Returns the session, or why it could not (a String).
## A saved session keeps its own teams, rivals, seed and round length.
static func open(path: String, team_count: int=2, rival_count: int=0, class_seed: int=0, round_shifts: int=Round.QUARTER_SHIFTS):
	var session=new()
	session.folder=path
	if FileAccess.file_exists(path.path_join("market.save")):
		var problem: String=session.restore()
		return session if problem.is_empty() else problem
	if team_count<1 or rival_count<0 or team_count+rival_count>MAX_FIRMS or team_count+rival_count<2:
		return "A market needs 2 to 30 firms, at least one of them a team."
	if round_shifts<1 or round_shifts>Round.YEAR_SHIFTS: return "A round is 1 to 260 shifts."
	if DirAccess.make_dir_recursive_absolute(path)!=OK: return "The session folder cannot be made."
	session.teams=team_count
	session.shifts=round_shifts
	session.market=Market.new()
	session.market.class_seed=class_seed
	for i in range(team_count+rival_count):
		session.market.add_firm(1,1,"" if i<team_count else Rivals.POLICIES.keys()[(i-team_count)%Rivals.POLICIES.size()])
	session.host_code=new_code(8)
	for firm in range(team_count):
		for role in ROLES: session.codes[new_code(5)]=[firm,role]
		session.drafts.append({"price":Market.LIST_PRICE,"markets":range(Market.MARKETS.size()),"fixture":false,"upgrade":-1,"supplier":0})
		session.revisions.append(0)
		session.receipts.append({})
		session.notes.append("")
	return session if session.save_desk() and session.save_market() else session.save_problem

static func new_code(bytes: int) -> String:
	return Crypto.new().generate_random_bytes(bytes).hex_encode()

## A request is {"code", "action": "view" | "decide" | "run", ...}. Returns {"ok": true, ...} or {"ok": false, "reason"}.
func handle(request) -> Dictionary:
	if not request is Dictionary or not request.get("code") is String or not request.get("action") is String:
		return refuse("The request needs a code and an action.")
	var code: String=request.code
	if code==host_code:
		match request.action:
			"view": return host_view()
			"run": return start_round(request.get("round"))
		return refuse("The instructor code can look and run rounds.")
	if not codes.has(code): return refuse("This join code is not in this session.")
	var firm: int=codes[code][0]
	var role: String=codes[code][1]
	match request.action:
		"view": return team_view(firm,role)
		"decide": return decide(firm,role,request)
	return refuse("A team code can look and send decisions.")

static func refuse(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason}

## {"id": unique per command, "round", "revision" the sender last saw, "changes": {field: value}}.
func decide(firm: int, role: String, request: Dictionary) -> Dictionary:
	var id=request.get("id")
	var changes=request.get("changes")
	if not id is String or id.is_empty() or id.length()>MAX_ID or not changes is Dictionary or changes.is_empty():
		return refuse("A decision needs an id and at least one change.")
	# A command sent again after a lost reply gets its first reply and has no second effect.
	var key: String=role+":"+id
	if receipts[firm].has(key):
		return receipts[firm][key].reply if receipts[firm][key].changes==JSON.stringify(changes) else refuse("This command id was already used for another change.")
	if not running.is_empty(): return refuse("The round is running. Wait for its result.")
	if not Units.whole(request.get("round"),rounds+1,rounds+1): return refuse("That round is closed. Look again.")
	if not Units.whole(request.get("revision"),revisions[firm],revisions[firm]): return refuse("Your team changed the decision meanwhile. Look again.")
	var draft: Dictionary=drafts[firm].duplicate(true)
	var model=market.firms[firm].model
	for field in changes:
		if not field in ROLES[role]: return refuse("Your role cannot change that.")
		var value=changes[field]
		var valid: bool=false
		match field:
			"price": valid=Units.whole(value,1,Market.MAX_PRICE)
			"markets": valid=value is Array and value.size()<=Market.MARKETS.size() and value.all(func(m): return Units.whole(m,0,Market.MARKETS.size()-1) and value.count(m)==1)
			"fixture": valid=value is bool
			"upgrade": valid=Units.whole(value,-1,model.s.stations.size()-1)
			"supplier": valid=Units.whole(value,0,Model.SUPPLIERS.size()-1)
		if not valid: return refuse("That value is not allowed.")
		draft[field]=value if value is bool else (value.map(func(m): return int(m)) if value is Array else int(value))
	var problem: String=Market.apply(model.copy_model(),decision_of(draft,true))
	if not problem.is_empty(): return refuse(problem)
	var before: Array=[drafts[firm],revisions[firm],receipts[firm].duplicate()]
	drafts[firm]=draft
	revisions[firm]+=1
	var reply: Dictionary={"ok":true,"revision":revisions[firm]}
	receipts[firm][key]={"changes":JSON.stringify(changes),"reply":reply}
	while receipts[firm].size()>KEPT_RECEIPTS: receipts[firm].erase(receipts[firm].keys()[0])
	if not save_desk():
		drafts[firm]=before[0]
		revisions[firm]=before[1]
		receipts[firm]=before[2]
		return refuse("The host could not save the decision. Tell your instructor.")
	return reply

## The market decision a draft stands for. Machines and fixtures are bought in a round's first shift.
static func decision_of(draft: Dictionary, first: bool) -> Dictionary:
	return {"price":draft.price,"markets":draft.markets,"material_orders":[],
		"quality_spend":Model.FIXTURE_COST if first and draft.fixture else 0,
		"capacity_change":[{"action":"upgrade","station":draft.upgrade}] if first and draft.upgrade>=0 else []}

## `number` is the round the instructor saw, so a button pressed twice runs it once.
func start_round(number) -> Dictionary:
	if not running.is_empty() or not Units.whole(number,rounds+1,rounds+1): return refuse("That round is already running or closed.")
	running={"before":Round.totals(market),"orders":market.firms.map(func(_firm): return 0),"asked":0,"played":0}
	return {"ok":true}

## Runs one shift of the open round, if any. The market is saved when the whole round is done, so a host
## stopped halfway reopens at the last finished round and the instructor runs this one again.
func step() -> void:
	if running.is_empty(): return
	var first: bool=running.played==0
	for firm in range(teams):
		var decision: Dictionary=decision_of(drafts[firm],first)
		for lot in range(mini(Rivals.lots_needed(market.firms[firm].model),Market.MAX_ENTRIES)):
			decision.material_orders.append({"material":0,"supplier":drafts[firm].supplier})
		var refusal: String=market.submit(firm,market.step,decision)
		if first: notes[firm]=refusal
		if not refusal.is_empty():
			# The price and markets still apply; what the firm cannot pay for is left out.
			decision.capacity_change=[]
			decision.quality_spend=0
			if not market.submit(firm,market.step,decision).is_empty():
				decision.material_orders=[]
				market.submit(firm,market.step,decision)
	market.advance(Model.SHIFT_LENGTH)
	running.asked+=Round.count(market,running.orders)
	running.played+=1
	if running.played<shifts: return
	last=Round.result(market,running.before,running.orders,running.asked,shifts)
	rounds+=1
	running={}
	for draft in drafts:
		draft.fixture=false
		draft.upgrade=-1
	save_market()
	save_desk()

## What every team and the instructor see about every firm: what the in-game market screen already shows.
func public_table() -> Array:
	if table_step!=market.step:
		table_step=market.step
		var ranked: Array=Standings.rank(Standings.rows(market),"profit")
		table=ranked.map(func(row):
			var i: int=row.firm
			var won: Dictionary=last.firms[i] if last.has("firms") else {}
			return {"rank":row.rank,"firm":i+1,"price":market.firms[i].price,"orders":won.get("orders"),"share":won.get("share"),
				"sales":won.get("sales"),"profit":row.profit,"cash":row.cash,"on_time":row.delivery,"quality":row.quality})
	return table

func shared_view() -> Dictionary:
	return {"ok":true,"round":rounds+1,"shifts":shifts,"running":not running.is_empty(),"played":running.get("played",0),"table":public_table()}

func team_view(firm: int, role: String) -> Dictionary:
	var model=market.firms[firm].model
	var upgrades: Array=[]
	for i in range(model.s.stations.size()):
		var station: Dictionary=model.s.stations[i]
		if model.station_level(station)<3: upgrades.append({"station":i,"name":model.station_name(station),"cost":model.equipment_upgrade_cost(station)})
	return shared_view().merged({"firm":firm+1,"role":role,"fields":ROLES[role],"revision":revisions[firm],"draft":drafts[firm],"note":notes[firm],
		"stock":model.s.supply.stock[0],"open":model.open_orders(),"upgrades":upgrades,
		"markets":Market.MARKETS.map(func(m): return m.name),"suppliers":Model.SUPPLIERS.map(func(s): return s.name),"fixture_cost":Model.FIXTURE_COST})

func host_view() -> Dictionary:
	var rows: Array=codes.keys().map(func(code): return {"firm":codes[code][0]+1,"role":codes[code][1],"code":code})
	return shared_view().merged({"host":true,"codes":rows,"revisions":revisions,"save_problem":save_problem})

func save_market() -> bool:
	return write("market.save",{"version":VERSION,"teams":teams,"shifts":shifts,"rounds":rounds,"last":last,"step":market.step,
		"seed":market.class_seed,"demand":market.demand,"report":market.report,
		"firms":market.firms.map(func(firm): return firm.merged({"model":firm.model.s},true))})

func save_desk() -> bool:
	return write("desk.save",{"version":VERSION,"rounds":rounds,"host":host_code,"codes":codes,"drafts":drafts,"revisions":revisions,"receipts":receipts,"notes":notes})

## Written beside the file and renamed over it, so a stopped host never leaves half a file.
func write(name: String, data: Dictionary) -> bool:
	var path: String=folder.path_join(name)
	var file=FileAccess.open(path+".tmp",FileAccess.WRITE)
	var ok: bool=file!=null
	if ok:
		file.store_var(data) # no objects are encoded, and get_var() below decodes none
		file.flush()
		ok=file.get_error()==OK
		file.close()
	ok=ok and DirAccess.rename_absolute(path+".tmp",path)==OK
	save_problem="" if ok else "The session could not be saved."
	if not ok: printerr(save_problem+" "+path)
	return ok

static func read(path: String):
	var file=FileAccess.open(path,FileAccess.READ)
	# get_var() starts with the byte count; a file that disagrees is damaged and is not decoded.
	if file==null or file.get_length()<4 or file.get_32()+4!=file.get_length(): return null
	file.seek(0)
	var data=file.get_var()
	return data if data is Dictionary and data.get("version")==VERSION else null

## An unreadable session is left as it is: the instructor gets the reason, not a new market over it.
func restore() -> String:
	var saved=read(folder.path_join("market.save"))
	var desk=read(folder.path_join("desk.save"))
	if saved==null or desk==null or not saved.has_all(["teams","shifts","rounds","last","step","seed","demand","report","firms"]) \
			or not desk.has_all(["rounds","host","codes","drafts","revisions","receipts","notes"]):
		return "The saved session cannot be read. Choose another folder to start a new one."
	market=Market.new()
	market.step=saved.step
	market.class_seed=saved.seed
	market.demand=saved.demand
	market.report=saved.report
	for row in saved.firms:
		var model=Model.new()
		model.s=row.model
		market.firms.append(row.merged({"model":model},true))
	teams=saved.teams
	shifts=saved.shifts
	rounds=saved.rounds
	last=saved.last
	host_code=desk.host
	codes=desk.codes
	drafts=desk.drafts
	revisions=desk.revisions
	receipts=desk.receipts
	notes=desk.notes
	# Stopped between the two files: the round ran, so its one-off purchases must not run again.
	if desk.rounds<rounds:
		for draft in drafts:
			draft.fixture=false
			draft.upgrade=-1
	return ""
