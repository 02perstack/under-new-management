extends RefCounted

## #167: the double-entry money journal on `model.s.ledger`. Every cash and receivable movement posts here as a
## balanced entry in whole cents; `accounts` is the signed snapshot (debit positive) the entries sum to.
## Inventory follows accrual (owner decision on #169): raw_inventory -> wip -> finished_goods -> cost_of_sales.
const EnvironmentRollup=preload("res://game/sim/environment_rollup.gd")
const Units=preload("res://game/sim/units.gd")
const SiteStock=preload("res://game/sim/site_stock.gd")
const KEY="ledger"
const ACCOUNTS=["cash","receivables","raw_inventory","wip","finished_goods","equipment","payables","loans","equity",
	"revenue","cost_of_sales","materials","wages","upkeep","carrying","site_items","interest"]
## spend() categories to the expense account they debit; anything else books to upkeep.
const SPEND_ACCOUNT={"labor":"wages","direct_labor":"wip","upkeep":"upkeep","carrying":"carrying","site_items":"site_items","materials":"materials",
	"equipment":"equipment","refund":"revenue"}
const MAX_CENTS=100000000000000
## Routine spending (wages, carrying, energy, every spend() call) accrues per account and posts one entry per
## account per shift (220 minutes), so the journal stays small; cash still moves, and reconciles, every minute.
## shortcut: entries still accumulate across shifts; a period close must compact them (#1034).
const ACCRUAL_MINUTES=220
## Accruals are whole millionths of a cent, so they survive a save exactly.
const MICRO=1000000
const MAX_MICRO=1000000000000000000
## One week of simulated minutes: accruals also flush at week boundaries so a week's statement owns its own spending (#172).
const WEEK_MINUTES=10080

## Whole cents of accrued micro-cents, rounded half up on the cumulative total, never per minute (#168: 33, 67, 100).
static func whole_cents(micro: int) -> int:
	return (micro+MICRO/2)/MICRO if micro>=0 else -((-micro+MICRO/2)/MICRO)

static func empty() -> Dictionary:
	var accounts: Dictionary={}
	for account in ACCOUNTS: accounts[account]=0
	# `residual` is the fraction of a cent of cash moved but not yet posted, in MICRO cents: a whole number, because
	# a save turns whole floats into ints and the reloaded ledger must compare equal.
	# `pending` holds accrued spending (MICRO cents, debit account -> credited from cash) not yet posted.
	# Every account is keyed in `pending` too, so its key order survives a save and reload.
	# Keys in save (sorted) order, so a reloaded ledger compares equal to the live one.
	return {"accounts":accounts,"entries":[],"pending":accounts.duplicate(),"period":0,"refs":{},"residual":0}

## Starts a fresh journal whose opening entry carries the state's cash and receivables against equity, and with `held`
## (see custody) the stock that an older save has on the road or half done.
static func open(state: Dictionary, held: Dictionary={}) -> void:
	state[KEY]=empty()
	var exact: float=float(state.get("cash",0))*100.0
	var cash: int=int(exact)
	state[KEY].residual=roundi((exact-cash)*MICRO)
	var receivables: int=int(state.get("finance",{}).get("receivables",0))*100
	var lines: Array=[]
	var stock: Array=held.keys().filter(func(account): return held[account]>0).map(func(account): return [account,held[account]])
	var total: int=stock.reduce(func(sum,pair): return sum+pair[1],cash+receivables)
	for pair in [["cash",cash],["receivables",receivables]]+stock+[["equity",-total]]:
		if pair[1]!=0: lines.append({"account":pair[0],"debit_cents":maxi(pair[1],0),"credit_cents":maxi(-pair[1],0)})
	if not lines.is_empty(): post_state(state,lines,{"minute":int(state.get("minute",0)),"kind":"opening","ref":"opening"})

## #171: a save with no journal gets an opening entry; one whose journal predates inventory accounts keeps every entry and
## gets one "migration" entry carrying the stock the records now hold against equity. Running it again changes nothing.
static func migrate(state: Dictionary) -> void:
	# Migration runs before validation: leave a damaged section for the validator to refuse.
	if not state.get("finance",{}) is Dictionary or not state.get("supply",{}) is Dictionary: return
	var receivables=state.get("finance",{}).get("receivables",0)
	if not (receivables is int or receivables is float): return
	if not state.has(KEY):
		open(state,custody(state) if state.has("finance") and state.get("jobs") is Array and state.jobs.all(func(job): return job is Dictionary) else {})
		return
	if not state.has("finance") or not valid_snapshot(state): return
	# The same for a damaged order.
	if not state.get("jobs",[]) is Array or not state.get("jobs",[]).all(func(job): return job is Dictionary and ["cost_cents","fg_cents","cogs_cents"].all(func(key): return job.get(key,0) is int or job.get(key,0) is float)): return
	var accounts: Dictionary=state[KEY].accounts
	if int(accounts.raw_inventory)!=0 or int(accounts.wip)!=0 or int(accounts.finished_goods)!=0: return
	var held: Dictionary=custody(state)
	var lines: Array=[]
	var total: int=0
	for account in held:
		if held[account]>0: lines.append({"account":account,"debit_cents":held[account],"credit_cents":0})
		total+=maxi(held[account],0)
	if total>0:
		lines.append({"account":"equity","debit_cents":0,"credit_cents":total})
		post_state(state,lines,{"minute":int(state.get("minute",0)),"kind":"migration","ref":"inventory"})

