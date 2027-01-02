extends RefCounted
## #1671: a talk with the customer's planner about a later date for an order that will be late. The contract way
## (simulation.gd:later_date) stays beside it. The planner has a limit and one or two fears, drawn from the run's seed and the
## order, so a save meets the same person; the page gives only signs of them, each with how sure it is, until the talk is over.
## What the player says changes how cornered the planner is, and a cornered planner can accept less. All numbers are authored.
## State on the order, `date_talk`: {due, price, expected, cornered, end, agreed, discount, goodwill, steps [{say, heard, mood}]}.
## `due` and `price` are those from before the talk. `heard`: the fear or the minute the player heard, or the date offered.
const Draws=preload("res://game/sim/draws.gd")
const Units=preload("res://game/sim/units.gd")
const Credit=preload("res://game/sim/service_agreement.gd")
const NAMES=["Ari Tallow","Kit Merrow","Noa Vellick","Remy Stroud","Jules Hatchell","Sam Orrin"]
const FEARS=["blame","gift","again"]
## The offer that gives the planner something to show their own boss against each fear.
const ANSWERS={"letter":"blame","cut":"gift","credit":"again"}
## What can be said, and how often.
const USES={"ask":2,"door":2,"promise":1,"ultimatum":1,"blame":1}
const ENDS=["","deal","broken","left","time"]
const TURNS=6
## How cornered the planner is: 0 at ease to 4, where they break off.
const START=1
const AGREES_BADLY=3
const BREAKS=4
## Minutes past the first date that a planner can sign alone: LIMIT_FROM to LIMIT_TO in steps of 5.
const LIMIT_FROM=45
const LIMIT_TO=120
const PRESSURE=15 # minutes lost for each step into the corner
const UNCOVERED=30 # minutes lost with nothing to show their boss
const MARGIN=15 # the minutes to spare in simulation.gd:later_date
const GIVE_OR_TAKE=20
const RIGHT=0.75 # the share of fears that are heard rightly
const REPROACH=0.25 # the share of questions that are heard as a reproach
const CUT_PERCENT=4

static func draw(model, job: Dictionary, what: String, index: int=0) -> float:
	return Draws.unit(model.LatePayers.run_seed(model),"date_talk "+what,"%s:%d" % [job.customer,int(job.id)],index)

static func contact(job: Dictionary) -> String:
	return NAMES[int(Draws.unit(0,"date_talk name",str(job.customer),0)*NAMES.size())]

static func limit(model, job: Dictionary) -> int:
	return LIMIT_FROM+5*int(draw(model,job,"limit")*((LIMIT_TO-LIMIT_FROM)/5+1))

static func fears(model, job: Dictionary) -> Array:
	var first: int=int(draw(model,job,"fear")*FEARS.size())
	var out: Array=[FEARS[first]]
	if draw(model,job,"two fears")<0.5: out.append(FEARS[(first+1+int(draw(model,job,"second fear")*2))%FEARS.size()])
	return out

static func of(job: Dictionary) -> Dictionary:
	return job.get("date_talk",{"due":int(job.due),"price":int(job.price),"expected":int(job.due),"cornered":START,"end":"","agreed":0,"discount":0,"goodwill":0,"steps":[]})

## A market firm, a day written for a role and a Casual Factory have only the contract way.
static func possible(model, job: Dictionary) -> bool:
	return model.crew_lives_on() and of(job).end==""

static func can(talk: Dictionary, move: String) -> bool:
	return ANSWERS.has(move) or talk.steps.filter(func(row): return row.say==move).size()<int(USES.get(move,0))

## What an offer takes off the price, and what goes back if the new date is missed too.
static func discount(price: int) -> int: return roundi(price*CUT_PERCENT/100.0)
static func credit(price: int) -> int: return roundi(price*Credit.CREDIT_PERCENT/100.0)

## Does this offer answer something they fear?
static func covers(model, job: Dictionary, move: String) -> bool:
	return ANSWERS.get(move,"") in fears(model,job)

## The minutes past the first date they would sign now. A threat leaves them no time to ask for cover.
static func allowance(model, job: Dictionary, move: String, cornered: int) -> int:
	return limit(model,job)-PRESSURE*cornered-(0 if move=="ultimatum" or covers(model,job,move) else UNCOVERED)

