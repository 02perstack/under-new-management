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
const Guess=preload("res://game/sim/market_guess.gd")
const Board=preload("res://game/sim/market_board.gd")
const Deals=preload("res://game/sim/market_deals.gd")
const Rule=preload("res://game/sim/market_rule.gd")
const Replay=preload("res://game/sim/market_replay.gd")
const VERSION=1
const MAX_FIRMS=30
const MAX_ID=40
const KEPT_RECEIPTS=100
## shortcut: a fixed split of the decisions; change it when a course asks for other roles.
const ROLES={"sales":["price","markets","advert"],"operations":["fixture","upgrade","ready"],"purchasing":["supplier"]}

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
## Every finished round: [{"round", "firms": [{orders, sales, on_time, cash, profit, price, ...}]}].
var history: Array=[]
## What the class writes and agrees beside its decisions (epic #1520): public facts, aims and guesses. An entry that is
## missing stands for its default, so a session from before it opens as it was.
var course: Dictionary={}
## The round being run: empty between rounds.
var running: Dictionary={}
## #1748: the session in which another team plays the weakest firm's worst round again, in a folder of its own. In that
## session `original` is the market that ended and `taken` the firm being played.
var replay=null
var original: Market=null
var taken: int=-1
## Why the last write to disk failed, or "".
var save_problem: String=""
## Single player only (#166): damaged files kept aside, whether the backup was loaded, and whether a damaged file
## that could not be moved is in the way of saving.
var kept: Array[String]=[]
var recovered: bool=false
var locked: bool=false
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
		session.drafts.append({"price":Market.LIST_PRICE,"markets":range(Market.MARKETS.size()),"fixture":false,"upgrade":-1,"supplier":0,"advert":0,"ready":""})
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
		if replaying() and request.action=="run": return replay.start_round(request.get("round"))
		match request.action:
			"replay": return change(func(): return open_replay(request))
			"view": return host_view()
			"run": return start_round(request.get("round"))
			"facts": return change(func(): return Guess.choose_facts(self,request.get("facts")))
			"rule": return change(func(): return bring_rule(request))
			"board": return change(func(): return Board.open(self))
			"end": return change(func(): return Guess.end(self))
		return refuse("The instructor code can look and run rounds.")
	if course.get("seats",{}).has(code): return seat_request(code,request)
	if not codes.has(code): return refuse("This join code is not in this session.")
	var firm: int=codes[code][0]
	var role: String=codes[code][1]
	if replaying() and firm==course.replay.by:
		if not request.action in ["view","decide"]: return refuse("In the replay only decisions count.")
		return replay.team_view(replay.taken,role).merged({"replay":replay_view()},true) if request.action=="view" else replay.decide(replay.taken,role,request)
	match request.action:
		"view": return team_view(firm,role)
		"decide": return decide(firm,role,request)
		"aim": return change(func(): return Guess.write(self,"aims",firm,request))
		"guess": return change(func(): return Guess.write(self,"guesses",firm,request))
		"offer": return change(func(): return Deals.offer(self,firm,request))
		"reply": return change(func(): return Deals.reply(self,firm,request))
		"leave": return change(func(): return Deals.leave(self,firm,request))
		"answer": return change(func(): return Board.answer(self,firm,request))
	return refuse("A team code can look and send decisions.")

static func refuse(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason}

## The instructor brings a new rule into the market (#1745), early enough for one round of signs and one of notice.
func bring_rule(request: Dictionary) -> String:
	if course.has("ended"): return "This market has ended."
	if course.has("rule"): return "This market has its new rule already."
	if not Units.whole(request.get("id"),0,Rule.RULES.size()-1) or not Units.whole(request.get("starts"),rounds+3,rounds+100): return "A rule starts two rounds after the next one at the earliest."
	course.rule={"id":int(request.id),"starts":int(request.starts),"dropped":false}
	return ""

