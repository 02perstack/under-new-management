extends RefCounted
## #126 (ACC-315, post-v1): a bounded risk register. Each entry names cause, event, consequence, owner and controls and
## carries ORDINAL ratings (likelihood and impact 1-5, rated low/medium/high from their product) before and after
## controls; no probabilities or dollar figures are implied. Entries link to supplier, hazard or maintenance state and
## read it only (evidence()). Stored in `state.risk_register`, an optional section. expected_loss() is the plain
## expected-value arithmetic of #126, not a forecast of what will happen.
const Units=preload("res://game/sim/units.gd")
const Draws=preload("res://game/sim/draws.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const Supplier=preload("res://game/sim/supplier_performance.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")
const KEY="risk_register"
const MAX_ENTRIES=24
const MAX_CONTROLS=4
const MAX_TEXT=160
const LINKS=["none","supplier","hazard","maintenance"]
const Ledger=preload("res://game/sim/ledger.gd")
const MAX_IMPACT=10000000
## A period is one shift. Events and the control cost post to the ledger (account upkeep) at each period end.
const PERIOD_MINUTES=220
## Optional quantified fields (all or none): probability_pct per period, impact_dollars, residual_probability_pct,
## residual_impact_dollars, mitigation_cost per period; runtime: active_from (period the control took effect, -1 none), start_period.
const QUANT=["probability_pct","impact_dollars","residual_probability_pct","residual_impact_dollars","mitigation_cost"]

static func rating(likelihood: int, impact: int) -> String:
	var product: int=likelihood*impact
	return "low" if product<=4 else ("medium" if product<=9 else "high")

## Probability per period (percent) x impact, against the same with a mitigation: {expected, mitigated, combined}.
static func expected_loss(percent: int, impact: int, mitigation_cost: int, reduced_impact: int) -> Dictionary:
	return {"expected":percent*impact/100.0,"mitigated":percent*reduced_impact/100.0,"combined":percent*reduced_impact/100.0+mitigation_cost}

## Seeded risk events over `periods`, each period one keyed draw (Draws, purpose "risk_event"), so a run with and
## without the mitigation sees identical luck. Mitigation costs `cost` every period and cuts each event to
## `reduced_impact`. Realised loss is what happened on these draws: it can differ from expected_loss() and a
## mitigation can cost more than it saves in a lucky run (no guaranteed protection).
static func paired_trial(run_seed: int, ref: String, percent: int, impact: int, cost: int, reduced_impact: int, periods: int) -> Dictionary:
	var events: Array=[]
	for period in periods:
		if Draws.chance(percent/100.0,run_seed,"risk_event",ref,period): events.append(period)
	var plain: int=events.size()*impact
	var mitigated: int=events.size()*reduced_impact+cost*periods
	return {"periods":periods,"events":events,"unmitigated_loss":plain,"mitigated_loss":mitigated,"saved":plain-mitigated,"expected":expected_loss(percent,impact,cost,reduced_impact)}

static func add(model, entry: Dictionary) -> String:
	var problem: String=problem_with(entry)
	if not problem.is_empty(): return problem
	if not model.s.has(KEY): model.s[KEY]={"entries":[],"next":1}
	var book: Dictionary=model.s[KEY]
	if book.entries.size()>=MAX_ENTRIES: return "Use at most %d risks." % MAX_ENTRIES
	var row: Dictionary=entry.duplicate(true)
	row.id=int(book.next)
	if is_quantified(row):
		row.start_period=int(model.s.minute)/PERIOD_MINUTES
		row.active_from=-1
	book.next=int(book.next)+1
	book.entries.append(row)
	return "R-%02d recorded: %s, residual %s." % [row.id,row.title,rating(int(row.residual_likelihood),int(row.residual_impact))]

static func problem_with(e) -> String:
	if not e is Dictionary: return "A risk is a record."
	for field in ["title","cause","event","consequence","owner"]:
		if not e.get(field) is String or e[field].strip_edges().is_empty() or e[field].length()>MAX_TEXT: return "Give a short %s." % field
	if not e.get("controls") is Array or e.controls.size()>MAX_CONTROLS or not e.controls.all(func(c): return c is String and c.length()<=MAX_TEXT): return "Give up to %d controls." % MAX_CONTROLS
	for field in ["likelihood","impact","residual_likelihood","residual_impact"]:
		if not Units.whole(e.get(field),1,5): return "%s runs from 1 to 5." % field
	if int(e.residual_likelihood)>int(e.likelihood) or int(e.residual_impact)>int(e.impact): return "Controls cannot raise a rating."
	if int(e.residual_likelihood)<int(e.likelihood) or int(e.residual_impact)<int(e.impact):
		if e.controls.is_empty(): return "A lower residual rating needs a named control."
	if not e.get("link") is Dictionary or e.link.get("kind") not in LINKS or not e.link.get("ref") is String: return "Link to none, supplier, hazard or maintenance."
	return quant_problem(e)

static func is_quantified(e: Dictionary) -> bool:
	return e.has("probability_pct")

## The quantified fields are all present or all absent (older saves); present ones must be sane.
static func quant_problem(e: Dictionary) -> String:
	if not is_quantified(e): return "" if not QUANT.any(func(f): return e.has(f)) else "Give every probability and dollar field."
	if not QUANT.all(func(f): return e.has(f)): return "Give every probability and dollar field."
	if not Units.whole(e.probability_pct,0,100) or not Units.whole(e.residual_probability_pct,0,100): return "Probability is a whole percent per period, 0 to 100."
	if not Units.whole(e.impact_dollars,1,MAX_IMPACT) or not Units.whole(e.residual_impact_dollars,0,MAX_IMPACT) or not Units.whole(e.mitigation_cost,0,MAX_IMPACT): return "Impacts and costs are whole dollars."
	if int(e.residual_probability_pct)>int(e.probability_pct) or int(e.residual_impact_dollars)>int(e.impact_dollars): return "Controls cannot raise a probability or impact."
	var lowered: bool=int(e.residual_probability_pct)<int(e.probability_pct) or int(e.residual_impact_dollars)<int(e.impact_dollars)
	if lowered and e.controls.is_empty(): return "A lower residual needs a named control."
	if not lowered and int(e.mitigation_cost)>0: return "A control that costs money must lower the probability or the impact."
	if e.has("active_from") and not Units.whole(e.active_from,-1,2147483647) or e.has("start_period") and not Units.whole(e.start_period,0,2147483647): return "Risk timing is invalid."
	return ""

## Events are the keyed draws of the register's external stream: purpose "risk_event", entity R-nn, index period. They
## never depend on firm decisions or other draws, so firms sharing a class seed (#131: `state.class_seed`, set by that
## issue's setting) face identical events; without one the register's own stored seed is used.
static func external_seed(model) -> int:
	return int(model.s.get("class_seed",model.s.get(KEY,{}).get("seed",1)))

static func ref_of(e: Dictionary) -> String:
	return "R-%02d" % int(e.id)

static func hit(model, e: Dictionary, period: int) -> bool:
	return Draws.chance(float(e.probability_pct)/100.0,external_seed(model),"risk_event",ref_of(e),period)

static func controlled(e: Dictionary, period: int) -> bool:
	return int(e.get("active_from",-1))>=0 and period>=int(e.active_from)

## Turns the control on from the next period on; it then costs mitigation_cost every period and uses the residual figures.
static func activate_control(model, id: int) -> String:
	for e in model.s.get(KEY,{}).get("entries",[]):
		if int(e.id)!=id: continue
		if not is_quantified(e) or e.controls.is_empty(): return "R-%02d has no quantified control." % id
		if int(e.active_from)>=0: return "The control on R-%02d is already in force." % id
		e.active_from=int(model.s.minute)/PERIOD_MINUTES+1
		return "R-%02d control starts in period %d: cost $%d a period, probability %d%% -> %d%%, impact $%d -> $%d." % [id,int(e.active_from)+1,int(e.mitigation_cost),int(e.probability_pct),int(e.residual_probability_pct),int(e.impact_dollars),int(e.residual_impact_dollars)]
	return "No risk R-%02d." % id

## Settles every completed period not yet settled: posts the control cost and, when the keyed draw says the event
## happened, its dollar impact (the residual impact while controlled), each as its own ledger entry with a unique ref.
## Returns the number of posted entries. Idempotent: periods already settled are skipped, and the ledger refuses a repeat ref.
static func settle(model) -> int:
	var book: Dictionary=model.s.get(KEY,{})
	var posted: int=0
	var completed: int=int(model.s.minute)/PERIOD_MINUTES
	for e in book.get("entries",[]):
		if not is_quantified(e): continue
		for period in range(maxi(int(e.start_period),int(e.get("settled",int(e.start_period)))),completed):
			var on: bool=controlled(e,period)
			if on and int(e.mitigation_cost)>0 and Ledger.move(model,float(e.mitigation_cost),"upkeep","cash","risk_control","%s:p%d" % [ref_of(e),period]).is_empty(): posted+=1
			var chance: float=float(e.residual_probability_pct if on else e.probability_pct)/100.0
			if Draws.chance(chance,external_seed(model),"risk_event",ref_of(e),period):
				var loss: int=int(e.residual_impact_dollars if on else e.impact_dollars)
				if loss>0 and Ledger.move(model,float(loss),"upkeep","cash","risk_event","%s:p%d" % [ref_of(e),period]).is_empty(): posted+=1
		e.settled=completed
	return posted

static func advance(model) -> void:
	var completed: int=int(model.s.minute)/PERIOD_MINUTES
	if model.s[KEY].entries.any(func(e): return is_quantified(e) and int(e.get("settled",int(e.start_period)))<completed): settle(model)

## Forecast against what happened for one quantified entry over its settled periods. Forecast is the expected value
## per period times periods; realised is the sum of its posted ledger entries (control cost and events); the
## unmitigated figure is what the same draws would have cost with no control, so the difference is traced, not promised.
static func outcome(model, e: Dictionary) -> Dictionary:
	if not is_quantified(e): return {}
	var settled: int=int(e.get("settled",int(e.start_period)))-int(e.start_period)
	var forecast: float=0.0
	var events: int=0
	var would_have_cost: int=0
	for period in range(int(e.start_period),int(e.start_period)+settled):
		var on: bool=controlled(e,period)
		forecast+=(float(e.residual_probability_pct)*float(e.residual_impact_dollars)/100.0+float(e.mitigation_cost)) if on else float(e.probability_pct)*float(e.impact_dollars)/100.0
		var happened: bool=Draws.chance(float(e.residual_probability_pct if on else e.probability_pct)/100.0,external_seed(model),"risk_event",ref_of(e),period)
		if happened: events+=1
		# The counterfactual must reuse the SAME draw: a lower residual probability is a smaller slice of the same unit draw.
		if Draws.chance(float(e.probability_pct)/100.0,external_seed(model),"risk_event",ref_of(e),period): would_have_cost+=int(e.impact_dollars)
	var realised: int=0
	var prefix: String=ref_of(e)+":p"
	for entry in model.s.get(Ledger.KEY,{}).get("entries",[]):
		if (entry.kind=="risk_event" or entry.kind=="risk_control") and str(entry.ref).begins_with(prefix):
			for line in entry.lines: if line.account=="upkeep": realised+=int(line.debit_cents)-int(line.credit_cents)
	return {"periods":settled,"events":events,"forecast_cents":roundi(forecast*100.0),"realised_cents":realised,"unmitigated_cents":would_have_cost*100}

## What the linked state says now (read only). Empty text when the link points at nothing.
static func evidence(model, entry: Dictionary) -> String:
	var ref: String=str(entry.link.ref)
	match entry.link.kind:
		"supplier":
			var row: Dictionary=Supplier.observed(model).get(ref,{})
			if row.is_empty(): return "No deliveries from %s yet." % ref
			return "%s: %d orders, %d late, %d units short, %d rejected." % [ref,int(row.orders),int(row.late),int(row.short),int(row.rejected)]
		"hazard":
			var area: Dictionary=Hazards.find_area(model,int(ref)) if ref.is_valid_int() else {}
			if area.is_empty(): return "No hazard area %s." % ref
			return "Hazard area %s: %d%% of uncontrolled exposure remains, %d control(s)." % [ref,Hazards.residual(area),area.controls.size()]
		"maintenance":
			var open: int=0
			for order in model.s.get(Maintenance.KEY,{}).get("orders",[]):
				if order.state!="closed" and str(order.station)==ref: open+=1
			return "Machine %s: %d open work order(s)." % [ref,open]
	return ""

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var book=state[KEY]
	if not book is Dictionary or not book.get("entries") is Array or book.entries.size()>MAX_ENTRIES or not Units.whole(book.get("next"),1,100000): return false
	var ids: Array=[]
	for e in book.entries:
		if not e is Dictionary or not Units.whole(e.get("id"),1,100000) or e.id in ids or not problem_with(e).is_empty() or not Units.whole(e.get("settled",0),0,2147483647): return false
		ids.append(e.id)
	return true
