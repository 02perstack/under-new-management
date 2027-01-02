extends RefCounted
## #220, G-220: the guided simple mode. It hides the desks in the Menu, optional controls (Products, Shift plan, Fork baseline, the Lenses, Undo and Redo tools and the two fastest speeds)
## and the machines no open order needs in the Build bar, and adds a one-line next-step prompt. It never hides hazards, badges, Business or Review, and it changes nothing in the
## model, the Ghost or the guide step: it only sets control visibility and one label.
const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const CalmStart=preload("res://game/ui/calm_start.gd")
const SmallFloor=preload("res://game/ui/small_floor_ui.gd")
## Menu entries that no first shift uses: Friday Rush and the jump to the next scheduled order.
const LATER_MENU=[4,7]
const HIDDEN=["Products","Shift plan","Save a Ghost"]

static func enabled(game) -> bool:
	return bool(game.shell.settings.get_value("interface","simple_mode",first_hour(game)))

## #1699: the floors of the first hour start with the simple interface until the player chooses one: the small floor for
## everybody, the first shift for a new player.
static func first_hour(game) -> bool: return SmallFloor.on(game.model) or first_shift(game)

static func first_shift(game) -> bool:
	return CalmStart.on(game.shell) and game.model!=null and game.model.s.get("workshop_guide",{}).get("kind","")=="first_shift"

static func set_enabled(game, on: bool) -> void:
	game.shell.settings.set_value("interface","simple_mode",on)
	game.shell.store_settings()
	game.layout_floor_toolbar() # restores every control, then apply() hides the optional ones again
	game.refresh() # names the Menu entries that came back

static func toggle(game) -> void:
	set_enabled(game,not enabled(game))

const HIDDEN_TOOLS=["Lenses","Undo","Redo"]

## #1446: the kinds of machine the open orders, the planned product and the next chapter still run through.
static func needed_kinds(model) -> Array:
	var kinds: Array=[]
	for job in model.s.jobs: kinds.append_array(model.remaining_operations(job))
	var business: Dictionary=model.s.get("business",{})
	if business.get("check_commissioning",false):
		for sector in [int(business.sector),int(business.sector)+1]:
			if sector<model.SECTORS.size(): kinds.append_array(model.product_route(sector,0,false))
	if business.get("product_plan",{}).has("module"): kinds.append_array(model.extra_stages(business.product_plan))
	return kinds

## The buttons of the Build bar. The simple mode keeps the machines the work needs and the catalogue, which has everything.
static func build_tools(game) -> Array:
	if game.hud==null or not enabled(game): return game.build_tools
	var kinds: Array=needed_kinds(game.model)
	if kinds.is_empty(): return game.build_tools
	var all: int=game.Model.TYPES.size() # the bar starts with one button for each kind
	return game.build_tools.filter(func(tool): return tool==game.hud.catalogue_button or game.build_tools.find(tool) in kinds and game.build_tools.find(tool)<all)

## Called from layout_floor_toolbar after the HUD has laid out everything visible.
static func apply(game) -> void:
	if game.simple_prompt==null or game.hud==null: return
	var simple: bool=enabled(game)
	for control in game.optional_toolbar:
		if simple and control.get_meta("source_text","") in HIDDEN: control.visible=false
	for tool in HIDDEN_TOOLS:
		var button: Button=game.hud.rail_button(tool)
		if button!=null: button.visible=not simple or (tool=="Undo" and SmallFloor.on(game.model)) # the only way to get money back there
	game.simple_prompt.set_meta("simple",simple)
	game.simple_prompt.visible=simple and not first_shift(game) # the guide card says what comes next there
	game.simple_prompt.add_theme_font_size_override("font_size",game.hud.figure_body)
	update_prompt(game)
	game.layout_game_menu()
	var leads_to: String="Full interface" if simple else "Simple guided mode"
	game.game_menu.get_popup().set_meta("source_18",leads_to) # what a change of language translates again
	game.name_menu_entry(18,L.t(leads_to))

static func next_step(game) -> String:
	var model=game.model
	if SmallFloor.on(model): return SmallFloor.prompt(game)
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
