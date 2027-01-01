extends "res://tests/test_case.gd"
## #1551: an assessed role day from a trainer's file. Built-in days written as files must load and play the same; a damaged, unknown or
## very large file is refused with a reason; practice and assessed days are told apart on every page and in the learner record.

const RoleDay=preload("res://game/sim/role_day.gd")
const DayPack=preload("res://game/sim/role_day_pack.gd")
const Days=preload("res://game/ui/role_day_ui.gd")
const Record=preload("res://game/sim/learner_record.gd")
const L=preload("res://game/ui/localization.gd")
const DAY="production_operator"

var game

func file(id: String, shown: bool=false) -> Dictionary:
	var day: Dictionary=RoleDay.roles()[id].duplicate(true)
	for source in day.research.sources: source.erase("url")
	day.play.erase("vary")
	day.erase("play_examples")
	return {"format":DayPack.FORMAT,"version":1,"id":id.replace("_","-"),"goals_shown":shown,"day":day}

func opened(value) -> Dictionary:
	return DayPack.parse(value if value is String else JSON.stringify(value))

func built_in_days() -> void:
	var tried: int=0
	for id in RoleDay.roles():
		if not RoleDay.roles()[id].has("moments"): continue
		tried+=1
		var found: Dictionary=opened(file(id))
		check(found.get("id","")=="assessed/"+id.replace("_","-"),"%s loads from a file: %s" % [id,found])
		if not found.has("id"): continue
		if id==DAY: check(RoleDay.play(found.id,[0,0,0]).counts==RoleDay.play(id,[0,0,0]).counts,"a day from a file runs like the built-in one")
	check(tried>40,"every playable day was tried: %d" % tried)
	RoleDay.assessed.clear()

func refused(why: String, change: Callable) -> void:
	var value: Dictionary=file(DAY)
	change.call(value)
	var found: Dictionary=opened(value)
	check(found.has("error") and RoleDay.assessed.is_empty(),"%s is refused and leaves nothing behind: %s" % [why,found])
	L.select_locale("es")
	check(L.t(str(found.get("error","")))!=str(found.get("error","")),why+" is explained in Spanish")
	L.select_locale("en")

func refusals() -> void:
	for text in ["","{ not a day","[]","null","{}"]: check(opened(text).has("error"),"a damaged file is refused: "+text)
	check(opened(" ".repeat(DayPack.Pack.MAX_BYTES+1)).error=="The file is larger than 2 MB.","a very large file is refused before it is read")
	var first=func(f): return f.day.moments[0].options[0]
	refused("another format",func(f): f.format="work-in-motion-content-pack")
	refused("a later version",func(f): f.version=2)
	refused("an extra key",func(f): f.extra=1)
	refused("an unsafe id",func(f): f.id="../day")
	refused("a script",func(f): f.day.play.setup.script="x")
	refused("a web address",func(f): f.day.title.en="https://example.com")
	refused("a day without decisions",func(f): f.day.moments=[])
	refused("a decision with one option",func(f): f.day.moments[0].options=[first.call(f)])
	refused("an unknown action",func(f): first.call(f)["do"]=[{"do":"delete_everything"}])
	refused("an action of another shape",func(f): first.call(f)["do"]=[{"do":"pause_machine","minutes":{"a":1}}])
	refused("a machine that does not exist",func(f): first.call(f)["do"]=[{"do":"pause_machine","station":40,"minutes":31}])
	refused("a role nobody has",func(f): first.call(f)["do"]=[{"do":"act","role":"king","action":"stop_work","target":2}])
	refused("a huge number",func(f): f.day.play.length=1e12)
	refused("an unknown setup",func(f): f.day.play.setup.cheat=1)
	refused("a broken site",func(f): f.day.play.setup.scenario={"stations":[]})
	refused("an unknown measure",func(f): f.day.play_goals[0].fact="nothing")
	refused("a text without Spanish",func(f): f.day.title.erase("es"))
	refused("a best course that loses",func(f): f.day.play_best=[2,0,0])
	refused("a best course that does not exist",func(f): f.day.play_best=[9,0,0])
	refused("a choice that adds decisions",func(f): first.call(f).moments=[7])
	refused("a choice that sets goals",func(f): first.call(f).play_goals="x")
	refused("a day with versions",func(f): f.day.play.vary=[])
	for key in RoleDay.roles()[DAY]: for wrong in [null,7,"x",[7],{"a":7}]:
		var value: Dictionary=file(DAY)
		if not value.day.has(key): continue
		value.day[key]=wrong
		opened(value) # any part may be of the wrong kind: a script error here fails the run
	for wrong in [null,7,"x",[7],{"a":7}]: # #1552: a file cannot join answers; what it says about that is left out
		var value: Dictionary=file(DAY)
		value.day.moments[0].apart=wrong
		value.day.moments[0].ask=wrong
		value.day.moments[0].quiet=wrong
		value.day.play_goals_open=wrong
		first.call(value).join=wrong
		var found: Dictionary=opened(value)
		check(found.has("id") and not RoleDay.entry_for(found.id).moments[0].keys().any(func(key): return key in ["apart","ask","quiet"]) and not RoleDay.entry_for(found.id).moments[0].options[0].has("join"),"joined answers of a file are plain answers: %s" % [found])
	RoleDay.assessed.clear()
	for key in file(DAY).day.play: for wrong in [null,"x",[7],{"a":7}]:
		var value: Dictionary=file(DAY)
		value.day.play[key]=wrong
		opened(value)
	RoleDay.assessed.clear()
	var claimed: Dictionary=file(DAY)
	claimed.day.review={"status":"reviewed"}
	check(RoleDay.entry_for(opened(claimed).id).review.status==RoleDay.UNCHECKED,"a file cannot claim a review")
	RoleDay.assessed.clear()