## Which firm prepared how, for the instructor and, once the market has ended, for everybody.
func rule_table() -> Array:
	if not course.has("rule_from") or Rule.phase(course.rule,rounds)!="force": return []
	return Rule.compare(market,course.rule,range(market.firms.size()).map(func(i): return Standings.profit(market.firms[i].model)-course.rule_from[i]))

## A seat on the board of one firm (#1742): it looks, asks and votes.
func seat_request(code: String, request: Dictionary) -> Dictionary:
	var firm: int=course.seats[code][0]
	var seat: int=course.seats[code][1]
	match request.action:
		"view": return shared_view().merged({"table":Guess.seen_by(self,public_table(),firm),"firm":firm+1,"seat":seat+1,"board":Board.view(self,firm,seat)},true)
		"ask": return change(func(): return Board.ask(self,firm,request))
		"vote": return change(func(): return Board.vote(self,firm,seat,request))
	return refuse("A board code can look, ask and vote.")

## The instructor hands the weakest firm to another team, whose codes then play it until its last round is over.
func open_replay(request: Dictionary) -> String:
	if not course.has("ended"): return "End the market first."
	if replaying(): return "A replay is open already."
	var open: Array=range(history.size()).filter(func(at): return FileAccess.file_exists(folder.path_join("round-%d.save" % (int(history[at].round)-1))))
	var worst: Dictionary=Replay.worst(history,open)
	if worst.is_empty(): return "No round of this market was kept, so it cannot be played again."
	if not Units.whole(request.get("team"),1,teams) or int(request.team)==worst.firm+1: return "Choose a team that did not run this firm."
	var number: int=int(course.get("replay",{}).get("number",0))+1
	course.replay={"number":number,"by":int(request.team)-1,"firm":worst.firm,"entry":worst.entry}
	var session=new()
	session.folder=folder.path_join("replay-%d" % number)
	if not session.load_market(read(folder.path_join("round-%d.save" % (int(history[worst.entry].round)-1)))) or DirAccess.make_dir_recursive_absolute(session.folder)!=OK: return "The saved session cannot be read. Choose another folder to start a new one."
	var own: Dictionary=session.market.firms[worst.firm]
	own.policy=""
	# What the class agreed and wrote belongs to the first history; the new rule and the public facts to the market.
	var kept_course: Dictionary={}
	for key in ["rule","rule_from","facts"]: if session.course.has(key) or course.has(key): kept_course[key]=session.course.get(key,course[key])
	session.course=kept_course
	for i in range(market.firms.size()):
		session.drafts.append({"price":int(session.market.firms[i].price),"markets":session.market.firms[i].markets.duplicate(),"fixture":false,"upgrade":-1,"supplier":0,"advert":0,"ready":""})
		session.revisions.append(0)
		session.receipts.append({})
		session.notes.append("")
	session.host_code=host_code
	attach(session)
	return "" if session.save_market() and session.save_desk() else session.save_problem

func attach(session) -> void:
	replay=session
	session.original=market
	session.taken=course.replay.firm

func replaying() -> bool: return replay!=null and replay.rounds<rounds

## The firms whose decisions come from a team's draft.
func played() -> Array: return range(teams) if original==null else [taken]

func replay_view() -> Dictionary:
	if replay==null: return {}
	return {"firm":replay.taken+1,"by":course.replay.by+1,"from":int(history[course.replay.entry].round),"to":rounds,"done":not replaying(),"round":replay.rounds+1,
		"running":not replay.running.is_empty(),"played":replay.running.get("played",0),"compare":Replay.compare(history,replay.history,replay.taken,course.replay.entry)}

