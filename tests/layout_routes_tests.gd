extends "res://tests/test_case.gd"
## #229: two layouts compared link by link. Planner traffic's compare_links reports each automated link's waiting in
## both layouts, largest difference first, and the shift report's "Compare material routes" page shows where material
## waits longer or shorter in the player's layout than in the Ghost's.

const L=preload("res://game/ui/localization.gd")
const Traffic=preload("res://game/sim/planner_traffic.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")

func settle(frames: int=2) -> void:
	for frame in frames: await process_frame

func run() -> void:
	var parsed: Dictionary=Scenario.parse(FileAccess.get_file_as_string("res://Training/belt-clearance.json"))
	var plan=parsed.model
	var other=plan.copy_model()
	other.s.links[0].capacity=1
	other.s.links[0].buffer=0
	var plan_before: Dictionary=plan.s.duplicate(true)
	var result: Dictionary=Traffic.compare_links(plan,other,120)
	check(plan.s==plan_before,"the comparison runs on copies")
	check(result.links.size()==1 and result.links[0].link==0,"one link is compared")
	var row: Dictionary=result.links[0]
	var first: Dictionary=Traffic.link_diagnosis(plan,0,120)
	var second: Dictionary=Traffic.link_diagnosis(other,0,120)
	check(row.first.wait_minutes==first.queue_minutes+first.blocked_minutes and row.second.wait_minutes==second.queue_minutes+second.blocked_minutes,"each side's waiting is that layout's own link diagnosis")
	check(row.change==row.second.wait_minutes-row.first.wait_minutes,"the change is second minus first")
	check(row.change!=0,"narrowing the link changes how long material waits (%s)" % [row])
	var same: Dictionary=Traffic.compare_links(plan,plan.copy_model(),120)
	check(same.links[0].change==0,"identical layouts show no change")
	# The page in the running game: plan against the Ghost.
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.close_menu()
	game.launch_business(1)
	await settle()
	game.model=plan
	game.ghost=other
	game.refresh()
	game.show_report()
	await settle()
	var link: Button
	for button in game.report_panel.find_children("*","Button",true,false):
		if button.text=="Compare material routes": link=button
	check(link!=null,"the report links to the route comparison")
	if link!=null:
		link.pressed.emit()
		await settle()
		var shown: Dictionary=game.layout_routes.result
		var text: String=game.report_text.text
		check(shown.links.size()==1 and text.contains("Link 1") and text.contains("min waiting") and (text.contains("longer here") or text.contains("shorter here")),"the page names the link and whether material waits longer or shorter: "+text)
		var jump: Button
		for button in game.report_panel.find_children("*","Button",true,false):
			if button.text=="Show link 1 on the floor": jump=button
		check(jump!=null,"each link offers a jump to the floor")
	if failures.is_empty(): print("PASS: layout-against-layout material routes are compared link by link and shown in the report.")
	else:
		for f in failures: printerr("FAIL: "+f)
	quit(1 if not failures.is_empty() else 0)
