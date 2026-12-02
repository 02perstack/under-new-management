extends SceneTree

const Model=preload("res://game/sim/simulation.gd")

func _initialize() -> void:
	var game=Model.new()
	game.start_business(1,0)
	assert(game.s.cash==Model.START_CASH[1]+Model.DIFFICULTY_CASH[0] and game.s.cash==11000 and game.delivery_target()==3)
	game.spend(game.s.cash-500)
	var baseline=game.copy_model()
	game.request_bridge_funding()
	assert(game.s.cash==500+Model.BRIDGE_AMOUNT and game.s.business.bridge_due==Model.BRIDGE_AMOUNT)
	assert(baseline.s.cash==500 and not baseline.s.business.has("bridge_due"))
	var ledger: Dictionary=game.shift_finances()
	assert(ledger.cash_change==ledger.collections-ledger.spending+ledger.funding)
	assert(game.request_bridge_funding().contains("already"))
	game.s.minute=Model.SHIFT_LENGTH
	var carrying: int=game.machine_carrying_cost()
	assert(carrying==roundi((1800+2400+1200)*Model.CARRY_PERCENT/100.0))
	var accrued: int=0
	for minute in Model.SHIFT_LENGTH: accrued+=game.carrying_charge(game.shift_start()+minute)
	assert(accrued==carrying)
	game.next_business_shift()
	var repaid: int=500+Model.BRIDGE_AMOUNT-Model.BRIDGE_RESERVE
	assert(game.s.cash==Model.BRIDGE_RESERVE and game.s.business.bridge_due==Model.BRIDGE_AMOUNT-repaid and game.validate_state())
	var hard=Model.new()
	hard.start_business(1,2)
	assert(hard.s.cash==Model.START_CASH[1]+Model.DIFFICULTY_CASH[2] and hard.s.cash==8000 and hard.delivery_target()==5)
	hard.spend(hard.s.cash+1000)
	assert(hard.request_bridge_funding().contains("unavailable"))
	hard.s.minute=Model.SHIFT_LENGTH
	assert(hard.next_business_shift().contains("insolvent") and hard.s.business.shift==1)
	print("PASS: difficulty, emergency funding, repayment, and Ghost isolation.")
	quit()
