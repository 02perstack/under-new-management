extends RefCounted
## #1696: a web address that ends in ?lesson=<id> opens that lesson in place of the title screen. Anybody can write an
## address, so it only chooses from the lessons this game already lists: nothing of it is shown, kept or used as a path,
## and the shop behind the lesson is never autosaved (main.gd scratch).
const L=preload("res://game/ui/localization.gd")
const Scorm=preload("res://game/ui/scorm.gd")
const Cases=preload("res://game/sim/method_cases.gd")
const Module=preload("res://game/sim/method_module.gd")

## A learning package has chosen its lesson itself.
const ADDRESS="window.unmCase ? '' : (new URLSearchParams(window.location.search).get('lesson') || '')"
const UNKNOWN="This version of the game does not have the lesson in your link. Choose one here."

## The lesson a link opened, "" for none: its last page leads on with one step.
static var opened: String=""

static func launch(game) -> void:
	opened=""
	var id=Scorm.page(ADDRESS)
	if id is String and not id.is_empty(): open(game,id)

## "hazard/<id>", "case/<id>" or "module/<id>" for a lesson a player may open, "" for anything else.
static func key(id: String) -> String:
	var hazards=load("res://game/ui/plant_hazard_ui.gd")
	if not hazards.find_case(id,hazards.player_cases()).is_empty(): return "hazard/"+id
	if Cases.cases().has(id): return "case/"+id
	if Module.list().has(id):
		var loaded: Dictionary=Module.load_file(Module.DIR+id+".json")
		if not loaded.has("error") and loaded.module.kind!="framework_example": return "module/"+id # the example is for authors
	return ""

static func open(game, id: String) -> void:
	var lesson: String=key(id)
	if lesson.is_empty():
		game.shell.open_door("Learn")
		game.shell.message.text=L.t(UNKNOWN)
		return
	opened=id
	game.scratch=game.model
	game.shell.open_learning(load("res://game/ui/method_cases_ui.gd").opener(lesson))

static func next_caption() -> String: return L.t("Next: design a small floor")

static func go_on(game) -> void: load("res://game/ui/small_floor_ui.gd").start(game)

## On the last page of a lesson: the one next step, above every other link.
static func finish(game, id: String) -> void:
	if id==opened: game.session_panels.pin_report_action(game.report_link(next_caption(),func(): go_on(game)))
