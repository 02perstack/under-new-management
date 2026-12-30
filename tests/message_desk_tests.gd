extends "res://tests/test_case.gd"
## #1600 (ACC-6113): messages of very different value, a filter by sender, and an evening list of what the filter kept away.
const Model=preload("res://game/sim/simulation.gd")
const Messages=preload("res://game/sim/message_desk.gd")
const Standards=preload("res://game/sim/standards_drift.gd")
const Problems=preload("res://game/sim/shift_problems.gd")
const Page=preload("res://game/ui/message_page.gd")
const L=preload("res://game/ui/localization.gd")
var game

func shop(run_seed: int=0):
	var model=Model.new()
	model.start_business(1,1)
	model.s.business.shift_problem={"seed":run_seed}
	model.s.business.shift=2
	model.s[Standards.KEY]={"lapses":[{"kind":3,"shift":1}],"checks":[],"failures":[]}
	Messages.open_shift(model)
	return model

func run_to(model, minute: int) -> void:
	while int(model.s.minute)<minute: model.tick()

func item(model, kind: String) -> Dictionary:
	var found: Array=Messages.book(model).items.filter(func(each): return each.kind==kind)
	return found[0] if not found.is_empty() else {}

func rules() -> void:
	var kinds: Array=Messages.KINDS.values()
	check(kinds.any(func(kind): return kind[1] and not kind[2]) and kinds.any(func(kind): return kind[2] and not kind[1]),"the mark of the sender does not say what matters")
	var worth: int=0
	var noise: int=0
	for run_seed in 20:
		var model=shop(run_seed)
		run_to(model,170)
		check(Messages.book(model).coming.is_empty() and model.validate_state(),"everything has arrived, and the state is valid")
		check(not item(model,"lapse").is_empty(),"somebody writes about the lapse that is there")
		var matters: int=Messages.book(model).items.filter(func(each): return Messages.KINDS[each.kind][2]).size()
		worth+=matters
		noise+=Messages.book(model).items.size()-matters
	check(noise>=worth*2 and worth>20,"most of it is noise, and something matters in every shift: %d %d" % [worth,noise])
	var none=shop()
	none.s.erase(Standards.KEY)
	run_to(none,170)
	check(item(none,"lapse").is_empty(),"nobody writes about a lapse that is not there")
	var first=Model.new()
	first.start_business(1,1)
	check(not first.s.has(Messages.KEY),"the first shift has no messages")
	first.s.business.authored_day=true
	Messages.open_shift(first)
	check(not first.s.has(Messages.KEY),"a role day has none")

## A message that matters does something real, and the promise it names is the one that moves.
func value() -> void:
	for run_seed in range(60):
		var model=shop(run_seed)
		run_to(model,170)
		var later: Dictionary=item(model,"later")
		if later.is_empty(): continue
		var due: int=int(model.s.jobs[int(later.about)].due)
		check(Messages.use(model,later)=="There is nothing left to do about this message.","a message must be read first")
		check(Messages.read(model,later).is_empty() and int(Messages.book(model).reads)==1,"reading costs one of the shift's looks")
		if not Messages.usable(model,later): continue
		Messages.use(model,later)
		check(int(model.s.jobs[int(later.about)].due)==due+Messages.LATER_MINUTES and not Messages.usable(model,later),"the customer's order gets its later time, once")
		break
	var crew=shop()
	run_to(crew,170)
	var lapse: Dictionary=item(crew,"lapse")
	Messages.read(crew,lapse)
	Messages.use(crew,lapse)
	check(Standards.open_lapses(crew).is_empty(),"the crew's message leads to the lapse")
	var campaign=Model.new()
	campaign.start_business(1,1,true)
	campaign.s.business.shift=6
	for station in campaign.s.stations: station.worked=50
	for worker in campaign.s.workers: worker.worked=50
	for run_seed in range(200):
		campaign.s.business.shift_problem={"seed":run_seed}
		var trouble: Dictionary=Problems.forecast(campaign)
		for kind in [["lorry","late"],["soon","rush"]]: check(Messages.subject(campaign,kind[0]).is_empty()==(trouble.get("kind","")!=kind[1]),"a warning comes only when the next shift has that trouble")

