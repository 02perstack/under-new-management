extends RefCounted
## #1636: three standards that the crew proposes and agrees. Now and then somebody lets one slip and a colleague sees it. Left alone, the
## colleague says so, sooner each time; a supervisor who is quicker takes that away, and in the end everybody waits for the supervisor.
## The standards are about good work only: a danger is never left to a colleague's courage. Nobody is scored and no slip is counted against
## a person. A reminder also puts one hidden lapse right (standards_drift.gd). Minutes are game assumptions.
## Optional state.crew_standards: {"shift", "rules": [{"id", "by"}], "habit", "next", "slip": {} or {"minute", "rule", "who", "by"},
## "past": [{"minute", "shift", "rule", "by", "how", "after", "habit", "more"}]}. The texts are in game/data/crew_standards.json.
const Units=preload("res://game/sim/units.gd")
const Draws=preload("res://game/sim/draws.gd")
const Prep=preload("res://game/sim/shift_preparation.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Drift=preload("res://game/sim/standards_drift.gd")
const KEY="crew_standards"
const COUNT=8 ## standards there are to propose
const AGREED=3
const MEET_MINUTES=10
const ASK_MINUTES=5
const START=2 ## the habit of a crew that has just agreed
const MOST=5
const FIRST_SLIP=45
const GAP=[200,280] ## minutes between two slips
const GIVEN_UP=60
const KEPT=20
const HOWS=["colleague","soon","needed","nobody"]

static func book(model) -> Dictionary: return model.s.get(KEY,{})
static func name_of(model, who: int) -> String: return str(model.s.workers[who].name)

## Minutes until a colleague says something; -1 when everybody waits for the supervisor.
static func waits(habit: int) -> int: return 30-5*habit if habit>0 else -1

static func refusal(model) -> String:
	if not model.s.has("business"): return "Standards belong to a running business."
	if model.shift_ended(): return "Start a shift first."
	return "" if Prep.crew(model).size()>1 else "At least two people must be here."

## What each person here would propose, and who wants it: [{"id", "by", "wanted": [names]}]. Everybody backs their own and that of the
## colleague they work with best.
static func proposals(model) -> Array:
	var here: Array=Prep.crew(model)
	var rows: Array=[]
	var turn: int=0
	while not here.is_empty() and rows.size()<mini(COUNT,maxi(AGREED,here.size())):
		var who: int=here[turn%here.size()]
		var id: int=who%COUNT
		while rows.any(func(row): return row.id==id): id=(id+1)%COUNT
		rows.append({"id":id,"by":name_of(model,who),"wanted":[name_of(model,who)]})
		turn+=1
	for who in here:
		var friends: Array=here.filter(func(other): return other!=who)
		if friends.is_empty(): continue
		friends.sort_custom(func(a,b): return [-Wellbeing.rapport(model,who,a),a]<[-Wellbeing.rapport(model,who,b),b])
		var backed: Array=rows.filter(func(row): return row.by==name_of(model,friends[0]))
		if not backed.is_empty(): backed[0].wanted.append(name_of(model,who))
	return rows

## The three that most of them want; where two are wanted alike, the one that was said first. The supervisor has no vote.
static func chosen(model) -> Array:
	var rows: Array=proposals(model)
	var order: Array=range(rows.size())
	order.sort_custom(func(a,b): return [-rows[a].wanted.size(),a]<[-rows[b].wanted.size(),b])
	return order.slice(0,AGREED).map(func(at): return {"id":rows[at].id,"by":rows[at].by})

## shortcut: agreed once for the whole run; let the crew agree again when players keep a shop for many weeks.
static func agree(model) -> String:
	var no: String=refusal(model)
	if no!="": return no
	if model.s.has(KEY): return "The crew has agreed its standards."
	model.s[KEY]={"shift":Prep.shift(model),"rules":chosen(model),"habit":START,"next":int(model.s.minute)+FIRST_SLIP,"slip":{},"past":[]}
	Prep.leave_floor(model,Prep.crew(model),MEET_MINUTES)
	model.log_event("The crew agreed three standards of its own.")
	return ""

static func draw(model, what: String, count: int) -> int:
	return int(Draws.unit(int(model.s.business.get("shift_problem",{}).get("seed",0)),"crew_standard_"+what,"slip",int(model.s[KEY].next))*count)

static func advance(model) -> void:
	if not model.s.has(KEY): return
	var now: Dictionary=model.s[KEY]
	var minute: int=int(model.s.minute)
	if now.slip.is_empty():
		var here: Array=Prep.crew(model)
		if minute<int(now.next) or here.size()<2: return
		var who: int=here[draw(model,"who",here.size())]
		here.erase(who)
		now.slip={"minute":minute,"rule":draw(model,"rule",now.rules.size()),"who":name_of(model,who),"by":name_of(model,here[draw(model,"by",here.size())])}
		model.log_event("One of the crew's own standards has slipped. A colleague has seen it.")
		return
	var after: int=minute-int(now.slip.minute)
	if after>=GIVEN_UP or minute-after<model.shift_start(): close(model,"nobody")
	elif waits(int(now.habit))>=0 and after>=waits(int(now.habit)):
		if not Prep.crew(model).any(func(who): return name_of(model,who)==now.slip.by): # gone home: somebody else has seen it too
			var others: Array=Prep.crew(model).filter(func(who): return name_of(model,who)!=now.slip.who)
			if others.is_empty(): return
			now.slip.by=name_of(model,others[0])
		close(model,"colleague")

## The supervisor says it. "" when it was said.
static func step_in(model) -> String:
	var no: String=refusal(model)
	if no!="": return no
	if book(model).get("slip",{}).is_empty(): return "Nothing has slipped at the moment."
	close(model,"soon" if int(model.s[KEY].habit)>0 else "needed")
	return ""

## When everybody waits for the supervisor, only a question brings the habit back: who says it next time?
static func ask_who(model) -> String:
	var no: String=refusal(model)
	if no!="": return no
	if not model.s.has(KEY) or int(model.s[KEY].habit)>0: return "The crew reminds each other already."
	model.s[KEY].habit=1
	Prep.leave_floor(model,Prep.crew(model),ASK_MINUTES)
	model.log_event("You asked the crew who speaks up next time. They want to do it themselves again.")
	return ""

static func close(model, how: String) -> void:
	var now: Dictionary=model.s[KEY]
	var slip: Dictionary=now.slip
	var lapses: Array=Drift.open_lapses(model) if how=="colleague" else []
	if not lapses.is_empty(): Drift.put_right(model,int(lapses[0].kind))
	now.past.append({"minute":int(slip.minute),"shift":Prep.shift(model),"rule":int(slip.rule),"by":slip.by,"how":how,"after":int(model.s.minute)-int(slip.minute),"habit":int(now.habit),"more":not lapses.is_empty()})
	if now.past.size()>KEPT: now.past.pop_front()
	now.habit=clampi(int(now.habit)+{"colleague":1,"soon":-1}.get(how,0),0,MOST)
	now.next=int(model.s.minute)+GAP[0]+draw(model,"gap",GAP[1]-GAP[0])
	now.slip={}
	if how=="colleague": model.log_event("%s reminded a colleague of a standard that the crew agreed." % slip.by)

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var now=state[KEY]
	var named:=func(value) -> bool: return value is String and value.length()<=100
	if not now is Dictionary or now.size()!=6 or not state.get("business") is Dictionary or not now.get("rules") is Array or now.rules.size()!=AGREED or not now.get("slip") is Dictionary or not now.get("past") is Array or now.past.size()>KEPT: return false
	if not Units.whole(now.get("shift"),1,int(state.business.get("shift",1))) or not Units.whole(now.get("habit"),0,MOST) or not Units.whole(now.get("next"),0,2147483647): return false
	if not now.rules.all(func(rule): return rule is Dictionary and rule.size()==2 and Units.whole(rule.get("id"),0,COUNT-1) and named.call(rule.get("by"))): return false
	if not now.slip.is_empty() and (now.slip.size()!=4 or not Units.whole(now.slip.get("minute"),0,int(state.minute)) or not Units.whole(now.slip.get("rule"),0,AGREED-1) or not named.call(now.slip.get("who")) or not named.call(now.slip.get("by"))): return false
	return now.past.all(func(row): return row is Dictionary and row.size()==8 and Units.whole(row.get("minute"),0,int(state.minute)) and Units.whole(row.get("shift"),1,int(state.business.get("shift",1))) and Units.whole(row.get("rule"),0,AGREED-1) \
		and named.call(row.get("by")) and row.get("how") is String and row.how in HOWS and Units.whole(row.get("after"),0,int(state.minute)) and Units.whole(row.get("habit"),0,MOST) and row.get("more") is bool)
