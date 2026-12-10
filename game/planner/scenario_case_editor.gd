extends "res://game/planner/scenario_editor_dialog.gd"
## Case page of the scenario planner (#148): the brief, one measured objective and the learner's hints.
## Events, absences and rosters have their own planner buttons; this edits the same draft.

const Goals=preload("res://game/planner/scenario_planner.gd")
const L=preload("res://game/ui/localization.gd")

var draft: Dictionary
var starting_text: String
var brief_input: TextEdit
var goal_picker: OptionButton
var target_input: SpinBox
var hints_input: TextEdit
var source_pickers: Dictionary={}
## #20: the inputs the importer lets an author label, and what each label means.
const INPUTS=["cash","wip_cap","stock","stations","orders","workers","process_minutes","site","links","timeline"]
const SOURCES=["not stated","measured","estimate","assumption"]

static func open(host, button: Control) -> void:
	var data: Dictionary=host.read_draft(false)
	if data.is_empty(): return
	var dialog=new()
	host.add_child(dialog)
	dialog.setup(host,button,data)
	dialog.popup_centered(Vector2i(520,600))
	dialog.brief_input.grab_focus()

func setup(host, button: Control, data: Dictionary) -> void:
	editor=host
	opener=button
	draft=data.duplicate(true)
	starting_text=host.source.text
	title="Case objective and hints"
	ok_button_text="Apply case"
	dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	add_child(body)
	brief_input=area(body,"CaseBrief","Case brief",str(draft.get("brief","")))
	var row=HBoxContainer.new()
	body.add_child(row)
	goal_picker=OptionButton.new()
	goal_picker.name="CaseGoal"
	goal_picker.accessibility_name="Case objective"
	goal_picker.add_item("No objective")
	for id in Goals.GOAL_PRESETS:
		goal_picker.add_item(Goals.METRICS[Goals.GOAL_PRESETS[id].metric].label)
		goal_picker.set_item_metadata(goal_picker.item_count-1,id)
	row.add_child(goal_picker)
	target_input=SpinBox.new()
	target_input.name="CaseTarget"
	target_input.get_line_edit().accessibility_name="Objective target"
	target_input.max_value=1000000
	row.add_child(target_input)
	var current=draft.get("objective")
	if current is Dictionary:
		for index in range(1,goal_picker.item_count):
			if goal_picker.get_item_metadata(index)==current.get("preset"):
				goal_picker.select(index)
				target_input.value=float(current.get("target",Goals.GOAL_PRESETS[current.preset].target))
	goal_picker.item_selected.connect(func(index: int):
		if index>0: target_input.value=Goals.GOAL_PRESETS[goal_picker.get_item_metadata(index)].target)
	var hints=draft.get("hints",[])
	hints_input=area(body,"CaseHints","Hints, one per line (up to five)","\n".join(hints) if hints is Array else "")
	var heading=Label.new()
	heading.text="Where each input comes from"
	body.add_child(heading)
	var grid=GridContainer.new()
	grid.columns=4
	body.add_child(grid)
	var sources=draft.get("input_sources",{})
	for key in INPUTS:
		if not draft.has(key): continue
		var label=Label.new()
		label.text=key.replace("_"," ").capitalize()
		grid.add_child(label)
		var picker=OptionButton.new()
		picker.name="Source_"+key
		picker.accessibility_name="Source of "+key.replace("_"," ")
		for source in SOURCES: picker.add_item(source)
		picker.select(maxi(0,SOURCES.find(sources.get(key,""))) if sources is Dictionary else 0)
		grid.add_child(picker)
		source_pickers[key]=picker
	feedback=Label.new()
	feedback.name="CaseFeedback"
	feedback.custom_minimum_size.x=460
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(feedback)
	confirmed.connect(apply)
	canceled.connect(close)
	close_requested.connect(close)

func area(parent: Control, key: String, caption: String, text: String) -> TextEdit:
	var label=Label.new()
	label.text=caption
	parent.add_child(label)
	var field=TextEdit.new()
	field.name=key
	field.accessibility_name=caption
	field.text=text
	field.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
	field.custom_minimum_size=Vector2(460,90)
	parent.add_child(field)
	return field

func apply() -> void:
	if starting_text!=editor.source.text:
		feedback.text="The scenario changed. Reopen Case to edit the current draft."
		return
	var candidate=draft.duplicate(true)
	for key in ["brief","objective","hints"]: candidate.erase(key)
	if not brief_input.text.strip_edges().is_empty(): candidate.brief=brief_input.text.strip_edges()
	if goal_picker.selected>0:
		candidate.objective={"preset":goal_picker.get_item_metadata(goal_picker.selected),"target":target_input.value}
		# An imported goal keeps its own name while it measures the same thing.
		var previous=draft.get("objective")
		if previous is Dictionary and previous.get("preset")==candidate.objective.preset and previous.has("name"): candidate.objective.name=previous.name
	var labelled: Dictionary={}
	for key in source_pickers:
		if source_pickers[key].selected>0: labelled[key]=SOURCES[source_pickers[key].selected]
	if labelled.is_empty(): candidate.erase("input_sources")
	else: candidate.input_sources=labelled
	var hints: Array=Array(hints_input.text.split("\n")).map(func(line): return line.strip_edges()).filter(func(line): return not line.is_empty())
	if not hints.is_empty(): candidate.hints=hints
	commit_draft(candidate)
