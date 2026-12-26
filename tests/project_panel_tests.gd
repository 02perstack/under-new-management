extends "res://tests/test_case.gd"
## ACC-910: a player completes PDCA, DMAIC, A3 and 8D through the screen's own inputs and buttons, links
## evidence, and the finished projects survive a save. Nothing here calls ProjectRecord.step or link.

const L=preload("res://game/ui/localization.gd")
const R=preload("res://game/sim/project_record.gd")
const Model=preload("res://game/sim/simulation.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")

var game

func node(label: String):
	for child in game.report_links.get_children():
		if child.name==label or (child is Button and child.text==label): return child
	return null

func press(label: String) -> void:
	var button=node(label)
	check(button!=null,"button "+label)
	if button!=null: button.pressed.emit()

func enter(values: Dictionary) -> void:
	for key in values:
		var input=node(key)
		check(input!=null,"input "+key)
		if input is LineEdit: input.text=str(values[key])
		elif input is OptionButton:
			for i in input.item_count:
				if typeof(input.get_item_metadata(i))==typeof(values[key]) and input.get_item_metadata(i)==values[key]: input.select(i)

func record(step: String, values: Dictionary) -> void:
	game.model.s.minute+=1
	enter(values)
	var id: int=game.model.s[R.KEY].size()-1
	var before: int=game.model.s[R.KEY][id].steps.size()
	press("Record "+step)
	check(game.model.s[R.KEY][id].steps.size()==before+1,"recorded %s: %s" % [step,game.report_text.text.get_slice("\n",0)])

func begin(label: String) -> void:
	game.report_dialogs.show_report()
	press("Improvement projects")
	press("Start %s project" % label)
	var list: Array=game.model.s[R.KEY]
	press("Open %d · %s" % [list.size(),L.dynamic(list[-1].title)])

func run() -> void:
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for f in 3: await process_frame
	if game.shell.is_open(): game.shell.enter_session()
	game.launch_business(1)
	for f in 3: await process_frame

	begin("PDCA")
	# A blank or mistyped number is refused, not recorded as zero.
	enter({"change":"Fit-check gauge","base_d":"20","base_n":"two hundred","scope_n":"200","predicted_rate":"0.03"})
	press("Record plan")
	check(game.model.s[R.KEY][0].steps.is_empty() and game.report_text.text.begins_with("Fill in: Baseline units"),"a mistyped number is refused")
	check(node("change").text=="Fit-check gauge","a refused entry keeps what was typed")
	record("plan",{"base_n":"200"})
	record("do",{"cost":"120"})
	record("check",{"d":"2","n":"200","claim":"met"})
	enter({"evidence_kind":"ghost","evidence_ref":"Gauge plan vs Ghost, day 1"})
	press("Link evidence")
	record("act",{"decision":"adopt"})
	check(R.passed(game.model.s[R.KEY][0]) and game.report_text.text.contains("outcome 2/2"),"PDCA completes and shows its scores")
	check(game.report_text.text.contains("Baseline defects: 20") and game.report_text.text.contains("Evidence (ghost): Gauge plan"),"starting point and evidence stay on screen")
	press("Link evidence")
	check(game.report_text.text.begins_with("Link evidence of a known kind"),"evidence needs a kind and a reference")

	begin("DMAIC")
	record("define",{"definition":"Loose fastener","unit":"kit","target_rate":"0.05"})
	record("measure",{"gauge_agree":"19","gauge_trials":"20","gauge_ok":true,"base":"Line A 0 100; Line B 20 100"})
	record("analyse",{"cause":"Unverified setup","stratum":"Line B"})
	record("improve",{"after":"Line A 0 100; Line B 4 100","cost":"50","claim":"improved"})
	record("control",{"d":"4","n":"200","owner":"Quality lead","reaction_limit":"0.05","decision":"adopt"})
	check(R.passed(game.model.s[R.KEY][1]) and game.model.s[R.KEY][1].outcome==2,"DMAIC completes")

	begin("A3")
	record("current",{"metric":"late orders","value":"8","evidence":"e1 kit short at assembly; e2 outage elsewhere"})
	record("target",{"value":"2"})
	record("cause",{"hypothesis":"Kits released before stock","supports":"e1"})
	record("countermeasure",{"action":"Release on stock","command":"release limit","owner":"Lead","due":str(game.model.s.minute+3)})
	game.model.s.minute+=5
	record("followup",{"value":"1","decision":"standardise"})
	check(R.passed(game.model.s[R.KEY][2]),"A3 completes with an empty revised hypothesis")

	begin("8D")
	record("d1_team",{"team":"Ana, Ben","leader":"Ana"})
	record("d2_problem",{"ncr":"NCR 1","problem":"Bore oversize","affected":"6"})
	record("d3_containment",{"hold":"Lot 1","contained":"6"})
	record("d4_cause",{"occurrence":"Worn tool","escape":"No bore check"})
	record("d5_correction",{"action":"Replace tool","command":"maintenance order"})
	var from: int=game.model.s.minute+1
	game.model.s.minute+=10
	record("d6_verify",{"review_from":str(from),"window_start":str(from),"n":"30","fails":"0","truncated":false})
	record("d7_prevent",{"prevent":"Tool life limit","spread":"Second mill"})
	record("d8_close",{"decision":"close"})
	check(R.passed(game.model.s[R.KEY][3]) and node("Record d8_close")==null,"8D completes and offers no further step")

	var saved: Dictionary=Model.migrate_state(JSON.parse_string(JSON.stringify(game.model.s)))
	check(SaveValidation.check_state(saved) and saved[R.KEY].size()==4 and saved[R.KEY].all(func(p): return p.closed),"completed projects survive a save and reload")
	check(saved[R.KEY][0].steps[0].data.base_d==20 and saved[R.KEY][0].evidence.size()==1,"baseline and evidence are saved")
	if failures.is_empty(): print("PASS: improvement project screens (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)
