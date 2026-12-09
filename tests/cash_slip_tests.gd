extends "res://tests/test_case.gd"
## #320: a delivered order's cash slip names its amount and payment minute from the ledger, the cash chip shows what is
## owed, the amount moves into cash when the model collects it, and hovering cash lists the last hour in and out.

const L=preload("res://game/ui/localization.gd")
const CashTiming=preload("res://game/sim/cash_timing.gd")

func settle(frames: int=2) -> void:
	for frame in frames: await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.close_menu()
	game.launch_business(1)
	await settle()
	var model=game.model
	var hud=game.hud
	check(CashTiming.slips(model).is_empty() and not hud.cash_slip.visible,"no slip before any delivery")
	model.toggle_release_pause()
	model.tick()
	var job: Dictionary=model.s.jobs[0]
	job.payment_term=25
	model.deliver_order(job)
	game.refresh()
	await settle()
	var slips: Array=CashTiming.slips(model)
	check(slips.size()==1 and slips[0].amount==int(job.price) and slips[0].due==int(job.payment_due),"the slip is the ledger invoice: %s" % [slips])
	check(slips[0].left==25 and hud.cash_slip.visible and hud.cash_slip.text=="+%s · paid in 25 min" % L.money(int(job.price)),"the slip says amount and minutes: '%s'" % hud.cash_slip.text)
	var entry: Dictionary=model.s.ledger.entries.filter(func(e): return e.ref=="order:%d" % job.id and e.kind=="invoice").front()
	check(entry.lines.any(func(l): return l.account=="receivables" and int(l.debit_cents)==int(job.price)*100),"the invoice entry in the ledger matches the slip amount")
	check(CashTiming.owed(model)==int(job.price) and hud.cash_value.get_parent().get_child(0).text.contains(L.money(int(job.price))),"the cash chip shows the owed amount: %s" % hud.cash_value.get_parent().get_child(0).text)
	var before: float=model.s.cash
	var due: int=int(job.payment_due)
	while model.s.minute<due: model.tick()
	model.tick()
	game.refresh()
	await settle()
	var collect: Array=model.s.ledger.entries.filter(func(e): return e.ref=="order:%d" % job.id and e.kind=="collect")
	check(collect.size()==1 and int(collect[0].minute)>=due,"the ledger collects the payment at the slip's minute")
	check(CashTiming.slips(model).is_empty() and not hud.cash_slip.visible and CashTiming.owed(model)==0,"the slip and the owed amount clear once paid")
	var recent: Dictionary=CashTiming.recent(model)
	check(recent["in"]>=int(job.price),"the last hour's cash in includes the payment: %s" % [recent])
	check(hud.cash_value.get_parent().get_parent().tooltip_text.contains(L.money(recent["in"])) and hud.cash_value.get_parent().get_parent().tooltip_text.contains("Last hour"),"hovering cash shows the last hour: "+hud.cash_value.get_parent().get_parent().tooltip_text)
	if failures.is_empty(): print("PASS: delivery slips, owed money and the last hour of cash match the ledger.")
	else: for f in failures: printerr("FAIL: "+f)
	quit(1 if not failures.is_empty() else 0)
