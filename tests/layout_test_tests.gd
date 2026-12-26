extends "res://tests/test_case.gd"

## ACC-5849 to ACC-5851: a drawn plan is tested on a copy, compared with the last version, kept, and found again after a try.
const LayoutTest=preload("res://game/sim/layout_trial.gd")
const Panel_=preload("res://game/planner/layout_trial_panel.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")

func start_plan() -> Dictionary: return JSON.parse_string(Scenario.template())

func measures() -> void:
	var plan: Dictionary=start_plan()
	var near: Dictionary=LayoutTest.run(JSON.stringify(plan))
	check(not near.has("error") and near.out==near.orders and near.frames.size()==near.minutes+1,"The shift runs to the last order and every minute is kept.")
	check(near.frames[0].out==0 and near.frames.back().out==near.out and near.frames[0].crew.size()==near.crew,"The film starts empty and ends with every order out.")
	var steps: int=0
	for index in range(1,near.frames.size()):
		for person in near.crew:
			if near.frames[index].crew[person][0]!=near.frames[index-1].crew[person][0]: steps+=1
	check(steps==near.steps and near.walked.values().reduce(func(sum,count): return sum+count,0)==steps,"The steps counted are the steps shown: %d, %d." % [steps,near.steps])
	check(LayoutTest.run(JSON.stringify(plan)).hash()==near.hash(),"The same plan always gives the same result.")
	check(near.cost==LayoutTest.price({"kind":0})+LayoutTest.price({"kind":1})+LayoutTest.price({"kind":2}) and near.cost>0,"The machines are priced from the catalogue.")
	check(LayoutTest.price({"kind":0,"name":"Cold saw"})==6800,"A named machine has its own price.")
	var far: Dictionary=plan.duplicate(true)
	far.stations[1].y=8
	far.stations[1].x=9
	far.stations[2].x=1
	far.stations[2].y=1
	var worse: Dictionary=LayoutTest.run(JSON.stringify(far))
	check(worse.steps>near.steps,"Machines far apart cost steps: %d against %d." % [worse.steps,near.steps])
	var rows: Array=LayoutTest.compare(worse,near)
	check(rows[2].key=="steps" and rows[2].change==worse.steps-near.steps and rows[2].better==-1,"More steps are worse.")
	check(rows[0].better==signi(worse.on_time-near.on_time) and rows[3].change==0 and rows[3].better==0,"More orders on time are better; the same price is neither.")
	check(LayoutTest.compare(near,{}).all(func(row): return row.change==0),"A first test has nothing to compare with.")
	var alone: Dictionary=plan.duplicate(true)
	for worker in alone.workers: worker.skills=[0]
	var stuck: Dictionary=LayoutTest.run(JSON.stringify(alone))
	check(stuck.has("error") or (stuck.out<stuck.orders and stuck.finding.text.contains("not delivered")),"A shop where nobody can assemble says which order never left.")
	check(LayoutTest.run("{").has("error"),"A broken plan is refused, not tested.")

func keeping() -> void:
	var path="user://kept_test.json"
	DirAccess.remove_absolute(path)
	check(LayoutTest.kept(path)=="","Nothing is kept at first.")
	LayoutTest.keep(Scenario.template(),path)
	LayoutTest.keep("{ broken",path)
	check(LayoutTest.kept(path)==Scenario.template(),"The plan is kept; a broken text never replaces it.")
	FileAccess.open(path,FileAccess.WRITE).store_string("nonsense")
	check(LayoutTest.kept(path)=="","A damaged file is ignored.")

func wait(frames: int=3) -> void:
	for frame in frames: await process_frame

