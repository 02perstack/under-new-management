extends "res://tests/misconception_exposure_tests.gd"
## No lesson is passed by an answer that takes no thought. Everything else is right, and in one case the learner leaves the
## page empty, picks the same option in every row of a choice or score column (one column, or all of them at once), types 0
## in every row of a number column that the criteria judge, or follows a simple rule the task names (`rivals`).
## It reads every file in Training/modules, so a new lesson is covered by being there; one with a plan to make needs a
## passing plan in GOOD. Where one answer everywhere is truly right, the task says why in `same_answer`: {column: text}.
const Modules=preload("res://game/sim/method_modules.gd")

## The plans that take no thought: [{what, cells}], laid over the right answer.
func lazy(m: Dictionary, s: Dictionary) -> Array:
	var out: Array=[]
	var spec: Dictionary=Module.register_spec(m,str(s.id))
	var rows: Array=Reg.rows(spec).map(func(r): return str(r.id))
	if rows.size()<2: return out
	var columns: Array=[]
	for c in Reg.columns(spec):
		var picks: Array=[]
		match str(c.kind):
			"choice": picks=c.choices.map(func(x): return str(x.id))
			"score": picks=range(int(Reg.scale_of(spec,c).min),int(Reg.scale_of(spec,c).max)+1)
			"number":
				if not rows.any(func(r): return spec.get("answer",{}).get("cells",{}).has(Reg.key(r,str(c.id)))): picks=[0.0]
		if not picks.is_empty(): columns.append({"id":str(c.id),"picks":picks})
	var plans: Array=[]
	for c in columns:
		for pick in c.picks: plans.append({c.id:pick})
	if columns.size()>1: # all columns at once: the first option everywhere, the second everywhere, and so on
		for i in columns.map(func(c): return c.picks.size()).max():
			var plan: Dictionary={}
			for c in columns: plan[c.id]=c.picks[mini(i,c.picks.size()-1)]
			plans.append(plan)
	for plan in plans:
		var cells: Dictionary={}
		for r in rows:
			for c in plan: cells[Reg.key(r,c)]=plan[c]
		out.append({"what":plan,"cells":cells})
	return out

func judge(m: Dictionary) -> void:
	var book: Dictionary=Rubric.new_book()
	for s in Walk.scenarios_of(m):
		var good: Dictionary=Module.check_task(m,str(s.id),right(m,s),"en")
		check(good.get("criteria",[]).all(func(c): return c.ok),str(s.id)+": needs a passing plan in GOOD (misconception_exposure_tests.gd)")
		Rubric.record(book,str(s.id),good.metrics,1)
	check(Rubric.evaluate(m,book,"en").status=="passed","the right answers pass the lesson")
	for s in Walk.scenarios_of(m):
		var needed: Dictionary={}
		var tries: Array=[{"what":"nothing filled in","answer":blank(m,s)}]
		if s.task.type=="register":
			for plan in lazy(m,s): tries.append({"what":plan.what,"answer":with_cells(m,s,plan.cells)})
			for rival in s.task.get("rivals",[]): tries.append({"what":rival.label.en,"answer":with_cells(m,s,rival.cells)})
		for one in tries:
			var marked: Dictionary=Module.check_task(m,str(s.id),one.answer,"en")
			var tried: Dictionary=book.duplicate(true)
			Rubric.record(tried,str(s.id),marked.metrics,2)
			var all_ok: bool=marked.items.all(func(i): return i.ok) and marked.get("criteria",[]).all(func(c): return c.ok) and marked.metrics.get("rank_ok",true)
			var e: Dictionary=Rubric.evaluate(m,tried,"en")
			if not all_ok:
				check(e.status!="passed","%s: %s passes the lesson at %d%%. Give the case a consequence, a goal or a row in which the easy answer is wrong" % [s.id,one.what,e.pct])
				continue
			var open: Array=one.what.keys().filter(func(c): return not s.task.get("same_answer",{}).has(c)) if one.what is Dictionary else ["any"]
			check(open.is_empty(),"%s: %s is all right. Change the case, or say in same_answer why one answer is right for column %s" % [s.id,one.what,", ".join(open)])
			if one.what is Dictionary:
				for c in one.what: needed[c]=true
		for c in s.task.get("same_answer",{}): check(needed.has(c),"%s: same_answer gives a reason for %s, but no single answer is right there any more" % [s.id,c])

