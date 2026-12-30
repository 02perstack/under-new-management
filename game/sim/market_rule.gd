extends RefCounted
## #1745: a new rule arrives in the middle of a market. First there are signs that nobody has to notice, then a notice
## with the date, then the rule itself. It covers the orders of one customer market. A firm can equip itself, which
## costs less the sooner it starts and wins buyers who want the certificate; it can pay somebody for papers on every
## order; or it can stop serving those customers. A firm that did nothing pays a penalty on every order.
## The three rules and all amounts are invented for the game. They are no statement about a real law.
##
## A rule is {"id", "starts", "dropped"}: `starts` counts rounds in a class market and quarters in a single-player one,
## from 1. What a firm did about it is kept on the firm: {way, when, spent, charged, orders, log: [[round, way]]}.

const Draws=preload("res://game/sim/draws.gd")
const RULES=[
	{"name":"Guards on every machine","market":0,
		"sign":"A trade paper writes about three accidents at open machines. A large buyer asks its suppliers for photographs of their guards.",
		"notice":"The rule is published: trade accounts may only buy parts that were made on guarded machines.",
		"equip":"Fit guards on the machines","paper":"Have an outside checker sign every order"},
	{"name":"A carbon figure for every order","market":0,
		"sign":"A newspaper writes that large companies will soon have to report the carbon in what they buy. One of them asks who can give figures.",
		"notice":"The rule is published: trade accounts may only buy parts that come with a carbon figure.",
		"equip":"Put meters on the machines and measure","paper":"Buy a carbon figure for every order"},
	{"name":"Proof of where the steel comes from","market":1,
		"sign":"Ships with sheet steel wait outside the port while officials talk. A carrier asks its customers what is in their boxes.",
		"notice":"The rule is published: urgent orders only cross the border with proof of where the steel comes from.",
		"equip":"Keep a steel register of your own","paper":"Let an agent write the papers for every order"}]
const PHASES=["sign","notice","force"]
const EQUIP={"sign":8000,"notice":14000,"force":24000}
const PAPER=45
const PENALTY=120
## Buyers under the rule prefer a firm that can show it is ready.
const READY_PULL=1.15
## In a single-player year the signs come to nothing this often, so that starting early is a decision and not a habit.
const DROPPED=0.3
## Which computer rival reads the signs, which one waits for the notice, and which one is taken by surprise.
const POLICY_PHASE={"quality leader":"sign","steady follower":"notice","price cutter":""}

static func words() -> Array:
	var found: Array=[]
	for rule in RULES: for key in ["name","sign","notice","equip","paper"]: found.append(rule[key])
	return found

static func yearly(class_seed: int, year: int, starts: int) -> Dictionary:
	return {"id":int(Draws.unit(class_seed,"market rule","which",year)*RULES.size()),"starts":starts,"dropped":year>0 and Draws.chance(DROPPED,class_seed,"market rule","dropped",year)}

## "" (nothing to see yet), "sign", "notice", "force", or "dropped" when the signs came to nothing.
static func phase(rule: Dictionary, now: int) -> String:
	if rule.is_empty() or now<int(rule.starts)-2: return ""
	if now>=int(rule.starts)-1 and rule.get("dropped",false): return "dropped"
	return PHASES[clampi(now-int(rule.starts)+2,0,2)]

static func done(firm: Dictionary) -> Dictionary:
	return firm.get("rule",{"way":"","when":"","spent":0,"charged":0,"orders":0,"log":[]})

## Why a firm cannot prepare in this way now, or "". Papers can be replaced by equipment later.
static func problem(firm: Dictionary, rule: Dictionary, way: String, now: int) -> String:
	var when: String=phase(rule,now)
	var mine: Dictionary=done(firm)
	if when in ["","dropped"] or not way in ["equip","paper"]: return "There is no rule to prepare for."
	if mine.way=="equip" or mine.way==way: return "Your firm is ready for the rule already."
	if way=="paper" and when=="sign": return "Nobody sells papers for a rule that has not been published."
	if way=="equip" and firm.model.s.cash<EQUIP[when]: return "Not enough cash for this."
	return ""

## Prepares a firm. Returns why it cannot, with nothing changed.
static func choose(firm: Dictionary, rule: Dictionary, way: String, now: int) -> String:
	var refusal: String=problem(firm,rule,way,now)
	if not refusal.is_empty(): return refusal
	var when: String=phase(rule,now)
	var mine: Dictionary=done(firm).duplicate(true)
	if way=="equip":
		firm.model.spend(EQUIP[when],"upkeep")
		mine.spent+=EQUIP[when]
	mine.way=way
	if mine.when.is_empty(): mine.when=when
	mine.log.append([now,way])
	firm.rule=mine
	return ""

## Takes back the choice just made, when the rest of the decision was refused.
static func undo(firm: Dictionary, was: Dictionary) -> void:
	firm.model.spend(int(was.spent)-int(done(firm).spent),"upkeep")
	firm.rule=was

## The computer rivals at the start of a round.
static func rivals(market, rule: Dictionary, now: int) -> void:
	var when: String=phase(rule,now)
	for firm in market.firms:
		if firm.policy.is_empty() or not done(firm).way.is_empty(): continue
		if when==POLICY_PHASE[firm.policy]: choose(firm,rule,"equip",now)
		elif now>int(rule.get("starts",now)): choose(firm,rule,"paper",now) # one round of penalties was enough

## How much more buyers of one customer market want this firm while the rule holds.
static func pull(market, index: int, m: int) -> float:
	var id: int=market.outside.get("rule",-1)
	return READY_PULL if id>=0 and RULES[id].market==m and done(market.firms[index]).way=="equip" else 1.0

## After a shift: papers or penalties for the orders of the covered market that were delivered since `since`.
static func charge(market, firm: Dictionary, since: int) -> void:
	var id: int=market.outside.get("rule",-1)
	if id<0: return
	var count: int=firm.model.s.jobs.filter(func(job): return job.get("market",-1)==RULES[id].market and job.status=="Delivered" and job.finished>since).size()
	var mine: Dictionary=done(firm)
	mine.orders+=count
	firm.rule=mine
	if mine.way=="equip" or count==0: return
	var amount: int=count*(PAPER if mine.way=="paper" else PENALTY)
	mine.charged+=amount
	firm.model.spend(amount,"upkeep")

## What one firm sees of the rule now, or {}. The first signs do not say what the rule will be.
static func view(rule: Dictionary, firm: Dictionary, now: int) -> Dictionary:
	var when: String=phase(rule,now)
	if when.is_empty(): return {}
	var law: Dictionary=RULES[rule.id]
	return {"phase":when,"name":"" if when=="sign" else law.name,"text":law.sign if when in ["sign","dropped"] else law.notice,"starts":int(rule.starts),"market":law.market,
		"equip":law.equip,"cost":EQUIP.get(when,0),"later":EQUIP.get({"sign":"notice","notice":"force"}.get(when,""),0),"paper":law.paper,"each":PAPER,"penalty":PENALTY,"way":done(firm).way}

## Prepared and surprised firms side by side. `profits` holds what each earned since the first signs.
static func compare(market, rule: Dictionary, profits: Array) -> Array:
	return range(market.firms.size()).map(func(i):
		var mine: Dictionary=done(market.firms[i])
		var way: String=mine.way
		if way.is_empty() and not RULES[rule.id].market in market.firms[i].markets: way="left"
		return {"firm":i+1,"way":way,"when":mine.when,"spent":mine.spent,"charged":mine.charged,"orders":mine.orders,"profit":profits[i]})
