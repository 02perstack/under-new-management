extends RefCounted
## #440: one customer request handled from three levels of responsibility. The business is a scenario
## (Training/roles/delivery-request.json) on the one simulation; a run is replayed from the start with the
## choices made so far, using only existing actions, so every result traces back to them.

const Scenario=preload("res://game/sim/scenario_io.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const FILE="res://Training/roles/delivery-request.json"
const CUSTOMER="Harbour Clinic"
const RAILS=3 # the clinic's order in the scenario's order list
const MEASURE_AT=20
const COMMIT_AT=40
const END=260
const HORIZON=[100,220,END] # supervisor, plant manager, chief executive
const BOOKED=200
## What the clinic pays for each date. The higher figures apply only if that date is kept.
const PRICE={130:2350,150:2100,200:1900}
const FLOORS=["Due date","High value"]
const MEASURES=["none","train","release","hold"]
const DATES=[130,150,200]

## choices: floor, measure, commit (missing ones are the as-booked defaults).
## Returns {model, trained}; trained is the name of the person on the course, or "".
static func play(choices: Dictionary, until: int=END) -> Dictionary:
	var model=Scenario.parse(FileAccess.get_file_as_string(FILE)).model
	var rails: Dictionary=model.s.jobs[RAILS]
	rails.customer=CUSTOMER
	model.set_dispatch_policy(choices.get("floor",FLOORS[0]))
	var trained:=""
	while model.s.minute<until:
		if model.s.minute==MEASURE_AT:
			match choices.get("measure","none"):
				"train": trained=_train_free_cutter(model)
				"release": model.set_wip_cap(4)
				"hold": model.set_wip_cap(2)
		if model.s.minute==COMMIT_AT:
			var date: int=choices.get("commit",BOOKED)
			rails.due=date
			rails.price=PRICE[date]
			if date==150: rails.renegotiated=true
		if rails.status!="Delivered" and model.s.minute>=rails.due: rails.price=PRICE[BOOKED]
		model.tick()
	return {"model":model,"trained":trained}

## The cutter the floor priority has left free; train() itself refuses a busy one.
static func _train_free_cutter(model) -> String:
	for index in [1,0]:
		if model.train(index).begins_with("Training started"): return model.s.workers[index].name
	return ""

static func outcome(choices: Dictionary) -> Dictionary:
	var run:=play(choices)
	var model=run.model
	var rails: Dictionary=model.s.jobs[RAILS]
	var others:=0
	var late_minutes:=0
	for job in model.s.jobs:
		var finished: int=END if job.finished<0 else int(job.finished)
		if job.id!=RAILS and finished>job.due:
			others+=1
			late_minutes+=finished-int(job.due)
	var standing: Dictionary=Wellbeing.customer_standing(model,CUSTOMER)
	return {"rails":int(rails.finished),"date":int(rails.due),"kept":rails.finished>=0 and rails.finished<=rails.due,
		"price":int(rails.price),"others_late":others,"late_minutes":late_minutes,"trained":run.trained,
		"cost":300 if not str(run.trained).is_empty() else 0,
		"money":roundi(model.s.cash+model.s.finance.receivables),
		"standing":standing.label,"price_percent":standing.price_percent}
