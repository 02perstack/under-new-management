extends "res://tests/test_case.gd"
## #1611 (ACC-6116): small lapses from the standards add up over about thirty shifts until a machine fails; a routine check finds
## the oldest one in time and is rewarded; the failure and the page name the shift in which the drift began.
const Model=preload("res://game/sim/simulation.gd")
const Standards=preload("res://game/sim/standards_drift.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const L=preload("res://game/ui/localization.gd")
var game

func shop(run_seed: int=0, difficulty: int=1):
	var model=Model.new()
	model.start_business(1,difficulty)
	model.s.business.shift_problem={"seed":run_seed}
	return model

## Opens shifts one after another without playing them; `every` shifts somebody checks the standards.
func pass_shifts(model, count: int, every: int=0) -> void:
	for at in count:
		model.s.business.shift=int(model.s.business.shift)+1
		model.s.stations[0].erase("broken") # repaired as soon as it fails, so only the count of failures matters here
		Standards.open_shift(model)
		if every>0 and int(model.s.business.shift)%every==0:
			model.s.workers[2].job=-1
			model.s.workers[2].erase("incident_absences")
			Standards.check(model,2)

func rules() -> void:
	var failed_at: Array=[]
	for run_seed in 40:
		var model=shop(run_seed)
		var before: Dictionary=model.s.stations[0].duplicate(true)
		while Standards.book(model).get("failures",[]).is_empty() and int(model.s.business.shift)<120:
			check(model.s.stations.all(func(station): return not station.get("broken",false)) and model.s.stations[0]==before,"a lapse alone does no harm")
			model.s.business.shift=int(model.s.business.shift)+1
			Standards.open_shift(model)
		var failure: Dictionary=Standards.book(model).failures[0]
		failed_at.append(int(failure.shift)-int(failure.began))
		check(failure.count==Standards.BREAKS_AT and model.s.stations.any(func(station): return station.get("broken",false)),"seven small lapses together stop a machine")
		check(int(failure.began)==int(Standards.book(model).lapses[0].shift),"it names the shift in which the first lapse began")
		check(model.s.event_history.any(func(entry): return str(entry.text).contains("No single cause: 7 small lapses had added up since shift %d." % int(failure.began))),"and so does the event log")
		check(Standards.valid_state(model.s) and Standards.open_lapses(model).is_empty(),"after the failure the crew goes through every standard")
	var mean: float=failed_at.reduce(func(sum,each): return sum+each,0)/float(failed_at.size())
	check(mean>20.0 and mean<34.0,"from the first lapse to the failure pass about thirty shifts: %.1f %s" % [mean,failed_at])

func checks_help() -> void:
	for run_seed in 10:
		var watched=shop(run_seed)
		pass_shifts(watched,60,3)
		var left=shop(run_seed)
		pass_shifts(left,60)
		check(Standards.book(watched).get("failures",[]).size()<Standards.book(left).get("failures",[]).size(),"a check every third shift prevents a failure: seed %d" % run_seed)
	var model=shop(3)
	while Standards.open_lapses(model).size()<2:
		model.s.business.shift=int(model.s.business.shift)+1
		Standards.open_shift(model)
	model.s.workers[2].job=-1
	var oldest: int=int(Standards.open_lapses(model)[0].shift)
	var voice: int=int(Talk.state_for(model,2).voice)
	var said: String=Standards.check(model,2)
	check(said.contains("found a small lapse from shift %d" % oldest) and Standards.open_lapses(model).size()==1,"the oldest lapse is found first: "+said)
	check(int(Talk.state_for(model,2).voice)==voice+Standards.VOICE,"the person who found it is thanked")
	check(not model.within_worker_calendar(model.s.workers[2]),"the check takes the person away for its minutes")
	check(Standards.check(model,1)=="The standards were checked this shift." and Standards.book(model).checks.size()==1,"once a shift")
	model.s.business.shift=int(model.s.business.shift)+1
	model.s.workers[1].job=-1
	Standards.check(model,1)
	model.s.business.shift=int(model.s.business.shift)+1
	model.s.workers[0].job=-1
	check(Standards.check(model,0).ends_with("everything is done as agreed."),"a check that finds nothing says so")
	check(Standards.valid_state(model.s),"the record is valid")

func spared() -> void:
	for case in ["supported","authored","casual"]:
		var model=shop(0,0 if case=="supported" else 1)
		if case=="authored": model.s.business.authored_day=true
		if case=="casual": model.s.casual_factory=true
		pass_shifts(model,60)
		check(not model.s.has(Standards.KEY),"no drift here: "+case)
	var broken: Dictionary=shop().s
	for bad in [{},{"lapses":[{"kind":99,"shift":1}],"checks":[],"failures":[]},{"lapses":[{"kind":1,"shift":9}],"checks":[],"failures":[]},{"lapses":[],"checks":[{"shift":1,"who":3,"found":0}],"failures":[]}]:
		broken.standards=bad
		check(not Standards.valid_state(broken),"a damaged record is refused: "+str(bad))

## The hook: a real shift is played to its end, and the next one opens with the draw of its number.
func real_shift() -> void:
	for run_seed in range(200):
		if not preload("res://game/sim/draws.gd").chance(Standards.LAPSE_PERCENT/100.0,run_seed,"standard_lapse","shift",2): continue
		var model=shop(run_seed)
		while not model.shift_ended() and int(model.s.minute)<900: model.tick()
		var opened: String=model.next_business_shift()
		check(Standards.open_lapses(model).size()==1 and int(Standards.open_lapses(model)[0].shift)==2,"the second shift opens with its first lapse: "+opened)
		check(model.validate_state(),"the whole state is valid")
		var copy=Model.new()
		copy.s=JSON.parse_string(JSON.stringify(model.s))
		check(Standards.valid_state(copy.s),"also after saving and loading")
		return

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
	game.model.s.erase(Standards.KEY)
	game.model.s.business.shift=9
	game.model.s[Standards.KEY]={"lapses":[{"kind":1,"shift":3},{"kind":4,"shift":5}],"checks":[],"failures":[{"shift":8,"began":2,"count":7,"station":"Assembly"}]}
	var worker: Dictionary=game.model.s.workers[2]
	worker.job=-1
	worker.erase("incident_absences")
	game.operations_desk.open_desk()
	press(L.t("Routine check of the standards"))
	for frame in 3: await process_frame
	check(game.report_text.text.contains(L.f("Shift %d: %s failed. The drift had begun in shift %d, %d shifts earlier.",[8,L.dynamic("Assembly"),2,6])),"the page shows when the drift began: "+locale)
	check(not game.report_text.text.contains(L.t(Standards.LAPSES[1][1])),"an open lapse is not given away")
	check(root.gui_get_focus_owner() is Button and game.report_back.visible,"the keyboard starts on a button, and Back is there")
	press(L.f("%s checks the standards (%d minutes)",[str(worker.name),Standards.CHECK_MINUTES]))
	await process_frame
	check(game.report_text.text.contains(L.f("%s Began in shift %d, put right in shift %d.",[L.t(Standards.LAPSES[1][1]),3,9])),"what was found is listed with the shift it began in: "+game.report_text.text)
	if locale=="es": check(not game.report_text.text.contains("shift") and not game.report_text.text.contains("lapse"),"no English is left")
	press(L.t("Safety and quality desk"))

func run() -> void:
	L.install()
	L.select_locale("en")
	rules()
	checks_help()
	spared()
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
	print(("PASS: standards drift %d checks: ACC-6116" % checks) if failures.is_empty() else ("FAIL: standards drift %d of %d checks failed" % [failures.size(),checks]))
	quit(0 if failures.is_empty() else 1)
