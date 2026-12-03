extends "res://game/planner/scenario_editor_dialog.gd"
const L=preload("res://game/ui/localization.gd")

const Units=preload("res://game/sim/units.gd")

const Safety=preload("res://game/sim/safety_incidents.gd")
const MAX_INCIDENTS=16

var draft: Dictionary
var entries: Array
var layout
var zone: Array=[]
var stations: Array[String]=[]
var schedule: ItemList
var station: OptionButton
var hazard: OptionButton
var minute: SpinBox
var control_minutes: SpinBox
var keep: Button
var remove: Button
var zone_button: Button

static func open(host, scenario: Dictionary, button: Control) -> void:
	var machines=scenario.get("stations")
	var existing=scenario.get("safety_incidents",[])
	if not machines is Array or machines.is_empty() or machines.any(func(machine): return not machine is Dictionary):
		host.feedback.text="Add machines to the site before scheduling a safety incident."
		return
	if not existing is Array or existing.size()>MAX_INCIDENTS or existing.any(
		func(record): return not Safety.valid_incident(record,machines.size(),Scenario.Model.SHIFT_LENGTH) or not Safety.valid_zone(record.get("zone",[]),Scenario.Model.MAX_SITE_SIZE)):
		host.feedback.text="Correct the incident records in the scenario JSON before opening this editor."
		return
	var floor_plan=scenario.duplicate(true)
	floor_plan.erase("safety_incidents")
	var result=Scenario.parse(JSON.stringify(floor_plan))
	if result.has("error"):
		host.feedback.text=result.error
		return
	var dialog=new()
	host.add_child(dialog)
	dialog.setup(host,scenario,result.model,button)
	dialog.popup_centered(Vector2i(520,385))
	dialog.schedule.grab_focus()

func setup(host, scenario: Dictionary, floor_plan, button: Control) -> void:
	editor=host
	opener=button
	layout=floor_plan
	draft=scenario.duplicate(true)
	entries=draft.get("safety_incidents",[])
	for record in entries:
		if record.has("zone"):
			record.zone=record.zone.map(func(point): return [int(point[0]),int(point[1])])
	for index in draft.stations.size():
		var machine: Dictionary=draft.stations[index]
		var kinds=["Cutting","Assembly","Inspection"]
		var kind=machine.get("kind")
		var machine_name: String=str(machine.get("name",kinds[int(kind)] if Units.whole(kind,0,2) else "Machine"))
		stations.append("%d · %s (%s, %s)" % [index+1,machine_name,machine.get("x","?"),machine.get("y","?")])
	title="Safety incident schedule"
	ok_button_text="Apply incidents"
	dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	add_child(body)
	var description=Label.new()
	description.custom_minimum_size.x=455
	description.size.x=455
	description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	description.text="An incident stops the selected machine. Control time is the minimum wait before a crew member can verify and clear the hold."
	body.add_child(description)
	var scroll=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(455,265)
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var content=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	schedule=ItemList.new()
	schedule.name="SafetySchedule"
	schedule.custom_minimum_size.y=100
	schedule.item_selected.connect(load_incident)
	content.add_child(schedule)
	var form=GridContainer.new()
	form.columns=2
	content.add_child(form)
	station=picker(form,"SafetyStation","Machine",stations)
	hazard=picker(form,"SafetyHazard","Hazard",Safety.HAZARDS)
	minute=number(form,"SafetyMinute","Incident minute",1,Scenario.Model.SHIFT_LENGTH-1)
	control_minutes=number(form,"SafetyControl","Control time (minutes)",1,Scenario.Model.SHIFT_LENGTH)
	zone_button=Button.new()
	zone_button.name="SafetyZone"
	zone_button.pressed.connect(open_zone)
	add_field(form,"SafetyZone","Restricted floor",zone_button)
	var actions=HBoxContainer.new()
	content.add_child(actions)
	keep=Button.new()
	keep.name="KeepIncident"
	keep.pressed.connect(keep_incident)
	actions.add_child(keep)
	var reset=Button.new()
	reset.name="NewIncident"
	reset.text="New incident"
	reset.pressed.connect(func(): load_incident(-1))
	actions.add_child(reset)
	remove=Button.new()
	remove.name="RemoveIncident"
	remove.text="Remove selected"
	remove.pressed.connect(erase_incident)
	actions.add_child(remove)
	feedback=Label.new()
	feedback.name="SafetyFeedback"
	feedback.custom_minimum_size.x=455
	feedback.size.x=455
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(feedback)
	confirmed.connect(apply)
	canceled.connect(close)
	close_requested.connect(close)
	refresh_schedule()
	load_incident(-1)

func picker(parent: GridContainer, key: String, caption: String, items: Array) -> OptionButton:
	var field=OptionButton.new()
	field.fit_to_longest_item=false
	field.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	for item in items:
		field.add_item(item)
		field.set_item_tooltip(field.item_count-1,item)
	add_field(parent,key,caption,field)
	return field

func number(parent: GridContainer, key: String, caption: String, low: int, high: int) -> SpinBox:
	var field=SpinBox.new()
	field.min_value=low
	field.max_value=high
	add_field(parent,key,caption,field)
	return field

func add_field(parent: GridContainer, key: String, caption: String, field: Control) -> void:
	var label=Label.new()
	label.text=caption
	parent.add_child(label)
	field.name=key
	field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(field)