## An entry in the course book, between rounds. `entry` returns why it is refused, or "". A refusal and a failed save
## change nothing.
func change(entry: Callable) -> Dictionary:
	if not running.is_empty(): return refuse("The round is running. Wait for its result.")
	var before: Dictionary=course.duplicate(true)
	var problem: String=entry.call()
	if problem.is_empty() and not save_desk(): problem="The host could not save the decision. Tell your instructor."
	if problem.is_empty(): return {"ok":true}
	course=before
	return refuse(problem)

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
	if course.has("ended"): return refuse("This market has ended.")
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
			"ready": valid=value is String and (value.is_empty() or Rule.problem(market.firms[firm],course.get("rule",{}),value,rounds+1).is_empty())
			"advert": valid=Units.whole(value,0,Guess.ADVERTS.size()-1)
		if not valid: return refuse("That value is not allowed.")
		draft[field]=value if value is bool or value is String else (value.map(func(m): return int(m)) if value is Array else int(value))
	var problem: String=Market.preview(model,decision_of(draft,true))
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
	if course.has("ended"): return refuse("This market has ended.")
	# The market as it is before the round, so that the round can be opened again (#1748).
	if original==null and folder!="": DirAccess.copy_absolute(folder.path_join("market.save"),folder.path_join("round-%d.save" % rounds))
	running={"before":Round.totals(market),"orders":market.firms.map(func(_firm): return 0),"asked":0,"played":0,"unpaid":[],"profit":market.firms.map(func(firm): return Standings.profit(firm.model))}
	Board.close(self)
	course.adverts={}
	for firm in played(): course.adverts[firm]=int(drafts[firm].get("advert",0))
	market.outside={}
	begin_rule()
	Deals.begin(self)
	table_step=-1
	return {"ok":true}

## The new rule at the start of a round: who gets ready, and whether it is in force.
func begin_rule() -> void:
	var rule: Dictionary=course.get("rule",{})
	var phase: String=Rule.phase(rule,rounds+1)
	if phase.is_empty(): return
	if not course.has("rule_from"): course.rule_from=running.profit
	if original!=null: Replay.prepare(market,original,taken,rule,rounds+1)
	for firm in played():
		var way: String=drafts[firm].get("ready","")
		if not way.is_empty(): running.unready=running.get("unready",{}).merged({firm:Rule.choose(market.firms[firm],rule,way,rounds+1)})
	Rule.rivals(market,rule,rounds+1)
	if phase=="force": market.outside.rule=rule.id

## Runs one shift of the open round, if any. The market is saved when the whole round is done, so a host
## stopped halfway reopens at the last finished round and the instructor runs this one again.
func step() -> void:
	if replay!=null: replay.step()
	if running.is_empty(): return
	var opening: bool=running.played==0
	if original!=null: Replay.follow(market,original,taken)
	for firm in played():
		var decision: Dictionary=decision_of(drafts[firm],opening)
		for lot in range(mini(Rivals.lots_needed(market.firms[firm].model),Market.MAX_ENTRIES)):
			decision.material_orders.append({"material":0,"supplier":drafts[firm].supplier})
		var refusal: String=market.submit(firm,market.step,decision)
		if opening: notes[firm]=refusal if not refusal.is_empty() else str(running.get("unready",{}).get(firm,""))
		if not refusal.is_empty():
			if opening: running.unpaid.append(firm)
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
	Deals.settle(self)
	market.outside={}
	last=Round.result(market,running.before,running.orders,running.asked,shifts)
	rounds+=1
	history.append({"round":rounds,"firms":range(market.firms.size()).map(func(i): return last.firms[i].merged({"price":market.firms[i].price,"profit":Standings.profit(market.firms[i].model)-running.profit[i]}))})
	running={}
	Board.remember(self)
	for draft in drafts:
		draft.fixture=false
		draft.upgrade=-1
		draft.ready=""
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
				"sales":won.get("sales"),"profit":row.profit,"cash":row.cash,"on_time":row.delivery,"quality":row.quality}.merged(Guess.street(self,i)))
	return table

func shared_view() -> Dictionary:
	return {"ok":true,"round":rounds+1,"shifts":shifts,"running":not running.is_empty(),"played":running.get("played",0),"table":public_table(),"facts":Guess.facts(self),"ended":course.has("ended"),"aims":Guess.AIMS,"adverts":Guess.ADVERTS,"kinds":Deals.KINDS,"replay":replay_view(),"rule_table":rule_table() if course.has("ended") else [],"records":Deals.records(self),"supplier_names":Model.SUPPLIERS.map(func(s): return s.name),"adviser":Board.ADVISER,"market_names":Market.MARKETS.map(func(m): return m.name),"reveal":Guess.reveal(self)}