func loop() -> void:
	DirAccess.remove_absolute(LayoutTest.KEPT)
	Panel_.last={}
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await wait()
	game.reduced_motion=true
	game.open_site_setup()
	await wait()
	var editor=game.find_children("SiteEditor","",true,false)[0]
	var first: String=editor.source.text
	editor.test_button.pressed.emit()
	await wait()
	check(editor.test.visible and not editor.side.visible and editor.test.strip.visible,"The result stands where the tools were.")
	check(editor.test.find_child("Change",true,false)==null and editor.test.find_child("BackToLast",true,false)==null,"The first test compares with nothing.")
	var focused: Control=editor.get_viewport().gui_get_focus_owner()
	check(focused!=null and focused.name=="KeepBuilding","The keyboard is on the next step.")
	check(editor.source.text==first,"Testing changes nothing in the plan.")
	for layer in ["LayerWalking","LayerMachines","LayerNothing"]:
		editor.test.strip.get_node(layer).pressed.emit()
		await wait(1)
		check(editor.test.choices.values().filter(func(choice): return choice.button_pressed).size()==1,"One layer is marked as shown: "+layer)
	check(editor.grid.layer=="","The floor shows one thing, or nothing.")
	editor.test.find_child("KeepBuilding",true,false).pressed.emit()
	check(editor.side.visible and not editor.test.visible and editor.grid.frames.is_empty(),"Keep building brings the tools back.")
	editor.grid.picked=["stations",1]
	editor.move_picked(Vector2i(0,3))
	var second: String=editor.source.text
	check(second!=first and LayoutTest.kept()==second,"Every change is kept.")
	editor.test_button.pressed.emit()
	await wait()
	check(editor.test.find_child("Change",true,false)!=null,"The second version is compared with the first.")
	editor.test.find_child("BackToLast",true,false).pressed.emit()
	await wait()
	check(JSON.parse_string(editor.source.text)==JSON.parse_string(first),"The last version comes back.")
	editor.restore_draft(editor.undo_drafts,editor.redo_drafts,false)
	check(editor.source.text==second,"And that can be undone.")
	editor.test_button.pressed.emit()
	await wait(1)
	editor.write_draft(JSON.parse_string(first))
	check(not editor.test.visible,"A change to the plan ends the replay.")
	var dialog: Window=editor.get_window()
	dialog.confirmed.emit()
	await wait()
	check(LayoutTest.on_floor(game.model),"The plan runs on the floor.")
	game.shell.open_pause()
	await wait()
	var back: Array=game.shell.find_children("*","Button",true,false).filter(func(button): return button.text=="Back to my plan" and button.is_visible_in_tree())
	check(back.size()==1,"The menu leads back.")
	back[0].pressed.emit()
	await wait()
	var again: Array=game.find_children("SiteEditor","",true,false).filter(func(node): return not node.is_queued_for_deletion())
	check(again.size()==1 and JSON.parse_string(again[0].source.text)==JSON.parse_string(first),"The designer opens with the plan as you left it.")
	again[0].get_window().canceled.emit()
	await wait()
	game.model.s.workplace.name="Another case"
	check(not LayoutTest.on_floor(game.model),"Another shift has no plan to go back to.")
	game.queue_free()
	await wait()

## The replay itself moves, and can be skipped.
func replay() -> void:
	var plan=load("res://game/planner/site_plan.gd").new()
	root.add_child(plan)
	var film: Array=LayoutTest.run(Scenario.template()).frames
	var seen: Array=[]
	plan.played.connect(func(minute: int): seen.append(minute))
	plan.draft=start_plan()
	plan.play(film)
	await wait(4)
	check(plan.pace>0.0 and plan.minute>0.0 and plan.minute<film.size()-1,"The film runs.")
	plan.play(film,true)
	check(plan.pace==0.0 and seen.back()==film.size()-1 and plan.crew_at(0)==film.back().crew[0][0],"Skip shows the end at once.")
	plan.stop_play()
	check(plan.crew_at(0)==Vector2(1,8),"Afterwards everyone stands where the plan puts them.")
	plan.queue_free()
	await wait()

func run() -> void:
	root.size=Vector2i(1440,900)
	measures()
	keeping()
	await replay()
	await loop()
	if failures.is_empty(): print("PASS: ACC-5849 ACC-5850 ACC-5851 layout test %d checks" % checks)
	quit(0 if failures.is_empty() else 1)