func text() -> String:
	return game.report_text.text+game.session_panels.report_header.text

func foot_text() -> String:
	return " ".join(game.session_panels.story.find_children("*","Label",true,false).map(func(label): return label.text)).to_lower()

func press(label: String) -> void:
	for node in game.report_links.get_children():
		if node is Button and not node.is_queued_for_deletion() and node.text==label:
			node.pressed.emit()
			return
	check(false,"no button "+label)

func on_screen(spanish: bool) -> void:
	var goals: String=RoleDay.text(RoleDay.roles()[DAY].play_goals[0].text,spanish)
	Days.show_start(game,DAY)
	check(text().contains(L.t("This is a practice day. Its answers are public, and it is never kept as assessed.")) and text().contains(goals),"#1816: a built-in day says that it is practice")
	Days.show_day(game,DAY,[])
	check(foot_text().contains(L.t("practice day")),"#1816: a built-in day says so while it is played: "+foot_text())
	Days.show_area(game,Days.AREAS[0])
	check(game.report_links.get_children().any(func(node): return node is Button and node.text==L.t("Open an assessed day from a trainer's file…")),"#1812: the page of an area offers to open a file")
	Days.open_assessed(game,Days.AREAS[0],{"text":"{ broken"})
	check(text().contains(L.t(Days.AREAS[0][0])) and RoleDay.assessed.is_empty(),"#1812: a refused file opens nothing: "+text().left(300)+str(RoleDay.assessed.keys()))
	for shown in [true,false]:
		Days.open_assessed(game,Days.AREAS[0],{"text":JSON.stringify(file(DAY,shown))})
		check(text().contains(L.t("This is an assessed day from a trainer's file. Your result is kept as assessed in your learner record.")),"#1816: the start says that the day is assessed")
		check(text().contains(goals)==shown,"#1816: the goals are shown in advance only when the trainer allows it")
	var id: String=RoleDay.assessed.keys()[0]
	var picks: Array=[0,0,0]
	Days.show_day(game,id,[])
	check(text().contains(L.t("assessed day").to_upper()) and foot_text().contains(L.t("assessed day")) and not text().contains(goals),"#1816: so does the day, without its goals")
	for moment in picks.size(): press(RoleDay.text(RoleDay.roles()[DAY].moments[moment].options[0].text,spanish))
	check(text().contains(L.t("assessed day").to_upper()),"#1816: and its result")
	press(L.t("Skip this question"))
	check(text().contains(goals),"the result tells the goals")
	check(not game.report_links.get_children().any(func(node): return node is Button and not node.is_queued_for_deletion() and node.text==L.t("Play the day again")),"an assessed day does not offer another try at its end")
	var record=Record.new()
	record.load_record()
	var kept: Dictionary=record.data.attempts[-1].lesson
	check(kept.id==id and kept.use=="assessed","#1816: the learner record keeps the kind: "+str(kept))
	Days.keep(game,DAY,picks,false)
	record.load_record()
	check(record.data.attempts[-1].lesson.use=="practice","#1816: a built-in day is kept as practice")
	for change in [["use","assessed"],["id","assessed/x"]]:
		var forged: Dictionary=record.data.duplicate(true)
		forged.attempts[-1].lesson[change[0]]=change[1]
		check(not Record.validate(forged).is_empty(),"#1816: practice cannot be passed off as assessed by its "+change[0])
	RoleDay.assessed.clear()

func run() -> void:
	L.install()
	built_in_days()
	refusals()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 4: await process_frame
	game.shell.close_menu()
	for locale in ["en","es"]:
		L.select_locale(locale)
		on_screen(locale=="es")
	L.select_locale("en")
	game.queue_free()
	await process_frame
	if failures.is_empty(): print("PASS: role day pack %d checks: days from a trainer's file, refused files, and practice and assessed days told apart." % checks)
	else: print("FAIL: %d of %d role day pack checks failed." % [failures.size(),checks])
	quit(int(not failures.is_empty()))