## #101 (owner decision on audit A12): stock a business opens with is owner-funded raw material at its declared cost.
static func declare_stock(state: Dictionary, cents: int, kind: String, ref: String) -> void:
	if cents<=0 or not state.has(KEY): return
	var refused: String=post_state(state,[{"account":"raw_inventory","debit_cents":cents,"credit_cents":0},{"account":"equity","debit_cents":0,"credit_cents":cents}],{"minute":int(state.get("minute",0)),"kind":kind,"ref":ref})
	if not refused.is_empty(): push_error(refused)

## Closes the books: every entry so far becomes one opening entry with the same balances. For a business that runs for
## hundreds of shifts and shows only totals; a weekly statement needs the entries.
static func close(state: Dictionary) -> void:
	if not state.has(KEY): return
	var ledger: Dictionary=state[KEY]
	var lines: Array=[]
	for account in ACCOUNTS:
		var cents: int=int(ledger.accounts[account])
		if cents!=0: lines.append({"account":account,"debit_cents":maxi(cents,0),"credit_cents":maxi(-cents,0)})
	if lines.size()<2: return
	for account in ACCOUNTS: ledger.accounts[account]=0
	ledger.entries=[]
	ledger.refs={}
	var refused: String=post_state(state,lines,{"minute":int(state.get("minute",0)),"kind":"opening","ref":"opening"})
	if not refused.is_empty(): push_error(refused)

static func balance(model, account: String) -> int:
	return int(model.s.get(KEY,{}).get("accounts",{}).get(account,0))

## Posts one balanced entry, or returns why it was refused; a refusal changes nothing.
static func post(model, lines: Array, event: Dictionary) -> String:
	if not model.s.has(KEY): open(model.s)
	return post_state(model.s,lines,event)

static func post_state(state: Dictionary, lines: Array, event: Dictionary) -> String:
	if not event.get("kind") is String or not event.get("ref") is String or event.kind.is_empty() or event.ref.is_empty() or not Units.whole(event.get("minute"),0,2147483647):
		return "An entry needs a minute, kind and ref."
	if lines.size()<2: return "An entry needs at least two lines."
	var debits: int=0
	var credits: int=0
	for line in lines:
		if not line is Dictionary or not str(line.get("account","")) in ACCOUNTS: return "Unknown account %s." % str(line.get("account","") if line is Dictionary else line)
		var debit=line.get("debit_cents",0)
		var credit=line.get("credit_cents",0)
		if not Units.whole(debit,0,MAX_CENTS) or not Units.whole(credit,0,MAX_CENTS): return "Amounts must be whole, non-negative cents."
		if (debit==0)==(credit==0): return "Each line is either a debit or a credit."
		debits+=int(debit)
		credits+=int(credit)
		if debits>MAX_CENTS or credits>MAX_CENTS: return "Amounts must be whole, non-negative cents."
	if debits!=credits: return "Debits %d and credits %d differ." % [debits,credits]
	var ledger: Dictionary=state[KEY]
	var key: String="%s|%s" % [event.kind,event.ref]
	if ledger.refs.has(key):
		var same: bool=JSON.stringify(normal(ledger.entries[int(ledger.refs[key])].lines))==JSON.stringify(normal(lines))
		return "Event %s is already posted." % key if same else "Event %s was posted with different amounts." % key
	var closing: Dictionary={}
	for line in lines:
		closing[line.account]=int(closing.get(line.account,ledger.accounts[line.account]))+int(line.get("debit_cents",0))-int(line.get("credit_cents",0))
		if absi(int(closing[line.account]))>MAX_CENTS: return "The %s balance would exceed the supported range." % line.account
	ledger.refs[key]=ledger.entries.size()
	ledger.entries.append({"minute":int(event.minute),"kind":event.kind,"ref":event.ref,"lines":normal(lines)})
	for line in lines: ledger.accounts[line.account]=int(ledger.accounts[line.account])+int(line.get("debit_cents",0))-int(line.get("credit_cents",0))
	return ""

static func normal(lines: Array) -> Array:
	return lines.map(func(line): return {"account":str(line.account),"debit_cents":int(line.get("debit_cents",0)),"credit_cents":int(line.get("credit_cents",0))})

