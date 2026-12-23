extends "res://tests/test_case.gd"
## Rubric engine (ACC-1702): levels per outcome from recorded evidence, the same score for the same evidence in any order,
## an unfamiliar follow-up case, pending instead of a made-up total, misconceptions named with their explanations, no luck.
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Module=preload("res://game/sim/method_module.gd")

var module: Dictionary

func attempt(book: Dictionary, scenario: String, response: Dictionary) -> void:
	var result: Dictionary=Module.check_task(module,scenario,response,"en")
	check(Rubric.record(book,scenario,result.metrics,10)=="","attempt recorded: "+scenario)

func run() -> void:
	var loaded: Dictionary=Module.load_file("res://Training/modules/framework-example.json")
	check(loaded.has("module"),"the framework example loads: "+str(loaded.get("error","")))
	module=loaded.module
	var book: Dictionary=Rubric.new_book()
	var none: Dictionary=Rubric.evaluate(module,book)
	check(none.status=="pending" and none.pct==null and none.missing==["s1","s2","s3"] and none.outcomes.all(func(o): return o.level==0),"nothing attempted: pending, no total, never a zero score")

	# Scenario 1: the classic slip (average of failed lives only = 300) is named; the retry replaces it for the score only.
	attempt(book,"s1",{"values":{"mtbf":300.0}})
	check(Rubric.latest(book).s1.metrics["ok.mtbf"]==false and Rubric.latest(book).s1.metrics["misconception.average_failed_only"]==true,"a wrong answer matching the misconception records it as evidence")
	attempt(book,"s1",{"values":{"mtbf":900.0}})
	check(Rubric.attempts_of(book,"s1")==2 and Rubric.latest(book).s1.metrics["ok.mtbf"]==true,"both attempts stay in the book; the latest counts")
	var seen: Array=Rubric.misconceptions(module,book,"en")
	check(seen.size()==1 and seen[0].id=="average_failed_only" and seen[0].scenario=="s1" and seen[0].attempt==1 and seen[0].explain.begins_with("Units still running"),"a corrected slip is still named, once, with its explanation")
	check(Rubric.misconceptions(module,book,"es")[0].explain.begins_with("Las unidades aún en marcha"),"the explanation is available in Spanish")
	var partial: Dictionary=Rubric.evaluate(module,book)
	check(partial.status=="pending" and partial.pct==null and partial.missing==["s2","s3"] and partial.outcomes[0].level==1 and partial.outcomes[0].waiting_for==["s2"],"partly assessed: a level shows, the total stays pending and says what it waits for")
	check(partial.outcomes[0].evidence.any(func(e): return e.metric=="s1:ok.mtbf" and e.value==true),"the level lists the evidence that earned it")

	attempt(book,"s2",{"values":{"availability":0.991}})
	var s: Dictionary=Module.register_spec(module,"s3")
	var state: Dictionary={"cells":{"crane.sev":5,"crane.lik":2,"press.sev":3,"press.lik":3,"label.sev":1,"label.lik":1},"order":["crane","press","label"]}
	attempt(book,"s3",{"state":state})
	var done: Dictionary=Rubric.evaluate(module,book)
	check(done.pct==100.0 and done.outcomes[0].level==2 and done.outcomes[1].level==2 and done.status=="pending","every scenario done: 100%, but the required unfamiliar case is still to do (pending)")

	# Unfamiliar follow-up: failing it blocks a pass; the next attempt can pass. Luck never enters.
	attempt(book,"f1",{"values":{"mtbf":300.0}})
	var failed: Dictionary=Rubric.evaluate(module,book)
	check(failed.status=="not_passed" and failed.outcomes[0].transfer==false and failed.outcomes[1].transfer==null,"a failed unfamiliar case: not passed, the tested outcome shows transfer false")
	check(Rubric.misconceptions(module,book,"en").any(func(m): return m.scenario=="f1"),"the follow-up slip is named too")
	var elsewhere: Dictionary=module.duplicate(true)
	for x in elsewhere.misconceptions: x.exposed_by=["s1"]
	check(Rubric.misconceptions(elsewhere,book,"en").all(func(x): return x.scenario=="s1") and Rubric.misconceptions(elsewhere,book,"en").size()==1,"a slip is named only in the scenarios built to expose it")
	attempt(book,"f1",{"values":{"mtbf":533.33}})
	var passed: Dictionary=Rubric.evaluate(module,book)
	check(passed.status=="passed" and passed.outcomes[0].transfer==true and passed.follow_up.attempted,"the unfamiliar case passed: module passed")
	check(JSON.stringify(Rubric.evaluate(module,book))==JSON.stringify(passed),"the same evidence gives the same result every time")

	# Order independence: the same latest attempts recorded in another order give the same levels.
	var other: Dictionary=Rubric.new_book()
	for sid in ["f1","s3","s2","s1"]: Rubric.record(other,sid,Rubric.latest(book)[sid].metrics,99)
	var a: Dictionary=Rubric.evaluate(module,other)
	check(a.status==passed.status and a.pct==passed.pct and a.outcomes.map(func(o): return o.level)==passed.outcomes.map(func(o): return o.level),"scenario order and time do not change the score")

	# First against latest, and what to practise (ACC-4100, ACC-4101). Reading never changes the book.
	var back: Dictionary=Rubric.new_book()
	var kept: String=JSON.stringify(book)
	check(Rubric.first(book).attempts.map(func(x): return str(x.scenario))==["s1","s2","s3","f1"] and Rubric.started(module,book)["calc"].level==0 and Rubric.evaluate(module,book).outcomes[0].level==2,"ACC-4100: the first attempts score the start, the latest score today")
	check(not Rubric.started(module,book).has("rank"),"ACC-4100: an outcome tried once has no earlier attempt to compare")
	check(Rubric.weakest(module,book).is_empty() and Rubric.weakest(module,back).is_empty(),"ACC-4101: nothing tried falls short, or nothing tried: no weakest outcome")
	check(JSON.stringify(book)==kept,"ACC-4100: comparing leaves the attempts as they were")
	Rubric.record(back,"s1",{"ok.mtbf":true})
	check(Rubric.weakest(module,back).is_empty(),"ACC-4101: work not yet attempted is not a weakness")
	Rubric.record(back,"s2",{"ok.availability":false})
	check(Rubric.weakest(module,back)=={"id":"calc","scenario":"s2"},"ACC-4101: the scenario that holds the outcome back is the one to practise")
	Rubric.record(back,"s3",{"rank_consistent":false,"rank_ok":false,"complete":true})
	check(Rubric.weakest(module,back)=={"id":"rank","scenario":"s3"},"ACC-4101: the lowest outcome comes first")
	Rubric.record(back,"s1",{"ok.mtbf":false})
	check(Rubric.started(module,back)["calc"].level==1 and Rubric.evaluate(module,back).outcomes[0].level==0,"ACC-4100: a weaker latest attempt shows as weaker")
	var strange: Dictionary=Rubric.new_book()
	for sid in ["s1","s2","s3"]: Rubric.record(strange,sid,Rubric.latest(book)[sid].metrics)
	Rubric.record(strange,"f1",{"ok.mtbf":false})
	check(Rubric.weakest(module,strange)=={"id":"calc","scenario":"f1"},"ACC-4101: a failed unfamiliar case is what is left to practise")

	# A level floor: weak on one outcome blocks a pass even with a high total.
	var weak: Dictionary=module.duplicate(true)
	weak.rubric.pass.min_pct=10
	var floor_book: Dictionary=Rubric.new_book()
	for sid in ["s1","s2","f1"]: Rubric.record(floor_book,sid,Rubric.latest(book)[sid].metrics)
	Rubric.record(floor_book,"s3",{"cells_pct":0.0,"complete":false,"rank_consistent":false,"rank_ok":false})
	var floor_result: Dictionary=Rubric.evaluate(weak,floor_book)
	check(floor_result.outcomes[1].level==0 and floor_result.pct>10.0 and floor_result.status=="not_passed","a zero on one outcome fails the module despite a total above the pass mark")

	# Evidence handling.
	var odd: Dictionary=Rubric.new_book()
	check(Rubric.record(odd,"s1",{"x":NAN})!="" and Rubric.record(odd,"s1",{"x":[1]})!="" and Rubric.record(odd,"",{})!="" and odd.attempts.is_empty(),"NaN, lists and unnamed scenarios are refused")
	for i in Rubric.MAX_ATTEMPTS: Rubric.record(odd,"s1",{"x":i})
	check(odd.attempts.size()==Rubric.MAX_ATTEMPTS and Rubric.record(odd,"s1",{"x":1})!="","the attempt book is bounded")
	check(Rubric.leaf_holds({"gte":5},5) and not Rubric.leaf_holds({"gt":5},5) and Rubric.leaf_holds({"in":["a","b"]},"b") and Rubric.leaf_holds({"neq":true},false) and not Rubric.leaf_holds({"eq":1},null) and not Rubric.leaf_holds({"eq":true},1),"condition operators; missing evidence is false")

	# Data checking.
	check(Rubric.rubric_issue(module)=="","the example rubric is valid: "+Rubric.rubric_issue(module))
	var bad: Dictionary=module.duplicate(true)
	bad.rubric.outcomes[0].levels[1].level=2
	check(Rubric.rubric_issue(bad).contains("in order"),"levels must run 0, 1, 2")
	bad=module.duplicate(true)
	bad.rubric.outcomes[0].levels[1].when.all[0].metric="s9:ok.mtbf"
	check(Rubric.rubric_issue(bad).contains("scenario that does not exist"),"a condition naming a missing scenario is refused")
	bad=module.duplicate(true)
	bad.rubric.outcomes.remove_at(1)
	check(Rubric.rubric_issue(bad).contains("no rubric levels"),"every learning outcome needs levels")
	bad=module.duplicate(true)
	bad.misconceptions[0].exposed_by=[]
	check(Rubric.rubric_issue(bad).contains("built to expose"),"a misconception must name the scenarios that expose it")
	bad=module.duplicate(true)
	bad.rubric.follow_up.scenario="s1"
	check(Rubric.rubric_issue(bad).contains("follow_up_case"),"the rubric's follow-up must be the follow-up case")

	# No luck: nothing scored may call a random generator.
	for path in ["res://game/sim/rubric_engine.gd","res://game/sim/method_module.gd","res://game/sim/stats.gd","res://game/sim/register_builder.gd"]:
		var source: String=FileAccess.get_file_as_string(path)
		check(not (source.contains("randi") or source.contains("randf") or source.contains("RandomNumberGenerator") or source.contains("shuffle") or source.contains("pick_random")),"no random calls in "+path)
	if failures.is_empty():
		print("PASS: rubric engine %d checks: ACC-1702 ACC-4100 ACC-4101" % checks)
		quit(0)
	else:
		print("FAIL: rubric engine %d of %d checks failed" % [failures.size(),checks])
		quit(1)
