extends RefCounted
## #139 (ACC-1260): a term loan, a credit line and owner equity as their own ledger events, one covenant checked at the
## end of every period, and its stated consequence. Whole dollars, in the optional state.financing section. A fictional
## teaching lender: no claim about real lending or accounting rules.
## shortcut: sandbox only, so borrowed money cannot meet campaign cash targets; widen when those targets net off debt.
const Ledger=preload("res://game/sim/ledger.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="financing"
const PERIOD_MINUTES=220  ## one shift
const LOAN=10000  ## one term loan at a time
const LINE_LIMIT=5000
const STEP=1000
const EQUITY_STEP=5000
const EQUITY_LIMIT=100000
const LOAN_PERCENT=1  ## interest per period on the highest balance of the period
const LINE_PERCENT=2
const WAIVER_FEE=100
## Covenant: current assets at least 1.5 times current liabilities; all debt counts as current.
const RATIO_PERCENT=150
const MAX_CHECKS=12

static func empty(minute: int) -> Dictionary:
	return {"loan":0,"line":0,"peak_loan":0,"peak_line":0,"equity":0,"period":minute/PERIOD_MINUTES,"breach":false,"checks":[]}

static func book(model) -> Dictionary:
	return model.s.get(KEY,empty(int(model.s.minute)))

static func available(model) -> bool:
	return model.is_sandbox() and model.s.has("finance")

static func passes(assets_cents: int, liabilities_cents: int) -> bool:
	return assets_cents*100>=liabilities_cents*RATIO_PERCENT

## Current assets and liabilities in cents, from the ledger (cash from the live balance, which includes accruals).
static func position(model) -> Dictionary:
	var assets: int=roundi(float(model.s.cash)*100.0)
	for account in ["receivables","raw_inventory","wip","finished_goods"]: assets+=Ledger.balance(model,account)
	return {"assets":assets,"liabilities":-Ledger.balance(model,"payables")-Ledger.balance(model,"loans")}

## Principal or equity in (positive) or principal repaid (negative): never revenue or expense.
static func fund(model, dollars: int, account: String, kind: String) -> void:
	Ledger.move(model,float(dollars),"cash",account,kind,"funding:")
	model.s.finance.recovery_funding=model.s.finance.get("recovery_funding",0)+dollars

static func open(model) -> Dictionary:
	if not model.s.has(KEY): model.s[KEY]=empty(int(model.s.minute))
	return model.s[KEY]

static func take_loan(model) -> String:
	if not available(model): return "The lender serves sandbox businesses."
	var b: Dictionary=book(model)
	if b.breach: return "No new borrowing while the covenant is breached."
	if int(b.loan)>0: return "Repay the current loan before taking another."
	b=open(model)
	b.loan=LOAN
	b.peak_loan=LOAN
	fund(model,LOAN,"loans","loan")
	return "Loan received."

static func repay_loan(model) -> String:
	var b: Dictionary=book(model)
	var amount: int=mini(STEP,int(b.loan))
	if amount<=0: return "There is no loan to repay."
	if float(model.s.cash)<amount: return "Not enough cash for this repayment."
	b.loan=int(b.loan)-amount
	fund(model,-amount,"loans","loan_repay")
	return "Loan principal repaid."

static func draw_line(model) -> String:
	if not available(model): return "The lender serves sandbox businesses."
	var b: Dictionary=book(model)
	if b.breach: return "No new borrowing while the covenant is breached."
	if int(b.line)+STEP>LINE_LIMIT: return "The credit line is fully drawn."
	b=open(model)
	b.line=int(b.line)+STEP
	b.peak_line=maxi(int(b.peak_line),int(b.line))
	fund(model,STEP,"loans","line_draw")
	return "Credit line drawn."

static func repay_line(model) -> String:
	var b: Dictionary=book(model)
	if int(b.line)<=0: return "The credit line is not drawn."
	if float(model.s.cash)<STEP: return "Not enough cash for this repayment."
	b.line=int(b.line)-STEP
	fund(model,-STEP,"loans","line_repay")
	return "Credit line repaid."

static func invest(model) -> String:
	if not available(model): return "The lender serves sandbox businesses."
	var b: Dictionary=book(model)
	if int(b.equity)+EQUITY_STEP>EQUITY_LIMIT: return "The owners will not invest more."
	b=open(model)
	b.equity=int(b.equity)+EQUITY_STEP
	fund(model,EQUITY_STEP,"equity","investment")
	return "Equity received."

static func charge(model, cents: int, kind: String, ref: String) -> void:
	if cents<=0: return
	if Ledger.move(model,cents/100.0,"interest","cash",kind,ref).is_empty(): model.s.finance.expenses+=cents/100.0

## Lifts the consequence for the coming period, for a fee; the next check judges the books again.
static func waive(model) -> String:
	var b: Dictionary=book(model)
	if not b.breach: return "There is no breach to waive."
	if float(model.s.cash)<WAIVER_FEE: return "Not enough cash for the waiver fee."
	b.breach=false
	b.checks[-1].waived=true
	charge(model,WAIVER_FEE*100,"waiver_fee","p%d" % int(b.period))
	return "Waiver granted for the coming period."

## At each period end: charge interest (doubled for a period that began in breach), then test the covenant while any
## debt is left.
static func advance(model) -> void:
	var b: Dictionary=model.s[KEY]
	var completed: int=int(model.s.minute)/PERIOD_MINUTES
	if completed<=int(b.period): return
	var multiple: int=2 if b.breach else 1
	charge(model,(int(b.peak_loan)*LOAN_PERCENT+int(b.peak_line)*LINE_PERCENT)*multiple,"interest","p%d" % completed)
	b.period=completed
	b.peak_loan=int(b.loan)
	b.peak_line=int(b.line)
	if int(b.loan)+int(b.line)==0:
		b.breach=false
		return
	var now: Dictionary=position(model)
	b.breach=not passes(now.assets,now.liabilities)
	b.checks.append({"minute":int(model.s.minute),"assets":int(now.assets),"liabilities":int(now.liabilities),"breach":b.breach,"waived":false})
	if b.checks.size()>MAX_CHECKS: b.checks.pop_front()
	if b.breach: model.log_event("Covenant breached: the lender stops new borrowing and doubles interest.")

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var b=state[KEY]
	if not b is Dictionary or not state.get("finance") is Dictionary or not b.get("breach") is bool or not b.get("checks") is Array or b.checks.size()>MAX_CHECKS: return false
	for field in [["loan",LOAN],["peak_loan",LOAN],["line",LINE_LIMIT],["peak_line",LINE_LIMIT],["equity",EQUITY_LIMIT],["period",2147483647]]:
		if not Units.whole(b.get(field[0]),0,field[1]): return false
	if b.breach and b.checks.is_empty(): return false
	for c in b.checks:
		if not c is Dictionary or not Units.whole(c.get("minute"),0,2147483647) or not c.get("breach") is bool or not c.get("waived") is bool: return false
		if not Units.whole(c.get("assets"),-Ledger.MAX_CENTS,Ledger.MAX_CENTS) or not Units.whole(c.get("liabilities"),-Ledger.MAX_CENTS,Ledger.MAX_CENTS): return false
	# The debt must be on the books.
	return not state.get(Ledger.KEY) is Dictionary or -int(state[Ledger.KEY].get("accounts",{}).get("loans",0))>=(int(b.loan)+int(b.line))*100
