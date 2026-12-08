extends "res://tests/test_case.gd"
## ACC-305 Value stream map: hand-computed 17 processing + 21 queue + 4 handling = 42 fixture (issue #237), Little's law and the screen.
const Flow=preload("res://game/sim/flow_metrics.gd")
const Vsm=preload("res://game/sim/value_stream.gd")
const Model=preload("res://game/sim/simulation.gd")
const Surface=preload("res://game/ui/inventory_surface.gd")
const L=preload("res://game/ui/localization.gd")

class Production extends RefCounted:
	func has_definition() -> bool: return false
class Host extends RefCounted:
	var model
	var production_surface=Production.new()

func near(a: float, b: float) -> bool: return absf(a-b)<1e-9

func run() -> void:
	var done={"id":"A","started":0,"finished":42,"intervals":[{"kind":"processing","from":0,"to":5},{"kind":"queue","from":5,"to":15},
		{"kind":"handling","from":15,"to":19},{"kind":"processing","from":19,"to":31},{"kind":"queue","from":31,"to":42}]}
	var flow: Dictionary=Flow.timed_flow([done],50)
	var cur: Dictionary=Vsm.current_state(flow,50)
	check(cur.processing==17 and cur.queue==21 and cur.handling==4 and cur.other==0 and cur.elapsed==42 and cur.reconciled,"17+21+4=42: "+str(cur))
	check(near(cur.process_ratio,17.0/42.0) and near(cur.mean_lead,42.0),"Processing share 17/42 = 40.48%.")
	check(near(cur.average_wip,0.84),"Little's law: (1/50) x 42 = 0.84.")
	var fut: Dictionary=Vsm.future_state(cur,10)
	check(fut.elapsed==32 and near(fut.process_ratio,17.0/32.0) and near(fut.reduction,10.0/42.0),"Removing 10 queue min: 32 elapsed, 53.125%, 23.81% shorter.")
	check(Vsm.future_state(cur,22).has("error") and Vsm.future_state(cur,-1).has("error"),"Cannot remove queue that was not observed.")
	# An open batch stays in the map: P10 + Q20 = 30 elapsed at minute 50. Totals 72 = 27 + 41 + 4; WIP 72/50 = 1.44 = (2/50) x 36.
	var open={"id":"B","started":20,"finished":-1,"intervals":[{"kind":"processing","from":20,"to":30},{"kind":"queue","from":30,"to":-1}]}
	var two: Dictionary=Vsm.current_state(Flow.timed_flow([done,open],50),50)
	check(two.open==1 and two.elapsed==72 and two.processing==27 and two.queue==41 and near(two.average_wip,1.44) and near(two.mean_lead,36.0),"Open batch counted: "+str(two))
	var overlap={"id":"C","started":0,"finished":10,"intervals":[{"kind":"processing","from":0,"to":6},{"kind":"queue","from":4,"to":10}]}
	check(Vsm.current_state(Flow.timed_flow([overlap],50)).has("error"),"Overlapping spans are rejected, not summed.")
	check(Vsm.current_state(Flow.timed_flow([],50)).has("error"),"Nothing started: nothing to map.")
	L.install()
	L.select_locale("en")
	var host=Host.new()
	host.model=Model.new()
	var surface=Surface.new(host)
	for tick in 80:
		host.model.tick()
		surface.after_tick()
	var text: String=surface.vsm_text()
	var live: Dictionary=Vsm.current_state(surface.flow_report())
	check(text.contains("VALUE STREAM MAP") and (live.has("error") or (live.reconciled and text.contains("elapsed %d = processing %d" % [live.elapsed,live.processing]))),"Screen reconciles to flow_metrics: "+text)
	if failures.is_empty(): print("PASS: value stream map fixtures, Little's law, open work and screen (%d checks)." % checks)
	else: for f in failures: printerr(f)
	quit(1 if not failures.is_empty() else 0)