## What "a case is done" means (Module._not_done), and that a lesson needs it of every case.
func rule() -> void:
	var load_it:=func(id: String) -> Dictionary: return Module.load_file(Module.DIR+id+".json").module
	var height: Dictionary=load_it.call("sa26-work-at-height")
	var said:=func(m: Dictionary, sid: String, cells: Dictionary, lang: String="en") -> String: return Module.check_task(m,sid,with_cells(m,Module.scenario(m,sid),cells),lang).not_done
	check(said.call(height,"s3",{})=="","the right answers make a case done")
	check(Module.check_task(height,"s3",blank(height,Module.scenario(height,"s3")),"en").not_done.begins_with("Less than half"),"an empty page is not done")
	var everywhere: Dictionary={"step.osha":"yes","low.osha":"yes","four.osha":"yes","ten.osha":"yes"}
	check(said.call(height,"s3",everywhere).contains("one answer for every row") and said.call(height,"s3",everywhere,"es").contains("la misma respuesta en todas las filas"),"six of eight right, but the edges are not told apart: not done, in both languages")
	check(said.call(height,"s3",{"low.osha":"yes"})=="","one slip leaves a case done")
	var steps: Dictionary=load_it.call("sa3-job-safety-analysis")
	check(said.call(steps,"s1",{"lift.level":5,"clamp.level":5,"wipe.level":5})!="","where one answer is right in every row, another one everywhere is not done")
	var ranks: Dictionary=load_it.call("sa1-hierarchy-of-controls")
	var same: Dictionary={"crossing.control":"engineer","lifting.control":"engineer","noise.control":"engineer","wet.control":"engineer"}
	check(said.call(ranks,"s4",same)=="A goal of the plan is not met.","a plan that misses a goal is not done")
	var book: Dictionary=Rubric.new_book()
	for s in Walk.scenarios_of(ranks): Rubric.record(book,str(s.id),Module.check_task(ranks,str(s.id),right(ranks,s),"en").metrics,1)
	var old: Dictionary=book.duplicate(true)
	for a in old.attempts: a.metrics.erase("done")
	check(Rubric.evaluate(ranks,old,"en").status=="passed","tries saved before this rule keep their result")
	book.attempts[0].metrics["done"]=false
	var e: Dictionary=Rubric.evaluate(ranks,book,"en")
	check(e.status=="not_passed" and e.pct>=99.0 and e.undone==[str(book.attempts[0].scenario)],"one case that is not done keeps the lesson open, and is named")
	check("done" in Modules.kept_metrics(ranks),"the mark is saved with the try")
	steps=steps.duplicate(true)
	for s in steps.scenarios:
		if s.id=="s1": s.task.same_answer={"colour":{"en":"Because.","es":"Porque sí."}}
	check(Module.module_issue(steps).contains("same_answer"),"a reason for a column that is not there is refused")

func run() -> void:
	var read: int=0
	for file in DirAccess.get_files_at(Module.DIR):
		if not file.ends_with(".json"): continue
		at=file.trim_suffix(".json")+" "
		var loaded: Dictionary=Module.load_file(Module.DIR+file)
		check(loaded.has("module"),"does not load: "+str(loaded.get("error","")))
		if loaded.has("module"): judge(loaded.module)
		read+=1
	at=""
	check(read>=83,"every lesson is read")
	rule()
	for line in failures: print("FAIL "+line)
	print(("PASS: lazy plans %d checks: ACC-5090 ACC-5091" % checks) if failures.is_empty() else "FAIL: lazy plans %d of %d checks failed" % [failures.size(),checks])
	quit(0 if failures.is_empty() else 1)
