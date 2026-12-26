extends "res://game/planner/scenario_editor_dialog.gd"
const L=preload("res://game/ui/localization.gd")

const Model=Scenario.Model

var draft: Dictionary
var starting_text: String
var worker_picker: OptionButton
var limit_to_roster: CheckBox
var window_type: OptionButton
var windows: ItemList
var weekday: OptionButton
var start_time: LineEdit
var end_time: LineEdit
var changing_worker: bool=false
var live_game
var live_model

static func open(host, button: Control) -> void:
	var data: Dictionary=host.read_draft(false)
	if data.is_empty(): return
	if not data.get("workers") is Array or data.workers.is_empty() or data.workers.any(func(worker_entry): return not worker_entry is Dictionary):
		host.feedback.text=Sound.refused(host,"The roster needs an authored list of workers. Start with the starter workshop or add worker records in the scenario text.")
		return
	var dialog=new()
	host.add_child(dialog)
	dialog.editor=host
	dialog.starting_text=host.source.text
	dialog.setup(button,data)
	dialog.popup_centered(Vector2i(520,360))
	dialog.worker_picker.grab_focus()

static func open_live(game, button: Control, worker_index: int) -> void:
	var dialog=new()
	game.add_child(dialog)
	dialog.live_game=game
	dialog.live_model=game.model
	dialog.setup(button,{"workers":game.model.s.workers})
	dialog.worker_picker.select(clampi(worker_index,0,dialog.worker_picker.item_count-1))
	dialog.refresh()
	dialog.popup_centered(Vector2i(520,360))
	dialog.worker_picker.grab_focus()

func setup(button: Control, data: Dictionary) -> void:
	opener=button
	draft=data.duplicate(true)
	title="Weekly roster"
	ok_button_text="Apply roster"
	dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	add_child(body)
	worker_picker=OptionButton.new()
	worker_picker.accessibility_name="Worker"
	worker_picker.fit_to_longest_item=false
	worker_picker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	for worker_entry in draft.workers: worker_picker.add_item(str(worker_entry.get("name","Unnamed worker")))
	body.add_child(worker_picker)
	worker_picker.item_selected.connect(func(_index): refresh())
	limit_to_roster=CheckBox.new()
	limit_to_roster.text="Limit this worker to listed hours"
	body.add_child(limit_to_roster)
	limit_to_roster.toggled.connect(toggle_limit)
	window_type=OptionButton.new()
	window_type.accessibility_name="Roster window type"
	for label in ["Work hours","Paid breaks","Unpaid breaks"]: window_type.add_item(label)
	body.add_child(window_type)
	window_type.item_selected.connect(func(_index): refresh())
	windows=ItemList.new()
	windows.accessibility_name="Scheduled work windows"
	windows.custom_minimum_size.y=110
	body.add_child(windows)
	var row=HBoxContainer.new()
	body.add_child(row)
	weekday=OptionButton.new()
	weekday.accessibility_name="Start day"
	for day in Model.WEEKDAYS: weekday.add_item(day)
	row.add_child(weekday)
	start_time=time_field(row,"Start time","08:00")
	end_time=time_field(row,"End time","16:00")
	var add=Button.new()
	add.text="Add"
	add.pressed.connect(add_window)
	row.add_child(add)
	var remove=Button.new()
	remove.text="Remove"
	remove.pressed.connect(remove_selected)
	row.add_child(remove)
	var note=Label.new()
	note.text="Enter 24-hour times. An earlier end time ends the following day."
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(note)
	feedback=Label.new()
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(feedback)
	confirmed.connect(apply)
	canceled.connect(close)
	close_requested.connect(close)
	worker_picker.select(0)
	refresh()

func time_field(parent: Control, label: String, initial: String) -> LineEdit:
	var field=LineEdit.new()
	field.text=initial
	field.placeholder_text=label
	field.accessibility_name=label
	field.max_length=5
	field.custom_minimum_size.x=66
	parent.add_child(field)
	return field

func worker() -> Dictionary:
	return draft.workers[worker_picker.selected]

