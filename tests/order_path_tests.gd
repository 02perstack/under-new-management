extends "res://tests/test_case.gd"
## #432 (ACC-2802..2804): the first customer order in everyday words, its path from material to the customer, the word
## "queue" only after the order has waited, and the player sending the finished order out themselves.

const Model=preload("res://game/sim/simulation.gd")
const L=preload("res://game/ui/localization.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
var OrderPath
var game

func run() -> void:
	L.install()
	L.select_locale("en")
	OrderPath=load("res://game/ui/order_path.gd")
	if OrderPath==null:
		check(false,"order_path.gd exists")
		quit(1)
		return
	words()
	missing_material()
	held_for_the_player()
	holding_has_limits()
	await from_a_new_game()
	if failures.is_empty(): print("PASS: order path (%d checks)" % checks)
	else:
		for f in failures: printerr(f)
	quit(0 if failures.is_empty() else 1)

func words() -> void:
	var m=Model.new()
	m.set_due_dates([75])
	var job: Dictionary=m.s.jobs[0]
	var text: String=OrderPath.text(m,job)
	check(text.contains("Keep a promise to a customer"),"the promise is in everyday words: "+text)
	check(text.contains("Riverside Water asked for 1 × Field enclosure. You promised it by 09:15."),"who, what, how many and by when: "+text)
	check(text.contains("[x] Material") and text.contains("[>] Cutting") and text.contains("[ ] Assembly") and text.contains("[ ] Customer"),"a new order stands at Cutting: "+text)
	for adds in ["cuts the sheet to size","fits the cut parts together","checks it works before it leaves"]:
		check(text.contains(adds),"the stage says what it adds: "+adds)
	check(not text.to_lower().contains("queue") and not text.contains("waited"),"no delay and no term before either has happened")
	job.stage=1
	job.status="Waiting"
	job.wait=4
	text=OrderPath.text(m,job)
	check(text.contains("[x] Cutting") and text.contains("[>] Assembly"),"the marker moves with the order: "+text)
	check(text.contains("has waited 4m") and not text.to_lower().contains("queue"),"a short delay is shown before the word for it: "+text)
	job.wait=12
	text=OrderPath.text(m,job)
	check(text.contains("has waited 12m") and text.contains("called a queue"),"after a real wait the word is introduced: "+text)
	job.stage=Model.DONE_STAGE
	job.status="Ready to dispatch"
	text=OrderPath.text(m,job)
	check(text.contains("[x] Inspection") and text.contains("[>] Customer"),"a finished order still has to reach the customer: "+text)
	job.status="Delivered"
	job.finished=70
	text=OrderPath.text(m,job)
	check(text.contains("[x] Customer") and text.contains("Riverside Water: \"Our Field enclosure arrived on time. Thank you.\""),"the customer acknowledges an on-time delivery: "+text)
	job.finished=90
	check(OrderPath.text(m,job).contains("Riverside Water: \"Our Field enclosure arrived 15m after you promised it.\""),"and says how late a late one was")
	job.customer="Harbor Lifts"
	check(OrderPath.text(m,job).contains("Harbor Lifts"),"an order's recorded customer is used when it has one")
	check(OrderPath.text(m,{"id":3,"component_for":0,"status":"Waiting"}).is_empty(),"a component has no customer promise")
	job.erase("customer")
	L.select_locale("es")
	text=OrderPath.text(m,job)
	for english in ["promise","asked for","Cutting","Assembly","Inspection","Customer","cuts the","arrived"]:
		check(not text.contains(english),"Spanish has no \"%s\": %s" % [english,text])
	L.select_locale("en")

## A route may start at Assembly. Its material is still missing until it is there.
func missing_material() -> void:
	var m=Model.new()
	var job: Dictionary=m.s.jobs[0]
	job.merge({"route":[1,2],"route_index":0,"stage":1,"status":"Backlog"},true)
	m.s.cash=0 # without a supply record, cash buys the material
	var short: String=OrderPath.text(m,job)
	check(not m.material_ready(job) and short.contains("[>] Material") and short.contains("[ ] Assembly") and not short.contains("[x]"),"missing material is not ticked on a route that starts at Assembly: "+short)
	m.s.cash=99999
	var ready: String=OrderPath.text(m,job)
	check(ready.contains("[x] Material") and ready.contains("[>] Assembly"),"with its material the order stands at Assembly: "+ready)
	job.merge({"route_index":1,"stage":2,"status":"Waiting"},true)
	m.s.cash=0 # without a supply record, cash buys the material
	check(OrderPath.text(m,job).contains("[x] Assembly"),"an order on its way keeps its ticks when the stock runs out")

func held_for_the_player() -> void:
	var auto=Model.new()
	var m=Model.new()
	check(m.send_order_myself(0).contains("not waiting"),"an order that is not finished cannot be sent")
	m.s.hand_send=0
	check(not m.copy_model().s.has("hand_send"),"a Ghost or trial copy delivers by itself")
	for minute in 220:
		auto.tick()
		m.tick()
		if m.s.jobs[0].status=="Ready to dispatch": break
	check(m.s.jobs[0].status=="Ready to dispatch" and m.s.jobs[0].finished<0,"the chosen order waits at dispatch when it is finished")
	check(auto.s.jobs[0].status=="Delivered","an order nobody chose still leaves by itself")
	check(m.reason(m.s.jobs[0])=="Passed inspection. Waiting for you to send it.","the order says it is waiting for the player: "+m.reason(m.s.jobs[0]))
	check(SaveValidation.check_state(m.s),"a waiting order is a valid save")
	for minute in 15: m.tick()
	check(m.s.jobs[0].status=="Ready to dispatch","it keeps waiting until the player sends it")
	var completed: int=int(m.s.completed)
	m.send_order_myself(0)
	check(m.s.jobs[0].status=="Delivered" and int(m.s.jobs[0].finished)==int(m.s.minute) and int(m.s.completed)==completed+1,"sending it delivers it now")
	check(not m.s.has("hand_send") and m.send_order_myself(0).contains("not waiting"),"it is sent once")

## Review findings on #1253: the hold must not block a machine, outlive an hour or change a closed shift.
func holding_has_limits() -> void:
	var m=Model.new()
	m.set_station_output_buffer(2,1)
	m.choose_hand_send(0)
	for minute in 2000:
		m.tick()
		if m.s.jobs[0].status=="Ready to dispatch": break
	check(m.s.jobs[0].status=="Ready to dispatch" and not m.s.jobs[0].has("output_slot"),"a held order does not take the machine's output space")
	var ready: int=int(m.s.minute)
	for minute in 59: m.tick()
	check(m.s.jobs[0].status=="Ready to dispatch","it waits for most of an hour")
	m.tick()
	m.tick()
	check(m.s.jobs[0].status=="Delivered" and int(m.s.jobs[0].finished)<=ready+61 and not m.s.has("hand_send"),"after an hour the dock sends it, so the shift can end")
	var closed=Model.new()
	closed.start_friday()
	closed.choose_hand_send(0)
	while not closed.shift_ended(): closed.tick()
	closed.s.jobs[0].status="Ready to dispatch"
	closed.s.jobs[0].finished=-1
	closed.s.jobs[0].inspected_at=int(closed.s.minute)
	var completed: int=int(closed.s.completed)
	check(closed.send_order_myself(0).contains("shift has ended") and int(closed.s.completed)==completed,"nothing is sent after the shift has closed")
	var rush: Dictionary=Model.new().s.jobs[0].duplicate()
	rush.status="Scheduled"
	check(OrderPath.text(m,rush).is_empty(),"an order no customer has placed yet makes no promise")
	check(OrderPath.clock(1500)=="09:00 on day 2" and OrderPath.clock(60)=="09:00","a later day is named")

func link(text: String) -> Button:
	for child in game.report_links.get_children():
		if child is Button and not child.is_queued_for_deletion() and child.text==text: return child
	return null

func from_a_new_game() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.shell.start_guide()
	var follow: Button=game.shell.guide_card.find_child("GuideFollowOrder",true,false)
	check(follow!=null and follow.text=="Follow my first order","a new game offers to follow the first order")
	if follow==null: return
	follow.pressed.emit()
	check(game.report_panel.visible and game.report_text.text.contains("Riverside Water asked for 1 × Field enclosure. You promised it by 09:15."),"the button opens the order with its promise: "+game.report_text.text)
	var choose: Button=link("Send this order myself when it is finished")
	check(choose!=null,"the order offers the player the send")
	if choose==null: return
	choose.pressed.emit()
	check(int(game.model.s.get("hand_send",-1))==0 and game.tracked_order==0,"choosing it holds and follows the order")
	game.report_panel.hide()
	game.shell.stop_guide()
	game.toggle_run()
	var frames: int=0
	while game.running and frames<3000 and game.model.s.jobs[0].status!="Ready to dispatch":
		frames+=1
		game._process(game.SECONDS_PER_TICK)
	check(game.model.s.jobs[0].status=="Ready to dispatch" and not game.running,"the clock stops when the order is ready to send (minute %d)" % game.model.s.minute)
	check(game.status.text=="Order 01 is finished and checked. Open it and send it to the customer.","the stop says what to do: "+game.status.text)
	game.inspect_order(0)
	var send: Button=link("Send Order 01 to the customer")
	check(send!=null,"the finished order has a send button")
	if send==null: return
	send.pressed.emit()
	check(game.model.s.jobs[0].status=="Delivered","the player's press delivers it")
	check(game.report_text.text.contains("Riverside Water: \"Our Field enclosure arrived "),"the customer acknowledges it: "+game.report_text.text)
	game.queue_free()
	await process_frame
