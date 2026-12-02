extends SceneTree

const History=preload("res://game/ui/inspector_history.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.enter_session()
	var history=History.new()
	game.pan=Vector2(34,-20)
	game.zoom=1.2
	game.selected_station=1
	game.set_floor_drawer("orders",false)
	game.orders_toggle.grab_focus()
	history.push(game)
	game.inspect_order(0)
	var opener: Button=game.report_links.get_child(-1)
	opener.grab_focus()
	history.push(game,func(): game.inspect_order(0))
	game.clear_report_links()
	game.report_panel.hide()
	game.pan=Vector2(-180,210)
	game.zoom=0.8
	game.selected_station=0
	game.set_floor_drawer("machine",false)
	assert(history.back(game))
	await process_frame
	await process_frame
	assert(game.pan==Vector2(34,-20) and is_equal_approx(game.zoom,1.2))
	assert(game.selected_station==1 and game.active_drawer=="orders")
	assert(game.report_panel.visible and game.report_text.text.contains("ORDER 01"))
	assert(root.gui_get_focus_owner()==game.report_links.get_child(-1),"Focus returns to the rebuilt report button.")
	assert(history.back(game))
	await process_frame
	await process_frame
	assert(not game.report_panel.visible and root.gui_get_focus_owner()==game.orders_toggle)
	assert(not history.back(game))
	history.push(game)
	game.model=game.model.copy_model()
	assert(not history.has_entries(game),"Replacing the factory invalidates earlier navigation history.")
	print("PASS: inspector Back restores report and floor context, keyboard focus and camera.")
	quit()
