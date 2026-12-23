extends "res://tests/test_case.gd"
## Acceptance criterion 6 of the method modules (#569 to #580, #606, #607, #623, #734): every listed misconception is shown by
## each case its `exposed_by` names when a player makes that mistake, and by no model answer and no blank page.
## A mistake that has its own marked answer is found in the module data; WRONG holds the rest.
const Module=preload("res://game/sim/method_module.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Reg=preload("res://game/sim/register_builder.gd")
const Walk=preload("res://tests/module_walk.gd")

## A passing plan for each register that has no single key: {module: {scenario: {column: {row: choice}}}}.
const GOOD={
	"ma1-asset-criticality":{"c1":{"task":{"retort":"service","palletiser":"service","compressor":"service","filler":"none","pump":"none","labeller":"none"}}},
	"ma2-rcm":{"c1":{"task":{"divert":"test","interlock":"test","switch":"restrict","seal":"none","belt":"cbm","board":"none"}}},
	"ma3-fmeca":{"c1":{"task":{"lid":"replace","motor":"replace","oil":"replace","belt":"cbm","lift":"test","timer":"none"}}},
	"ma4-risk-based-inspection":{"c1":{"interval":{"valve":"w26","seal":"w4","pump":"w8","gearbox":"w26","fan":"w26"}}},
	"ma5-tpm-six-losses":{"c1":{"action":{"stops":"care","setup":"project","scrap":"care","press":"none","guard":"planned"}}},
	"ma6-autonomous-maintenance":{"c1":{"owner":{"sight":"op_shift","drain":"op_week","chain":"tech","sensor":"op_shift","motor":"tech","noise":"op_week"}}},
	"ma7-condition-based":{"s4":{"check":{"press":"fortnight","gear":"fortnight","fan":"twice","motor":"monthly","guard":"proof"},"suspect":{"press":"retake","gear":"retake","fan":"retake","motor":"retake","guard":"inspect"}}},
	"ma8-monitoring-technique":{"c1":{"method":{"bearing":"oil","gear":"oil","terminal":"thermo","gland":"ultra","fan":"rtf"}}},
	"ma9-pm-optimisation":{"c1":{"do":{"a":"join","b":"drop","c":"drop","d":"keep","e":"keep","f":"keep","g":"keep","h":"keep"}}},
	"ma10-run-to-failure":{"s2":{"policy":{"lamp":"rtf","pump_a":"rtf","pump_b":"test","standby":"test","printer":"service"}}},
	"ma11-reliability-block-diagrams":{"c1":{"buy":{"pump":"standby","capper":"none","air":"standby","conveyor":"none"}}},
	"ma12-mtbf-mttr":{"c1":{"action":{"filler":"none","labeller":"check","packer":"kit"}}},
	"sa7-energy-isolation":{"s4":{"do":{"who":"own","hold":"locks","check":"try","restart":"auth","fault":"cause"}}},
	"sa8-permit-to-work":{"s4":{"use":{"move":"in","clear":"out","extinguisher":"out","authorise":"in","selfsign":"out","watch":"in","passby":"out","decantlater":"in","decantbefore":"out","decantbeside":"out","handover":"in","rollover":"out","close":"in","closeearly":"out"}}},
	"sa24-machine-guarding":{"s4":{"do":{"feed":"method","guard":"interlock","restart":"auth","reports":"reopen","order":"date"}}},
	"wa11-mobile-plant-and-people":{"a1":{"action":{"meet":"reroute","stack":"rebook","cut":"fence","sight":"trail"}}},
}
## The mistake itself, as {cell: value} on the passing plan or a decision option.
const WRONG={
	"ma1-asset-criticality":{"failure_rate_is_criticality":{"s3":{"printer.output":5}},"safety_averaged_away":{"s3":{"hoist.safety":2}},"invented_precision":{"s2":{"weld.repair":1}},
		"money_buys_safety":{"c1":{"palletiser.task":"none","filler.task":"service"}}},
	"ma2-rcm":{"pm_always":{"s1":{"lamp.task":"replace"},"s2":{"lamp.task":"replace"}},"budget_beats_safety":{"c1":{"interlock.task":"none"}}},
	"ma3-fmeca":{"invented_precision":{"s2":{"contam.occ":10}}},
	"ma4-risk-based-inspection":{"save_hours_on_protection":{"c1":{"valve.interval":"w52"}}},
	"ma5-tpm-six-losses":{"pillars_as_buffs":{"s3":"all_equal"},"safety_is_a_trade":{"c1":{"guard.action":"none"}}},
	"ma7-condition-based":{"interval_longer_than_warning":{"s4":{"fan.check":"weekly"}},"monitoring_replaces_safety_test":{"s4":{"guard.check":"online"}},"silence_the_data":{"s4":{"motor.suspect":"raise"}}},
	"sa7-energy-isolation":{"need_is_authority":{"s3":"cut"}},
	"sa8-permit-to-work":{"quick_is_safe":{"s1":"quick"}},
	"sa24-machine-guarding":{"word_restart":{"s3":"word"}},
	"wa11-mobile-plant-and-people":{"warning_separates":{"s4":"marshal"}},
}
## Drawings that are right, for the scenarios where the player draws links.
const DRAWN={"ma11-reliability-block-diagrams":{"s1":[["in","conveyor"],["conveyor","pump1"],["conveyor","pump2"],["pump1","capper"],["pump2","capper"],["capper","air"],["air","out"]]}}

## A right answer to one scenario, then `slip` laid over it.
func answer(m: Dictionary, s: Dictionary, slip=null) -> Dictionary:
	match str(s.task.type):
		"decision":
			var best: Dictionary=s.task.options[0]
			for o in s.task.options: if int(o.level)>int(best.level): best=o
			return {"choice":slip if slip is String else str(best.id)}
		"diagram": return {"links":DRAWN[m.id][s.id]}
		"register":
			var spec: Dictionary=Module.register_spec(m,s.id)
			var state: Dictionary=Reg.new_state(spec)
			for k in spec.get("answer",{}).get("cells",{}):
				var item=spec.answer.cells[k].accept[0]
				var value=item.min if item is Dictionary else item
				state.cells[k]=int(value) if value is float and value==int(value) else value
			var plan: Dictionary=GOOD.get(m.id,{}).get(s.id,{})
			for column in plan: for row in plan[column]: state.cells[row+"."+column]=plan[column][row]
			for r in Reg.rows(spec): for c in Reg.columns(spec): if c.kind=="text": state.cells[str(r.id)+"."+str(c.id)]="It does its job; a person can check this reason."
			if slip is Dictionary: state.cells.merge(slip,true)
			state.order=Reg.sorted_order(spec,state)
			return {"state":state}
	var values: Dictionary=Walk.right(s)
	if slip is Dictionary: values.merge(slip,true)
	return {"values":values}

func blank(m: Dictionary, s: Dictionary) -> Dictionary:
	return {"state":Reg.new_state(Module.register_spec(m,s.id))} if s.task.type=="register" else {"values":{},"links":[],"choice":""}

## The marked answers in the data that carry this misconception, as slips.
func marked(m: Dictionary, s: Dictionary, id: String) -> Array:
	var out: Array=[]
	if s.task.type=="calculation":
		for item in s.task.items: for e in item.get("errors",[]): if str(e.get("misconception",""))==id: out.append({str(item.id):float(e.near)})
	elif s.task.type=="register":
		var cells: Dictionary=Module.register_spec(m,s.id).get("answer",{}).get("cells",{})
		for k in cells: for given in cells[k].get("errors",{}): if str(cells[k].errors[given].get("misconception",""))==id: out.append({k:int(given) if str(given).is_valid_int() else given})
	return out

func named(m: Dictionary, s: Dictionary, response: Dictionary) -> Array:
	var book: Dictionary=Rubric.new_book()
	Rubric.record(book,str(s.id),Module.check_task(m,str(s.id),response,"en").metrics,1)
	return Rubric.misconceptions(m,book,"en").map(func(x): return str(x.id))

func run() -> void:
	for id in GOOD:
		var loaded: Dictionary=Module.load_file(Module.DIR+id+".json")
		check(loaded.has("module"),id+" loads: "+str(loaded.get("error","")))
		if not loaded.has("module"): continue
		var m: Dictionary=loaded.module
		for s in Walk.scenarios_of(m):
			var right: Dictionary=Module.check_task(m,str(s.id),answer(m,s),"en")
			check(right.get("criteria",[]).all(func(c): return c.ok) and right.items.all(func(i): return i.ok),"%s %s: the model answer used here is right" % [id,s.id])
			check(named(m,s,answer(m,s)).is_empty(),"%s %s: right work shows no misconception: %s" % [id,s.id,str(named(m,s,answer(m,s)))])
			check(named(m,s,blank(m,s)).is_empty(),"%s %s: a blank page shows no misconception: %s" % [id,s.id,str(named(m,s,blank(m,s)))])
		for mc in m.misconceptions:
			for sid in mc.exposed_by:
				var s: Dictionary=Module.scenario(m,sid)
				var slips: Array=marked(m,s,mc.id)
				var stated=WRONG.get(id,{}).get(mc.id,{}).get(sid,null)
				if stated!=null: slips.append(stated)
				check(not slips.is_empty(),"%s: '%s' says %s exposes it, but no answer there does" % [id,mc.id,sid])
				for slip in slips: check(mc.id in named(m,s,answer(m,s,slip)),"%s %s: %s is named '%s'" % [id,sid,str(slip),mc.id])
	if failures.is_empty():
		print("PASS: misconception links %d checks: ACC-4540" % checks)
		quit(0)
	else:
		for failure in failures: printerr(failure)
		print("FAIL: %d misconception link checks failed." % failures.size())
		quit(1)
