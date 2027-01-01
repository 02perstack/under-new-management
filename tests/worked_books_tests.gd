extends "res://tests/test_case.gd"
## Issue #1538: one trading week, played from docs/books/source-documents.csv through the functions of the game that buy, pay, issue,
## ship and collect. Every entry the ledger posted is docs/books/ledger-entries.csv, and docs/books/differences.csv explains each
## line where the game's statements differ from the set worked by hand. The company and all amounts are invented.
const Model=preload("res://game/sim/simulation.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Statements=preload("res://game/sim/statements.gd")
const BOOKS="res://docs/books/"
const WEEK=Ledger.WEEK_MINUTES

func table(name: String) -> Array:
	var rows: Array=Array(FileAccess.get_file_as_string(BOOKS+name).strip_edges().split("\n")).map(func(line): return line.strip_edges().split(","))
	return rows.slice(1).map(func(row): return Dictionary(range(rows[0].size()).reduce(func(out, at): return out.merged({rows[0][at]:row[at]}),{})))

func order_of(row: Dictionary) -> String:
	return str(row.description).right(1) if str(row.description).begins_with("Hours on order") else ""

## The week, one minute at a time. Only the documents say what happens; prices, wages and quantities come from them.
func play(until: int=WEEK):
	var model=Model.new()
	model.start_business(1)
	model.s.jobs=[]
	model.s.workers=[]
	model.s.supply.stock=[0,0,0]
	model.s.cash=0.0
	model.s.finance.opening_cash=0.0
	model.s.supply.erase("opening_cents")
	Ledger.open(model.s)
	var documents: Array=table("source-documents.csv")
	var orders: Dictionary={}
	var working: Array=[]
	for row in documents:
		row.minute=int(row.minute)
		if row.type=="material_slip":
			var name: String=str(row.party).right(1)
			orders[name]={"id":model.s.jobs.size(),"status":"Released","sector":0,"units":int(row.quantity),"price":0,"due":WEEK}
			model.s.jobs.append(orders[name])
		if row.type=="timesheet": working.append(row)
	orders.B.due=6000
	for minute in until:
		model.s.minute=minute
		for row in documents: if row.minute==minute: happen(model,row,orders)
		model.receive_material()
		for row in working:
			if minute<row.minute or minute>=row.minute+int(row.quantity)*60: continue
			var worker: Dictionary={"wage":float(row.unit_price)/60.0}
			if order_of(row)!="": model.book_direct_labor(orders[order_of(row)],worker)
			else: model.spend(model.worker_wage(worker),"labor")
		model.pay_crew() # nobody is on this roster, but the game closes the week here
		model.advance_logistics()
	model.s.minute=until
	return model

func happen(model, row: Dictionary, orders: Dictionary) -> void:
	match str(row.type):
		"owner_cash":
			model.s.cash=float(row.amount)
			model.s.finance.opening_cash=float(row.amount)
			Ledger.open(model.s)
		"owner_stock":
			model.s.supply.stock[0]=int(row.quantity)
			model.declare_opening_stock()
		"machine": model.spend_to(int(row.amount),"equipment","machine:")
		"supplier_invoice":
			var supplier: int=Model.SUPPLIERS.find_custom(func(one): return one.name==row.party)
			check(model.material_quote(0,supplier)*100==roundi(float(row.amount)*100),"%s: the game asks the price of the invoice: %d" % [row.document,model.material_quote(0,supplier)])
			model.buy_material(0,supplier)
			if row.party=="Economy": model.s.supply.incoming[0].merge({"units":6,"expected_units":8},true)
		"material_slip": model.issue_material(orders[str(row.party).right(1)])
		"finished": model.book_finished_goods(orders[str(row.party).right(1)])
		"sale":
			var job: Dictionary=orders[str(row.party).right(1)]
			job.price=int(float(row.unit_price))
			model.deliver_order(job)
			check(int(job.price)==int(float(row.amount)),"%s: the invoice is the document's amount: %d" % [row.document,job.price])
		"energy_bill": model.spend(float(row.amount),"upkeep")
		_: check(row.type=="timesheet","%s has a kind this week knows: %s" % [row.document,row.type])

func exported(model) -> String:
	var out: Array=["entry,minute,kind,reference,account,debit,credit"]
	for index in model.s.ledger.entries.size():
		var entry: Dictionary=model.s.ledger.entries[index]
		for line in entry.lines: out.append("%d,%d,%s,%s,%s,%.2f,%.2f" % [index+1,entry.minute,entry.kind,entry.ref,line.account,line.debit_cents/100.0,line.credit_cents/100.0])
	for line in Statements.pending_lines(model.s): out.append("open,%d,accrued,not posted yet,%s,%.2f,%.2f" % [model.s.minute,line.account,line.debit_cents/100.0,line.credit_cents/100.0])
	return "\n".join(out)+"\n"

func cents(text) -> int:
	return roundi(float(text)*100)

func lines(report: Dictionary) -> Dictionary:
	var spent: Dictionary=report.income.expenses
	var has: Dictionary=report.balance.assets
	return {"Revenue":report.income.revenue,"Cost of sales":report.income.cost_of_sales,"Gross profit":report.income.gross_profit,"Wages":spent.wages,"Energy":spent.upkeep,
		"Material lost":spent.materials,"Depreciation":report.income.depreciation,"Other expenses":spent.carrying+spent.site_items+spent.interest,"Profit before tax":report.income.profit,"Income tax":0,"Profit":report.income.profit,
		"Cash":has.cash,"Receivables":has.receivables,"Sheets in stock":has.raw_inventory,"Work in progress":has.wip,"Finished goods":has.finished_goods,"Machine":has.equipment,"Total assets":report.balance.total_assets,
		"Suppliers owed":report.balance.liabilities.payables,"Wages owed":0,"Tax owed":0,"Loans":report.balance.liabilities.loans,"Paid in by the owner":report.balance.equity.contributed,"Profit kept":report.balance.equity.retained,"Total claims":report.balance.total_claims,
		"Cash from operations":report.cash_flow.operating,"Cash into machines":report.cash_flow.investing,"Cash from the owner":report.cash_flow.opening+report.cash_flow.financing}

func run() -> void:
	var model=play()
	var entries: String=exported(model)
	check(entries==exported(play()),"the week can be produced again exactly")
	FileAccess.open("user://ledger-entries.csv",FileAccess.WRITE).store_string(entries)
	check(entries==FileAccess.get_file_as_string(BOOKS+"ledger-entries.csv").replace("\r",""),"docs/books/ledger-entries.csv holds every entry of this week; the new one is in "+ProjectSettings.globalize_path("user://ledger-entries.csv"))
	check(Ledger.valid_journal(model.s) and Ledger.reconciles(model.s) and Ledger.custody_problem(model.s)=="","the books of the week balance: "+Ledger.custody_problem(model.s))
	var report: Dictionary=Statements.week(model.s,0)
	check(report.agrees,"the three statements agree")
	var game: Dictionary=lines(report)
	var explained: Array=table("differences.csv")
	var sheet: Array=table("worked-set.csv").filter(func(row): return game.has(row.line))
	check(sheet.size()==game.size() and explained.size()==game.size(),"both sets and the comparison have the same %d lines: %d, %d" % [game.size(),sheet.size(),explained.size()])
	for row in explained:
		var worked: Array=sheet.filter(func(line): return line.line==row.line)
		if not check_line(row,worked,game): print("%s: game %.2f, sheet %s" % [row.line,game.get(row.line,0)/100.0,worked[0].amount if not worked.is_empty() else "?"])
	var next=play(WEEK+30)
	var after: Dictionary=Statements.week(next.s,1)
	check(after.cash_flow.operating==230000 and after.balance.assets.receivables==0 and after.income.revenue==0,"the late payment arrives in the next week and is no revenue there: %s" % after.cash_flow)
	if failures.is_empty(): print("PASS: worked books %d checks: one week from its documents, and every difference has a cause." % checks)
	quit(int(not failures.is_empty()))

func check_line(row: Dictionary, worked: Array, game: Dictionary) -> bool:
	if worked.is_empty() or not game.has(row.line):
		check(false,"%s stands in both sets" % row.line)
		return false
	var gap: int=int(game[row.line])-cents(worked[0].amount)
	var good: bool=cents(row.game)==int(game[row.line]) and cents(row.sheet)==cents(worked[0].amount) and cents(row.difference)==gap and (gap==0)==(row.kind=="same") and row.kind in ["same","simplification","fault","sheet mistake"] and (gap==0 or str(row.cause)!="")
	check(good,"%s: the comparison states the real difference and its cause" % row.line)
	return good