func team_view(firm: int, role: String) -> Dictionary:
	var model=market.firms[firm].model
	var upgrades: Array=[]
	for i in range(model.s.stations.size()):
		var station: Dictionary=model.s.stations[i]
		if model.station_level(station)<3: upgrades.append({"station":i,"name":model.station_name(station),"cost":model.equipment_upgrade_cost(station)})
	return shared_view().merged({"table":Guess.seen_by(self,public_table(),firm),"study":Guess.team_view(self,firm),"board":Board.view(self,firm),"deals":Deals.view(self,firm),"rule":Rule.view(course.get("rule",{}),market.firms[firm],rounds+1)},true).merged({"firm":firm+1,"role":role,"fields":ROLES[role],"revision":revisions[firm],"draft":drafts[firm],"note":notes[firm],
		"stock":model.s.supply.stock[0],"open":model.open_orders(),"upgrades":upgrades,
		"markets":Market.MARKETS.map(func(m): return m.name),"suppliers":Model.SUPPLIERS.map(func(s): return s.name),"fixture_cost":Model.FIXTURE_COST})

func host_view() -> Dictionary:
	var rows: Array=codes.keys().map(func(code): return {"firm":codes[code][0]+1,"role":codes[code][1],"code":code})
	return shared_view().merged({"host":true,"codes":rows,"revisions":revisions,"save_problem":save_problem,"guessed":Guess.guessed(self),"deals":Deals.view(self),"rule_table":rule_table(),"rule_plan":course.get("rule",{}),"rules":Rule.RULES.map(func(one): return one.name),"weakest":0 if history.is_empty() else Replay.worst(history,[0]).firm+1,"teams":teams,"meeting":course.has("board"),"seats":course.get("seats",{}).keys().map(func(code): return {"firm":course.seats[code][0]+1,"seat":course.seats[code][1]+1,"code":code}),"minutes":course.get("minutes",[]),"all_facts":Guess.FACTS,"street":["price"]+Guess.STREET},true)

func save_market(name: String="market.save") -> bool:
	return write(name,{"version":VERSION,"teams":teams,"shifts":shifts,"rounds":rounds,"last":last,"step":market.step,
		"seed":market.class_seed,"demand":market.demand,"report":market.report,"running":running,
		"rules":market.first_rules,"season":market.season,"outside":market.outside,"history":history,"course":course,"firms":market.firms.map(func(firm): return firm.merged({"model":firm.model.s},true))})

func save_desk() -> bool:
	return write("desk.save",{"version":VERSION,"rounds":rounds,"host":host_code,"codes":codes,"drafts":drafts,"revisions":revisions,"receipts":receipts,"notes":notes,"course":course})

## #166: the single-player market is the same market.save with no desk beside it, and the save before it kept as
## its backup. `market` stays null when there is nothing to resume. `running` is the round the game was closed in:
## the market is the one from before that round. A file that cannot be read is kept beside it.
static func open_local(path: String):
	var store=new()
	store.folder=path
	for name in ["market.save","market.save.backup"]:
		var file: String=path.path_join(name)
		if not FileAccess.file_exists(file): continue
		if store.load_market(read(file)) and store.market.firms.all(func(firm): return firm.model.validate_state()):
			store.recovered=name!="market.save"
			# The backup is a save older than whatever came next, so its round may well have finished.
			if store.recovered: store.running={}
			break
		store.market=null
		var aside: String="%s.corrupt-%d" % [file,int(Time.get_unix_time_from_system())]
		if DirAccess.rename_absolute(file,aside)==OK: store.kept.append(aside.get_file())
		else: store.locked=true
	return store

