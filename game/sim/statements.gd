extends RefCounted

## #172: the three weekly statements (income statement, balance sheet, cash flow), derived read-only from the ledger journal.
## Weeks are simulated weeks of Ledger.WEEK_MINUTES from minute 0. Accrued spending belongs to the week that earned it,
## not the later flush; spending not yet flushed is added to the current week without touching the journal.
## Straight-line depreciation (#101): each equipment purchase loses 1/LIFE_WEEKS of its cost per full
## week after the week it was bought, no salvage value. LIFE_WEEKS is a game assumption, shown on the screen.
const Ledger=preload("res://game/sim/ledger.gd")
const LIFE_WEEKS=104
const EXPENSES=["materials","wages","upkeep","carrying","site_items","interest"]

static func week_of(minute: int) -> int:
	return maxi(minute,0)/Ledger.WEEK_MINUTES

## The minute an entry's spending was earned: accrual flushes name the period or week boundary they closed.
static func earned_minute(entry: Dictionary) -> int:
	var parts: PackedStringArray=str(entry.get("ref","")).split(":")
	if entry.get("kind")=="spend" and parts.size()==3 and parts[1].is_valid_int():
		return maxi((int(parts[1])*(Ledger.ACCRUAL_MINUTES if parts[0]=="period" else Ledger.WEEK_MINUTES))-1,0)
	return int(entry.get("minute",0))

## Statements for `week`, or {"available":false,"reason":...} when the journal does not cover it.
static func week(state: Dictionary, week_index: int) -> Dictionary:
	if not state.has(Ledger.KEY) or state[Ledger.KEY].entries.is_empty(): return {"available":false,"reason":"No journal."}
	var ledger: Dictionary=state[Ledger.KEY]
	var first: int=week_of(int(ledger.entries[0].minute))
	if week_index<first: return {"available":false,"reason":"The journal starts in week %d; earlier periods are not recorded." % (first+1)}
	var current: int=week_of(maxi(int(state.get("minute",0))-1,0))
	if week_index>current: return {"available":false,"reason":"That week has not happened yet."}
	var upto: Dictionary={}  ## balances at the end of the week
	var before_cash: int=0
	var flow: Dictionary={"operating":0,"investing":0,"financing":0}
	var movement: Dictionary={}  ## income-statement accounts moved this week, debit positive
	var purchases: Array=[]  ## [week, cents] of equipment bought after the opening
	var opening_stock: int=0  ## declared cost of the stock the business opened with (#101)
	var wip_labour: int=0  ## labour capitalised to work in progress to date, wherever that cost sits now
	for account in Ledger.ACCOUNTS: upto[account]=0
	var entries: Array=ledger.entries.duplicate()
	entries.append({"kind":"pending","minute":int(state.get("minute",0)),"ref":"","lines":pending_lines(state) if week_index==current else []})
	for entry in entries:
		var carried: bool=entry.kind=="opening" or entry.kind=="migration"
		var at: int=-1 if carried else week_of(earned_minute(entry))
		if at>week_index: continue
		for line in entry.lines:
			if line.account=="raw_inventory" and entry.ref in ["stock","opening-stock","item-stock"]: opening_stock+=int(line.debit_cents)
			if line.account=="wip" and entry.kind in ["labor","pending"]: wip_labour+=int(line.debit_cents)-int(line.credit_cents)
		var cash: int=0
		var kind: String="operating"
		for line in entry.lines:
			var delta: int=int(line.debit_cents)-int(line.credit_cents)
			upto[line.account]+=delta
			if line.account=="cash": cash+=delta
			elif line.account in ["equity","loans"]: kind="financing"
			elif line.account=="equipment" and kind!="financing": kind="investing"
			if at==week_index and (line.account=="revenue" or line.account=="cost_of_sales" or line.account in EXPENSES): movement[line.account]=int(movement.get(line.account,0))+delta
			if line.account=="equipment" and delta>0 and not carried: purchases.append([at,delta])
		if at<week_index: before_cash+=cash
		elif at==week_index: flow[kind]+=cash
		elif carried: before_cash+=cash
	var revenue: int=-int(movement.get("revenue",0))
	var cost: int=int(movement.get("cost_of_sales",0))
	var expenses: Dictionary={}
	var spend: int=0
	for account in EXPENSES:
		expenses[account]=int(movement.get(account,0))
		spend+=expenses[account]
	var dep_end: int=accumulated(purchases,week_index)
	var dep_week: int=dep_end-accumulated(purchases,week_index-1)
	var profit: int=revenue-cost-spend-dep_week
	var assets: Dictionary={"cash":upto.cash,"receivables":upto.receivables,"raw_inventory":upto.raw_inventory,"wip":upto.wip,"finished_goods":upto.finished_goods,"equipment":int(upto.equipment)-dep_end}
	var liabilities: Dictionary={"payables":-int(upto.payables),"loans":-int(upto.loans)}
	var earnings: int=-int(upto.revenue)-int(upto.cost_of_sales)-dep_end
	for account in EXPENSES: earnings-=int(upto[account])
	var equity: Dictionary={"contributed":-int(upto.equity),"retained":earnings}
	var total_assets: int=0
	for account in assets: total_assets+=int(assets[account])
	var total_claims: int=int(liabilities.payables)+int(liabilities.loans)+int(equity.contributed)+int(equity.retained)
	var net: int=int(flow.operating)+int(flow.investing)+int(flow.financing)
	return {"available":true,"week":week_index,
		"income":{"revenue":revenue,"cost_of_sales":cost,"gross_profit":revenue-cost,"expenses":expenses,"depreciation":dep_week,"profit":profit},
		"balance":{"assets":assets,"total_assets":total_assets,"liabilities":liabilities,"equity":equity,"total_claims":total_claims,"accumulated_depreciation":dep_end,"opening_stock":opening_stock,"wip_labour":wip_labour},
		"cash_flow":{"opening":before_cash,"operating":flow.operating,"investing":flow.investing,"financing":flow.financing,"net":net,"closing":before_cash+net},
		"agrees":total_assets==total_claims and before_cash+net==int(upto.cash)}

static func accumulated(purchases: Array, week_index: int) -> int:
	var total: int=0
	for purchase in purchases: total+=int(purchase[1])*clampi(week_index-int(purchase[0]),0,LIFE_WEEKS)/LIFE_WEEKS
	return total

## Spending accrued but not yet posted, as balanced lines against cash (read only).
static func pending_lines(state: Dictionary) -> Array:
	var lines: Array=[]
	for account in Ledger.ACCOUNTS:
		var cents: int=Ledger.whole_cents(int(state[Ledger.KEY].pending[account]))
		if cents==0: continue
		lines.append({"account":account,"debit_cents":maxi(cents,0),"credit_cents":maxi(-cents,0)})
		lines.append({"account":"cash","debit_cents":maxi(-cents,0),"credit_cents":maxi(cents,0)})
	return lines
