extends "res://game/planner/scenario_editor_dialog.gd"
const L=preload("res://game/ui/localization.gd")

const Units=preload("res://game/sim/units.gd")

const DEFAULTS={"name":"Custom workshop","cash":12000,"wip_cap":4,"stock":[16,0,0]}
const PRESETS=[
	{"label":"Starter workshop","cash":12000,"wip_cap":4,"stock":[16,0,0]},
	{"label":"Mixed production","cash":18000,"wip_cap":5,"stock":[18,8,8]},
	{"label":"Tight cash","cash":5000,"wip_cap":3,"stock":[8,3,3]}
]

var draft: Dictionary
var starting_text: String
var title_input: LineEdit
var cash: SpinBox
var wip: SpinBox
var run_minutes: SpinBox
var stock: Array[SpinBox]=[]
var preset: OptionButton

static func open(host, button: Control) -> void:
	var data: Dictionary=host.read_draft(false)
	if data.is_empty(): return
	var dialog=new()
	host.add_child(dialog)
	dialog.setup(host,button,data)
	dialog.popup_centered(Vector2i(490,390))
	dialog.title_input.grab_focus()

func setup(host, button: Control, data: Dictionary) -> void:
	editor=host
	opener=button
	draft=data.duplicate(true)
	starting_text=host.source.text
	title="Scenario basics"
	ok_button_text="Apply basics"
	dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	add_child(body)
	var presets=HBoxContainer.new()
	body.add_child(presets)
	caption(presets,"Starting setup")
	preset=OptionButton.new()
	preset.name="StartingPreset"
	preset.accessibility_name="Starting setup preset"
	preset.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	preset.add_item("Choose a preset")
	preset.set_item_disabled(0,true)
	for entry in PRESETS: preset.add_item(entry.label)
	preset.select(0)
	presets.add_child(preset)
	preset.item_selected.connect(apply_preset)
	var form=GridContainer.new()
	form.columns=2
	body.add_child(form)
	caption(form,"Scenario name")
	title_input=LineEdit.new()
	title_input.name="ScenarioName"
	title_input.accessibility_name="Scenario name"
	title_input.max_length=60
	title_input.text=str(draft.get("name",DEFAULTS.name))
	title_input.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	form.add_child(title_input)
	cash=number(form,"OpeningCash",L.show("Starting cash ($)"),0,1000000,draft.get("cash"),DEFAULTS.cash)
	wip=number(form,"OpeningWip","Work-in-progress limit",1,8,draft.get("wip_cap"),DEFAULTS.wip_cap)
	run_minutes=number(form,"RunMinutes","Operating horizon (min)",Scenario.Model.SHIFT_LENGTH,
		Scenario.Model.MINUTES_PER_WEEK,draft.get("run_minutes"),Scenario.Model.SHIFT_LENGTH)
	var stock_note=caption(body,"Opening stock")
	stock_note.add_theme_font_size_override("font_size",18)
	var materials=GridContainer.new()
	materials.columns=2
	body.add_child(materials)
	var opening=draft.get("stock",[])
	for index in Scenario.Model.MATERIALS.size():
		var fallback: int=DEFAULTS.stock[index]
		var amount=opening[index] if opening is Array and index<opening.size() else fallback
		stock.append(number(materials,"OpeningStock%d" % index,Scenario.Model.MATERIALS[index],0,10000,amount,fallback))
	feedback=caption(body,"")
	feedback.name="BasicsFeedback"
	feedback.custom_minimum_size.x=440
	feedback.size.x=440
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	confirmed.connect(apply)
	canceled.connect(close)
	close_requested.connect(close)

func caption(parent: Control, title_text: String) -> Label:
	var label=Label.new()
	label.text=title_text
	parent.add_child(label)
	return label

func number(parent: Control, key: String, label: String, low: int, high: int, value, fallback: int) -> SpinBox:
	caption(parent,label)
	var field=SpinBox.new()
	field.name=key
	field.get_line_edit().accessibility_name=label
	field.min_value=low
	field.max_value=high
	field.value=value if Units.whole(value,low,high) else fallback
	field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(field)
	return field

func apply_preset(index: int) -> void:
	if index<1 or index>PRESETS.size(): return
	var entry: Dictionary=PRESETS[index-1]
	cash.value=entry.cash
	wip.value=entry.wip_cap
	for material in stock.size(): stock[material].value=entry.stock[material]
	preset.select(0)
	feedback.text=L.f("%s loaded into the form. Adjust the values, then apply.",entry.label)

func apply() -> void:
	if starting_text!=editor.source.text:
		feedback.text=Sound.refused(self,"The scenario changed. Reopen Basics to edit the current draft.")
		return
	var name_value=title_input.text.strip_edges()
	if not Scenario.valid_name(name_value):
		feedback.text=Sound.refused(self,"Enter a scenario name from 1 to 60 characters.")
		title_input.grab_focus()
		return
	var candidate=draft.duplicate(true)
	candidate.name=name_value
	candidate.cash=int(cash.value)
	candidate.wip_cap=int(wip.value)
	if run_minutes.value==Scenario.Model.SHIFT_LENGTH: candidate.erase("run_minutes")
	else: candidate.run_minutes=int(run_minutes.value)
	candidate.stock=[]
	for field in stock: candidate.stock.append(int(field.value))
	if candidate.get("input_sources") is Dictionary:
		for key in ["cash","wip_cap","stock"]:
			if candidate.input_sources.has(key) and field_changed(candidate[key],draft.get(key)):
				candidate.input_sources[key]="assumption"
	var result=Scenario.parse(JSON.stringify(candidate))
	if result.has("error"):
		feedback.text=Sound.refused(self,result.error)
		return
	editor.write_draft(candidate)
	close()

func field_changed(value, previous) -> bool:
	if not value is Array: return value!=previous
	if not previous is Array or value.size()!=previous.size(): return true
	for index in value.size():
		if value[index]!=previous[index]: return true
	return false

