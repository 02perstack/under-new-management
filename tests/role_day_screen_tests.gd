extends "res://tests/test_case.gd"
## ACC-3300 (#452): the shared role-day screen. A day is decision moments over the one simulation; the player's
## choices change what is measured, and the screen plays it in English and Spanish.

const RoleDay=preload("res://game/sim/role_day.gd")
const Ui=preload("res://game/ui/role_day_ui.gd")
const RoleDayCase=preload("res://tests/role_day_case.gd")
const L=preload("res://game/ui/localization.gd")
const RoleDayUi=preload("res://game/ui/role_day_ui.gd")
const ID="production_operator"
const SAFE=[0,0,0]     # stop and tell, keep it off, say what you saw
const CARELESS=[2,2,1] # say nothing, leave it, "it is probably fine"

var game

func press(text: String) -> bool:
	for found in game.report_panel.find_children("*","Button",true,false):
		if found.is_visible_in_tree() and found.text==text:
			found.pressed.emit()
			return true
	check(false,"the player sees the choice: "+text+" in "+game.report_text.text.left(200))
	return false

func run() -> void:
	L.install()
	L.select_locale("es")
	check(RoleDayUi.seen("Assembly, Inspection")==L.t("Assembly")+", "+L.t("Inspection") and L.t("Assembly")!="Assembly","a list of machines is in Spanish: "+RoleDayUi.seen("Assembly, Inspection"))
	check(RoleDayUi.seen("")=="—","an empty value shows a dash")
	L.select_locale("en")
	var safe: Dictionary=RoleDay.play(ID,SAFE)
	var careless: Dictionary=RoleDay.play(ID,CARELESS)
	var waited: Dictionary=RoleDay.play(ID,[1,2,0])
	check(safe.done and careless.done and safe.valid and careless.valid,"both days finish and leave a valid state")
	check(not RoleDay.play(ID,[]).done and RoleDay.play(ID,[]).options.size()==3,"the day opens on a real choice")
	check(safe.counts.exposed_minutes==0 and careless.counts.exposed_minutes>0,"choices change who works beside the guard: %d / %d" % [safe.counts.exposed_minutes,careless.counts.exposed_minutes])
	check(waited.counts.exposed_minutes>0 and waited.counts.exposed_minutes<careless.counts.exposed_minutes,"told but left running is better than silence: %d / %d" % [waited.counts.exposed_minutes,careless.counts.exposed_minutes])
	for first in 3:
		for second in 3:
			for third in 2:
				var path: Dictionary=RoleDay.play(ID,[first,second,third])
				check(path.done and path.valid and (first==0 or not path.goals.all(func(goal): return goal.met)),"only stopping it at once can meet every goal: %s %s" % [[first,second,third],path.counts])
	check(safe.counts.held_minutes>0 and safe.counts.held_minutes<60,"stopping costs time, and the fix gives the machine back: %d" % safe.counts.held_minutes)
	check(safe.goals.all(func(goal): return goal.met),"the safe day meets every goal: "+str(safe.goals))
	check(careless.goals.all(func(goal): return not goal.met),"saying nothing meets none: "+str(careless.goals))
	var override: Dictionary=RoleDay.play(ID,[0,1,1])
	check(override.counts.restarts==0 and override.refusals.any(func(line): return line.contains("Restart needs")),"the operator cannot restart it: "+str(override.log))
	check(RoleDay.play(ID,SAFE,true).debrief!=safe.debrief,"the debrief has Spanish")
	check(safe.debrief.find("{")<0,"no unfilled placeholder: "+safe.debrief)
	for role in RoleDay.roles():
		for problem in RoleDay.problems(role,RoleDay.roles()[role]): check(false,problem)

	var placed: Array=[]
	for area in Ui.AREAS: placed.append_array(area[1])
	for role in RoleDay.roles(): check(placed.count(role)==1,"ACC-3860: %s is in exactly one area of the business" % role)
	var played: Array=[]
	for suite in RoleDayCase.SUITES:
		var days: Array=RoleDayCase.days(suite)
		check(not days.is_empty(),"the %s suite has days to play" % suite)
		played.append_array(days)
		check(ResourceLoader.exists("res://tests/role_day_%s_tests.gd" % suite),"the %s days have a suite" % suite)
	for area in Ui.AREAS: for day in Ui.playable(RoleDay.roles(),area): check(played.count(day)==1,"the %s day is played by exactly one suite" % day)

	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 4: await process_frame
	for locale in ["en","es"]:
		game.shell.settings.set_value("accessibility","locale",locale)
		game.shell.store_settings()
		game.shell.apply_settings()
		game.shell.open_title()
		check(L.spanish()==(locale=="es"),"the game is in "+locale)
		game.shell.open_door("Learn")
		for i in 4: await process_frame
		var door: Array=game.shell.menu_box.find_children("*","Button",true,false).filter(func(found): return found.text.begins_with(L.t("Role days (draft, not reviewed)")))
		check(door.size()==1,"the Learn door offers role days in "+locale)
		if door.is_empty(): break
		door[0].pressed.emit()
		for i in 4: await process_frame
		var spanish: bool=locale=="es"
		var floor_before: Dictionary=game.model.s.duplicate(true)
		press(L.t("On the shop floor"))
		for i in 4: await process_frame
		press(RoleDay.text(RoleDay.roles()[ID].title,spanish))
		for moment in SAFE.size():
			await process_frame
			press(RoleDay.text(RoleDay.roles()[ID].moments[moment].options[SAFE[moment]].text,spanish))
		for i in 4: await process_frame
		var shown: String=game.report_text.text
		check(shown.contains(RoleDay.play(ID,SAFE,spanish).debrief) and shown.contains(L.f("Goals met: %d of %d. Your best: %d.",[3,3,3])),"the result is on screen in %s: %s" % [locale,shown.left(400)])
		check(shown.contains(L.t("No person who does this job has checked this day.")),"the screen says it is unchecked, in "+locale)
		check(game.model.s==floor_before,"the player's own floor is untouched")
		if spanish: check(not shown.contains("Goals met") and not shown.contains("What happened"),"no English left: "+shown.left(400))
		press(L.t("Play the day again"))
		for moment in CARELESS.size():
			await process_frame
			press(RoleDay.text(RoleDay.roles()[ID].moments[moment].options[CARELESS[moment]].text,spanish))
		check(game.report_text.text.contains(L.f("Goals met: %d of %d. Your best: %d.",[0,3,3])),"a worse replay keeps the best: "+game.report_text.text.left(200))
		for i in 4: await process_frame
		press(L.t("All role days"))
		for i in 4: await process_frame
		check(game.report_text.text.contains(L.f("%s: %d played of %d",[L.t("On the shop floor"),1,Ui.playable(RoleDay.roles(),Ui.AREAS[0]).size()])),"ACC-3860: the first page counts the jobs already played: "+game.report_text.text)
		press(L.t("On the shop floor"))
		for i in 4: await process_frame
		check(game.report_text.text.contains(L.f("Your best: %d of %d goals.",[3,3])),"ACC-3860: the area shows the best result of each job")
		# ACC-4320: in a small window the story stays on the page, once and in full; an ordinary page still folds its details.
		var window: Vector2i=root.size
		for small in [Vector2i(960,600),Vector2i(844,390)]:
			root.size=small
			for i in 4: await process_frame
			Ui.show_day(game,ID,[])
			for i in 4: await process_frame
			var fold: Button=game.report_panel.find_child("DetailToggle",true,false)
			var story: String=RoleDay.play(ID,[],spanish).prompt
			check(game.report_text.is_visible_in_tree() and not fold.visible and game.report_text.text.contains(story),"the whole story is on the page at %s in %s" % [small,locale])
			check(not game.session_panels.briefing.get_children().any(func(part): return part is Label and part.text.ends_with("…")),"no cut copy of the story stands above it at %s in %s" % [small,locale])
			game.show_report()
			for i in 4: await process_frame
			check(fold.visible,"the shift report still folds its details at %s in %s" % [small,locale])
		root.size=window
		for i in 4: await process_frame
		game.report_panel.hide()
	game.queue_free()
	await process_frame
	if failures.is_empty():
		print("PASS: role day screen %d checks: choices change measured exposure and stopped time; English and Spanish play-through." % checks)
		quit(0)
	else:
		print("FAIL: %d of %d role day screen checks failed." % [failures.size(),checks])
		quit(1)
