extends "res://tests/test_case.gd"
## #432 Stage 57 (ACC-2125..2127): the followed order's one-line feedback on the job ticket, from waiting customer to
## payment, read only from recorded state. Dispatch and the carrier never say the customer has it, money is never
## said before the ledger records it, two same-tick deliveries keep their own facts, a partial shipment says how much
## shipped, Spanish reads, and a reload never repeats a milestone on the status line.

const Model=preload("res://game/sim/simulation.gd")
const L=preload("res://game/ui/localization.gd")
const JobTicket=preload("res://game/ui/job_ticket.gd")

func line(m, job: Dictionary) -> String: return JobTicket.progress_line(m,job)

func run() -> void:
	L.install()
	L.select_locale("en")
	script_lines()
	await hud_lines()
	L.select_locale("en")
	print("First delivery feedback: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty(): print("PASS: the followed order reads waiting, stage complete, blocked, sent to dispatch, released to carrier, reached on time or N minutes late with invoice and due minute, then received; partial and same-tick deliveries keep their own facts; Spanish reads; reload repeats nothing.")
	else:
		for f in failures: printerr(f)
	quit(1 if not failures.is_empty() else 0)

func script_lines() -> void:
	var m=Model.new()
	m.start_business(1)
	var job: Dictionary=m.s.jobs[0]
	var due: int=int(job.due)
	var text: String=line(m,job)
	check(text.begins_with("Your customer is waiting for Order 01,") and text.ends_with("by minute %d." % due),"before work the customer is waiting: "+text)
	if job.has("route") and job.route.size()>=2:
		job.status="Waiting"
		job.route_index=1
		job.stage=job.route[1]
		text=line(m,job)
		check(text==("%s complete. Next: %s." % [Model.TYPES[int(job.route[0])],Model.TYPES[int(job.route[1])]]),"a finished stage names the next: "+text)
		job.route_index=job.route.size()
		job.stage=Model.TYPES.size()
		check(line(m,job).ends_with("Next: dispatch."),"after the last stage the next step is dispatch: "+line(m,job))
	else: check(false,"a campaign order has a route")
	job.status="Blocked output"
	check(line(m,job)=="Order 01 is waiting for space for its finished output.","a blocked order names its recorded reason: "+line(m,job))
	for status in ["Ready to dispatch","In transit"]:
		job.status=status
		text=line(m,job)
		check(not text.contains("customer") and not text.contains("invoiced") and not text.contains("received"),"%s never says the customer has it or that money moved: %s" % [status,text])
	job.status="Ready to dispatch"
	check(line(m,job)=="Order 01 sent to dispatch.","finished work is sent to dispatch")
	job.status="In transit"
	check(line(m,job)=="Order 01 released to carrier.","a shipped order is with the carrier")
	# Two deliveries in the same tick: each keeps its own order, timing and invoice.
	var other: Dictionary=m.s.jobs[1]
	m.s.minute=due
	m.deliver_order(job)
	m.deliver_order(other)
	text=line(m,job)
	check(text==("Order 01 reached the customer on time. %s invoiced; payment due at minute %d." % [L.money(int(job.price)),int(job.payment_due)]),"delivery and invoice in one tick read as one grouped line: "+text)
	check(not text.contains("received"),"an invoice is never read as cash")
	var late: int=int(other.finished)-int(other.due)
	var other_text: String=line(m,other)
	check(other_text.begins_with("Order 02 reached the customer ") and (other_text.contains("%d minutes late" % late) if late>0 else other_text.contains("on time")),"the second same-tick delivery has its own timing: "+other_text)
	check(other_text.contains(L.money(int(other.price))+" invoiced"),"and its own amount")
	other.finished=int(other.due)+7
	check(line(m,other).begins_with("Order 02 reached the customer 7 minutes late."),"a late delivery says how late")
	job.paid_at=int(job.payment_due)
	check(line(m,job)=="Order 01 reached the customer on time. %s received." % L.money(int(job.price)),"payment reads only once paid_at is recorded")
	# Partial shipment: 20 of 40 shipped and invoiced, the rest still owed.
	var split: Dictionary=m.s.jobs[2]
	split.status="In transit"
	split.ordered_units=40
	split.shipments=[{"id":"S1","units":20,"amount":500,"invoiced_at":10,"payment_due":55}]
	text=line(m,split)
	check(text==("Order 03 released to carrier. 20 of 40 units shipped. %s invoiced; payment due at minute 55." % L.money(500)),"a partial shipment says how much shipped and what is owed: "+text)
	check(line(m,{"id":4,"component_for":0,"status":"Waiting"}).is_empty(),"a component order has no customer line")
	L.select_locale("es")
	text=line(m,job)
	check(text.begins_with("El pedido 01 llegó") and not text.contains("reached"),"Spanish reads: "+text)
	check(line(m,split).contains("transportista"),"Spanish carrier line: "+line(m,split))
	L.select_locale("en")

func hud_lines() -> void:
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 3: await process_frame
	game.shell.close_menu()
	game.tracked_order=0
	var hud=game.hud
	hud.sync_goals()
	var job: Dictionary=game.model.s.jobs[0]
	check(hud.goals_label.text.contains(JobTicket.progress_line(game.model,job)) and not JobTicket.progress_line(game.model,job).is_empty(),"the ticket shows the followed order's line")
	game.set_status("quiet")
	hud.sync_goals()
	check(game.status.text=="quiet","an unchanged line is not announced again")
	job.status="Ready to dispatch"
	hud.sync_goals()
	check(game.status.text=="Order 01 sent to dispatch.","a change is said once on the status line: "+game.status.text)
	game.set_status("quiet")
	hud.sync_goals()
	check(game.status.text=="quiet","and only once")
	game.save_game(7,"Followed order")
	game.load_game(7)
	game.set_status("quiet")
	hud.sync_goals()
	check(game.tracked_order==0 and game.status.text=="quiet","a reload restores the line without repeating it")
	check(hud.goals_label.text.contains("Order 01 sent to dispatch."),"the reloaded ticket still reads the recorded stage")
	game.queue_free()
	await process_frame