## One thing said, or one offer (a key of ANSWERS) for the date with or without time to spare. "" when it was said.
static func say(model, id: int, move: String, spare: bool=true) -> String:
	var found: Dictionary=model.later_date(id)
	if found.has("error"): return found.error
	var job: Dictionary=model.s.jobs[id]
	if not possible(model,job): return "This talk is over."
	var talk: Dictionary=of(job)
	if not can(talk,move): return "You have said that already."
	var due: int=int(found.due)-(0 if spare or move=="ultimatum" else MARGIN)
	var turn: int=talk.steps.size()
	var heard: int=0
	var change: int=0
	match move:
		"ask":
			heard=fear_heard(model,job,turn)
			change=1 if draw(model,job,"reproach",turn)<REPROACH else 0
		"door":
			heard=int(talk.due)+limit(model,job)-GIVE_OR_TAKE+5*int(draw(model,job,"limit heard",turn)*(GIVE_OR_TAKE*2/5+1))
			change=-1
		"promise": change=0 if word_spent(talk) else -1
		"ultimatum":
			heard=due
			change=2
		"blame": change=2
		_: heard=due
	job.date_talk=talk
	talk.expected=int(found.due)-MARGIN
	talk.cornered=clampi(int(talk.cornered)+change,0,BREAKS)
	var offer: bool=ANSWERS.has(move)
	var accepted: bool=(offer or move=="ultimatum") and due-int(talk.due)<=allowance(model,job,move,int(talk.cornered))
	if offer and not accepted: talk.cornered=mini(int(talk.cornered)+1,BREAKS) # saying no costs them face as well
	talk.steps.append({"say":move,"heard":heard,"mood":int(talk.cornered)})
	if accepted: agree(model,job,move,due)
	elif int(talk.cornered)>=BREAKS:
		talk.end="broken"
		talk.goodwill=model.LatePayers.change_goodwill(model,job.customer,-1)
		record(model,job,"%s breaks off the talk about order %02d. The date stays." % [job.customer,id+1])
	elif talk.steps.size()>=TURNS: talk.end="time"
	return ""

## After a last word that was not the last, a promise calms nobody.
static func word_spent(talk: Dictionary) -> bool:
	return talk.steps.any(func(row): return row.say=="ultimatum")

static func fear_heard(model, job: Dictionary, turn: int) -> int:
	var true_ones: Array=fears(model,job)
	var right: bool=draw(model,job,"sign",turn)<RIGHT
	var pool: Array=FEARS.filter(func(fear): return (fear in true_ones)==right)
	return FEARS.find(pool[int(draw(model,job,"which sign",turn)*pool.size())])

## The deal goes through the same fields as the contract way, so the invoice, the forecast and the standing need nothing new.
static func agree(model, job: Dictionary, move: String, due: int) -> void:
	var talk: Dictionary=job.date_talk
	talk.end="deal"
	talk.agreed=due
	talk.discount=discount(int(talk.price)) if move=="cut" else 0
	job.due=due
	job.price-=talk.discount
	job.renegotiated=true
	if move=="credit": job.breach_credit=int(job.get("breach_credit",0))+credit(int(talk.price))
	talk.goodwill=model.LatePayers.change_goodwill(model,job.customer,1 if theirs(model,job) and yours(talk) else -1 if int(talk.cornered)>=AGREES_BADLY else 0)
	var when: String=model.clock_at(due)
	record(model,job,"%s agrees after a talk: order %02d is now due at %s." % [job.customer,int(job.id)+1,when] if int(talk.discount)==0
		else "%s agrees after a talk: order %02d is now due at %s, for %s less." % [job.customer,int(job.id)+1,when,model.dollars(int(talk.discount))])

static func record(model, job: Dictionary, message: String) -> void:
	model.trace_order(job,message)
	model.log_event(message,{"order":int(job.id)})

## Can they explain the deal to their boss: it answers a fear, and nobody forced it.
static func theirs(model, job: Dictionary) -> bool:
	var talk: Dictionary=of(job)
	return talk.end=="deal" and covers(model,job,talk.steps.back().say) and int(talk.cornered)<AGREES_BADLY-1

## Can you explain it: the date has time to spare.
static func yours(talk: Dictionary) -> bool:
	return talk.end=="deal" and int(talk.agreed)>int(talk.expected)

## Leaves the talk with the door open: the contract way is still there.
static func leave(model, id: int) -> String:
	if id<0 or id>=model.s.jobs.size() or not model.s.jobs[id].has("date_talk") or model.s.jobs[id].date_talk.end!="": return "This talk is over."
	model.s.jobs[id].date_talk.end="left"
	return ""

static func valid_state(state: Dictionary) -> bool:
	for job in state.get("jobs",[]):
		if not job.has("date_talk"): continue
		var talk=job.date_talk
		if not talk is Dictionary or talk.size()!=9 or not job.get("customer") is String or not talk.get("end") is String or talk.end not in ENDS: return false
		for field in ["due","price","expected","agreed","discount"]: if not Units.whole(talk.get(field),0,2147483647): return false
		if not Units.whole(talk.get("cornered"),0,BREAKS) or not Units.whole(talk.get("goodwill"),-1,1): return false
		if not talk.get("steps") is Array or talk.steps.is_empty() or talk.steps.size()>TURNS: return false
		for row in talk.steps:
			if not row is Dictionary or row.size()!=3 or not row.get("say") is String or not (USES.has(row.say) or ANSWERS.has(row.say)): return false
			if not Units.whole(row.get("heard"),0,2147483647 if row.say!="ask" else FEARS.size()-1) or not Units.whole(row.get("mood"),0,BREAKS): return false
		if talk.end=="deal" and not (ANSWERS.has(talk.steps.back().say) or talk.steps.back().say=="ultimatum"): return false
	return true
