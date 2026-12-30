extends RefCounted
## #1739: an agreement between two firms of the class market. One firm offers and writes what it promises, the other
## accepts and writes its own promise. It holds for a number of rounds. Either side can leave it without a word: the
## partner finds out when the round is over, and everybody can see the record for the rest of the market.
## There is no agreement about prices or about who serves whom: that is not a partnership but a cartel.
## State: `deals` in market_session.gd's `course`. Money moves inside a round only, so it is saved with the round.

const Guess=preload("res://game/sim/market_guess.gd")
const STEEL=0
const CUSTOMERS=1
const MACHINES=2
const KINDS=[
	{"name":"Buy steel together","rounds":2,"promise":"We buy all our sheet stock from Standard.","effect":"Both pay 10% less for steel from Standard. If one firm leaves, the other pays 10% more in that round."},
	{"name":"Pass on the customers we lose","rounds":2,"promise":"We pay 10% of the price for every order the partner sends us.","effect":"Customers who give up on one firm because it is late go to the other one, and not to nobody."},
	{"name":"Buy machine upgrades together","rounds":1,"promise":"We buy a machine upgrade in the next round.","effect":"When both buy, each gets 15% of its price back."}]
const TOGETHER_PERCENT=90
const ALONE_PERCENT=110
const FEE=0.10
const REBATE=0.15
## What a firm must put down for each agreement it has broken. It comes back when the agreement is kept, and goes to the partner when not.
const DEPOSIT=5000
const OPEN=["offered","agreed","running"]

static func words() -> Array: return KINDS.map(func(kind): return kind.name)+KINDS.map(func(kind): return kind.promise)+KINDS.map(func(kind): return kind.effect)

static func all(session) -> Array: return session.course.get("deals",[])

static func broken(session, firm: int) -> int: return all(session).filter(func(deal): return firm in deal.broke).size()

static func find(session, id, firm: int, states: Array) -> Dictionary:
	for deal in all(session): if session.Units.whole(id,deal.id,deal.id) and firm in deal.firms and deal.state in states: return deal
	return {}

## A computer rival keeps what it agrees. It buys no machines, and wants nothing to do with a firm that broke an agreement.
static func offer(session, firm: int, request: Dictionary) -> String:
	if session.course.has("ended"): return "This market has ended."
	var text=Guess.typed(request.get("text"))
	if not session.Units.whole(request.get("kind"),0,KINDS.size()-1) or not session.Units.whole(request.get("to"),1,session.market.firms.size()) or int(request.to)==firm+1: return "Choose an agreement and another firm."
	if text==null: return "Write what your firm promises, in 1 to 200 characters."
	var to: int=int(request.to)-1
	var kind: int=int(request.kind)
	if all(session).any(func(deal): return deal.kind==kind and deal.state in OPEN and (firm in deal.firms or to in deal.firms)): return "One of the two firms has an agreement or an offer of this kind already."
	var deal: Dictionary={"id":all(session).size()+1,"kind":kind,"firms":[firm,to],"texts":[text,""],"state":"offered","round":session.rounds+1,"left":int(KINDS[kind].rounds),"leaving":[],"broke":[],"deposit":[0,0],"sent":[0,0],"money":[0,0]}
	if not session.market.firms[to].policy.is_empty(): deal.state="refused" if kind==MACHINES or broken(session,firm)>0 else "agreed"
	if not session.course.has("deals"): session.course.deals=[]
	session.course.deals.append(deal)
	return ""

static func reply(session, firm: int, request: Dictionary) -> String:
	if session.course.has("ended"): return "This market has ended."
	var deal: Dictionary=find(session,request.get("id"),firm,["offered"])
	if deal.is_empty() or deal.firms[1]!=firm or not request.get("yes") is bool: return "That offer is not open."
	if request.yes:
		var text=Guess.typed(request.get("text"))
		if text==null: return "Write what your firm promises, in 1 to 200 characters."
		deal.texts[1]=text
	deal.state="agreed" if request.yes else "refused"
	return ""

## Leaves an agreement from the next round on, or changes its mind. Only the instructor and the firm itself can see it.
## An offer that nobody has answered is simply taken back.
static func leave(session, firm: int, request: Dictionary) -> String:
	var deal: Dictionary=find(session,request.get("id"),firm,OPEN)
	if deal.is_empty() or not request.get("leave") is bool: return "That agreement is not open."
	if deal.state=="offered":
		if deal.firms[0]!=firm: return "Answer the offer first."
		deal.state="refused"
		return ""
	deal.leaving.erase(firm)
	if request.leave: deal.leaving.append(firm)
	return ""

static func model(session, firm: int): return session.market.firms[firm].model

static func pay(session, firm: int, amount: int) -> void:
	if amount!=0: model(session,firm).spend(amount,"upkeep")

