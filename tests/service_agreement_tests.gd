extends "res://tests/test_case.gd"
## #1271 (ACC-3501): accept, counter or decline; accepted terms set due time and payment date of new orders; one breach credit.
const Model=preload("res://game/sim/simulation.gd")
const Agreement=preload("res://game/sim/service_agreement.gd")
const L=preload("res://game/ui/localization.gd")

const NAME="Northline Service"

func business():
	var model=Model.new()
	model.start_business(1,1)
	return model

func run() -> void:
	answers()
	orders()
	await dialog()
	L.select_locale("en")
	if failures.is_empty(): print("PASS: service agreement %d checks: ACC-3501" % checks)
	quit(0 if failures.is_empty() else 1)

func said(message: String) -> String:
	L.select_locale("es")
	check(L.untranslated_parts(message).is_empty(),"Spanish: %s" % message)
	L.select_locale("en")
	return message

func answers() -> void:
	var model=business()
	# Northline's usual terms are due 120, paid after 10. Due 100 and paid after 20 is worth +6%.
	check(said(Agreement.propose(model,0,100,20,9)).contains("counters") and said(Agreement.propose(model,0,100,20,9)).contains("+6%"),"counter at what the terms are worth")
	check(said(Agreement.propose(model,0,100,20,12)).contains("declines"),"too high declines")
	check(Agreement.terms(model,NAME).is_empty(),"neither counter nor decline records terms")
	model.s.business.customer_delivery={NAME:{"delivered":2,"on_time":0}}
	check(said(Agreement.propose(model,0,100,20,0)).contains("repeated late"),"an at-risk customer declines")
	model.s.business.erase("customer_delivery")
	check(said(Agreement.propose(model,0,100,20,6)).contains("accepts"),"accept")
	check(model.validate_state(),"valid: %s" % model.state_problem())
	var offer: Dictionary=model.quoted_bid(0,true)
	check(offer.due==100 and offer.term==20 and offer.price==1643 and offer.credit==164,"the next offer carries the terms: %s" % str(offer))
	check(said(model.bid_summary(0).split("\n")[4]).contains("$164"),"agreement shown on the offer: %s" % model.bid_summary(0))

func orders() -> void:
	var model=business()
	model.book_bid(0)
	var booked: Dictionary=model.s.business.booked_bid.duplicate()
	Agreement.propose(model,0,100,20,6)
	check(model.s.business.booked_bid==booked,"a booked order is unchanged")
	model.s.business.erase("booked_bid")
	model.book_bid(0)
	model.release_booked_bid()
	var job: Dictionary=model.s.jobs.back()
	check(job.due==model.shift_start()+100 and job.payment_term==20 and job.breach_credit==164,"due time and term: %s" % str([job.due,job.payment_term]))
	model.s.minute=job.due
	var cash: float=model.s.cash
	Agreement.pay_breaches(model)
	check(model.s.cash==cash,"nothing is owed at the due minute")
	model.s.minute=job.due+1
	Agreement.pay_breaches(model)
	model.deliver_order(job)
	check(job.payment_due==model.s.minute+20,"payment date follows the agreed term")
	model.s.minute+=1
	Agreement.pay_breaches(model)
	check(model.s.cash==cash-164,"one breach credit: %s" % str(cash-model.s.cash))
	check(model.validate_state(),"ledger reconciles: %s" % model.state_problem())
	var saved: Dictionary=Model.migrate_state(JSON.parse_string(JSON.stringify(model.s)))
	check(preload("res://game/sim/save_validation.gd").check_state(saved) and saved.jobs.back().has("breach_paid"),"agreement survives a save")

func dialog() -> void:
	L.select_locale("en")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	await process_frame
	game.hud_panels.open_agreement(0)
	await process_frame
	var opened: Array=game.find_children("*","ConfirmationDialog",true,false).filter(func(d): return d.title=="Service agreement with "+NAME)
	check(opened.size()==1,"the negotiation dialog opens")
	if opened.is_empty(): return
	opened[0].confirmed.emit()
	check(Agreement.terms(game.model,NAME).get("lead",0)==120,"proposing the usual terms at list price is accepted")
