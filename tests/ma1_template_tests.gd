extends "res://tests/test_case.gd"
## ACC-3400..3402: the MA1 template. Published worked examples reproduced, a Create task scored against stated criteria,
## and an instructor pack the player can open. Sources were read on 2026-12-17; see the module's `sources`.
const Module=preload("res://game/sim/method_module.gd")
const Modules=preload("res://game/sim/method_modules.gd")
const Reg=preload("res://game/sim/register_builder.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Stats=preload("res://game/sim/stats.gd")
const Cons=preload("res://game/sim/module_consequence.gd")
const Model=preload("res://game/sim/simulation.gd")
const Player=preload("res://game/ui/module_player.gd")
const L=preload("res://game/ui/localization.gd")
const ID="ma1-asset-criticality"

func state_of(m: Dictionary, sid: String, cells: Dictionary) -> Dictionary:
	var state: Dictionary=Reg.new_state(Module.register_spec(m,sid))
	state.cells=cells
	return state

## The accepted classifications plus the plan given as {row: task}, each with a written reason.
func plan(m: Dictionary, sid: String, tasks: Dictionary, reason: String="Its failure can kill, or it earns its hours.") -> Dictionary:
	var spec: Dictionary=Module.register_spec(m,sid)
	var cells: Dictionary={}
	for k in spec.answer.cells: cells[k]=str(spec.answer.cells[k].accept[0])
	for row in tasks:
		cells[row+".task"]=tasks[row]
		if reason!="": cells[row+".reason"]=reason
	return state_of(m,sid,cells)

func text_of(node: Node) -> String:
	return " ".join(node.find_children("*","Label",true,false).map(func(l): return l.text))

func run() -> void:
	L.install()
	L.select_locale("en")

	# --- Published worked example 1: Lopes, Figueiredo and Sá (2020), Tables 7 and 9 and the Table 10 text.
	var table7: Array=[[1,5,7,1,8],[0.2,1,3,0.2,4],[1.0/7,1.0/3,1,1.0/7,2],[1,5,7,1,8],[0.125,0.25,0.5,0.125,1]]
	var a: Dictionary=Stats.ahp(table7)
	for i in 5: check(absf(a.weights[i]-[0.398,0.111,0.055,0.398,0.037][i])<0.0006,"Lopes Table 7: weight %d is %f" % [i+1,a.weights[i]])
	check(absf(a.lambda_max-5.12)<0.005 and absf(a.ci-0.03)<0.001 and absf(a.cr-0.027)<0.001,"Lopes: lambda max 5.12, CI 0.03, CR 0.027: %s" % str(a))
	var ranges: Dictionary=Stats.ahp([[1,3,5,7,9],[1.0/3,1,3,5,7],[0.2,1.0/3,1,3,5],[1.0/7,0.2,1.0/3,1,3],[1.0/9,1.0/7,0.2,1.0/3,1]])
	for i in 5: check(absf(ranges.weights[i]/ranges.weights[0]-[1.0,0.517,0.254,0.125,0.065][i])<0.0015,"Lopes Table 9: idealized priority of range %d" % (5-i))
	var lowest: float=0.0
	for w in a.weights: lowest+=w*ranges.weights[4]/ranges.weights[0]
	check(absf(lowest-0.065)<0.001,"Lopes: a machine in the lowest range on every criterion scores 0.065: %f" % lowest)
	check(Stats.ahp([[1,2],[2]]).has("error") and Stats.ahp([[1,0],[1,1]]).has("error"),"a ragged or zero matrix is refused")

	# --- Published worked example 2: Vatn (2024), Example 4.1: downtime 36,000 NOK, total cost of a failure 66,000 NOK.
	var motor: Dictionary={"repair_hours":12,"loss_per_hour":0.5*6000,"repair_cost":30000}
	check(is_equal_approx(Cons.cost_of_failure(motor),66000.0),"Vatn 4.1: 30,000 + 12 h x 3,000 = 66,000 NOK")

	var m: Dictionary=Module.load_file(Module.DIR+ID+".json").get("module",{})
	check(not m.is_empty(),"MA1 loads")
	if m.is_empty(): return finish()
	check(Module.review_label(m,"en")=="Research-based, not reviewed by a qualified person" and Module.review_label(m,"es")=="Basado en investigación, no revisado por una persona cualificada" and not Module.is_reviewed(m),"three university sources: the tier 2 label, never reviewed")
	var bloom: Array=m.outcomes.map(func(o): return o.bloom)
	for level in ["apply","analyse","evaluate","create"]: check(level in bloom,"an outcome at "+level)
	var w: Dictionary=Module.scenario(m,"w1").task
	var values: Dictionary={}
	for item in w.items: values[str(item.id)]=Module.expected_value(item)
	check(absf(values.w_mtbf-0.398)<0.001 and is_equal_approx(values.cost,66000.0),"the module's own items compute the published numbers: %s" % str(values))

	# --- The Create task: the player's own plan, scored against stated criteria. No single answer key.
	var good: Dictionary={"retort":"service","palletiser":"service","compressor":"service","filler":"none","pump":"none","labeller":"none"}
	var r: Dictionary=Module.check_task(m,"c1",{"state":plan(m,"c1",good)},"en")
	for id in ["hours","mandatory","value","reasons"]: check(r.metrics.get("crit."+id)==true,"a defensible plan meets "+id+": "+str(r.get("criteria")))
	var other: Dictionary=good.duplicate()
	other["compressor"]="none"
	other["filler"]="service"
	var o: Dictionary=Module.check_task(m,"c1",{"state":plan(m,"c1",other)},"en")
	check(o.metrics["crit.hours"] and o.metrics["crit.mandatory"] and o.metrics["crit.value"],"a second plan is accepted on the same criteria: "+str(o.consequence))
	var cheapest: Dictionary=good.duplicate()
	cheapest["palletiser"]="none"
	cheapest["filler"]="service"
	var c: Dictionary=Module.check_task(m,"c1",{"state":plan(m,"c1",cheapest)},"en")
	check(not c.metrics["crit.mandatory"],"leaving a machine that can kill unserved fails, whatever it saves")
	var greedy: Dictionary={}
	for row in good: greedy[row]="service"
	check(not Module.check_task(m,"c1",{"state":plan(m,"c1",greedy)},"en").metrics["crit.hours"],"a plan that does not fit the hours fails")
	check(not Module.check_task(m,"c1",{"state":plan(m,"c1",good,"")},"en").metrics["crit.reasons"],"a plan with no written reasons fails that criterion")
	var none: Dictionary={}
	for row in good: none[row]="none"
	check(not Module.check_task(m,"c1",{"state":plan(m,"c1",none)},"en").metrics["crit.value"],"doing nothing does not meet the value criterion")
	check(r.consequence==Module.check_task(m,"c1",{"state":plan(m,"c1",good)},"en").consequence,"the same plan gives the same result every time")

	var blind: Dictionary=plan(m,"c1",good)
	for row in good: blind.cells[row+".kills"]="no"
	for pair in [[plan(m,"c1",good),2],[blind,0]]:
		var seen=Model.new()
		seen.start_business(1)
		Modules.attempt(seen,m,"c1",{"state":pair[0]},"en")
		var line: Array=Rubric.evaluate(m,Modules.book(seen,ID),"en").outcomes.filter(func(x): return x.id=="create")
		check(line[0].level==pair[1],"create level %d: a plan that says nothing can kill does not count, whatever it serves" % pair[1])

	var model=Model.new()
	model.start_business(1)
	var saved: Dictionary=Modules.attempt(model,m,"c1",{"state":plan(m,"c1",good)},"en")
	check(not saved.has("error") and model.s[Modules.KEY][ID].attempts[0].metrics["crit.mandatory"]==true and Modules.valid_state(model.s),"the criteria are saved as evidence")

	# --- Instructor pack and bilingual data.
	check(Module.spanish_gaps(m).is_empty(),"every text has Spanish: "+str(Module.spanish_gaps(m).slice(0,3)))
	var md: String=Module.export_markdown(m,"en")
	check(md.contains("How the plan is scored") and md.contains("Where sources disagree") and md.contains("https://") and md.contains("Press: crush injury"),"the pack carries the criteria, disagreements, source links and each scenario's facts")
	check(Module.export_markdown(m,"es").contains("Cómo se puntúa el plan"),"and in Spanish")

	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	var dialog: AcceptDialog=Player.open(game,ID)
	await process_frame
	dialog.find_child("scenario_c1",true,false).pressed.emit()
	await process_frame
	check(not text_of(dialog).contains("How your plan is scored") and dialog.find_child("Goals",true,false)!=null and dialog.find_child("SaveWork",true,false)!=null,"ACC-5722: the goals wait for the first check, so they do not give the plan away")
	var table=dialog.find_child("Register",true,false)
	table.state=plan(m,"c1",cheapest)
	table.check_now()
	await process_frame
	check(text_of(dialog).contains("Not met") and text_of(dialog).contains("can kill"),"a failed criterion says why on screen")
	check(dialog.find_child("InstructorPack",true,false)==null,"ACC-5727: a learner is not offered the answers")
	game.shell.settings.set_value("gameplay","trainer_controls",true)
	dialog.find_child("scenario_c1",true,false).pressed.emit()
	await process_frame
	check(text_of(dialog).contains("How your plan is scored"),"ACC-5722: after a try the goals stand above the work")
	var pack: Button=dialog.find_child("InstructorPack",true,false)
	check(pack!=null and pack.custom_minimum_size.y>=44,"the module screen offers the instructor pack")
	if pack!=null: pack.pressed.emit()
	await process_frame
	var shown: RichTextLabel=game.find_child("PackText",true,false)
	var read: String=shown.get_parsed_text() if shown!=null else ""
	check(read.contains("Session plan") and not read.contains("##") and not read.contains("**") and not read.contains("_accepts") and shown.text.contains("[url]https://"),"ACC-5727: the pack opens as a page: no raw marks, and links that can be pressed")
	game.shell.settings.set_value("gameplay","trainer_controls",false)
	finish()

func finish() -> void:
	if failures.is_empty():
		print("PASS: ma1 template %d checks: ACC-3400 ACC-3401 ACC-3402" % checks)
		quit(0)
	else:
		for failure in failures: printerr(failure)
		print("FAIL: %d ma1 template checks failed." % failures.size())
		quit(1)