## The finance path's one way to move money: posts `amount` dollars from `credit` to `debit` and applies any cash
## part to `s.cash`. A negative amount reverses the direction. Sub-cent cash waits in the residual.
static func move(model, amount: float, debit: String, credit: String, kind: String, ref: String="") -> String:
	if not model.s.has(KEY): open(model.s)
	var ledger: Dictionary=model.s[KEY]
	post_accruals(model)
	if kind=="spend" and ref.is_empty():
		if not debit in ACCOUNTS or credit!="cash": return "Unknown account %s." % debit
		var micro: int=roundi(amount*100.0*MICRO)
		ledger.pending[debit]=int(ledger.pending[debit])+micro
		model.s.cash-=micro/(100.0*MICRO)
		return ""
	var cash_side: int=(1 if debit=="cash" else 0)-(1 if credit=="cash" else 0)
	var exact: float=amount*100.0
	var cents: int=roundi(exact)
	# Whole-cent amounts (invoices, collections) post exactly; only sub-cent cash carries the residual.
	if absf(exact-cents)>0.000001:
		if cash_side==0: return "Amounts must be whole cents."
		exact+=float(ledger.residual)/MICRO*cash_side
		cents=int(exact)
	else: exact=cents+float(ledger.residual)/MICRO*cash_side
	# A ref ending in ":" names its record (order, lot, purchase order); the sequence number keeps it unique.
	if ref.is_empty() or ref.ends_with(":"): ref+=str(ledger.entries.size())
	if cents!=0:
		var lines: Array=[{"account":debit,"debit_cents":absi(cents),"credit_cents":0},{"account":credit,"debit_cents":0,"credit_cents":absi(cents)}]
		if cents<0: lines=[{"account":credit,"debit_cents":-cents,"credit_cents":0},{"account":debit,"debit_cents":0,"credit_cents":-cents}]
		var refused: String=post_state(model.s,lines,{"minute":int(model.s.minute),"kind":kind,"ref":ref})
		if not refused.is_empty():
			push_error(refused)
			return refused
		if kind=="scrap" and debit=="materials": EnvironmentRollup.record_scrap(model,cents)
	if cash_side!=0:
		ledger.residual=roundi((exact-cents)*cash_side*MICRO)
		model.s.cash+=amount*cash_side
	return ""

## Posts `cents` already accrued to `account` (and paid from cash) now, instead of at the next period flush.
static func release(model, account: String, cents: int, ref: String) -> String:
	var ledger: Dictionary=model.s[KEY]
	if cents>int(ledger.pending[account])/MICRO: return "Nothing accrued to release."
	var refused: String=post_state(model.s,[{"account":account,"debit_cents":cents,"credit_cents":0},{"account":"cash","debit_cents":0,"credit_cents":cents}],{"minute":int(model.s.minute),"kind":"labor","ref":ref})
	if refused.is_empty(): ledger.pending[account]=int(ledger.pending[account])-cents*MICRO
	return refused

## Posts the whole cents accrued in an earlier hour, one entry per account; sub-cent remainders keep accruing.
static func post_accruals(model) -> void:
	var ledger: Dictionary=model.s[KEY]
	var minute: int=int(model.s.get("minute",0))
	var period: int=minute/ACCRUAL_MINUTES
	var week: int=minute/WEEK_MINUTES
	if period==int(ledger.period) and week==int(ledger.get("week",0)): return
	var tag: String="period:%d" % period if period!=int(ledger.period) else "week:%d" % week
	ledger.period=period
	ledger.week=week
	# Chart order, not dictionary order: a reloaded save lists keys sorted, and replays must post identically.
	for account in ACCOUNTS:
		var cents: int=whole_cents(int(ledger.pending[account]))
		if cents==0 or account=="wip": continue # wip labour posts per order (release), never by period
		var lines: Array=[{"account":account,"debit_cents":absi(cents),"credit_cents":0},{"account":"cash","debit_cents":0,"credit_cents":absi(cents)}]
		if cents<0: lines=[lines[1].merged({"debit_cents":-cents,"credit_cents":0},true),lines[0].merged({"debit_cents":0,"credit_cents":-cents},true)]
		var refused: String=post_state(model.s,lines,{"minute":int(model.s.minute),"kind":"spend","ref":"%s:%s" % [tag,account]})
		if not refused.is_empty():
			push_error(refused)
			continue
		ledger.pending[account]=int(ledger.pending[account])-cents*MICRO

## Snapshot checks cheap enough for every minute: the snapshot balances and cash and receivables reconcile.
static func valid_state(state: Dictionary) -> bool:
	return valid_snapshot(state) and (not state.has(KEY) or reconciles(state))

