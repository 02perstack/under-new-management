extends RefCounted
## #1697: a case that begins in the customer's workplace (Training/cases/customer-visit.json). The order, a short visit where the
## learner watches what people do, three choices for the design, and what follows from them. Nothing is saved: the moments watched
## and the choices live only in the buttons of the page.
const L=preload("res://game/ui/localization.gd")
const Text=preload("res://game/sim/module_text.gd")
const Lessons=preload("res://game/ui/lesson_list.gd")
const FILE="res://Training/cases/customer-visit.json"

static func file() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FILE))

static func say(words: Dictionary) -> String:
	return Text.pick(words,"es" if L.spanish() else "en")

static func page(game, lines: Array) -> void:
	lines.append(Lessons.page_badge()+" "+L.t("The shop and its people are invented."))
	game.report_text.text="\n\n".join(lines)
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()

static func begin(game) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILE")
	game.session_panels.report_header.text=L.t("A visit before the design").to_upper()
	game.report_text.set_meta("story",true)

## The order, before anything is seen.
static func show(game) -> void:
	begin(game)
	game.report_link(L.t("Go to the customer's workplace"),func(): visit(game,[])).name="Visit"
	game.report_link(L.t("Make it as ordered"),func():
		begin(game)
		game.report_link(L.t("Go back to the order"),func(): show(game)).name="Back"
		page(game,[say(file().as_ordered)])).name="AsOrdered"
	page(game,[say(file().order)])

static func watched(data: Dictionary, seen: Array) -> Array:
	return seen.map(func(at): return say(data.moments[at].name)+"\n"+say(data.moments[at].see))

static func visit(game, seen: Array) -> void:
	var data: Dictionary=file()
	var left: int=int(data.visits)-seen.size()
	begin(game)
	var lines: Array=[say(data.order)]
	if left==0:
		lines.append(L.t("The visit is over. Now decide what to make."))
		game.report_link(L.t("Design the product"),func(): design(game,seen,[])).name="Design"
	else:
		lines.append(L.t("You can watch one more moment.") if left==1 else L.f("You can watch %d moments. Watch what people do.",[left]))
		for i in data.moments.size():
			var at: int=i
			if not at in seen: game.report_link(say(data.moments[at].name),func(): visit(game,seen+[at])).name="Moment%d" % at
	lines.append_array(watched(data,seen))
	page(game,lines)

static func design(game, seen: Array, picks: Array) -> void:
	var data: Dictionary=file()
	var number: int=picks.size()
	if number==data.questions.size():
		result(game,data,seen,picks)
		return
	var question: Dictionary=data.questions[number]
	begin(game)
	for i in Text.mixed(question.options.size(),["visit",number]):
		var pick: int=i
		game.report_link(say(question.options[pick].text),func(): design(game,seen,picks+[pick])).name="Pick%d" % pick
	page(game,[L.f("Part %d of %d of the design",[number+1,data.questions.size()]),say(question.prompt)]+watched(data,seen))

## A part follows from the visit when it fits and a moment that shows why was watched.
static func follows(question: Dictionary, pick: int, seen: Array) -> bool:
	return question.options[pick].get("because",[]).any(func(at): return int(at) in seen)

static func result(game, data: Dictionary, seen: Array, picks: Array) -> void:
	begin(game)
	var count: int=range(picks.size()).filter(func(i): return follows(data.questions[i],picks[i],seen)).size()
	var lines: Array=[L.t("One of the three parts follows from what you saw.") if count==1 else L.f("%d of the three parts follow from what you saw.",[count]),L.t("A month later:")]
	for i in picks.size():
		var question: Dictionary=data.questions[i]
		var option: Dictionary=question.options[picks[i]]
		var shows: Array=question.options.filter(func(one): return one.has("because"))[0].because
		var named: String=", ".join(shows.map(func(at): return say(data.moments[int(at)].name)))
		var note: String
		if follows(question,picks[i],seen): note=L.f("You saw why: %s.",[", ".join(shows.filter(func(at): return int(at) in seen).map(func(at): return say(data.moments[int(at)].name)))])
		elif option.has("because"): note=L.f("This helps, but it was a guess: you did not watch %s.",[named])
		else: note=L.f("Watch again what happens here: %s.",[named])
		lines.append("%s %s\n%s %s" % [say(question.prompt),say(option.text),say(option.after),note])
	lines.append(L.t("The order named a size. Nobody in the shop said what they needed: it was in what they did. Before you make something else than was ordered, show the customer what you saw and agree it together."))
	game.report_link(L.t("Visit again"),func(): show(game)).name="Again"
	page(game,lines)
