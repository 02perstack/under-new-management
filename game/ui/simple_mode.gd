extends RefCounted
## #220, G-220: the guided simple mode. It hides the desks in the Menu, optional controls (Products, Shift plan, Fork baseline, the Lenses, Undo and Redo tools and the two fastest speeds)
## and adds a one-line next-step prompt. It never hides hazards, badges, Business or Review, and it changes nothing in the
## model, the Ghost or the guide step: it only sets control visibility and one label.
const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const HIDDEN=["Products","Shift plan","Save a Ghost"]

static func enabled(game) -> bool:
	return bool(game.shell.settings.get_value("interface","simple_mode",false))

static func set_enabled(game, on: bool) -> void:
	game.shell.settings.set_value("interface","simple_mode",on)
	game.shell.store_settings()
	game.layout_floor_toolbar() # restores every control, then apply() hides the optional ones again

static func toggle(game) -> void:
	set_enabled(game,not enabled(game))

const HIDDEN_TOOLS=["Lenses","Undo","Redo"]

## Called from layout_floor_toolbar after the HUD has laid out everything visible.
static func apply(game) -> void:
	if game.simple_prompt==null or game.hud==null: return
	var simple: bool=enabled(game)
	for control in game.optional_toolbar:
		if simple and control.get_meta("source_text","") in HIDDEN: control.visible=false
	for tool in HIDDEN_TOOLS:
		var button: Button=game.hud.rail_button(tool)
		if button!=null: button.visible=not simple
	game.simple_prompt.visible=simple
	update_prompt(game)
	game.layout_game_menu()

static func next_step(game) -> String:
	var model=game.model
	if model.shift_ended(): return L.t("Shift complete. Open the shift report to see how it went.")
	for index in model.s.stations.size():
		var issue: String=game.hud_panels.machine_issue(index)
		if not issue.is_empty(): return L.f("Needs attention: %s",L.dynamic(issue))
	for job in model.s.jobs:
		var issue: String=game.hud_panels.order_issue(job)
		if not issue.is_empty(): return L.f("Needs attention: %s",L.dynamic(issue))
	if model.s.stations.is_empty(): return L.t("Open Build and place a machine first.")
	if not game.running: return L.t("Press Run to start the shift clock.")
	return L.t("Watch the floor. Pause any time to plan.")

static func update_prompt(game) -> void:
	if game.simple_prompt==null or not game.simple_prompt.visible: return
	game.simple_prompt.text=next_step(game)
	# Centred left of the alert notices.
	UiTheme.fit_plate(game.simple_prompt,640.0+game.extra_width*0.5)
