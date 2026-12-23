extends "res://tests/test_case.gd"
## Every misconception a module lists is really exposed by each case it names: one wrong answer in that case brings it up,
## while a blank answer and the right answer do not. Covers the supply, finance, service-level and human performance modules.
const Module=preload("res://game/sim/method_module.gd")
const Reg=preload("res://game/sim/register_builder.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const IDS=["su1-reorder-eoq","su2-abc-xyz","su3-demand-forecasting","su4-forecast-accuracy","fi4-break-even","fi5-capital-budgeting","cm5-service-level",
	"hop27-human-performance","hp27-safety-ii-resilience","hp3-precursor-severity","hp4-critical-control-verification","hp5-demand-driven-buffers","hp27-problem-analysis",
	"crm1-crew-resource-management","hp8-bad-news-up","hp9-operator-early-fault-finding","sa4-human-performance-learning","hp11-safety-quality-cost-tradeoff","hp12-target-gaming"]

## The right answers. A plan row with no single right answer is left blank.
func right(m: Dictionary, s: Dictionary) -> Dictionary:
	match str(s.task.type):
		"decision":
			var best: Dictionary=s.task.options[0]
			for o in s.task.options:
				if int(o.level)>int(best.level): best=o
			return {"choice":best.id}
		"calculation":
			var values: Dictionary={}
			for item in s.task.items: values[item.id]=Module.expected_value(item)
			return {"values":values}
	var cells: Dictionary={}
	var answers: Dictionary=Module.register_spec(m,str(s.id)).get("answer",{}).get("cells",{})
	for k in answers:
		var a=answers[k].accept[0]
		cells[k]=(float(a.min)+float(a.max))/2.0 if a is Dictionary else a
	return {"state":{"cells":cells,"order":[]}}

## Every answer that differs from the right one in one place, by a slip the module knows or another option in the list.
func one_slip(m: Dictionary, s: Dictionary) -> Array:
	var out: Array=[]
	var good: Dictionary=right(m,s)
	match str(s.task.type):
		"decision":
			for o in s.task.options:
				if o.id!=good.choice: out.append({"choice":o.id})
			return out
		"calculation":
			for item in s.task.items:
				for e in item.get("errors",[]):
					var slip: Dictionary=good.duplicate(true)
					slip.values[item.id]=float(e.near)
					out.append(slip)
			return out
	var spec: Dictionary=Module.register_spec(m,str(s.id))
	for r in Reg.rows(spec):
		for c in Reg.columns(spec):
			var picks: Array=[]
			if str(c.kind)=="choice": picks=c.choices.map(func(x): return x.id)
			elif str(c.kind)=="score": picks=range(int(Reg.scale_of(spec,c).min),int(Reg.scale_of(spec,c).max)+1)
			var k: String=Reg.key(str(r.id),str(c.id))
			for pick in picks:
				var rule: Dictionary=spec.get("answer",{}).get("cells",{}).get(k,{})
				if rule.get("accept",[]).any(func(a): return Reg.accepts(a,pick)): continue
				var slip: Dictionary=good.duplicate(true)
				slip.state.cells[k]=pick
				out.append(slip)
	return out

## The right answers with one cell changed to another accepted option.
func other_right(m: Dictionary, s: Dictionary) -> Array:
	var out: Array=[]
	if str(s.task.type)!="register": return out
	var answers: Dictionary=Module.register_spec(m,str(s.id)).get("answer",{}).get("cells",{})
	for k in answers:
		for a in answers[k].accept.slice(1):
			var other: Dictionary=right(m,s)
			other.state.cells[k]=(float(a.min)+float(a.max))/2.0 if a is Dictionary else a
			out.append(other)
	return out

func named(m: Dictionary, sid: String, response: Dictionary) -> Array:
	var book: Dictionary=Rubric.new_book()
	Rubric.record(book,sid,Module.check_task(m,sid,response,"en").metrics,1)
	return Rubric.misconceptions(m,book,"en").map(func(x): return x.id)

func run() -> void:
	for id in IDS:
		var loaded: Dictionary=Module.load_file(Module.DIR+id+".json")
		check(loaded.has("module"),id+" loads: "+str(loaded.get("error","")))
		if not loaded.has("module"): continue
		var m: Dictionary=loaded.module
		var blank: Dictionary={"choice":"","values":{},"state":{"cells":{},"order":[]}}
		for s in m.scenarios+[m.follow_up_case]:
			var sid: String=str(s.id)
			check(named(m,sid,blank).is_empty(),"%s %s: a blank answer names no misconception %s" % [id,sid,named(m,sid,blank)])
			check(named(m,sid,right(m,s)).is_empty(),"%s %s: the right answer names no misconception %s" % [id,sid,named(m,sid,right(m,s))])
			for other in other_right(m,s):
				check(named(m,sid,other).is_empty(),"%s %s: another accepted answer names no misconception %s" % [id,sid,named(m,sid,other)])
			var found: Dictionary={}
			for slip in one_slip(m,s):
				for x in named(m,sid,slip): found[x]=true
			for x in m.misconceptions:
				check(found.has(x.id)==(sid in x.exposed_by),"%s %s: one wrong answer brings up '%s' exactly where exposed_by says (found %s)" % [id,sid,x.id,found.has(x.id)])
	# The marks a detector reads: what was picked is recorded, and a blank records nothing.
	var hp4: Dictionary=Module.load_file(Module.DIR+"hp4-critical-control-verification.json").module
	var picked: Dictionary=Module.check_task(hp4,"s1",{"state":{"cells":{"c3.hold":"no"},"order":[]}},"en").metrics
	check(picked["pick.c3.hold"]=="no" and not picked.has("pick.c1.hold") and Module.check_task(hp4,"f1",{"state":{"cells":{},"order":[]}},"en").metrics.keys().all(func(k): return not k.begins_with("pick.")),"a register records what was picked and leaves blanks out")
	var hp11: Dictionary=Module.load_file(Module.DIR+"hp11-safety-quality-cost-tradeoff.json").module
	check(Module.check_task(hp11,"s2",{"choice":"run_all_today"},"en").metrics.choice=="run_all_today" and not Module.check_task(hp11,"s2",{"choice":""},"en").metrics.has("choice"),"a decision records the option chosen")
	if failures.is_empty():
		print("PASS: misconception exposure %d checks: ACC-4580" % checks)
		quit(0)
	else:
		for f in failures: printerr("FAIL: "+f)
		print("FAIL: misconception exposure %d of %d checks failed" % [failures.size(),checks])
		quit(1)