func refresh() -> void:
	changing_worker=true
	limit_to_roster.button_pressed=worker().has("weekly_availability")
	changing_worker=false
	windows.clear()
	var shifts=worker().get(active_key(),[])
	if not Model.valid_weekly_availability(shifts):
		feedback.text="This worker has invalid roster windows. Turn the limit off to replace them."
		return
	for shift in shifts:
		windows.add_item(L.f("%s to %s",[format_time(int(shift[0])),format_time(int(shift[1]))]))
	feedback.text=""
	if windows.item_count==0 and limit_to_roster.button_pressed:
		feedback.text=L.f("No %s scheduled.",L.t(window_type.get_item_text(window_type.selected)).to_lower())

func active_key() -> String:
	return ["weekly_availability","weekly_breaks","weekly_unpaid_breaks"][window_type.selected]

func format_time(minute: int) -> String:
	var day: int=floori(float(minute)/Model.MINUTES_PER_DAY)
	var day_minute: int=minute%Model.MINUTES_PER_DAY
	return "%s %02d:%02d" % [Model.WEEKDAYS[day%7],floori(float(day_minute)/60),day_minute%60]

func toggle_limit(enabled: bool) -> void:
	if changing_worker: return
	if enabled: worker().get_or_add("weekly_availability",[])
	else:
		worker().erase("weekly_availability")
		worker().erase("weekly_breaks")
		worker().erase("weekly_unpaid_breaks")
	refresh()

func parse_time(value: String, allow_midnight_endpoint: bool=false) -> int:
	var parts=value.strip_edges().split(":")
	if parts.size()!=2 or not parts[0].is_valid_int() or not parts[1].is_valid_int() or parts[1].length()!=2: return -1
	var hour:int=int(parts[0])
	var minute:int=int(parts[1])
	if allow_midnight_endpoint and hour==24 and minute==0: return Model.MINUTES_PER_DAY
	if hour<0 or hour>23 or minute<0 or minute>59: return -1
	return hour*60+minute

func add_window() -> void:
	var first:int=parse_time(start_time.text)
	var last:int=parse_time(end_time.text,true)
	if first<0 or last<0 or first==last:
		feedback.text=Sound.refused(self,"Enter different valid start and end times.")
		return
	var key: String=active_key()
	var shifts=worker().get(key,[])
	if not Model.valid_weekly_availability(shifts):
		feedback.text=Sound.refused(self,"Clear the invalid roster before adding windows.")
		return
	var start:int=weekday.selected*Model.MINUTES_PER_DAY+first
	var finish:int=weekday.selected*Model.MINUTES_PER_DAY+last
	if last<first: finish+=Model.MINUTES_PER_DAY
	var candidate:Array=shifts.duplicate(true)
	candidate.append([start,mini(finish,Model.MINUTES_PER_WEEK)])
	if finish>Model.MINUTES_PER_WEEK: candidate.append([0,finish-Model.MINUTES_PER_WEEK])
	candidate.sort_custom(func(a,b): return a[0]<b[0])
	if not Model.valid_weekly_availability(candidate):
		feedback.text=Sound.refused(self,"Windows cannot overlap. Use up to 16 windows per worker.")
		return
	var updated=worker().duplicate()
	updated[key]=candidate
	if not Model.valid_roster_breaks(updated):
		feedback.text=Sound.refused(self,"Breaks must fit inside scheduled work hours and cannot overlap.")
		return
	worker()[key]=candidate
	refresh()

func remove_selected() -> void:
	var selected=windows.get_selected_items()
	if selected.is_empty(): return
	worker()[active_key()].remove_at(selected[0])
	refresh()

func apply() -> void:
	if live_game!=null:
		if live_game.model!=live_model:
			feedback.text=Sound.refused(self,"The active session changed. Reopen the roster.")
			return
		var issue: String=live_model.apply_weekly_roster(draft.workers)
		if not issue.is_empty():
			feedback.text=Sound.refused(self,issue)
			return
		live_game.set_status("Weekly crew roster updated.")
		live_game.refresh()
		close()
		return
	if editor.source.text!=starting_text:
		feedback.text=Sound.refused(self,"The draft changed. Reopen Weekly roster to edit the current draft.")
		return
	var original: Dictionary=JSON.parse_string(starting_text)
	if draft.workers!=original.workers and draft.get("input_sources") is Dictionary and draft.input_sources.has("workers"):
		draft.input_sources.workers="assumption"
	commit_draft(draft)

