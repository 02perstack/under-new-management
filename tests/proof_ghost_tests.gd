extends SceneTree
## Build 11B proof (ACC-112): Ghost variants, side-by-side comparison, adoption and the tempting-upgrade
## case. Test-only. PX-069 disclosure of cost/downtime and PX-073 (no case where a local upgrade changes the outcome: both upgrades gave identical on-time and open counts) and PX-080 are left open.

const Model=preload("res://game/sim/simulation.gd")
const Variants=preload("res://game/sim/ghost_variants.gd")
const PlanCompare=preload("res://game/ui/ghost_plan_compare.gd")
const Review=preload("res://game/ui/ghost_promise_review.gd")

var failures: Array[String]=[]

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
		printerr("FAIL: "+label)

func run() -> void:
	variants_and_replay()
	side_by_side()
	await adoption_review()
	if failures.is_empty():
		print("PASS: three named Ghost variants share horizon and start, export and replay keep names and results, side-by-side shows paired orders and differences, adoption keeps the baseline.")
	quit(1 if not failures.is_empty() else 0)

func base():
	var m=Model.new()
	m.start_business(1)
	for i in 6: m.tick()
	return m

func plans(reference):
	var out=[]
	for entry in [["Wide release",6,"Due date"],["Tight release",2,"Due date"],["Value first",4,"High value"]]:
		var m=reference.copy_model()
		m.s.cap=entry[1]
		m.s.policy=entry[2]
		out.append({"name":entry[0],"model":m})
	return out

func variants_and_replay() -> void:
	var reference=base()
	var named=plans(reference)
	var result=PlanCompare.compare(reference,named,150)
	check(not result.has("error") and result.plans.size()==3,"three named plans compared")
	if result.has("error"): return
	check(result.minutes==150 and result.start==reference.s.minute,"one horizon and start for all plans")
	var names=result.plans.map(func(p): return p.name)
	check(names==["Wide release","Tight release","Value first"],"names retained in order")
	check(result.plans.all(func(p): return p.start_state.minute==result.start),"every plan starts at the same minute (same input schedule)")
	var signatures={}
	for p in result.plans: signatures[JSON.stringify([p.metrics,p.orders])]=true
	check(signatures.size()>=2,"plans produce different results")
	var exported=Variants.normalize(JSON.parse_string(JSON.stringify(result)))
	var replay=PlanCompare.replay(exported)
	check(not replay.has("error"),"export replays")
	if not replay.has("error"):
		check(replay.plans.map(func(p): return p.name)==names,"replay keeps names")
		check(JSON.stringify(replay.plans.map(func(p): return p.metrics))==JSON.stringify(result.plans.map(func(p): return p.metrics)),"replay keeps results")
	var saved=[]
	for p in named:
		var title="b11b %s %d" % [p.name,Time.get_ticks_usec()]
		check(Variants.save_variant(title,p.model,reference).is_empty(),"save "+p.name)
		saved.append(title)
	check(saved.all(func(t): return t in Variants.list_variants()),"all three variants listed by name")
	for t in saved:
		var path=Variants.variant_path(t)
		for s in ["",".backup",".pending"]:
			if FileAccess.file_exists(path+s): DirAccess.remove_absolute(path+s)

func side_by_side() -> void:
	var reference=base()
	var named=plans(reference)
	var result=PlanCompare.compare(reference,named,80)
	check(result.baseline.keys().size()>0 and result.plans[0].metrics.has("cash") and result.plans[0].metrics.has("on_time"),"cost and service metrics for plan and baseline")
	check(result.plans[0].orders.size()>0,"paired order commitments are listed")
	check(result.plans.any(func(p): return not p.changes.is_empty()),"changes between plan and baseline are listed")
	var plan=named[0].model.copy_model()
	var ghost=reference.copy_model()
	for i in 80:
		plan.tick()
		ghost.tick()
	check(plan.s.minute==ghost.s.minute,"identical elapsed time")
	var changes=Review.changed_promises(plan,ghost)
	check(changes.all(func(c): return c.has("plan") and c.has("baseline") and c.id>=0),"decisive promise changes pair plan and baseline orders")

func adoption_review() -> void:
	var reference=base()
	var named=plans(reference)
	var result=PlanCompare.compare(reference,named,40)
	var adopted=PlanCompare.apply_adoption(reference,result.plans[1],result.baseline_state,result.plans)
	check(not adopted.has("error") and adopted.plan.s.cap==2 and adopted.baseline.s.cap==reference.s.cap,"adoption applies the plan and keeps the baseline")
	check(result.plans[1].has("changes") and result.baseline_state.minute==reference.s.minute,"comparison stored with its baseline")
	await process_frame