func refresh_schedule() -> void:
	schedule.clear()
	var indices=range(entries.size())
	indices.sort_custom(func(a,b): return a<b if entries[a].minute==entries[b].minute else entries[a].minute<entries[b].minute)
	for index in indices:
		var record: Dictionary=entries[index]
		var label="%03dm · %s · %s · %dm to verify" % [record.minute,record.hazard,stations[int(record.station)],record.control_minutes]
		schedule.add_item(label)
		schedule.set_item_metadata(schedule.item_count-1,index)
		schedule.set_item_tooltip(schedule.item_count-1,label)

func load_incident(row: int) -> void:
	if row<0: schedule.deselect_all()
	else: schedule.select(row)
	var record: Dictionary=entries[int(schedule.get_item_metadata(row))] if row>=0 else {}
	station.select(int(record.get("station",0)))
	hazard.select(Safety.HAZARDS.find(record.get("hazard",Safety.HAZARDS[0])))
	minute.value=int(record.get("minute",30))
	control_minutes.value=int(record.get("control_minutes",5))
	zone=record.get("zone",[]).duplicate(true)
	refresh_zone_button()
	remove.disabled=row<0
	keep.text="Add incident" if row<0 else "Update incident"
	keep.disabled=row<0 and entries.size()>=MAX_INCIDENTS
	feedback.text=L.f("%d of %d incident slots used.",[entries.size(),MAX_INCIDENTS])

func edited_record() -> Dictionary:
	var record={"station":station.selected,"minute":int(minute.value),"hazard":Safety.HAZARDS[hazard.selected],"control_minutes":int(control_minutes.value)}
	if not zone.is_empty(): record.zone=zone.duplicate(true)
	return record

func refresh_zone_button() -> void:
	zone_button.text="Select tiles" if zone.is_empty() else "Edit %d restricted tiles" % zone.size()

func open_zone() -> void:
	var selected=zone.duplicate(true)
	var dialog=ConfirmationDialog.new()
	dialog.title="Restricted floor tiles"
	dialog.ok_button_text="Use selected tiles"
	add_child(dialog)
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var legend=Label.new()
	legend.custom_minimum_size.x=440
	legend.size.x=440
	legend.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(legend)
	var scroll=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(440,215)
	scroll.follow_focus=true
	body.add_child(scroll)
	var grid=GridContainer.new()
	grid.columns=layout.site_width()
	scroll.add_child(grid)
	var buttons: Dictionary={}
	var finish=func():
		dialog.queue_free()
		zone_button.call_deferred("grab_focus")
	var count=func():
		legend.text=L.f("%d of 12 tiles restricted during the incident. R Receiving · D Dispatch · × unavailable",selected.size())
	for y in layout.site_height():
		for x in layout.site_width():
			var cell=Vector2i(x,y)
			var point=[x,y]
			var button=Button.new()
			button.custom_minimum_size=Vector2(25,25)
			button.tooltip_text=L.f("Tile (%d, %d)",[x,y])
			button.name="Tile%d_%d" % [x,y]
			button.disabled=layout.blocked(cell)
			button.toggle_mode=true
			var symbol="×" if button.disabled else "R" if cell==layout.receiving_cell() else "D" if cell==layout.dispatch_cell() else "·"
			button.text="X" if point in selected else symbol
			button.set_pressed_no_signal(point in selected)
			grid.add_child(button)
			buttons[button]={"point":point,"symbol":symbol}
			button.toggled.connect(func(active: bool):
				if active and selected.size()>=12:
					button.set_pressed_no_signal(false)
					legend.text="Limit reached. Clear a tile before selecting another."
					return
				if active: selected.append(point)
				else: selected.erase(point)
				button.text="X" if active else symbol
				count.call()
			)
	var clear=Button.new()
	clear.text="Clear selected tiles"
	clear.pressed.connect(func():
		selected.clear()
		for button in buttons:
			button.set_pressed_no_signal(false)
			button.text=buttons[button].symbol
		count.call()
	)
	body.add_child(clear)
	dialog.confirmed.connect(func():
		zone=selected
		refresh_zone_button()
		finish.call()
	)
	dialog.canceled.connect(finish)
	dialog.close_requested.connect(finish)
	count.call()
	dialog.popup_centered(Vector2i(500,320))
	for button in buttons:
		if not button.disabled:
			button.grab_focus()
			break

func selected_entry() -> int:
	var selected=schedule.get_selected_items()
	return -1 if selected.is_empty() else int(schedule.get_item_metadata(selected[0]))

func keep_incident() -> void:
	if keep.disabled: return
	var index=selected_entry()
	var record=edited_record()
	if index<0: entries.append(record)
	else:
		entries[index].erase("zone")
		entries[index].merge(record,true)
	refresh_schedule()
	load_incident(-1)
	feedback.text="Schedule updated. Apply incidents to update the scenario."

func erase_incident() -> void:
	var index=selected_entry()
	if index<0: return
	entries.remove_at(index)
	refresh_schedule()
	load_incident(-1)

func apply() -> void:
	var index=selected_entry()
	var record=edited_record()
	if index>=0 and (not record.keys().all(func(key): return record[key]==entries[index].get(key)) or zone!=entries[index].get("zone",[])):
		feedback.text="Update the selected incident before applying."
		return
	if index<0 and record!={"station":0,"minute":30,"hazard":Safety.HAZARDS[0],"control_minutes":5}:
		feedback.text="Add the new incident before applying."
		return
	if entries.is_empty(): draft.erase("safety_incidents")
	else: draft.safety_incidents=entries
	commit_draft(draft)

