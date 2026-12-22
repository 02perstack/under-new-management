extends AcceptDialog

const People=preload("res://game/sim/people.gd")
const RoomAbilities=preload("res://game/sim/room_abilities.gd")
const Localization=preload("res://game/ui/localization.gd")

var model_now: Callable
var pause: Callable
var refresh: Callable
var set_status: Callable
var summary: Label
var pickers: Array[OptionButton]=[]
var rows: Array[HBoxContainer]=[]
var shift_change: SpinBox

## `pause` stops the clock and any placement tool before the plan opens.
func setup(current_model: Callable, pause_game: Callable, refresh_view: Callable, show_status: Callable) -> void:
	model_now=current_model
	pause=pause_game
	refresh=refresh_view
	set_status=show_status
	var model=model_now.call()
	# Built once: these captions stay in English here and follow the language by themselves.
	title="Shift plan"
	ok_button_text="Apply crew plan"
	confirmed.connect(save_plan)
	var content=VBoxContainer.new()
	content.custom_minimum_size=Vector2(505,250)
	add_child(content)
	summary=Label.new()
	content.add_child(summary)
	for kind in model.TYPES.size():
		var row=HBoxContainer.new()
		content.add_child(row)
		rows.append(row)
		var label=Label.new()
		label.text=model.TYPES[kind]
		label.custom_minimum_size.x=110
		row.add_child(label)
		var picker=OptionButton.new()
		picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(picker)
		pickers.append(picker)
	# #1041: the time to change into work clothes and PPE; a locker room shortens it.
	var change_row=HBoxContainer.new()
	content.add_child(change_row)
	var change_label=Label.new()
	change_label.text="Shift change (minutes)"
	change_label.custom_minimum_size.x=110
	change_row.add_child(change_label)
	shift_change=SpinBox.new()
	shift_change.max_value=RoomAbilities.SHIFT_CHANGE_MAX
	shift_change.tooltip_text="Time the crew spends changing into work clothes and PPE when a shift opens. A locker room shortens it. 0 = none."
	change_row.add_child(shift_change)

func open_plan() -> void:
	var model=model_now.call()
	pause.call()
	var lines: Array[String]=[Localization.f("%d open orders · WIP limit %d · %s dispatch",[model.open_orders(),model.s.cap,Localization.t(model.s.policy)]),
		Localization.t("Choose a preferred worker. Other qualified workers cover when needed."),
		Localization.t("Coverage looks ahead 30m using known availability. Live assignments can change it."),""]
	var used: Array=model.workplace_stages()
	for kind in pickers.size():
		var picker=pickers[kind]
		rows[kind].visible=kind in used
		picker.clear()
		picker.add_item(Localization.t("Automatic"))
		var preferred: int=model.preferred_worker(kind)
		var forecast=People.qualified_coverage(model,kind)
		var available=0
		var stations=0
		for worker in model.s.workers:
			if kind not in worker.skills: continue
			if model.available_for_assignment(worker,kind):
				available+=1
		for station in model.s.stations:
			if station.kind==kind and model.station_available(station): stations+=1
		for index in model.s.workers.size():
			var worker: Dictionary=model.s.workers[index]
			if kind in worker.skills:
				picker.add_item(worker.name,index+1)
				if index==preferred: picker.select(picker.item_count-1)
		var gap: String=Localization.f(" · coverage gap at %dm",[forecast.gap-model.shift_start()]) if forecast.gap>=0 else ""
		if kind not in used: continue
		lines.append(Localization.f("%s: %d qualified, %d free, %d available stations%s",[Localization.t(model.TYPES[kind]),forecast.qualified,available,stations,gap]))
	summary.text="\n".join(lines)
	shift_change.value=int(model.s.get("shift_change_minutes",0))
	shift_change.get_line_edit().accessibility_name=Localization.t("Shift change (minutes)")
	refresh.call()
	popup_centered()

func save_plan() -> void:
	var preferences: Array=[]
	for picker in pickers:
		preferences.append(picker.get_selected_id()-1)
	var model=model_now.call()
	var status: String=Localization.dynamic(model.set_crew_plan(preferences))
	if int(shift_change.value)!=int(model.s.get("shift_change_minutes",0)):
		status+=" "+Localization.dynamic(RoomAbilities.set_shift_change(model,int(shift_change.value)))
	set_status.call(status)
	refresh.call()