static func valid_snapshot(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var ledger=state[KEY]
	if not ledger is Dictionary or not ledger.get("accounts") is Dictionary or not ledger.get("entries") is Array or not ledger.get("refs") is Dictionary or not Units.whole(ledger.get("residual"),1-MICRO,MICRO-1): return false
	if ledger.accounts.size()!=ACCOUNTS.size() or not ledger.get("pending") is Dictionary or ledger.pending.size()!=ACCOUNTS.size() or not Units.whole(ledger.get("period"),0,2147483647): return false
	for account in ledger.pending:
		if not account in ACCOUNTS or not Units.whole(ledger.pending[account],-MAX_MICRO,MAX_MICRO): return false
	var total: int=0
	for account in ACCOUNTS:
		if not Units.whole(ledger.accounts.get(account),-MAX_CENTS,MAX_CENTS): return false
		total+=int(ledger.accounts[account])
	return total==0 and ledger.refs.size()==ledger.entries.size()

## Cash and receivables match the finance records, like the per-minute cash rule in simulation.gd.
## shortcut: training saves (no finance) skip the cash check like the existing rule; tighten once all modes keep books.
static func reconciles(state: Dictionary) -> bool:
	if not state.has("finance"): return true
	var ledger: Dictionary=state[KEY]
	var accrued: float=0.0
	for account in ledger.pending: accrued+=float(ledger.pending[account])/MICRO
	if absf(float(state.get("cash",0))*100.0-int(ledger.accounts.cash)-float(ledger.residual)/MICRO+accrued)>0.01: return false
	return int(ledger.accounts.receivables)==int(state.finance.get("receivables",0))*100

## #170: recomputes raw_inventory, wip and finished_goods from the custody records (lots, deliveries in transit or at the
## dock, item records, orders) without reading the ledger, and returns why they differ from the accounts ("" when they agree).
## A balanced posting that is missing or wrong leaves every other check balanced; only this comparison catches it.
static func custody_problem(state: Dictionary) -> String:
	if not state.has(KEY) or not state.has("finance"): return ""
	var held: Dictionary=custody(state)
	for account in held:
		if int(state[KEY].accounts[account])!=held[account]: return "The %s account holds %d cents but the stock, order and delivery records hold %d." % [account,int(state[KEY].accounts[account]),held[account]]
	return ""

## The cents the custody records hold in raw_inventory, wip and finished_goods.
static func custody(state: Dictionary) -> Dictionary:
	var raw: int=SiteStock.carried_cents(state) # stock at other sites and on the road (#121)
	var supply: Dictionary=state.get("supply",{})
	for lot in supply.get("lots",[]): raw+=int(lot.get("value_cents",0))
	for cents in supply.get("opening_cents",[]): raw+=int(cents) # declared, not yet split into lots
	var paid_loads: Array=supply.get("incoming",[]).duplicate()
	if supply.get("receiving",{}).get("dock",{}) is Dictionary and not supply.get("receiving",{}).get("dock",{}).is_empty(): paid_loads.append(supply.receiving.dock)
	for load in paid_loads: raw+=int(load.sku_price)*int(load.units)*100 if load.has("sku") else int(load.get("cost",0))*100
	for record in state.get("item_inventory",{}).values(): raw+=int(record.get("value_cents",0))
	var wip: int=0
	var finished: int=0
	for job in state.get("jobs",[]):
		if job.status!="Consumed": wip+=int(job.get("cost_cents",0))-int(job.get("fg_cents",0))
		finished+=int(job.get("fg_cents",0))-int(job.get("cogs_cents",0))
	# Routed work orders: labour is wip until the route completes, then finished goods.
	# shortcut: pieces a merge operation consumes keep their labour in finished_goods; move it to the parent when work orders sell.
	for order in state.get("production_definition",{}).get("work_orders",[]):
		wip+=int(order.get("cost_cents",0))-int(order.get("fg_cents",0))
		finished+=int(order.get("fg_cents",0))
	return {"raw_inventory":raw,"wip":wip,"finished_goods":finished}

## Full O(n) replay for audits and tests: every entry balances and the entries sum to the snapshot. Loading checks
## only the snapshot (valid_snapshot), so load cost does not grow with the journal.
static func valid_journal(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	if not valid_snapshot(state): return false
	# One scratch journal replays every entry: each must post (balanced, whole, unique) and land at its index.
	var scratch: Dictionary={KEY:empty()}
	var index: int=0
	for entry in state[KEY].entries:
		if not entry is Dictionary or not entry.get("lines") is Array or int(state[KEY].refs.get("%s|%s" % [entry.get("kind"),entry.get("ref")],-1))!=index: return false
		if not post_state(scratch,entry.lines,entry).is_empty(): return false
		index+=1
	return ACCOUNTS.all(func(account): return int(scratch[KEY].accounts[account])==int(state[KEY].accounts[account]))
