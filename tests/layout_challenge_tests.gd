extends SceneTree
## ACC-5854 ACC-5855: design challenges in the site designer, their rules, the player's own records, and the floors to start from.
const Challenges=preload("res://game/sim/layout_challenges.gd")
const LayoutTest=preload("res://game/sim/layout_trial.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Start=preload("res://game/planner/layout_start_dialog.gd")
const TestPanel=preload("res://game/planner/layout_trial_panel.gd")
const PATH="user://layout_records_test.cfg"
## Answers found by trying random layouts, each with other machines.
const SOLVED={
	"small-crew":[
		[{"footprint":[1,1],"kind":0,"name":"Cold saw","output_buffer":1,"process_minutes":6,"rotation":1,"x":2,"y":5},{"footprint":[1,1],"kind":1,"name":"Press-fit station","output_buffer":2,"process_minutes":6,"rotation":1,"x":3,"y":3},{"footprint":[1,1],"kind":2,"name":"Gauge bench","output_buffer":2,"process_minutes":5,"rotation":3,"x":5,"y":5}],
		[{"kind":0,"rotation":2,"x":4,"y":5},{"footprint":[1,1],"kind":1,"name":"Press-fit station","output_buffer":2,"process_minutes":6,"rotation":0,"x":7,"y":4},{"footprint":[1,1],"kind":2,"name":"Gauge bench","output_buffer":2,"process_minutes":5,"rotation":0,"x":8,"y":6}]],
	"columns":[
		[{"kind":0,"rotation":0,"x":1,"y":7},{"footprint":[1,1],"kind":1,"name":"Kitting station","output_buffer":3,"process_minutes":8,"rotation":2,"x":2,"y":6},{"kind":2,"rotation":1,"x":9,"y":7}],
		[{"footprint":[1,1],"kind":0,"name":"Cold saw","output_buffer":1,"process_minutes":6,"rotation":1,"x":3,"y":2},{"footprint":[1,1],"kind":1,"name":"Press-fit station","output_buffer":2,"process_minutes":6,"rotation":1,"x":5,"y":1},{"kind":2,"rotation":0,"x":3,"y":4}],
		[{"kind":0,"rotation":2,"x":1,"y":4},{"footprint":[1,1],"kind":1,"name":"Press-fit station","output_buffer":2,"process_minutes":6,"rotation":1,"x":4,"y":5},{"footprint":[1,1],"kind":2,"name":"Gauge bench","output_buffer":2,"process_minutes":5,"rotation":1,"x":7,"y":5}]],
	"tight-budget":[
		[{"footprint":[1,1],"kind":0,"name":"Bench shear","output_buffer":1,"process_minutes":8,"rotation":0,"x":2,"y":5},{"footprint":[1,1],"kind":1,"name":"Bearing heater","output_buffer":1,"process_minutes":8,"rotation":1,"x":4,"y":5},{"footprint":[1,1],"kind":2,"name":"Gauge bench","output_buffer":2,"process_minutes":5,"rotation":3,"x":6,"y":4}],
		[{"footprint":[1,1],"kind":0,"name":"Bench shear","output_buffer":1,"process_minutes":8,"rotation":0,"x":3,"y":5},{"footprint":[1,1],"kind":1,"name":"Assembly bench","output_buffer":2,"process_minutes":14,"rotation":3,"x":4,"y":2},{"footprint":[1,1],"kind":2,"name":"Gauge bench","output_buffer":2,"process_minutes":5,"rotation":3,"x":9,"y":7},{"footprint":[1,1],"kind":1,"name":"Assembly bench","output_buffer":2,"process_minutes":14,"rotation":0,"x":5,"y":5}],
		[{"footprint":[1,1],"kind":0,"name":"Bench shear","output_buffer":1,"process_minutes":8,"rotation":1,"x":4,"y":4},{"footprint":[1,1],"kind":1,"name":"Kitting station","output_buffer":3,"process_minutes":8,"rotation":0,"x":2,"y":6},{"footprint":[1,1],"kind":2,"name":"Gauge bench","output_buffer":2,"process_minutes":5,"rotation":0,"x":5,"y":6},{"footprint":[1,1],"kind":1,"name":"Kitting station","output_buffer":3,"process_minutes":8,"rotation":2,"x":1,"y":7}]]}
var checks: int=0
var failures: Array[String]=[]

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		push_error(message)

func _initialize() -> void:
	if not preload("res://tests/test_case.gd").isolated_profile(self): return
	rules()
	solved()
	records()
	await start_window()
	if failures.is_empty(): print("PASS: ACC-5854 ACC-5855 layout challenges %d checks" % checks)
	quit(0 if failures.is_empty() else 1)

func rules() -> void:
	for challenge in Challenges.LIST:
		var plan: Dictionary=Challenges.plan(challenge)
		check(not Scenario.parse(JSON.stringify(plan)).has("error"),"%s opens: %s" % [challenge.id,Scenario.parse(JSON.stringify(plan)).get("error","")])
		check(Challenges.of(plan).id==challenge.id and Challenges.broken_rule(challenge,plan)=="","%s: its own start counts: %s" % [challenge.id,Challenges.broken_rule(challenge,plan)])
		var changed=func(change: Callable) -> String:
			var other: Dictionary=plan.duplicate(true)
			change.call(other)
			return Challenges.broken_rule(challenge,other)
		check(changed.call(func(d): d.orders.pop_back()).contains("orders"),"%s: fewer orders do not count." % challenge.id)
		check(changed.call(func(d): d.workers[0].skills=[0.0,1.0,2.0]).contains("crew"),"%s: a taught crew does not count." % challenge.id)
		check(changed.call(func(d): d.site.mask[0]="###########."  ).contains("hall"),"%s: another hall does not count." % challenge.id)
		check(changed.call(func(d): d.stations[0].process_minutes=1.0).contains("settings"),"%s: a machine sped up by hand does not count." % challenge.id)
		check(changed.call(func(d): d.cash=1.0).contains("rules"),"%s: other rules do not count." % challenge.id)
		check(changed.call(func(d): d.workers[0].x=5.0)=="" and changed.call(func(d): d.stations[0].x=6.0)=="","%s: moving people and machines counts." % challenge.id)
	check(Challenges.of(JSON.parse_string(Scenario.template())).is_empty(),"An ordinary plan is no challenge.")

## Each goal is out of reach for the floor it starts with, and has at least two answers with different machines.
func solved() -> void:
	var answers: Dictionary=JSON.parse_string(JSON.stringify(SOLVED))
	for challenge in Challenges.LIST:
		var plan: Dictionary=Challenges.plan(challenge)
		check(not Challenges.reached(challenge,LayoutTest.run(JSON.stringify(plan))),"%s: the starting floor does not solve it." % challenge.id)
		var kinds: Array=[]
		for stations in answers[challenge.id]:
			var draft: Dictionary=plan.duplicate(true)
			draft.stations=stations
			var result: Dictionary=LayoutTest.run(JSON.stringify(draft))
			check(not result.has("error") and Challenges.broken_rule(challenge,draft)=="" and Challenges.reached(challenge,result),"%s: a known answer works: %s" % [challenge.id,result.get("error",result.get("on_time"))])
			var set_of: Array=stations.map(func(station): return str(station.get("name",station.kind)))
			set_of.sort()
			if set_of not in kinds: kinds.append(set_of)
		check(kinds.size()>=2,"%s: more than one choice of machines works." % challenge.id)

func records() -> void:
	DirAccess.remove_absolute(PATH)
	check(Challenges.best("columns",PATH).is_empty(),"Nothing is recorded at first.")
	check(Challenges.record("columns",{"minutes":90,"steps":200,"cost":5000},PATH)==["minutes","steps","cost"],"The first finish sets all three.")
	check(Challenges.record("columns",{"minutes":95,"steps":150,"cost":5000},PATH)==["steps"],"A worse time with fewer steps breaks one record.")
	check(Challenges.best("columns",PATH)=={"minutes":90,"steps":150,"cost":5000},"The best of each is kept: %s" % Challenges.best("columns",PATH))
	check(Challenges.record("columns",{"minutes":99,"steps":199,"cost":5001},PATH).is_empty(),"A worse layout changes nothing.")
	DirAccess.remove_absolute(PATH)

func start_window() -> void:
	DirAccess.remove_absolute(Challenges.PATH)
	TestPanel.last={}
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.open_site_setup()
	await settle()
	var fresh: Button=root.find_child("NewPlan",true,false)
	var editor=root.find_child("ScenarioSetupScroll",true,false).get_child(0).get_child(0)
	# The page opens with the small workshop, so a plan of the player's own comes first: every choice must replace it.
	var own: Dictionary=editor.read_draft()
	own.name="My own hall"
	editor.write_draft(own)
	await settle()
	for key in ["StartEmpty","StartFull","StartSmall","Challenge_small-crew"]:
		var earlier: String=editor.source.text
		fresh.pressed.emit()
		await settle()
		var window: Window=root.find_child("LayoutStart",true,false)
		check(window!=null and window.visible,"New plan opens the choice for "+key)
		window.find_child(key,true,false).pressed.emit()
		await settle()
		check(editor.source.text!=earlier and Scenario.draft_problem(editor.source.text)=="" and root.find_child("LayoutStart",true,false)==null,key+" opens its floor.")
		var machines: int=JSON.parse_string(editor.source.text).stations.size()
		check(machines=={"StartEmpty":0,"StartFull":9,"StartSmall":3,"Challenge_small-crew":3}[key],"%s has %d machines." % [key,machines])
		editor.restore_draft(editor.undo_drafts,editor.redo_drafts,false)
		check(editor.source.text==earlier,key+" can be undone.")
	var answers: Dictionary=JSON.parse_string(JSON.stringify(SOLVED))
	var challenge: Dictionary=Challenges.LIST[0]
	editor.open_plan(JSON.stringify(Challenges.plan(challenge)))
	check(editor.details.find_child("Challenge",true,false)!=null,"The task stays beside the plan.")
	editor.test.still=true
	editor.test.start()
	check(editor.test.body.get_node("Challenge").text.contains("not reached"),"The start does not reach it: "+editor.test.body.get_node("Challenge").text)
	var draft: Dictionary=Challenges.plan(challenge)
	draft.stations=answers[challenge.id][0]
	editor.open_plan(JSON.stringify(draft))
	editor.test.start()
	check(editor.test.body.get_node("Challenge").text.contains("done") and not Challenges.best(challenge.id).is_empty(),"An answer is recorded: "+editor.test.body.get_node("Challenge").text)
	DirAccess.remove_absolute(Challenges.PATH)

func settle() -> void:
	for step in 5: await process_frame