func save_local() -> bool:
	var path: String=folder.path_join("market.save")
	if locked or DirAccess.make_dir_recursive_absolute(folder)!=OK or (FileAccess.file_exists(path) and DirAccess.copy_absolute(path,path+".backup")!=OK):
		save_problem="The session could not be saved."
		return false
	return save_market()

## Written beside the file and renamed over it, so a stopped host never leaves half a file. A digest follows
## the data, so a file damaged later is recognised.
func write(name: String, data: Dictionary) -> bool:
	var path: String=folder.path_join(name)
	var file=FileAccess.open(path+".tmp",FileAccess.WRITE)
	var ok: bool=file!=null
	if ok:
		var bytes: PackedByteArray=var_to_bytes(data) # no objects are encoded, and bytes_to_var() below decodes none
		file.store_32(bytes.size())
		file.store_buffer(bytes)
		file.store_buffer(digest(bytes))
		file.flush()
		ok=file.get_error()==OK
		file.close()
	ok=ok and DirAccess.rename_absolute(path+".tmp",path)==OK
	save_problem="" if ok else "The session could not be saved."
	if not ok: printerr(save_problem+" "+path)
	return ok

static func digest(bytes: PackedByteArray) -> PackedByteArray:
	var context=HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish()

static func read(path: String):
	var file=FileAccess.open(path,FileAccess.READ)
	# The file starts with the byte count; one that disagrees, or whose digest does, is damaged and is not decoded.
	if file==null or file.get_length()<4: return null
	var size: int=file.get_32()
	var rest: int=file.get_length()-4-size
	if rest!=0 and rest!=32: return null # 0: written before the digest was added
	var bytes: PackedByteArray=file.get_buffer(size)
	if rest==32 and file.get_buffer(32)!=digest(bytes): return null
	var data=bytes_to_var(bytes)
	return data if data is Dictionary and data.get("version")==VERSION else null

## An unreadable session is left as it is: the instructor gets the reason, not a new market over it.
func restore() -> String:
	var saved=read(folder.path_join("market.save"))
	var desk=read(folder.path_join("desk.save"))
	if desk==null or not desk.has_all(["rounds","host","codes","drafts","revisions","receipts","notes"]) or not load_market(saved):
		return "The saved session cannot be read. Choose another folder to start a new one."
	host_code=desk.host
	codes=desk.codes
	drafts=desk.drafts
	revisions=desk.revisions
	receipts=desk.receipts
	notes=desk.notes
	# The desk has every entry since the last round; the market's copy is newer only when the host stopped between the two files.
	if desk.rounds>=rounds: course=desk.get("course",{})
	if course.has("replay"):
		var session=new()
		session.folder=folder.path_join("replay-%d" % int(course.replay.number))
		if session.restore().is_empty(): attach(session)
	# Stopped between the two files: the round ran, so its one-off purchases must not run again.
	if desk.rounds<rounds:
		for draft in drafts:
			draft.fixture=false
			draft.upgrade=-1
			draft.ready=""
	return ""

func load_market(saved) -> bool:
	if saved==null or not saved.has_all(["teams","shifts","rounds","last","step","seed","demand","report","firms"]): return false
	market=Market.new()
	market.step=saved.step
	market.class_seed=saved.seed
	market.demand=saved.demand
	market.report=saved.report
	market.season=saved.get("season",{})
	market.outside=saved.get("outside",{})
	# shortcut: a file from before this number was kept knows only its last shift's rules, so an earlier change in it is not seen.
	if market.step>0: market.first_rules=saved.get("rules",saved.report.get("rules",Market.RULES))
	for row in saved.firms:
		var model=Model.new()
		model.s=Model.migrate_state(row.model)
		if model.s.has("business"): model.s.business.market_firm=true # a session from before this mark goes on by the same rules
		market.firms.append(row.merged({"model":model},true))
	teams=saved.teams
	shifts=saved.shifts
	rounds=saved.rounds
	last=saved.last
	running=saved.get("running",{})
	history=saved.get("history",[])
	course=saved.get("course",{})
	return true
