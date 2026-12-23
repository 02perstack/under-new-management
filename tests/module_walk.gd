extends RefCounted
## Shared walk-through for method-module suites (not a suite itself): loads a module, plays every calculation task with the
## right answers, with each listed slip, and with wrong answers, and checks the rubric, misconceptions and instructor export.
const Module=preload("res://game/sim/method_module.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Conversation=preload("res://game/sim/conversation.gd")

static func scenarios_of(m: Dictionary) -> Array:
	var all: Array=m.scenarios.duplicate()
	all.append(m.follow_up_case)
	return all

## Right answers for one calculation scenario, as the module's own expected values.
static func right(s: Dictionary) -> Dictionary:
	var values: Dictionary={}
	for item in s.task.items: values[item.id]=float(Module.expected_value(item))
	return values

## Every talk a learner can have: the picks of each path, from the first line to the end.
static func talks(task: Dictionary, said: Array=[]) -> Array:
	var played: Dictionary=Conversation.play(task,said)
	if played.done: return [said]
	var out: Array=[]
	for option in played.options: out.append_array(talks(task,said+[str(option.id)]))
	return out

## The label a module has earned: "Research-based" only with three recorded university or institute sources.
static func label_of(m: Dictionary) -> String:
	return "Research-based, not reviewed by a qualified person" if Module.sourced(m) else "Draft, not reviewed by a qualified person; sources not yet recorded"

static func walk(t, file: String, tier_scenarios: int, slips_in_calculations: bool=true) -> Dictionary:
	var loaded: Dictionary=Module.load_file(Module.DIR+file)
	t.check(loaded.has("module"),file+" loads and passes the module checker: "+str(loaded.get("error","")))
	if not loaded.has("module"): return {}
	var m: Dictionary=loaded.module
	t.check(m.kind=="method_module" and m.scenarios.size()==tier_scenarios,file+" has "+str(tier_scenarios)+" scenarios plus a follow-up case")
	t.check(Module.review_label(m,"en")==label_of(m) and not Module.is_reviewed(m),file+" is labelled not reviewed")
	t.check(Module.spanish_gaps(m).is_empty(),file+" has every text in Spanish: "+str(Module.spanish_gaps(m)))
	t.check(m.sources.all(func(x): return x.status=="to be confirmed" or (str(x.get("url","")).begins_with("https://") and x.has("type") and x.has("jurisdiction") and x.has("checked"))),file+" confirms a source only with its link, type, jurisdiction and checked date")
	var book: Dictionary=Rubric.new_book()
	var wrong_book: Dictionary=Rubric.new_book()
	var seen: Dictionary={}
	for s in scenarios_of(m):
		if s.task.type!="calculation": continue
		var good: Dictionary=right(s)
		var r: Dictionary=Module.check_task(m,s.id,{"values":good},"en")
		t.check(r.metrics.complete and r.metrics.items_pct==100.0,"%s %s: the expected values are accepted" % [file,s.id])
		Rubric.record(book,s.id,r.metrics,10)
		var bad: Dictionary={}
		for k in good: bad[k]=good[k]*3.0+7.0
		Rubric.record(wrong_book,s.id,Module.check_task(m,s.id,{"values":bad},"en").metrics,10)
		for item in s.task.items:
			for e in item.get("errors",[]):
				var slip: Dictionary=good.duplicate()
				slip[item.id]=float(e.near)
				var rs: Dictionary=Module.check_task(m,s.id,{"values":slip},"en")
				var names: String=str(e.get("misconception","")) # a near miss may explain itself without being a listed misconception
				t.check((names=="" or rs.metrics.get("misconception."+names,false)==true) and rs.metrics["ok."+item.id]==false,"%s %s: the slip '%s' is named" % [file,s.id,names])
				t.check(Module.check_task(m,s.id,{"values":slip},"es").items.any(func(i): return i.explain!="" and not i.explain.begins_with(str(item.why.en).substr(0,12))),"%s %s: the slip explanation is shown in Spanish" % [file,s.id])
				seen[names]=s.id
	for mc in m.misconceptions:
		if not slips_in_calculations: break
		if mc.exposed_by.all(func(x): return Module.scenario(m,x).task.type!="calculation"): continue # a register or decision slip, checked by the module's own suite
		t.check(seen.has(mc.id) and seen[mc.id] in mc.exposed_by,"%s: misconception '%s' is exposed by a scenario that detects it" % [file,mc.id])
	return {"module":m,"book":book,"wrong":wrong_book}

static func grade(t, file: String, played: Dictionary) -> void:
	var m: Dictionary=played.module
	var ok: Dictionary=Rubric.evaluate(m,played.book,"en")
	t.check(ok.status=="passed" and is_equal_approx(ok.pct,100.0),file+": all-right play passes at 100%")
	var bad: Dictionary=Rubric.evaluate(m,played.wrong,"en")
	t.check(bad.status=="not_passed",file+": all-wrong play does not pass")
	var md: String=Module.export_markdown(m,"en")
	t.check(md.contains("**%s**" % label_of(m)) and md.contains("## Rubric") and md.contains("## Misconceptions"),file+": instructor export carries the review label, rubric and misconceptions")
