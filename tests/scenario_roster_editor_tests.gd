extends SceneTree

const Roster=preload("res://game/planner/scenario_roster_editor.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.open_site_setup()
	await process_frame
	var opener: Button=game.find_child("ScenarioRoster",true,false)
	assert(opener!=null and opener.is_visible_in_tree())
	var editor=opener.get_parent().get_parent()
	var initial: String=editor.source.text
	var dialog=open_roster(opener,editor)
	dialog.weekday.select(6)
	dialog.start_time.text="22:30"
	dialog.end_time.text="02:45"
	dialog.add_window()
	assert(dialog.windows.item_count==2)
	assert(dialog.worker().weekly_availability==[[0,165],[9990,10080]])
	dialog.start_time.text="23:30"
	dialog.add_window()
	assert(dialog.feedback.text.contains("overlap") and dialog.windows.item_count==2)
	dialog.canceled.emit()
	await process_frame
	assert(editor.source.text==initial)
	dialog=open_roster(opener,editor)
	dialog.weekday.select(3)
	dialog.start_time.text="23:00"
	dialog.end_time.text="00:00"
	dialog.add_window()
	assert(dialog.windows.item_count==1)
	dialog.window_type.select(1)
	dialog.start_time.text="22:45"
	dialog.end_time.text="23:15"
	dialog.add_window()
	assert(dialog.feedback.text.contains("fit inside"))
	dialog.start_time.text="23:15"
	dialog.end_time.text="23:30"
	dialog.add_window()
	assert(dialog.windows.item_count==1)
	dialog.confirmed.emit()
	await process_frame
	var changed: Dictionary=JSON.parse_string(editor.source.text)
	assert(changed.workers[0].weekly_availability==[[5700.0,5760.0]])
	assert(changed.workers[0].weekly_breaks==[[5715.0,5730.0]])
	assert(Scenario.parse(editor.source.text).has("model"))
	editor.undo_button.pressed.emit()
	assert(editor.source.text==initial)
	var setup_dialog: Window=editor.get_window()
	setup_dialog.hide()
	setup_dialog.queue_free()
	await process_frame
	game.start_workplace_case(initial)
	game.open_people(0)
	var live: Button=game.find_child("LiveWeeklyRoster",true,false)
	assert(live!=null and live.is_visible_in_tree())
	live.pressed.emit()
	dialog=game.get_children().filter(func(node): return node is Roster and not node.is_queued_for_deletion())[0]
	dialog.weekday.select(0)
	dialog.start_time.text="11:00"
	dialog.end_time.text="14:00"
	dialog.add_window()
	dialog.confirmed.emit()
	assert(game.model.s.workers[0].weekly_availability==[[660,840]])
	assert(not game.model.within_worker_calendar(game.model.s.workers[0]))
	assert(game.model.s.minute==0 and game.model.validate_state())
	game.save_game(1,"Updated crew roster")
	var saved: Dictionary=game.read_slot(1)
	assert(saved.get("name")=="Updated crew roster" and saved.current.workers[0].weekly_availability==[[660,840]])
	await process_frame
	game.queue_free()
	await process_frame
	print("PASS: visual roster, Sunday wrap, overnight entry, overlap rejection, transactional apply, cancel and undo.")
	quit()

func open_roster(opener: Button, editor) -> Roster:
	opener.pressed.emit()
	return editor.get_children().filter(func(node): return node is Roster and not node.is_queued_for_deletion())[0]
