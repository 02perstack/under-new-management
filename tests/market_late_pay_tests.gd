extends "res://tests/test_case.gd"
## PF-130: a late order pays 70% in a market or a campaign. On-time orders, and late orders outside both, keep the full price.
## Changed with the owner's campaign rule: campaign late orders used to pay in full, so the third check was inverted.
const Model=preload("res://game/sim/simulation.gd")

func delivered_price(market: bool, late: bool, mode: String="campaign") -> int:
	var model=Model.new()
	model.start_business(1,1)
	model.s.mode=mode
	var job: Dictionary=model.new_order(0,0)
	job.price=1000
	job.due=100
	if market: job.market=0
	model.s.jobs=[job]
	model.s.minute=150 if late else 50
	model.deliver_order(job)
	return int(job.price)

func run() -> void:
	check(delivered_price(true,false)==1000,"an on-time market order pays in full")
	check(delivered_price(true,true)==700,"a late market order pays %d, not 700" % delivered_price(true,true))
	check(delivered_price(false,true)==700,"a late campaign order pays %d, not 700" % delivered_price(false,true))
	check(delivered_price(false,true,"training")==1000,"a late order outside a campaign keeps its price")
	if failures.is_empty(): print("PASS: market late pay %d checks: PF-130" % checks)
	quit(0 if failures.is_empty() else 1)
