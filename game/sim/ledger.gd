extends RefCounted

## #167: the double-entry money journal on `model.s.ledger`. Every cash and receivable movement posts here as a
## balanced entry in whole cents; `accounts` is the signed snapshot (debit positive) the entries sum to.
## Inventory follows accrual (owner decision on #169): raw_inventory -> wip -> finished_goods -> cost_of_sales.
const Units=preload("res://game/sim/units.gd")
const KEY="ledger"
const ACCOUNTS=["cash","receivables","raw_inventory","wip","finished_goods","equipment","payables","loans","equity",
	"revenue","cost_of_sales","materials","wages","upkeep","carrying","site_items","interest"]
## spend() categories to the expense account they debit; anything else books to upkeep.
const SPEND_ACCOUNT={"labor":"wages","upkeep":"upkeep","carrying":"carrying","site_items":"site_items","materials":"materials",
	"equipment":"equipment","refund":"revenue"}
const MAX_CENTS=100000000000000

static func empty() -> Dictionary:
	var accounts: Dictionary={}
	for account in ACCOUNTS: accounts[account]=0
	# `residual` is the fraction of a cent of cash moved but not yet posted, so sub-cent wages never drift.
	return {"accounts":accounts,"entries":[],"refs":{},"residual":0.0}

## Starts a fresh journal whose opening entry carries the state's cash and receivables against equity.
static func open(state: Dictionary) -> void:
	state[KEY]=empty()
	var exact: float=float(state.get("cash",0))*100.0
	var cash: int=int(exact)
	state[KEY].residual=exact-cash
	var receivables: int=int(state.get("finance",{}).get("receivables",0))*100
	var lines: Array=[]
	for pair in [["cash",cash],["receivables",receivables],["equity",-cash-receivables]]:
		if pair[1]!=0: lines.append({"account":pair[0],"debit_cents":maxi(pair[1],0),"credit_cents":maxi(-pair[1],0)})
	if not lines.is_empty(): post_state(state,lines,{"minute":int(state.get("minute",0)),"kind":"opening","ref":"opening"})

static func migrate(state: Dictionary) -> void:
	if not state.has(KEY): open(state)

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
	var cash_side: int=(1 if debit=="cash" else 0)-(1 if credit=="cash" else 0)
	var exact: float=amount*100.0
	var cents: int=roundi(exact)
	# Whole-cent amounts (invoices, collections) post exactly; only sub-cent cash carries the residual.
	if absf(exact-cents)>0.000001:
		if cash_side==0: return "Amounts must be whole cents."
		exact+=ledger.residual*cash_side
		cents=int(exact)
	else: exact=cents+ledger.residual*cash_side
	if ref.is_empty(): ref=str(ledger.entries.size())
	if cents!=0:
		var lines: Array=[{"account":debit,"debit_cents":absi(cents),"credit_cents":0},{"account":credit,"debit_cents":0,"credit_cents":absi(cents)}]
		if cents<0: lines=[{"account":credit,"debit_cents":-cents,"credit_cents":0},{"account":debit,"debit_cents":0,"credit_cents":-cents}]
		var refused: String=post_state(model.s,lines,{"minute":int(model.s.minute),"kind":kind,"ref":ref})
		if not refused.is_empty():
			push_error(refused)
			return refused
	if cash_side!=0:
		ledger.residual=(exact-cents)*cash_side
		model.s.cash+=amount*cash_side
	return ""

## Snapshot checks cheap enough for every minute: the snapshot balances and cash and receivables reconcile.
static func valid_state(state: Dictionary) -> bool:
	return valid_snapshot(state) and (not state.has(KEY) or reconciles(state))

static func valid_snapshot(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var ledger=state[KEY]
	if not ledger is Dictionary or not ledger.get("accounts") is Dictionary or not ledger.get("entries") is Array or not ledger.get("refs") is Dictionary or not (ledger.get("residual") is float or ledger.get("residual") is int): return false
	if ledger.accounts.size()!=ACCOUNTS.size() or absf(ledger.residual)>=1.0: return false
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
	if absf(float(state.get("cash",0))*100.0-int(ledger.accounts.cash)-float(ledger.residual))>0.01: return false
	return int(ledger.accounts.receivables)==int(state.finance.get("receivables",0))*100

## Full replay for loaded saves: every entry balances and the entries sum to the snapshot. Reconciling with cash
## stays with validate_state, as the per-minute cash rule does.
static func valid_journal(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	if not valid_snapshot(state): return false
	var sums: Dictionary={}
	for account in ACCOUNTS: sums[account]=0
	var index: int=0
	for entry in state[KEY].entries:
		if not entry is Dictionary or not entry.get("lines") is Array or int(state[KEY].refs.get("%s|%s" % [entry.get("kind"),entry.get("ref")],-1))!=index: return false
		var scratch: Dictionary={KEY:empty()}
		if not post_state(scratch,entry.lines,entry).is_empty(): return false
		for account in ACCOUNTS: sums[account]+=int(scratch[KEY].accounts[account])
		index+=1
	return ACCOUNTS.all(func(account): return sums[account]==int(state[KEY].accounts[account]))
