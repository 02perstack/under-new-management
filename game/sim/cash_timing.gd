extends RefCounted

## #320: when delivered orders pay. Everything here reads the order records and the double-entry ledger (#167); no date
## is invented. A slip is an invoiced order or shipment not yet collected; `due` is the minute the model collects it.
const Ledger=preload("res://game/sim/ledger.gd")
const WINDOW=60

## Unpaid invoices, soonest first: {"ref","amount","due","left"} with `left` the minutes until the collect entry posts.
static func slips(model) -> Array:
	var out: Array=[]
	var now: int=int(model.s.minute)
	for job in model.s.jobs:
		if not job.has("payment_due") and not job.has("shipments"): continue
		if job.has("shipments"):
			for shipment in job.shipments:
				if not shipment.has("paid_at") and not job.has("returned_at"):
					out.append({"ref":"order:%d:%s" % [job.id,shipment.id],"order":int(job.id),"amount":int(shipment.amount),"due":int(shipment.payment_due),"left":maxi(0,int(shipment.payment_due)-now)})
		elif not job.has("paid_at") and not job.has("returned_at"):
			out.append({"ref":"order:%d" % job.id,"order":int(job.id),"amount":int(job.price),"due":int(job.payment_due),"left":maxi(0,int(job.payment_due)-now)})
	out.sort_custom(func(a,b): return a.due<b.due or (a.due==b.due and a.ref<b.ref))
	return out

## Dollars owed and not yet paid: the receivables account.
static func owed(model) -> int:
	return Ledger.balance(model,"receivables")/100

static func slip_text(slip: Dictionary) -> String:
	return "+$%d · %s" % [slip.amount,"paid now" if int(slip.left)<=0 else "paid in %d min" % slip.left]

## Cash that moved in and out through posted ledger entries in the last `WINDOW` minutes, in dollars, plus the spending
## still accruing (wages and carrying post once a shift, though cash left minute by minute).
static func recent(model) -> Dictionary:
	var since: int=int(model.s.minute)-WINDOW
	var cash_in: int=0
	var cash_out: int=0
	for entry in model.s.get(Ledger.KEY,{}).get("entries",[]):
		if int(entry.minute)<since or entry.kind=="opening": continue
		for line in entry.lines:
			if line.account=="cash":
				cash_in+=int(line.debit_cents)
				cash_out+=int(line.credit_cents)
	var accruing: int=0
	for account in model.s.get(Ledger.KEY,{}).get("pending",{}): accruing+=Ledger.whole_cents(int(model.s[Ledger.KEY].pending[account]))
	return {"in":cash_in/100,"out":cash_out/100,"accruing":accruing/100}

static func tooltip(model) -> String:
	var r: Dictionary=recent(model)
	return "Last hour: $%d in · $%d out · $%d still accruing\n$%d owed to you" % [r["in"],r.out,r.accruing,owed(model)]