## Before the first shift of a round: deposits, steel prices and whose customers go where.
static func begin(session) -> void:
	var partners: Dictionary={}
	for deal in all(session):
		if not deal.state in ["agreed","running"]: continue
		if deal.state=="agreed":
			for side in 2:
				deal.deposit[side]=mini(DEPOSIT*broken(session,deal.firms[side]),maxi(0,int(model(session,deal.firms[side]).s.cash)))
				pay(session,deal.firms[side],deal.deposit[side])
		deal.state="running"
		match deal.kind:
			STEEL:
				for firm in deal.firms: if firm<session.teams and session.drafts[firm].supplier!=0 and not firm in deal.leaving: deal.leaving.append(firm)
				for side in 2: price_steel(session,deal.firms[side],100 if deal.firms[side] in deal.leaving else (ALONE_PERCENT if deal.firms[1-side] in deal.leaving else TOGETHER_PERCENT))
			CUSTOMERS:
				for side in 2: if not deal.firms[side] in deal.leaving: partners[deal.firms[side]]=deal.firms[1-side]
			MACHINES:
				for side in 2:
					var chosen: int=session.drafts[deal.firms[side]].upgrade
					deal.money[side]=0 if chosen<0 else roundi(model(session,deal.firms[side]).equipment_upgrade_cost(model(session,deal.firms[side]).s.stations[chosen])*REBATE)
	if not partners.is_empty(): session.market.outside.merge({"partners":partners,"sent":{},"fees":{}},true)

static func price_steel(session, firm: int, percent: int) -> void:
	var supply: Dictionary=model(session,firm).s.supply
	var standard: Dictionary=session.Model.SUPPLIERS[0]
	supply.erase("agreements")
	if percent!=100: supply.agreements={standard.name:{"percent":percent,"lead":standard.lead,"min_lots":0,"from":int(model(session,firm).s.minute),"period":0,"lots":0}}

## Called by market.gd for every customer market in every shift: `lost` are the orders each firm lost by being late.
## The partner is judged by the same customers, so it does not get all of them.
static func pass_on(market, m: int, shares: Array[int], lost: Array[int]) -> void:
	var partners: Dictionary=market.outside.get("partners",{})
	for from in partners:
		var to: Dictionary=market.firms[partners[from]]
		if not m in to.markets or to.model.shift_ended(): continue
		var sent: int=roundi(lost[from]*market.stays(to.model))
		shares[partners[from]]+=sent
		market.outside.sent[from]=int(market.outside.sent.get(from,0))+sent
		market.outside.fees[from]=float(market.outside.fees.get(from,0))+sent*to.price*market.MARKETS[m].percent/100.0*FEE

## After the last shift of a round, before the drafts are cleared: who kept what it promised, and what that costs.
static func settle(session) -> void:
	for deal in all(session):
		if deal.state!="running": continue
		if deal.kind==STEEL: for firm in deal.firms: price_steel(session,firm,100)
		if deal.kind==CUSTOMERS:
			for side in 2:
				deal.sent[side]+=int(session.market.outside.get("sent",{}).get(deal.firms[side],0))
				if deal.firms[1-side] in deal.leaving: continue # it keeps the money
				var fee: int=roundi(session.market.outside.get("fees",{}).get(deal.firms[side],0.0))
				pay(session,deal.firms[1-side],fee)
				pay(session,deal.firms[side],-fee)
				deal.money[side]+=fee
				deal.money[1-side]-=fee
		if deal.kind==MACHINES:
			for firm in deal.firms: if (session.drafts[firm].upgrade<0 or firm in session.running.unpaid) and not firm in deal.leaving: deal.leaving.append(firm)
			for side in 2:
				if not deal.leaving.is_empty(): deal.money[side]=0
				pay(session,deal.firms[side],-deal.money[side])
		deal.left-=1
		if deal.leaving.is_empty() and deal.left>0: continue
		deal.state="kept" if deal.leaving.is_empty() else "broken"
		deal.broke=deal.leaving
		for side in 2:
			var forfeited: bool=deal.firms[side] in deal.broke and not deal.firms[1-side] in deal.broke
			pay(session,deal.firms[1-side if forfeited else side],-deal.deposit[side])

## Everybody's record, which is what the market remembers.
static func records(session) -> Array:
	return range(session.market.firms.size()).map(func(firm): return {"firm":firm+1,"kept":all(session).filter(func(deal): return deal.state=="kept" and firm in deal.firms).size(),
		"broken":broken(session,firm),"deposit":DEPOSIT*broken(session,firm)})

## The agreements of one firm, or all of them for the instructor (-1). A partner who is about to leave is not given away.
static func view(session, firm: int=-1) -> Array:
	return all(session).filter(func(deal): return firm<0 or firm in deal.firms).map(func(deal):
		var copy: Dictionary=deal.duplicate(true)
		copy.firms=deal.firms.map(func(one): return one+1)
		copy.broke=deal.broke.map(func(one): return one+1)
		copy.leaving=deal.leaving.filter(func(one): return firm<0 or one==firm).map(func(one): return one+1)
		return copy)