func filter() -> void:
	var model=shop()
	for sender in Messages.SENDERS: check(Messages.set_level(model,sender,"marked").is_empty(),"the filter can be set: "+sender)
	run_to(model,170)
	check(Messages.inbox(model).all(func(each): return Messages.KINDS[each.kind][1]),"only what is marked urgent comes through")
	var rest: Dictionary=Messages.evening(model)
	check(rest.kept.any(func(each): return each.kind=="lapse"),"the filter has kept away the one that mattered")
	check(Messages.read(model,rest.kept[0])=="Choose a message you have not read.","what was kept away cannot be read during the shift")
	var lines: String="\n".join(Page.evening_lines(model))
	check(lines.contains("Messages your filter kept away: %d." % rest.kept.size()) and lines.contains("somebody should look at how we do things here") and lines.contains(Standards.LAPSES[3][1]),"the evening shows what was kept away, and what it meant: "+lines)
	model.s.business.shift=3
	Messages.open_shift(model)
	check(Messages.level(model,"crew")=="marked" and Messages.book(model).items.is_empty(),"the filter stays for the next shift, the messages do not")
	check(Messages.set_level(model,"moon","all")=="Choose a sender and how much of it reaches you.","only real senders")
	var all=shop()
	run_to(all,170)
	for each in Messages.inbox(all).slice(0,Messages.READS): check(Messages.read(all,each).is_empty(),"there is time for four")
	if Messages.inbox(all).size()>Messages.READS: check(Messages.read(all,Messages.inbox(all)[Messages.READS])=="You have no time left for messages this shift.","and not for a fifth")
	for bad in [{},{"shift":1,"items":[{}],"reads":0,"filter":{},"coming":[]},{"shift":1,"items":[],"reads":0,"filter":{"moon":"all"},"coming":[]},{"shift":1,"items":[],"reads":9,"filter":{},"coming":[]}]:
		all.s[Messages.KEY]=bad
		check(not Messages.valid_state(all.s),"a damaged record is refused: "+str(bad))

func press(test: Callable, what: String) -> void:
	for node in game.report_links.get_children():
		if node is Button and not node.is_queued_for_deletion() and test.call(node):
			node.pressed.emit()
			return
	check(false,"no button: "+what)

func on_screen(locale: String, size: Vector2i) -> void:
	game.shell.settings.set_value("accessibility","locale",locale)
	game.shell.apply_settings()
	root.size=size
	game.running=false
	var model=game.model
	model.s.business.shift=2
	model.s[Standards.KEY]={"lapses":[{"kind":3,"shift":1}],"checks":[],"failures":[]}
	model.s[Messages.KEY]={"shift":2,"coming":[],"reads":0,"filter":{},"items":[
		{"kind":"lapse","who":"","about":3,"minute":0,"kept":false,"read":false,"done":false},
		{"kind":"mug","who":"","about":-1,"minute":0,"kept":true,"read":false,"done":false}]}
	game.alert_inbox.open_inbox()
	press(func(node): return node.text==L.f("Messages (%d unread)",[1]),"messages")
	for frame in 3: await process_frame
	check(root.gui_get_focus_owner() is Button and game.report_back.visible,"the keyboard starts on a button, and Back is there")
	check(not game.report_text.text.contains(L.t(Messages.KINDS.lapse[3])) and not game.report_text.text.contains(L.t(Messages.KINDS.mug[3])),"the list gives no message away: "+locale)
	press(func(node): return node.get_meta("message","")=="lapse","read")
	check(game.report_text.text.contains(L.t(Messages.KINDS.lapse[3])) and game.report_text.text.contains(L.t(Standards.LAPSES[3][1])),"it can be read: "+game.report_text.text)
	press(func(node): return node.text==L.t("Go and put it right together"),"use")
	check(Standards.open_lapses(model).is_empty() and game.report_text.text.contains(L.t("Done.")),"and acted on")
	press(func(node): return node.get_meta("sender","")=="office","filter")
	check(Messages.level(model,"office")=="marked","one press sets the filter a step stricter")
	game.operations_desk.go_and_see.open_evening()
	check(game.report_text.text.contains(L.t(Messages.KINDS.mug[3])),"the evening page shows what was kept away")
	if locale=="es": check(not game.report_text.text.contains("message") and not game.report_text.text.contains("filter"),"no English is left: "+game.report_text.text)

func run() -> void:
	L.install()
	L.select_locale("en")
	rules()
	value()
	filter()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 4: await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	await on_screen("en",Vector2i(1440,900))
	await on_screen("es",Vector2i(960,600))
	await on_screen("en",Vector2i(1920,1080))
	for failure in failures: printerr(failure)
	print(("PASS: message desk %d checks: ACC-6113" % checks) if failures.is_empty() else ("FAIL: message desk %d of %d checks failed" % [failures.size(),checks]))
	quit(0 if failures.is_empty() else 1)
