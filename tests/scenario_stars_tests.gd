extends "res://tests/test_case.gd"
## #223/#225: stars come from measured on-time orders, cash and first-pass waste; the best is kept per scenario and
## version, shown on the scenario card, and never shown in workshop cases.
const Stars=preload("res://game/sim/scenario_stars.gd")
const StarsUi=preload("res://game/ui/scenario_stars_ui.gd")
const L=preload("res://game/ui/localization.gd")

func finish(model, late: int, cash: int, checks: int, passes: int) -> void:
	model.s.completed=3
	model.s.late=late
	model.s.cash=float(cash)
	model.s.quality={"first_checks":checks,"first_passes":passes,"rework_minutes":0}

func run() -> void:
	L.install()
	L.select_locale("en")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	DirAccess.remove_absolute(Stars.PATH)
	game.start_casual_factory("Lean Start")
	await process_frame
	var model=game.model
	check(Stars.applies(model) and Stars.stars(model)==0 and not Stars.finished(model),"an unfinished scenario earns no stars")
	finish(model,0,2100,10,10)
	check(Stars.stars(model)==3,"on time, cash over $2,000 and clean first pass earn three stars")
	var text: String=StarsUi.summary(model)
	check(text.contains("★★★") and text.contains("need 3") and text.contains("$2,000") and text.contains("90%"),"every star shows its threshold: "+text)
	finish(model,1,2100,10,10)
	check(Stars.stars(model)==2 and not Stars.criteria(model)[0].earned,"one late order loses the on-time star only")
	finish(model,0,1900,10,10)
	check(Stars.stars(model)==0 and not Stars.criteria(model)[1].earned and Stars.criteria(model)[0].earned,"G-154 cash is the goal of Lean Start, so without it no star counts")
	check(StarsUi.summary(model).contains("once the goal is met"),"the summary says why there are no stars: "+StarsUi.summary(model))
	finish(model,0,2100,10,8)
	check(Stars.stars(model)==2 and not Stars.criteria(model)[2].earned,"80% first pass loses the waste star only")
	finish(model,0,2100,0,0)
	check(not Stars.criteria(model)[2].earned,"waste is not rated when nothing was checked")
	# Personal best: kept per scenario and version, never lowered.
	var path="user://stars_test.cfg"
	DirAccess.remove_absolute(path)
	finish(model,1,2100,10,10)
	check(Stars.record(model,path) and Stars.best(model.s.workplace.name,path)==2,"a first result becomes the best")
	finish(model,0,1900,10,8)
	check(not Stars.record(model,path) and Stars.best(model.s.workplace.name,path)==2 and Stars.stars(model)==0,"a worse result leaves the best alone")
	finish(model,0,2100,10,10)
	check(Stars.record(model,path) and Stars.best(model.s.workplace.name,path)==3,"a better result raises it")
	var other=ConfigFile.new()
	other.set_value(model.s.workplace.name,"stars_0.deadbeef",3)
	other.save("user://stars_other.cfg")
	check(Stars.best(model.s.workplace.name,"user://stars_other.cfg")==0,"a best from other rules or an edited case does not count")
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute("user://stars_other.cfg")
	# The card on the Casual Factory page.
	Stars.record(model)
	game.shell.open_casual_start()
	var cards=game.shell.menu_box.find_children("*","Button",true,false)
	check(cards.any(func(card): return card.text.begins_with("Lean Start") and card.text.contains("Best stars: ★★★")),"the scenario card shows the best")
	check(cards.any(func(card): return card.text.begins_with("Express Orders") and card.text.contains("No stars yet.")),"a scenario with no result says so")
	# The shift report shows the stars for a finished casual scenario.
	game.show_report()
	check(game.report_text.text.contains("Stars ★★★"),"the report shows the stars")
	DirAccess.remove_absolute(Stars.PATH)
	# Workshop cases never show ratings.
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/fit-check.json")).is_empty(),"a workshop case starts")
	finish(game.model,0,99999,10,10)
	check(not Stars.applies(game.model) and not Stars.finished(game.model),"workshops are not rated")
	game.show_report()
	check(not game.report_text.text.contains("Stars"),"the workshop report has no stars")
	if failures.is_empty():
		print("PASS: stars from on-time orders, cash and waste with thresholds; best kept per scenario and version; hidden in workshops.")
		quit()
	else:
		print("FAIL: %d of %d scenario star checks failed." % [failures.size(),checks])
		quit(1)
