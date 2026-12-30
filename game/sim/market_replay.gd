extends RefCounted
## #1748: after the market, the firm that did worst is played again from the start of its worst round, by somebody else.
## Everything around it stays what it was: the same events, computer rivals with the same policies, and firms run by
## people that repeat the decisions they made then. Agreements and board votes are not repeated. The first history is
## never written to. A class does this in market_session.gd, a single player on game/ui/market_year.gd.
## history: [{"firms": [{orders, sales, on_time, cash, profit, price}]}], one entry a round.

const Rule=preload("res://game/sim/market_rule.gd")

## {"firm", "entry"}: the firm that earned least over `history`, and the place in it of that firm's worst round among
## those in `open`. {} when none of them can be opened.
static func worst(history: Array, open: Array) -> Dictionary:
	if history.is_empty() or open.is_empty(): return {}
	var sums: Array=range(history[0].firms.size()).map(func(i): return history.reduce(func(sum,entry): return sum+float(entry.firms[i].profit),0.0))
	var firm: int=sums.find(sums.min())
	return {"firm":firm,"entry":open.reduce(func(best,at): return at if history[at].firms[firm].profit<history[best].firms[firm].profit else best,open[0])}

## Before a round: the people's firms get ready for a new rule when they did the first time.
static func prepare(market, first, seat: int, rule: Dictionary, now: int) -> void:
	for i in range(market.firms.size()):
		if i==seat or not market.firms[i].policy.is_empty(): continue
		for step in Rule.done(first.firms[i]).log: if int(step[0])==now: Rule.choose(market.firms[i],rule,step[1],now)

## Before a shift: the people's firms decide what they decided the first time. What a firm can no longer pay is left out.
static func follow(market, first, seat: int) -> void:
	for i in range(market.firms.size()):
		if i==seat or not market.firms[i].policy.is_empty(): continue
		var decision=first.firms[i].decisions.get(market.step)
		if decision==null: continue
		if market.submit(i,market.step,decision).is_empty(): continue
		decision=decision.merged({"capacity_change":[],"quality_spend":0},true)
		if not market.submit(i,market.step,decision).is_empty(): market.submit(i,market.step,decision.merged({"material_orders":[]},true))

## Both histories of the firm, round by round; `second` is null until it has been played.
static func compare(first: Array, second: Array, firm: int, entry: int) -> Array:
	return range(entry,first.size()).map(func(at): return {"round":int(first[at].get("round",at+1)),"first":first[at].firms[firm],"second":second[at].firms[firm] if at<second.size() else null})
