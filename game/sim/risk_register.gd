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
	return ""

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
		if not e is Dictionary or not Units.whole(e.get("id"),1,100000) or e.id in ids or not problem_with(e).is_empty(): return false
		ids.append(e.id)
	return true
