extends RefCounted

## The league table (#133). A course picks the one measure it ranks on; the others stay visible beside it.
## Firms in one market share its scenario, rules and horizon, so only those are compared.

const Market=preload("res://game/sim/market.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const MEASURES=["profit","cash","delivery","quality"]
const COSTS=["cost_of_sales","materials","wages","upkeep","carrying","site_items","interest"]

## Profit from the firm's own books, in money. Equipment depreciation is not charged.
static func profit(model) -> float:
	var cents: int=-Ledger.balance(model,"revenue")
	for account in COSTS: cents-=Ledger.balance(model,account)
	return cents/100.0

## One row per firm. A measure with nothing to measure is null. A firm that stopped before the end of the
## last step, or a market with no step run, has no comparable result.
static func rows(market) -> Array:
	var list: Array=[]
	for i in range(market.firms.size()):
		var firm: Dictionary=market.firms[i]
		var open: Dictionary=firm.model.quality_metrics()
		var checks: int=firm.checks+int(open.first_checks)
		var due: Array[int]=Market.on_time_counts(firm.model)
		list.append({"firm":i,"complete":not market.report.is_empty() and str(market.report.firms[i].stopped).is_empty(),
			"profit":profit(firm.model),"cash":float(firm.model.s.cash),
			"delivery":null if due[1]==0 else float(due[0])/due[1],"quality":null if checks==0 else float(firm.passes+int(open.first_passes))/checks})
	return list

## Rows in league order, each with a rank. Equal scores share a rank and list by firm number; a firm with
## no comparable result has rank 0 and lists last.
static func rank(list: Array, measure: String) -> Array:
	var ranked: Array=[]
	var rest: Array=[]
	for row in list:
		var copy: Dictionary=row.duplicate()
		copy.rank=0
		if copy.complete and copy[measure]!=null: ranked.append(copy)
		else: rest.append(copy)
	ranked.sort_custom(func(a,b): return a[measure]>b[measure] if not is_equal_approx(a[measure],b[measure]) else a.firm<b.firm)
	for i in range(ranked.size()):
		ranked[i].rank=ranked[i-1].rank if i>0 and is_equal_approx(ranked[i][measure],ranked[i-1][measure]) else i+1
	return ranked+rest
