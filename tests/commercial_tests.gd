extends SceneTree

const Model=preload("res://game/sim/simulation.gd")
var failures: int=0

func check(condition: bool, message: String) -> void:
	if not condition:
		failures+=1
		printerr(message)

func _initialize() -> void:
	var bids=Model.new()
	bids.start_business(0)
	var original_state=bids.s.duplicate(true)
	var unavailable=bids.bid_projection(0)
	assert(unavailable.delivery==-1 and not unavailable.on_time)
	assert(not unavailable.reason_at_due.is_empty())
	assert(bids.bid_summary(0).contains("No delivery projected"))
	assert(bids.s==original_state)
	var bid_baseline=bids.copy_model()
	bids.book_bid(0)
	assert(not bid_baseline.s.business.has("booked_bid"))
	assert(bids.book_bid(1).begins_with("One bid"))
	for step in range(Model.SHIFT_LENGTH): bids.tick()
	bids.next_business_shift()
	var booked: Dictionary=bids.s.jobs.back()
	assert(booked.customer=="Northline Service" and booked.payment_term==10)
	assert(booked.due==Model.SHIFT_LENGTH+120 and bids.validate_state())
	var revised=Model.new()
	revised.start_business(1)
	var standard=revised.bid_projection(1)
	var repeat=revised.bid_projection(1)
	assert(standard==repeat and not standard.has("error"))
	assert(standard.reason_at_due.contains("Sheet stock"))
	var prepared=revised.copy_model()
	prepared.s.cap=24
	prepared.s.supply.stock[0]=80
	prepared.s.supply.received[0]=80
	for station in prepared.s.stations: station.process_minutes=1
	var feasible=prepared.bid_projection(0)
	assert(feasible.on_time and feasible.delivery>0 and not feasible.delayed.is_empty())
	prepared.book_bid(0)
	for step in range(Model.SHIFT_LENGTH): prepared.tick()
	prepared.next_business_shift()
	for step in range(Model.SHIFT_LENGTH): prepared.tick()
	assert(prepared.s.jobs.back().finished-prepared.shift_start()==feasible.delivery)
	revised.book_bid(1,true)
	assert(revised.bid_projection(0).has("error"))
	revised.revise_booked_bid()
	assert(revised.revise_booked_bid().contains("already"))
	revised.release_booked_bid()
	var customer_order: Dictionary=revised.s.jobs.back()
	assert(customer_order.due==225 and customer_order.price==1530 and customer_order.payment_term==45)
	revised.deliver_order(customer_order)
	assert(revised.customer_delivery_summary()=="Cedar Works: 1/1 on time")
	var sourcing=Model.new()
	sourcing.start_business(0)
	sourcing.buy_material(1,2)
	sourcing.buy_material(1,1)
	assert(sourcing.s.supply.incoming[0].supplier=="Express")
	assert(sourcing.s.supply.spend==1806)
	for i in range(12): sourcing.tick()
	assert(sourcing.s.supply.stock[1]==8 and sourcing.s.supply.incoming[0].supplier=="Economy")
	assert(sourcing.validate_state())
	var current=Model.new()
	current.start_business(1)
	var baseline=current.copy_model()
	var original_price: int=current.s.jobs[0].price
	current.rotate_customer_terms()
	check(current.s.jobs[0].price==original_price and current.s.jobs[0].payment_term==25,"Negotiation changed a booked order.")
	check(baseline.customer_terms_label().begins_with("Standard"),"Negotiation changed Ghost terms.")
	for step in range(Model.SHIFT_LENGTH):
		current.tick()
		baseline.tick()
	current.next_business_shift()
	baseline.next_business_shift()
	var next_order: Dictionary=current.s.jobs[8]
	var reference: Dictionary=baseline.s.jobs[8]
	check(next_order.price==roundi(reference.price*0.94) and next_order.payment_term==10,"Next shift did not book the negotiated terms.")
	current.deliver_order(next_order)
	check(next_order.payment_due==current.s.minute+10,"Invoice ignored booked payment timing.")
	var legacy=Model.new()
	check(legacy.customer_terms_label().is_empty(),"Non-campaign scenario offered campaign terms.")
	print("Commercial terms: %d failures." % failures)
	if failures==0: print("PASS: commercial terms — bid projections without side effects, one booked bid per shift, booked customer orders and payment terms, renegotiated delivery history, express and economy sourcing, negotiated terms that leave booked orders and the Ghost unchanged and apply next shift, invoice timing, and no campaign terms outside a campaign.")
	quit(1 if failures else 0)
