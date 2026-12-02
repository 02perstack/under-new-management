extends SceneTree

const Scenario=preload("res://game/sim/scenario_io.gd")
const Editor=preload("res://game/planner/site_editor.gd")
const TimelineEditor=preload("res://game/planner/scenario_timeline_editor.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const Variants=preload("res://game/sim/ghost_variants.gd")

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	draft.timeline=[
		{"kind":"rush_order","minute":35,"order":{"name":"Priority replacement","material":1,"units":2,"due":112,"price":1200,"route":[1,2]}},
		{"kind":"supply_delay","minute":28,"material":0,"delay_minutes":10}
	]
	draft.input_sources.timeline="assumption"
	var imported=Scenario.parse(JSON.stringify(draft))
	assert(imported.has("model"),str(imported))
	var model=imported.model
	var rush_id: int=draft.orders.size()
	assert(model.s.jobs[rush_id].status=="Scheduled" and model.s.jobs[rush_id].stage==1)
	assert(model.s.workplace.input_sources.timeline=="assumption")
	assert(model.s.timeline[0].minute==28)
	assert(model.reason(model.s.jobs[rush_id]).contains("35"))
	model.buy_material(0)
	model.buy_material(1)
	for minute in range(28): model.tick()
	assert(model.s.supply.incoming.size()==1 and model.s.supply.incoming[0].arrival==38)
	assert(model.s.supply.stock[1]==Scenario.Model.SUPPLY_LOT,"Only the selected material is delayed.")
	assert(model.s.jobs[rush_id].status=="Scheduled")
	var saved=JSON.parse_string(JSON.stringify(model.s))
	assert(SaveValidation.check_state(saved))
	var reopened=Scenario.Model.new()
	reopened.s=Variants.normalize(saved)
	var ghost=model.copy_model()
	for minute in range(10):
		model.tick()
		reopened.tick()
		ghost.tick()
	assert(model.s==ghost.s,"Ghost replays the same events exactly once.")
	assert(model.s.events==reopened.s.events and model.s.jobs==reopened.s.jobs and model.s.supply==reopened.s.supply,
		"Save/reload preserves the event history, jobs and stock.")
	assert(model.s.supply.incoming.is_empty())
	assert(model.s.jobs[rush_id].status!="Scheduled" and model.s.jobs[rush_id].trace.any(func(line): return line.contains("Scheduled rush order received.")))
	assert(SaveValidation.check_state(model.s) and model.validate_state())
	var invalid_save: Dictionary=model.s.duplicate(true)
	invalid_save.jobs[rush_id].status="Scheduled"
	assert(not SaveValidation.check_state(invalid_save),"Already-applied arrivals cannot be scheduled again.")
	var invalid_draft=draft.duplicate(true)
	invalid_draft.timeline[0].order.due=35
	assert(Scenario.parse(JSON.stringify(invalid_draft)).has("error"))
	invalid_draft=draft.duplicate(true)
	invalid_draft.timeline[1].delay_minutes=-1
	assert(Scenario.parse(JSON.stringify(invalid_draft)).has("error"))

	var source=TextEdit.new()
	root.add_child(source)
	source.text=Scenario.template()
	var editor=Editor.new()
	root.add_child(editor)
	editor.setup(source)
	TimelineEditor.open(editor,JSON.parse_string(source.text))
	var dialog=editor.get_children().filter(func(node): return node is TimelineEditor)[0]
	dialog.inputs.minute.value=20
	dialog.save_event.pressed.emit()
	dialog.kind.select(1)
	dialog.kind.item_selected.emit(1)
	dialog.inputs.order_name.text="Workshop priority"
	dialog.inputs.minute.value=50
	dialog.inputs.due.value=90
	dialog.save_event.pressed.emit()
	assert(dialog.schedule.item_count==2)
	assert(not JSON.parse_string(source.text).has("timeline"),"Editing remains a draft until Apply.")
	dialog.confirmed.emit()
	var authored=Scenario.parse(source.text)
	assert(authored.has("model") and authored.model.s.timeline.size()==2)
	assert(authored.model.s.jobs.back().name=="Workshop priority")
	await process_frame
	print("PASS: authored supply delay and rush demand, aligned replay, persistence and invalid input rejection.")
	quit()
