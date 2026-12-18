extends "res://tests/test_case.gd"
## ACC-1260 (#139): loans, credit line and equity as ledger events; a covenant checked each period; a breach does what
## it says. Money reconciles, old saves load, and the finance desk page drives it.
const Model=preload("res://game/sim/simulation.gd")
const Financing=preload("res://game/sim/financing.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Statements=preload("res://game/sim/statements.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")

func sandbox():
	var model=Model.new()
	model.start_sandbox(0)
	return model

func period(model) -> void:
	model.s.minute=(int(model.s.minute)/Financing.PERIOD_MINUTES+1)*Financing.PERIOD_MINUTES
	Financing.advance(model)

func run() -> void:
	fixture()
	breach()
	await desk()
	if failures.is_empty(): print("PASS: %d financing checks: ledger events, covenant, breach, reload, desk page." % checks)
	else: print("FAIL: %d of %d checks: %s" % [failures.size(),checks,"; ".join(failures)])
	quit(1 if not failures.is_empty() else 0)

## The #139 comment's fixture: $10,000 in, $1,000 principal back, $100 interest: debt $9,000, cash +$8,900.
func fixture() -> void:
	var model=sandbox()
	var cash: float=model.s.cash
	check(Financing.take_loan(model)=="Loan received.","the loan is received")
	check(Financing.repay_loan(model)=="Loan principal repaid.","principal is repaid")
	period(model)
	check(is_equal_approx(model.s.cash-cash,8900.0),"net cash change is $8,900: %s" % str(model.s.cash-cash))
	check(Ledger.balance(model,"loans")==-900000 and Ledger.balance(model,"interest")==10000 and Ledger.balance(model,"revenue")==0,"debt is $9,000 and only interest is an expense")
	check(model.state_problem()=="" and Ledger.valid_journal(model.s),"the books reconcile: "+model.state_problem())
	var report: Dictionary=Statements.week(model.s,0)
	check(report.agrees and report.cash_flow.financing==900000,"principal is financing cash flow")
	check(Financing.passes(150000,100000) and not Financing.passes(140000,100000),"assets $1,500 pass and $1,400 fail on $1,000 owed")
	check(Financing.invest(model)=="Equity received." and Ledger.balance(model,"equity")==-int((cash+5000)*100)-16*80*100,"equity posts to equity")
	check(Financing.draw_line(model)=="Credit line drawn." and Financing.repay_line(model)=="Credit line repaid." and model.state_problem()=="","the line draws and repays")
	var campaign=Model.new()
	campaign.start_business(0,1,true)
	check(Financing.take_loan(campaign)!="Loan received." and not campaign.s.has(Financing.KEY) and campaign.state_problem()=="","campaigns are refused and unchanged")

func breach() -> void:
	var model=sandbox()
	Financing.take_loan(model)
	Financing.draw_line(model)
	period(model)
	check(not model.s.financing.breach and model.s.financing.checks.size()==1,"a covered loan passes its check")
	model.spend_to(int(model.s.cash)-12000,"equipment")
	var interest: int=Ledger.balance(model,"interest")
	period(model)
	check(model.s.financing.breach and model.s.financing.checks[-1].breach,"spending the cash on equipment breaches the covenant")
	check(Ledger.balance(model,"interest")-interest==12000,"the breached period's own interest is not doubled")
	var before: String=JSON.stringify(model.s)
	check(Financing.draw_line(model).begins_with("No new borrowing") and JSON.stringify(model.s)==before,"a breach stops new borrowing and changes nothing")
	var saved: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	var loaded=Model.new()
	loaded.s=saved
	check(Financing.valid_state(loaded.s),"the breach survives a save")
	interest=Ledger.balance(model,"interest")
	period(model)
	check(Ledger.balance(model,"interest")-interest==24000,"the period after a breach charges double interest")
	check(Financing.waive(model).begins_with("Waiver") and not model.s.financing.breach and model.s.financing.checks[-1].waived,"a waiver is recorded and lifts the consequence")
	check(model.state_problem()=="" and Ledger.valid_journal(model.s),"the books still reconcile: "+model.state_problem())
	var file: Dictionary=SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(SaveValidation.problem(file)=="","the save loads: "+SaveValidation.problem(file))
	var old=sandbox()
	check(not old.s.has(Financing.KEY) and old.state_problem()=="","a save without financing is valid")
	model.s.financing.loan=1000000
	check(not Financing.valid_state(model.s),"an impossible debt is rejected on load")

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func press(game, text: String) -> void:
	for node in game.report_links.get_children():
		if node is Button and node.visible and node.text==text:
			node.pressed.emit()
			await settle()
			return
	check(false,"the \"%s\" link is shown" % text)

func desk() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.model.start_sandbox(0)
	game.finance_surface.open_desk()
	await settle()
	await press(game,"Loans and covenants")
	await press(game,"Borrow $10,000")
	check(game.report_text.text.contains("Loan owed $10,000"),"the page shows the debt: "+game.report_text.text)
	game.queue_free()
	await settle()
