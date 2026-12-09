extends RefCounted
## #117 (ACC-640): a monthly budget frozen before the month, compared with ledger spending. Actuals are the same
## ledger window sums the board pack uses (BoardPack.totals), so there is no second money engine. A month is a named
## game-time assumption of two shifts (MONTH_MINUTES). A budget is versioned and may be revised only before its month
## starts; from then on it is frozen, so a bad month cannot be rewritten after the fact. Variance = actual - budget in
## cents: positive is adverse (overspent), negative favourable. Each line is explained on its own and the lines add
## up to the total. An unfinished month is shown as in progress, with a straight-line projection labelled as one.
## Optional section `state.budget_book`.
const BoardPack=preload("res://game/sim/board_pack.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="budget_book"
const MONTH_MINUTES=440
const MAX_MONTHS=48
const MAX_VERSIONS=5
const LINES=["materials","wages"] ## ledger accounts; direct labour booked to work in progress is not in "wages"

static func window(month: int) -> Array:
	return [month*MONTH_MINUTES,(month+1)*MONTH_MINUTES-1]

static func entry(model, month: int) -> Dictionary:
	for e in model.s.get(KEY,{}).get("months",[]):
		if int(e.month)==month: return e
	return {}

## Whole dollars per line. A new month's first call freezes version 1; later calls before the month starts add a
## version. After the month starts nothing changes.
static func set_budget(model, month, materials, wages) -> String:
	if not Units.whole(month,0,MAX_MONTHS-1) or not Units.whole(materials,0,100000000) or not Units.whole(wages,0,100000000): return "Budget: a month 0-%d and whole dollars for materials and wages." % (MAX_MONTHS-1)
	var minute: int=int(model.s.minute)
	if minute>window(month)[0]:
		if entry(model,month).is_empty(): return "Month %d has started with no budget; a budget must be set before it begins." % (month+1)
		return "Month %d has started: its budget is frozen at version %d." % [month+1,entry(model,month).versions.size()]
	if not model.s.has(KEY): model.s[KEY]={"months":[]}
	var e: Dictionary=entry(model,month)
	if e.is_empty():
		e={"month":month,"versions":[]}
		model.s[KEY].months.append(e)
	if e.versions.size()>=MAX_VERSIONS: return "Month %d already has %d budget versions." % [month+1,MAX_VERSIONS]
	e.versions.append({"minute":minute,"materials":materials,"wages":wages})
	return "Month %d budget version %d: materials $%d, wages $%d." % [month+1,e.versions.size(),materials,wages]

static func actual_cents(model, month: int) -> Dictionary:
	var span: Array=window(month)
	var sums: Dictionary=BoardPack.totals(model,span[0],span[1])
	var out: Dictionary={}
	for account in LINES: out[account]=int(sums[account])
	return out

static func kind(variance: int) -> String:
	return "adverse" if variance>0 else ("favourable" if variance<0 else "on budget")

## {status:"no_budget"} or the comparison against the budget version in force when the month began.
static func variance(model, month: int) -> Dictionary:
	var e: Dictionary=entry(model,month)
	var span: Array=window(month)
	if e.is_empty(): return {"status":"no_budget","month":month,"from":span[0],"to":span[1]}
	var budget: Dictionary=e.versions[e.versions.size()-1]
	var actual: Dictionary=actual_cents(model,month)
	var elapsed: int=clampi(int(model.s.minute)-span[0]+1,0,MONTH_MINUTES)
	var complete: bool=int(model.s.minute)>span[1]
	var rows: Array=[]
	var total_budget: int=0
	var total_actual: int=0
	for account in LINES:
		var planned: int=int(budget[account])*100
		var v: int=int(actual[account])-planned
		rows.append({"account":account,"budget_cents":planned,"actual_cents":int(actual[account]),"variance_cents":v,"kind":kind(v)})
		total_budget+=planned
		total_actual+=int(actual[account])
	var out: Dictionary={"status":"ok","month":month,"from":span[0],"to":span[1],"version":e.versions.size(),"complete":complete,"rows":rows,
		"budget_cents":total_budget,"actual_cents":total_actual,"variance_cents":total_actual-total_budget,"kind":kind(total_actual-total_budget),
		"elapsed":elapsed}
	if not complete and elapsed>0: out.projected_cents=total_actual*MONTH_MINUTES/elapsed
	return out

## The ledger entries behind one line in the month: the evidence for a figure.
static func evidence(model, month: int, account: String) -> Array:
	var span: Array=window(month)
	var rows: Array=[]
	for en in model.s.get(Ledger.KEY,{}).get("entries",[]):
		if int(en.minute)<span[0] or int(en.minute)>span[1]: continue
		var cents: int=0
		for line in en.lines:
			if line.account==account: cents+=int(line.debit_cents)-int(line.credit_cents)
		if cents!=0: rows.append({"minute":int(en.minute),"kind":en.kind,"ref":en.ref,"cents":cents})
	return rows

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var book=state[KEY]
	if not book is Dictionary or book.size()!=1 or not book.get("months") is Array or book.months.size()>MAX_MONTHS: return false
	var seen: Array=[]
	for e in book.months:
		if not e is Dictionary or e.size()!=2 or not Units.whole(e.get("month"),0,MAX_MONTHS-1) or e.month in seen: return false
		seen.append(e.month)
		if not e.get("versions") is Array or e.versions.is_empty() or e.versions.size()>MAX_VERSIONS: return false
		var last: int=-1
		for v in e.versions:
			if not v is Dictionary or v.size()!=3 or not Units.whole(v.get("minute"),last,window(e.month)[0]): return false
			if not Units.whole(v.get("materials"),0,100000000) or not Units.whole(v.get("wages"),0,100000000): return false
			last=int(v.minute)
	return true
