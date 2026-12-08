extends "res://tests/test_case.gd"
## ACC-310 (#111): each short leadership case reaches its debrief within 15 SIMULATED minutes of
## brief + decision + run + debrief. This is not a measurement of human completion time.

const Leadership=preload("res://game/sim/leadership_cases.gd")

func run() -> void:
	var data: Dictionary=Leadership.short_cases()
	var limit: int=int(data.get("limit_minutes",0))
	check(limit==15 and data.get("cases",{}).size()>=2,"two short cases with a 15-minute limit are authored")
	check(Leadership.run_short("nope").is_empty(),"an unknown case id is reported, not run")
	for id in data.cases:
		var entry: Dictionary=data.cases[id]
		var result: Dictionary=Leadership.run_short(id)
		check(result.get("complete",false),"%s: every decision is accepted (refused: %s)" % [id,str(result.get("refused"))])
		check(int(result.total_minutes)<=limit,"%s: authored %d minutes fits %d" % [id,result.total_minutes,limit])
		check(int(result.ticked)==int(entry.minutes.run),"%s: the model really ran %d simulated minutes" % [id,entry.minutes.run])
		check(result.valid and result.debrief.has("process") and result.debrief.competency.begins_with("Not verified"),"%s: the debrief separates process from outcome and claims no competency" % id)
		var last: int=0
		for d in entry.decisions: last=maxi(last,int(d.at))
		check(last<=int(entry.minutes.run),"%s: no decision falls after the run" % id)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_shift(false)
	game.shell.enter_session()
	game.talk_to_worker(0)
	var link: Button=null
	for child in game.report_links.get_children():
		if child is Button and child.text.begins_with("Rehearse (13 min)"): link=child; break
	check(link!=null,"the Crew Clipboard offers the short cases")
	if link:
		var minute_before: int=int(game.model.s.minute)
		link.pressed.emit()
		check(game.report_text.text.contains("Not verified") and int(game.model.s.minute)==minute_before,"a rehearsal shows its debrief and leaves the live shift untouched")
	if failures.is_empty(): print("PASS: leadership timing %d checks: ACC-310 short cases complete their decisions and debrief within 15 simulated minutes." % checks)
	quit(0 if failures.is_empty() else 1)
