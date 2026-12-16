extends AcceptDialog

const People=preload("res://game/sim/people.gd")
const Localization=preload("res://game/ui/localization.gd")

var model_now: Callable
var pause: Callable
var refresh: Callable
var set_status: Callable
var summary: Label
var pickers: Array[OptionButton]=[]
var rows: Array[HBoxContainer]=[]

## `pause` stops the clock and any placement tool before the plan opens.
func setup(current_model: Callable, pause_game: Callable, refresh_view: Callable, show_status: Callable) -> void:
	model_now=current_model
	pause=pause_game
	refresh=refresh_view
	set_status=show_status
	var model=model_now.call()
	title=Localization.t("Shift plan")
	ok_button_text=Localization.t("Apply crew plan")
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

func open_plan() -> void:
	var model=model_now.call()
	pause.call()
	var lines: Array[String]=[Localization.f("%d open orders · WIP limit %d · %s dispatch",[model.open_orders(),model.s.cap,model.s.policy]),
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
		lines.append(Localization.f("%s: %d qualified, %d free, %d available stations%s",[model.TYPES[kind],forecast.qualified,available,stations,gap]))
	summary.text="\n".join(lines)
	refresh.call()
	popup_centered()

func save_plan() -> void:
	var preferences: Array=[]
	for picker in pickers:
		preferences.append(picker.get_selected_id()-1)
	set_status.call(model_now.call().set_crew_plan(preferences))
	refresh.call()
