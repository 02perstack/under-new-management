extends "res://tests/test_case.gd"
## ACC-6252 (#1633): the result of every day checks whether somebody was hurt, exposed or worn out, and names that person and the cause first.
const Model=preload("res://game/sim/simulation.gd")
const Harm=preload("res://game/sim/harm_check.gd")
const Lines=preload("res://game/ui/harm_lines.gd")
const End=preload("res://game/ui/role_day_end.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Validation=preload("res://game/sim/save_validation.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const L=preload("res://game/ui/localization.gd")

var game

func settle() -> void:
	for frame in 4: await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	floor_counts()
	away()
	again()
	saves()
	texts()
	scenarios()
	told_harm()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	for lang in ["en","es"]:
		L.select_locale(lang)
		role_pages()
		await shift_report()
	L.select_locale("en")
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: %d harm checks: a day that hurt, exposed or wore out somebody names them first and is no win." % checks)
	quit(0 if failures.is_empty() else 1)

func shop() -> Model:
	var model=Model.new()
	model.start_business(1,1,true)
	return model

func rows(model, kind: String) -> Array: return Harm.found(model).filter(func(row): return row.kind==kind)

## Counts the same things again by its own rule, minute by minute, and compares.
func watch(model, minutes: int, name: String) -> void:
	var worn: int=0
	var seen: int=0
	var before: Dictionary={}
	for report in Safety.reports(model.s): before[report.id]=int(report.get("exposed",0))
	for minute in minutes:
		if model.shift_ended() and model.mode() in ["campaign","workplace"]: break
		model.tick()
		var beside: Dictionary={} # each danger at a machine once, however many people reported it
		for report in Safety.reports(model.s):
			if int(report.get("exposed",0))>int(before.get(report.id,0)): beside["%d %s" % [report.station,report.hazard]]=true
			before[report.id]=int(report.get("exposed",0))
		seen+=beside.size()
		for worker in model.s.workers: worn+=int(model.within_worker_calendar(worker) and not (int(worker.job)>=0 and int(worker.station)>=0 and model.station_outage_active(model.s.stations[int(worker.station)])) and int(worker.get("wellbeing",{}).get("fatigue",0))>=800 and (worker.task in ["To pickup","Carrying","Processing","Resuming"] or str(worker.task).to_lower().ends_with("duty")))
	var total=func(kind: String) -> int: return rows(model,kind).reduce(func(sum,row): return sum+int(row.minutes),0)
	check(total.call("worn")==worn,"%s: every exhausted minute of work has a name: %d, not %d" % [name,total.call("worn"),worn])
	check(total.call("exposed")==seen,"%s: every exposed minute has a name: %d, not %d" % [name,total.call("exposed"),seen])
	var due: int=model.s.get("safety_incidents",[]).filter(func(row): return row.has("absent") and int(row.minute)<=int(model.s.minute)).size()+model.s.get("delegation",{}).get("cases",[]).filter(func(row): return row.kind=="injury" and row.has("fired_at")).size()
	check(rows(model,"hurt").size()==due,name+": everybody who was hurt is named")
	check(Harm.valid_state(model.s) and model.validate_state(),name+": the floor can be saved")
	check(Validation.check_state(Validation.normalize(JSON.parse_string(JSON.stringify(model.s)))),name+": and read again")

func floor_counts() -> void:
	var calm=shop()
	for minute in 60: calm.tick()
	check(not calm.s.has(Harm.KEY),"an ordinary hour leaves nothing in the save")
	var tired=shop()
	for worker in tired.s.workers: worker.wellbeing=Wellbeing.default_record(worker.name).merged({"fatigue":900},true)
	watch(tired,40,"an exhausted crew")
	check(not rows(tired,"worn").is_empty() and rows(tired,"worn").all(func(row): return int(row.order)>=0),"they carry on, and the order they began with is known: "+str(tired.s.get("harm")))
	var exposed=shop()
	Safety.report(exposed,1,0,"Guard fault","The cover is loose","concern",false)
	watch(exposed,60,"an open report")
	check(rows(exposed,"exposed").size()==1 and rows(exposed,"exposed")[0].hazard=="Guard fault" and int(rows(exposed,"exposed")[0].minutes)>5,"one row for one person and one danger: "+str(exposed.s.get("harm")))
	var often=shop()
	for who in [1,2,1]: Safety.report(often,who,0,"Guard fault","The cover is loose","concern",false)
	watch(often,60,"three reports of one danger")
	check(rows(often,"exposed").size()==1 and int(rows(often,"exposed")[0].minutes)==int(rows(exposed,"exposed")[0].minutes),"three reports of one danger are not three times the minutes: "+str(often.s.get("harm")))
	var stopped=shop()
	Safety.report(stopped,1,0,"Guard fault","The cover is loose","concern",true)
	for minute in 60: stopped.tick()
	check(Harm.found(stopped).is_empty(),"a stopped machine exposes nobody")
	var hurt=shop()
	check(Safety.configure(hurt,[{"station":0,"minute":5,"hazard":"Near miss","control_minutes":5,"absent":2,"absent_minutes":30}]).is_empty(),"an incident")
	watch(hurt,10,"an incident that takes somebody off the floor")
	check(rows(hurt,"hurt").size()==1 and rows(hurt,"hurt")[0].who==hurt.s.workers[2].name,"the person is named")
	var later=shop()
	later.s.harm=[sample()]
	later.s.business.shift=2
	check(Harm.found(later,2).is_empty() and Harm.found(later).size()==1,"yesterday's harm is not in today's report, and a day over several shifts keeps all of it")

## ACC-6252: nobody is named for minutes in which they were not there, or in which the machine stood still.
func away() -> void:
	for how in ["ill","on leave","on a break","gone","stopped machine"]:
		var model=shop()
		Safety.report(model,1,0,"Guard fault","The cover is loose","concern",false)
		for minute in 200:
			if int(model.s.stations[0].busy)>=0 and model.s.workers[int(model.s.stations[0].busy)].task=="Processing": break
			model.tick()
		var who: int=int(model.s.stations[0].busy)
		var worker: Dictionary=model.s.workers[who]
		check(who>=0 and int(worker.remaining)>2,"somebody works at the open danger")
		worker.wellbeing.fatigue=1000
		var now: int=int(model.s.minute)
		match how:
			"ill": worker.incident_absences=[[now+1,now+200]]
			"on leave": worker.personal_leave=[[now+1,now+200]]
			"on a break": worker.weekly_breaks=[[now+1+Model.OPENING_CLOCK_MINUTE,now+200+Model.OPENING_CLOCK_MINUTE]]
			"gone": worker.availability=[[0,now+1]]
			"stopped machine": model.s.stations[0].outages=[[now+1,now+200]]
		var named: Array=rows(model,"exposed")+rows(model,"worn").filter(func(row): return row.who==worker.name)
		var counted: int=int(Safety.reports(model.s)[0].get("exposed",0))
		for minute in 10:
			model.tick()
			worker.wellbeing.fatigue=1000
		check(worker.task=="Processing","%s: the work waits for them: %s" % [how,worker.task])
		check(rows(model,"exposed")+rows(model,"worn").filter(func(row): return row.who==worker.name)==named and int(Safety.reports(model.s)[0].get("exposed",0))==counted,"%s: no minute is counted: %s" % [how,model.s.get("harm")])

## A danger that was made safe and then reported again is open again.
func again() -> void:
	for after in [false,true]:
		var model=shop()
		check(Safety.configure(model,[{"station":0,"minute":5,"hazard":"Guard fault","control_minutes":5}]).is_empty(),"an incident")
		for minute in 9: model.tick()
		if not after: Safety.report(model,1,0,"Guard fault","The cover is loose","concern",false)
		for minute in 3: model.tick()
		check(model.close_safety_incident(0,"Cover fixed and tested").contains("controlled") or model.s.safety_incidents[0].has("controlled_at"),"it is made safe")
		model.tick()
		if after: Safety.report(model,1,0,"Guard fault","The cover is loose again","concern",false)
		for minute in 60: model.tick()
		check(rows(model,"exposed").is_empty()!=after,"reported %s it was made safe: %s" % ["after" if after else "before",model.s.get("harm")])

func sample() -> Dictionary: return {"shift":1,"who":"Ren","kind":"worn","minutes":9,"station":"","hazard":"","order":3}

func saves() -> void:
	var model=shop()
	model.s.harm=[sample()]
	for minute in 20: model.tick()
	var back: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	check(Harm.valid_state(back),"a save keeps it")
	back.erase("harm")
	check(Harm.valid_state(back),"a save from before it loads")
	for bad in [{},[1],[{"shift":1}]]+[{"kind":"lazy"},{"shift":9},{"minutes":99999},{"who":7}].map(func(wrong): return [sample().merged(wrong,true)]):
		back.harm=bad
		check(not Harm.valid_state(back),"a damaged entry is refused: "+str(bad))

func texts() -> void:
	for text in [Lines.NOT_A_WIN,Lines.NOBODY,Lines.DRAFT,"WHO PAID FOR THIS DAY"]+Safety.REPORT_HAZARDS: check(not L.spanish_entry(text).is_empty(),"Spanish: "+text)
	var made=func(kind: String, hazard: String="", order: int=-1) -> Dictionary: return {"shift":1,"who":"Ren","kind":kind,"minutes":12,"station":"Assembly bench","hazard":hazard,"order":order}
	for lang in ["en","es"]:
		L.select_locale(lang)
		for row in [made.call("hurt"),made.call("hurt","Spill"),made.call("exposed"),made.call("exposed","Spill"),made.call("worn"),made.call("worn","",6)]:
			var said: String=Lines.line(row)
			check(said.begins_with("Ren ") and not said.contains("%") and not said.contains("  "),"the person comes first: "+said)
		var many: Array=range(9).map(func(at): return made.call("worn","",at))
		var words: String=Lines.told(many)
		check(words.split("\n").size()==Lines.SHOWN+4 and words.ends_with(L.t(Lines.DRAFT)),"a long list is cut and keeps its draft note: "+words)
		check(Lines.told([])=="" and not Lines.told(many,false).contains(L.t(Lines.NOT_A_WIN)),"nobody paid: nothing; a day without goals cannot be won")
	L.select_locale("en")

## Every training floor and every kind of campaign, run for a shift: nobody who paid is left out.
func scenarios() -> void:
	var count: int=0
	for file in DirAccess.get_files_at("res://Training"):
		if not file.ends_with(".json"): continue
		var model=Scenario.parse(FileAccess.get_file_as_string("res://Training/"+file)).get("model")
		if model==null: continue
		count+=1
		watch(model,520,file)
	check(count>=20,"all training floors are walked: %d" % count)
	for sector in Model.SECTORS.size():
		var model=Model.new()
		model.start_business(sector,1,true)
		watch(model,480,"campaign %d" % sector)

## What only the story of a day tells is named as well, and only on that course of the day.
func told_harm() -> void:
	var seen: int=0
	for data in [RoleDay.roles(),RoleDay.dilemmas(),RoleDay.open_cases()]: for id in data: if data[id].has("play_harm"):
		seen+=1
		check(data[id].has("warning"),"#1641: a day on which somebody may be hurt warns first: "+id)
	check(seen==4,"four days tell of somebody who is hurt: %d" % seen)
	var bad: Dictionary=RoleDay.entry_for("warehouse_manager")
	bad.play_harm[0].who="Somebody else"
	check(RoleDay.problems("warehouse_manager",bad).any(func(line): return line.contains("names harm")),"harm without the person is refused")
	var hurt: int=0
	for first in 3:
		for last in 3:
			var day: Dictionary=RoleDay.play("past-the-limit",[first,0,last],last%2==1)
			check(day.harm.any(func(row): return row.who=="Elsa Brandt")==(int(day.counts.first_minute)>=116),"past the limit %d %d: %s" % [first,last,day.harm])
			hurt+=int(not day.harm.is_empty())
	check(hurt>0 and hurt<9,"Elsa Brandt is hurt on some courses only: %d" % hurt)

func text() -> String: return game.report_text.text

func finish_day(id: String, picks: Array, dilemma: bool=false) -> void:
	End.result({"game":game,"id":id,"picks":picks,"back":Callable(),"home":"Case files","job":{},"version":0,"day":RoleDay.play(id,picks,L.spanish()),"role":RoleDay.followed(RoleDay.entry_for(id),picks),"dilemma":dilemma})

func press(words: String) -> void:
	for node in game.report_links.get_children():
		if node is Button and not node.is_queued_for_deletion() and node.text==L.t(words):
			node.pressed.emit()
			return
	check(false,"no button "+words)

func role_pages() -> void:
	var best: Array=RoleDay.roles().production_operator.moments.map(func(_moment): return 0) # the first answers are its best course
	finish_day("production_operator",best)
	check(text().contains(L.t(Lines.NOBODY)) and not text().contains(L.t(Lines.NOT_A_WIN)),"a day that harmed nobody says so: "+text())
	var found: Array=[]
	for option in RoleDay.roles().production_operator.moments[0].options.size():
		if not RoleDay.play("production_operator",[option]+best.slice(1)).harm.is_empty(): found=[option]+best.slice(1)
	check(not found.is_empty(),"somebody is exposed on another course")
	if found.is_empty(): return
	finish_day("production_operator",found)
	var top: String=L.t("WHO PAID FOR THIS DAY")+"\n"+Lines.line(RoleDay.play("production_operator",found).harm[0])
	check(text().begins_with(top) and text().contains(L.t(Lines.NOT_A_WIN)),"the person and the cause come before the goals: "+text().left(400))
	press("Skip this question")
	check(text().begins_with(top),"and on the page with the explanation")
	finish_day("past-the-limit",[2,2,2],true)
	check(text().contains("Elsa Brandt") and text().contains(L.t("WHO PAID FOR THIS DAY")) and not text().contains(L.t(Lines.NOT_A_WIN)),"a dilemma names her and cannot be won: "+text().left(400))

func shift_report() -> void:
	root.size=Vector2i(1440,900) # alone in its process a headless suite starts with a tiny window
	game.shell.launch(1,false)
	await settle()
	for harmed in [false,true]:
		for plan in [game.model,game.ghost]:
			plan.s.minute=plan.shift_limit()
			plan.s.completed=plan.s.jobs.size()
			for job in plan.s.jobs: job.merge({"status":"Delivered","finished":int(job.due)},true)
		game.model.s.erase(Harm.KEY)
		if harmed: Harm.note(game.model,2,"worn",-1,"",4)
		game.show_report()
		await settle()
		var page: Node=game.session_panels.comparison
		if not harmed:
			check(not page.has_node("ShiftHarm") and text().contains(L.t(Lines.NOBODY)),"a shift that harmed nobody says so")
			continue
		var first: Label=page.get_child(0)
		check(first.name=="ShiftHarm" and first.text.contains(Lines.line(Harm.found(game.model)[0])) and first.text.contains(L.t(Lines.NOT_A_WIN)),"the person stands above the verdict: "+str(first.name))
		check(first.text==Lines.told(Harm.paid(game.model)) and first.text.ends_with(L.t(Lines.DRAFT)) and not page.has_node("ShiftHarmMore"),"a large window says under the names that the check is a draft")
		check(page.has_node("ShiftVerdict") and not text().contains(L.t(Lines.NOBODY)),"and above the promises that were kept")
		check(game.report_links.find_child("Celebration",true,false)==null,"nothing is celebrated")
		for window in [Vector2i(1440,900),Vector2i(800,600)]:
			root.size=window
			await settle()
			check(first.get_line_count()==first.get_visible_line_count() and first.get_global_rect().end.x<=game.report_panel.get_global_rect().end.x,"%s: no line is cut" % window)
		root.size=Vector2i(1440,900)
