extends RefCounted
## #1588: a set of small projects whose results range from nothing to very much, funded in stages at fixed dates and judged together.
##
## The six results are drawn once, from the saved factory, when the first idea is funded. The draw is kept in state.small_bets, so a
## loaded game gives the same outcome. A date comes with each shift, DATES in all. At each date an idea is funded for its next stage, waits
## or is closed; an idea that is still open after the last date closes without a return. A paid stage teaches something: at the next date
## the chances are worked out again from what was seen (Bayes), and after the last stage the money comes in. Names, costs, chances and
## amounts are invented for the exercise.
const Units=preload("res://game/sim/units.gd")
const Seeded=preload("res://game/sim/seeded_challenge.gd")
const People=preload("res://game/sim/people.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const KEY="small_bets"
const DATES=5
const IDEAS=[
	{"id":"lid","name":"A lid that needs no glue","costs":[60,120,240]},
	{"id":"offcut","name":"A box made of offcuts","costs":[40,100,200]},
	{"id":"rental","name":"Frames for rent","costs":[80,160,300]},
	{"id":"kit","name":"A repair kit for customers","costs":[50,100,220]},
	{"id":"jig","name":"A jig that sets itself","costs":[70,150,260]},
	{"id":"label","name":"A label that shows a hard knock","costs":[60,140,280]},
]
const CLASSES=["nothing","some","very much"]
## Chances in percent before anything is known, and what one whole idea can bring in, in dollars.
const CHANCE=[60,30,10]
const RETURNS=[[0,0],[200,900],[3000,9000]]
## Chance in percent that a paid stage looks good, for an idea that will bring nothing, some or very much. The last stage tells all.
const GOOD=[[35,60,85],[20,60,90]]

static func shift(model) -> int: return People.current_shift(model)

static func idea(id: String) -> Dictionary:
	for row in IDEAS: if row.id==id: return row
	return {}

## Date 1 is the shift in which the first idea was funded; 0 before that.
static func date(model) -> int:
	return shift(model)-int(model.s[KEY].first_shift)+1 if model.s.has(KEY) else 0

static func over(model) -> bool: return date(model)>DATES

## One result per idea: which class, how much, and whether each of the first two stages looks good.
static func deal(seed_value: int) -> Array:
	var state: Array=[posmod(seed_value,2147483646)+1]
	for i in 3: Seeded.draw(state,2) # near seeds start with near numbers
	var out: Array=[]
	for row in IDEAS:
		var roll: int=Seeded.draw(state,100)
		var kind: int=0 if roll<CHANCE[0] else 1 if roll<CHANCE[0]+CHANCE[1] else 2
		var amount: int=int(RETURNS[kind][0])+10*Seeded.draw(state,(int(RETURNS[kind][1])-int(RETURNS[kind][0]))/10+1)
		var signs: Array=GOOD.map(func(chances): return Seeded.draw(state,100)<int(chances[kind]))
		out.append({"kind":kind,"amount":amount,"signs":signs})
	return out

## The chances in percent of nothing, some and very much, from the stages whose lesson is in.
static func chances(signs: Array) -> Array:
	var weight: Array=CHANCE.map(func(c): return float(c))
	for i in signs.size():
		for kind in 3: weight[kind]*=float(GOOD[i][kind] if signs[i] else 100-int(GOOD[i][kind]))
	var total: float=weight.reduce(func(a,b): return a+b,0.0)
	return weight.map(func(w): return w*100.0/total)

## What the manager may know about one idea now.
static func view(model, id: String) -> Dictionary:
	var row: Dictionary=idea(id)
	var out: Dictionary={"id":id,"name":row.name,"costs":row.costs,"paid":0,"spent":0,"state":"open","signs":[],"asked":false}
	if model.s.has(KEY):
		var bet: Dictionary=model.s[KEY].bets[id]
		out.paid=bet.funded.size()
		out.asked=int(bet.last)==shift(model)
		out.signs=bet.signs.slice(0,bet.funded.filter(func(at): return int(at)<shift(model)).size())
		if bet.has("returned"): out.merge({"state":"paid out","returned":int(bet.returned)},true)
		elif bet.has("closed"): out.state="closed"
		elif over(model): out.state="closed"
	for i in out.paid: out.spent+=int(row.costs[i])
	out.needed=int(row.costs.reduce(func(a,b): return a+b,0))-out.spent if out.state=="open" else 0
	out.next=int(row.costs[out.paid]) if out.state=="open" and out.paid<row.costs.size() else 0
	out.chances=chances(out.signs)
	return out

static func refusal(model, id: String) -> String:
	if idea(id).is_empty(): return "Choose one of the ideas."
	if not model.s.has("business") or not model.s.has("finance"): return "Small bets belong to a campaign business."
	if over(model): return "The last date has passed."
	var now: Dictionary=view(model,id)
	if now.state!="open": return "This idea is no longer open."
	if now.asked: return "You have decided on this idea at this date. The next date comes with the next shift."
	return ""

static func fund(model, id: String) -> String:
	var refused: String=refusal(model,id)
	if not refused.is_empty(): return refused
	var now: Dictionary=view(model,id)
	if now.next==0: return "All of it is paid. The result comes in with the next shift."
	if float(model.s.cash)<float(now.next): return "There is not enough cash for this stage."
	if not model.s.has(KEY): open_set(model)
	var stage: int=int(now.paid)
	refused=Ledger.move(model,float(now.next),"upkeep","cash","small_bet","bet:%s:%d" % [id,stage+1])
	if not refused.is_empty(): return refused
	model.s.finance.expenses+=float(now.next)
	var bet: Dictionary=model.s[KEY].bets[id]
	bet.funded.append(shift(model))
	bet.last=shift(model)
	model.log_event("Small bet funded: %s." % now.name)
	return "Paid. What it teaches comes in with the next shift."

static func close(model, id: String) -> String:
	var refused: String=refusal(model,id)
	if not refused.is_empty(): return refused
	if not model.s.has(KEY) or int(view(model,id).paid)==0: return "Nothing is paid for this idea yet, so there is nothing to close."
	var bet: Dictionary=model.s[KEY].bets[id]
	if bet.funded.size()==idea(id).costs.size(): return "All of it is paid. The result comes in with the next shift."
	bet.closed=shift(model)
	bet.last=shift(model)
	model.log_event("Small bet closed: %s." % idea(id).name)
	return "Closed. The money already spent stays spent; the rest is free for other ideas."

static func open_set(model) -> void:
	# The state of this factory at this minute; stored, so nothing later can change the draw.
	var seed_value: int=JSON.stringify([model.s.minute,roundi(float(model.s.cash)*100.0),model.s.jobs.map(func(job): return [job.name,job.due,job.price])]).sha256_text().left(7).hex_to_int()
	var bets: Dictionary={}
	var dealt: Array=deal(seed_value)
	for i in IDEAS.size(): bets[IDEAS[i].id]={"kind":dealt[i].kind,"amount":dealt[i].amount,"signs":dealt[i].signs,"funded":[],"last":0}
	model.s[KEY]={"seed":seed_value,"first_shift":shift(model),"bets":bets}

## A new shift has started: an idea whose last stage was paid in an earlier shift brings in its money, once.
static func open_date(model) -> void:
	for row in IDEAS:
		var bet: Dictionary=model.s[KEY].bets[row.id]
		if bet.has("returned") or bet.funded.size()<row.costs.size() or int(bet.funded.back())>=shift(model): continue
		if int(bet.amount)>0 and not Ledger.move(model,float(bet.amount),"cash","revenue","small_bet","bet:%s:return" % row.id).is_empty(): continue
		bet.returned=int(bet.amount)
		model.s.finance.collected+=float(bet.amount)
		model.log_event("Small bet paid out: %s, $%d." % [row.name,int(bet.amount)])

## The whole set, over all its dates: one idea says little, so nothing here praises or blames a single one.
static func verdict(model) -> Dictionary:
	var out: Dictionary={"funded":0,"open":0,"spent":0,"needed":0,"returned":0,"paid_off":0,"losing":0,"saved":0,"date":date(model),"final":false}
	if not model.s.has(KEY): return out
	for row in IDEAS:
		var now: Dictionary=view(model,row.id)
		if now.paid==0: continue
		out.funded+=1
		out.spent+=now.spent
		out.returned+=int(now.get("returned",0))
		if now.state=="open":
			out.open+=1
			out.needed+=now.needed
		elif int(now.get("returned",0))>now.spent: out.paid_off+=1
		else: out.losing+=1
		if now.state=="closed": out.saved+=int(row.costs.reduce(func(a,b): return a+b,0))-now.spent
	out.net=out.returned-out.spent
	out.final=over(model) or out.funded==IDEAS.size() and out.open==0
	return out

static func valid_state(state) -> bool:
	if not state.has(KEY): return true
	var set_now=state[KEY]
	if not set_now is Dictionary or not Units.whole(set_now.get("seed"),0,268435455) or not Units.whole(set_now.get("first_shift"),1,1000000) or not set_now.get("bets") is Dictionary: return false
	if set_now.bets.size()!=IDEAS.size(): return false
	var dealt: Array=deal(int(set_now.seed))
	for i in IDEAS.size():
		var bet=set_now.bets.get(IDEAS[i].id)
		if not bet is Dictionary or not Units.whole(bet.get("last"),0,1000000) or not bet.get("funded") is Array or bet.funded.size()>IDEAS[i].costs.size(): return false
		if bet.get("kind")!=dealt[i].kind or bet.get("amount")!=dealt[i].amount or bet.get("signs")!=dealt[i].signs: return false
		if not bet.funded.all(func(at): return Units.whole(at,int(set_now.first_shift),int(set_now.first_shift)+DATES-1)): return false
		for stage in range(1,bet.funded.size()): if int(bet.funded[stage])<=int(bet.funded[stage-1]): return false
		if bet.has("closed") and not Units.whole(bet.closed,int(set_now.first_shift),int(set_now.first_shift)+DATES-1): return false
		if bet.has("returned") and (bet.returned!=bet.amount or bet.funded.size()<IDEAS[i].costs.size()): return false
	return true
