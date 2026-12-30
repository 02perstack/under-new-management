extends "res://tests/test_case.gd"
## #1604 (ACC-6114): one slow change, its weak signs in the ordinary reports, and the trail at the end of the campaign.
const Model=preload("res://game/sim/simulation.gd")
const Change=preload("res://game/sim/slow_change.gd")
const GoAndSee=preload("res://game/ui/go_and_see.gd")
const L=preload("res://game/ui/localization.gd")
var game

func shop(run_seed: int=0):
	var model=Model.new()
	model.start_business(1,1)
	model.s.business.shift_problem={"seed":run_seed}
	return model

## Writes the orders of the coming shifts the way next_business_shift does, without playing them.
func pass_shifts(model, count: int) -> void:
	for at in count:
		model.s.business.shift=int(model.s.business.shift)+1
		var first: int=model.s.jobs.size()
		for slot in 8: model.s.jobs.append(model.new_order(first+slot,slot))
		model.configure_contract(first,8)
		Change.open_shift(model,first)

func rules() -> void:
	var early: int=0
	var late: int=0
	var asked: int=0
	for run_seed in 20:
		var model=shop(run_seed)
		pass_shifts(model,14)
		var rows: Array=Change.book(model).rows
		for row in rows:
			if int(row.shift)<Change.BEGINS: early+=int(row.count)
			if int(row.shift)>=13: late+=int(row.count)
			asked+=int(row.asked)
			check(int(row.shift)>=Change.BEGINS or (int(row.count) in [2,3] and not row.asked),"before it begins nothing is unusual: "+str(row))
		check(Change.valid_state(model.s),"the record is valid")
		check(model.s.jobs.all(func(job): return int(job.units)==2),"only the names on the orders change")
	check(early/40.0<3.1 and late/60.0>4.5,"the wanted product goes from under three to about five of eight: %.1f %.1f" % [early/40.0,late/60.0])
	check(asked>20 and asked<130,"now and then a customer asks: %d" % asked)
	for step in range(1,20): check(Change.percent(step+1)-Change.percent(step)<=Change.STEP_PERCENT,"no single shift gives it away")

func answer() -> void:
	var model=shop(5)
	check(Change.say(model,"product")=="There is not enough to go by yet.","not before there are orders to read")
	pass_shifts(model,5)
	var plain: int=int(model.s.jobs.filter(func(job): return job.name==Change.wanted(model)).back().price)
	check(Change.say(model,"product").begins_with("Noted.") and int(Change.book(model).named.shift)==6,"an answer is noted and not judged")
	check(Change.say(model,"hurry")=="Give your last answer a few shifts before you change it.","trying them all is no way to find out")
	pass_shifts(model,1)
	var better: Array=model.s.jobs.slice(-8).filter(func(job): return job.name==Change.wanted(model))
	check(better.all(func(job): return int(job.price)==roundi(plain*(100+Change.BETTER_PERCENT)/100.0)) and not better.is_empty(),"who named it sells the wanted product dearer: %d %s" % [plain,better.map(func(job): return job.price)])
	check(GoAndSee.trail(model).contains("You named it in shift 6, 2 shifts after it began."),"the trail says when")
	var wrong=shop(5)
	pass_shifts(wrong,5)
	Change.say(wrong,"hurry")
	pass_shifts(wrong,1)
	check(wrong.s.jobs.slice(-8).filter(func(job): return job.name==Change.wanted(wrong)).all(func(job): return int(job.price)==plain),"a wrong answer costs nothing and brings nothing")
	check(GoAndSee.trail(wrong).contains("The orders said something else."),"the trail says so")
	var silent=shop(5)
	pass_shifts(silent,8)
	var trail: String=GoAndSee.trail(silent)
	check(trail.contains("It began in shift 4") and trail.contains("You never said what you thought was changing."),"without an answer the trail is there as well")
	for row in Change.book(silent).rows: check(trail.contains("Shift %d: %d of 8 orders were for %s." % [int(row.shift),int(row.count),row.name]),"every shift is on the trail")
	for spared in ["authored","supported"]:
		var other=shop()
		if spared=="authored": other.s.business.authored_day=true
		else: other.s.business.difficulty=0
		pass_shifts(other,8)
		check(not other.s.has(Change.KEY),"no slow change here: "+spared)
	for bad in [{},{"rows":[{}]},{"rows":[],"named":{"shift":1,"answer":"moon"}},{"rows":[{"shift":1,"count":9,"of":8,"name":"x","asked":false}]}]:
		silent.s[Change.KEY]=bad
		check(not Change.valid_state(silent.s),"a damaged record is refused: "+str(bad))

