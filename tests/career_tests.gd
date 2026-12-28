extends "res://tests/test_case.gd"
## #540: a career is a chain of role days in one company. A day that shows judgement opens the next job, and what the
## player did earlier changes how a later day opens. Played through the pages, as a player does it.

const Career=preload("res://game/sim/career.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const Page=preload("res://game/ui/career_ui.gd")
const L=preload("res://game/ui/localization.gd")

var game

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func buttons() -> Array:
	return game.report_panel.find_children("*","Button",true,false).filter(func(button): return button.is_visible_in_tree())

func press(text: String) -> bool:
	for button in buttons():
		if button.text==text or button.text.begins_with(text+"\n"):
			button.pressed.emit()
			return true
	check(false,"the player sees %s in %s" % [text,buttons().map(func(button): return button.text.left(60))])
	return false

func option(entry: Dictionary) -> String:
	return RoleDay.text(entry.text,L.spanish())

## Plays the day of the job the player holds, choice by choice.
func play_day(picks: Array) -> void:
	var id: String=Page.read(game).now
	press(L.t("Start the day"))
	for moment in picks.size(): press(option(RoleDay.roles()[id].moments[moment].options[picks[moment]]))
	press("Skip this question")

func best(id: String) -> Array:
	var role: Dictionary=RoleDay.roles()[id]
	return role.play_best.map(func(pick): return int(pick)) if role.has("play_best") else role.moments.map(func(_moment): return 0)

## A finished day without playing it: `met` goals met, and the facts given.
func done(id: String, met: int, facts: Dictionary={}) -> Dictionary:
	return {"id":id,"picks":[],"facts":facts,"met":range(RoleDay.roles()[id].play_goals.size()).map(func(number): return number<met)}

func rules() -> void:
	var data: Dictionary=Career.data()
	for id in data.jobs:
		var job: Dictionary=data.jobs[id]
		check(RoleDay.roles().has(id) and RoleDay.roles()[id].has("moments") and int(job.needs)<=RoleDay.roles()[id].play_goals.size() and int(job.needs)*2>=RoleDay.roles()[id].play_goals.size(),"%s is a playable day and asks for at least half of its goals" % id)
		for next in job.up+job.aside: check(data.jobs.has(next),"%s leads to a job of the career" % id)
		if job.has("help"):
			check(RoleDay._both(job.help.prompt) and job.help.options.all(func(entry): return RoleDay._both(entry.text) and RoleDay._both(entry.after)),id+" asks about the successor in both languages")
			for index in job.help.options.size(): check(data.carry.any(func(line): return line.from==id and int(line.get("help",-1))==index),"%s: choice %d for the successor comes back later" % [id,index])
	for line in data.carry:
		check(RoleDay._both(line.text) and line.to.all(func(to): return data.jobs.has(to)),"a line has both languages and a later job: "+line.text.en)
		if line.has("fact"): check(line.fact in RoleDay.roles()[line.from].play.get("measures",[])+["told_at_once"],"%s measures %s" % [line.from,line.fact])
	var career: Dictionary=Career.begin()
	check(Career.valid(career) and not Career.move(career,"team_leader"),"no job opens before the first day")
	career.jobs=[done("production_operator",1)]
	check(Career.valid(career) and Career.open_jobs(career).up.is_empty() and not Career.move(career,"team_leader"),"a day that misses most goals opens nothing")
	career.jobs=[done("production_operator",2,{"told_at_once":1})]
	check(not Career.move(career,"plant_manager") and Career.move(career,"team_leader") and Career.valid(career),"a good day opens the next job, and only that")
	career.jobs.append(done("team_leader",3,{"learner_ready":1}))
	check(Career.owes_help(career) and not Career.move(career,"shift_supervisor"),"nobody leaves a crew before deciding about the successor")
	career.help.team_leader=0
	check(Career.move(career.duplicate(true),"production_planner") and Career.move(career,"shift_supervisor"),"after that the way leads up or into another function")
	for broken in [null,{},{"now":"team_leader","jobs":[],"help":{}},{"now":"plant_manager","jobs":career.jobs,"help":{}},{"now":3,"jobs":career.jobs,"help":{}},{"now":"shift_supervisor","jobs":career.jobs,"help":{"team_leader":7}},{"now":"team_leader","jobs":[done("production_operator",1)],"help":{}},{"now":"production_operator","jobs":["x"],"help":{}}]:
		check(not Career.valid(broken),"a damaged career counts as none: %s" % str(broken).left(80))

func run() -> void:
	rules()
	L.install()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.reset_shift(false)
	game.shell.close_menu()
	if game.shell.settings.has_section("career"): game.shell.settings.erase_section("career") # what a stopped run left behind
	load("res://game/ui/role_day_ui.gd").show_list(game)
	press(L.t("Your career")+" · "+L.t("four jobs in one company"))
	press("Start as production operator")
	check(game.report_text.text.contains("Your goals for the day") and not game.report_text.text.contains("From your earlier jobs"),"the first job has no past")
	# Say nothing about the guard: the day opens no job, and can be played again.
	play_day([2,2,1])
	press("Your career")
	check(Page.read(game).jobs.size()==1 and game.report_text.text.contains("Another job opens when a day meets at least 2 of its 3 goals.") and not buttons().any(func(button): return button.text.begins_with("TEAM LEADER")),"a careless day opens no job")
	press("Play the day again")
	play_day([0,0,0])
	check(game.report_text.text.contains("Goals met: 3 of 3."),"the finished day says what it met")
	press("Your career")
	check(buttons().any(func(button): return button.text.begins_with("QUALITY INSPECTOR\nA step into another function")),"a job in another function is open too")
	press("TEAM LEADER")
	check(game.report_text.text.contains("From your earlier jobs\n• Ren remembers that you spoke up"),"the next day opens with what the player did before: "+game.report_text.text.left(400))
	check(game.shell.settings.get_value("career","state",{}).now=="team_leader","the career is kept with the settings")
	play_day(best("team_leader"))
	press("Your career")
	var help: Dictionary=Career.data().jobs.team_leader.help
	check(game.report_text.text.contains(help.prompt.en) and not buttons().any(func(button): return button.text.begins_with("SHIFT SUPERVISOR")),"the successor comes before the next job")
	press(help.options[0].text.en)
	press("SHIFT SUPERVISOR")
	check(game.report_text.text.contains("Sam has not forgotten that you took the time to teach them") and game.report_text.text.contains("Ren knows the assembly machine"),"both the lesson and the successor come back")
	play_day(best("shift_supervisor"))
	press("Your career")
	press(Career.data().jobs.shift_supervisor.help.options[0].text.en)
	press("PLANT MANAGER")
	play_day(best("plant_manager"))
	press("Your career")
	var told: String=game.report_text.text
	check(told.contains("You have reached the end of this career.") and told.contains("4. Plant manager") and told.contains("→ Plant manager: Sam has not forgotten how you talked about coming in late. When"),"the last page looks back on every job and what came of it: "+told)
	L.select_locale("es")
	Page.show_career(game)
	check(game.report_text.text.contains("4. Gerente de planta") and game.report_text.text.contains("Cumplido") and not game.report_text.text.contains("Met:"),"the career reads in Spanish: "+game.report_text.text.left(300))
	L.select_locale("en")
	Page.show_career(game)
	press("Start a new career")
	await settle()
	check(Page.read(game).jobs.size()==4,"a new career asks first")
	for dialog in root.find_children("*","ConfirmationDialog",true,false): if dialog.visible: dialog.confirmed.emit()
	await settle()
	check(Page.read(game).jobs.is_empty() and Page.read(game).now=="production_operator","and then starts again at the first job")
	comes_back()
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: career %d checks: promotion, a step aside, a successor, and earlier jobs that change later days." % checks)
	quit(1 if not failures.is_empty() else 0)

## For each thing carried over: a day that ends differently because of it, with the same choices.
## [the earlier job, the later one, what it is about, the choices]; measured by playing the later day both ways.
const TOLD=[["production_operator","team_leader","told_at_once",[0,0,0,0,1]],["quality_inspector","team_leader","voice_2",[0,0,0,0,1]],
	["team_leader","shift_supervisor","learner_ready",[0,0,1,1,0]],["team_leader","shift_supervisor","help",[1,1,1,1,0]],["team_leader","production_planner","setup_fixed",[2,2,1,1,1]],
	["shift_supervisor","production_planner","help",[2,1,1,1,1]],["shift_supervisor","plant_manager","help",[0,1,2,1]],["shift_supervisor","plant_manager","voice_3",[0,2,2,0]],
	["production_planner","plant_manager","",[0,2,2,2]]]
## Choices that win the later day whatever came before.
const WINS={"team_leader":[0,0,0,1,1],"shift_supervisor":[0,1,1,1,0],"production_planner":[2,2,2,1,1],"plant_manager":[2,2,0,1]}

func comes_back() -> void:
	var told: int=0
	for row in TOLD:
		var lines: Array=Career.data().carry.filter(func(line): return line.from==row[0] and row[1] in line.to and (row[2].is_empty() or line.get("fact","help")==row[2]))
		check(lines.size()==2,"%s leaves one of two things behind for %s: %s" % [row[0],row[1],row[2]])
		var ends: Array=lines.map(func(line): return RoleDay.play(row[1],row[3],false,line.setup).goals.map(func(goal): return goal.met))
		check(ends[0]!=ends[1],"the same choices end %s differently after another %s (%s): %s" % [row[1],row[0],row[2],ends])
		for line in lines:
			var day: Dictionary=RoleDay.play(row[1],WINS[row[1]],false,line.setup)
			check(day.valid and day.bare.is_empty() and day.goals.all(func(goal): return goal.met),"%s can still be won after: %s" % [row[1],line.text.en])
		told+=lines.size()
	check(told==Career.data().carry.reduce(func(sum,line): return sum+line.to.size(),0),"everything that is carried over is measured here")