## The hook in a real change of shift, with the chapter's own orders left alone.
func real_shift() -> void:
	var model=Model.new()
	model.start_business(1,1,true)
	model.s.business.shift=11
	while not model.shift_ended() and int(model.s.minute)<900: model.tick()
	model.next_business_shift()
	check(int(model.s.business.shift)==12 and int(Change.book(model).rows.back().shift)==12,"a real shift writes its row")
	var first: int=int(model.s.business.chapters.current.first_order)
	check(model.s.jobs[first].name!=Change.wanted(model) and model.s.jobs[first+1].name!=Change.wanted(model),"the chapter's own orders keep their names")
	check(model.validate_state(),"the whole state is valid")
	var said: Array=Change.report_counts(model)
	model.s.jobs.append(model.new_order(model.s.jobs.size(),0).merged({"name":"Grand Union Stores batch"},true))
	check(Change.report_counts(model)==said and not said.is_empty(),"an order that joins the book later, such as a large one (#1735), is not in the ordinary line: "+str(said))

func press(text: String) -> void:
	for node in game.report_links.get_children():
		if node is Button and not node.is_queued_for_deletion() and node.text==text:
			node.pressed.emit()
			return
	check(false,"no button: "+text)

func on_screen(locale: String, size: Vector2i) -> void:
	game.shell.settings.set_value("accessibility","locale",locale)
	game.shell.apply_settings()
	root.size=size
	var model=game.model
	model.s.erase(Change.KEY)
	model.s.business.shift=3
	pass_shifts(model,4)
	game.report_dialogs.show_report()
	await process_frame
	var wanted: String=L.job(Change.wanted(model))
	check(game.report_text.text.contains(L.f("Orders this shift: %s",[", ".join(Change.report_counts(model).map(func(row): return "%d × %s" % [row[1],L.job(row[0])]))])) and game.report_text.text.contains(wanted),"the ordinary shift report carries the sign: "+locale)
	check(not game.report_text.text.contains(L.t("THE SLOW CHANGE")),"and says nothing about it")
	game.operations_desk.open_desk()
	press(L.t("What is changing?"))
	for frame in 3: await process_frame
	check(root.gui_get_focus_owner() is Button and game.report_back.visible,"the keyboard starts on a button, and Back is there")
	press(L.t(GoAndSee.CHANGES.product))
	check(game.report_text.text.contains(L.f("In shift %d you said: %s.",[7,L.t(GoAndSee.CHANGES.product)])),"the answer is on the page")
	var trail: String=GoAndSee.trail(model)
	check(trail.contains(L.t("THE SLOW CHANGE")) and trail.contains(wanted),"the trail is written in the player's language")
	if locale=="es": check(not trail.contains("shift") and not trail.contains("orders") and not game.report_text.text.contains("changing"),"no English is left: "+trail)
	if not model.s.business.has("chapters"): model.Chapters.start(model,0)
	model.s.jobs[0].finished=100
	preload("res://game/ui/campaign_progress_ui.gd").show_ending(game)
	check(game.report_text.text.contains(trail),"the ending of the campaign shows it")

func run() -> void:
	L.install()
	L.select_locale("en")
	rules()
	answer()
	real_shift()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 4: await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	await on_screen("en",Vector2i(1440,900))
	await on_screen("es",Vector2i(960,600))
	await on_screen("en",Vector2i(1920,1080))
	for failure in failures: printerr(failure)
	print(("PASS: slow change %d checks: ACC-6114" % checks) if failures.is_empty() else ("FAIL: slow change %d of %d checks failed" % [failures.size(),checks]))
	quit(0 if failures.is_empty() else 1)
