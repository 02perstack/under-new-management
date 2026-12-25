extends ConfirmationDialog
const Sound=preload("res://game/audio/workshop_audio.gd")
const L=preload("res://game/ui/localization.gd")

const Scenario=preload("res://game/sim/scenario_io.gd")
const Layout=preload("res://game/sim/scenario_layout.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const CAD=preload("res://game/sim/planner_dxf.gd")

var editor
var opener: Control
var feedback: Label
var preview: Label
var staged: Dictionary
var original_text: String

static func open(host, button: Control) -> void:
	var dialog=new()
	host.add_child(dialog)
	dialog.setup(host,button)
	dialog.popup_centered(Vector2i(555,270))
	dialog.find_child("OpenLayout",true,false).grab_focus()

func setup(host, button: Control) -> void:
	editor=host
	opener=button
	title="Reusable factory layouts"
	ok_button_text="Apply layout"
	dialog_hide_on_ok=false
	get_ok_button().disabled=true
	var body=VBoxContainer.new()
	add_child(body)
	message(body,"Share the floor, docks, aisle rules, machines and belts in a layout JSON file.")
	message(body,"Orders, staff, warehouse, receiving settings and shipping remain in the current scenario. Existing incident zones keep their tile coordinates.")
	var actions=HBoxContainer.new()
	body.add_child(actions)
	var browse=Button.new()
	browse.name="OpenLayout"
	browse.text="Open layout JSON…"
	browse.pressed.connect(choose_layout)
	actions.add_child(browse)
	var save=Button.new()
	save.name="ExportLayout"
	save.text="Save current layout…"
	save.pressed.connect(export_layout)
	actions.add_child(save)
	var save_cad=Button.new()
	save_cad.name="ExportCad"
	save_cad.text="Export CAD (DXF)"
	save_cad.pressed.connect(export_cad)
	actions.add_child(save_cad)
	preview=message(body,"Choose a layout file to preview.")
	preview.name="LayoutPreview"
	feedback=message(body,"")
	feedback.name="LayoutFeedback"
	confirmed.connect(apply)
	canceled.connect(close)
	close_requested.connect(close)

func message(parent: Control, text: String) -> Label:
	var label=Label.new()
	label.custom_minimum_size.x=500
	label.size.x=500
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.text=text
	parent.add_child(label)
	return label

func choose_layout() -> void:
	Exchange.open_json(self,Scenario.MAX_TEXT,stage_import)

func export_layout() -> void:
	var draft: Dictionary=editor.read_draft(false)
	if draft.is_empty():
		feedback.text=editor.feedback.text
		return
	var result=Layout.export_layout(draft)
	if result.has("error"):
		feedback.text=Sound.refused(self,result.error)
		return
	Exchange.save_json(self,"under-new-management-layout.json",result.text,func(outcome: Dictionary):
		feedback.text=outcome.get("error","Layout saved.")
		if outcome.has("error"): Sound.refused(self,feedback.text)
	)

func export_cad() -> void:
	var draft: Dictionary=editor.read_draft(false)
	if draft.is_empty():
		feedback.text=editor.feedback.text
		return
	var result=CAD.export(draft)
	if result.has("error"):
		feedback.text=Sound.refused(self,result.error)
		return
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(result.text.to_utf8_buffer(),"under-new-management-floor.dxf","application/dxf")
		feedback.text="CAD floor downloaded in centimetres."
		return
	var dialog=FileDialog.new()
	dialog.title="Save measured floor CAD"
	dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE
	dialog.access=FileDialog.ACCESS_FILESYSTEM
	dialog.filters=PackedStringArray(["*.dxf ; CAD drawing"])
	add_child(dialog)
	dialog.current_file="under-new-management-floor.dxf"
	dialog.file_selected.connect(func(path):
		if path.get_extension().to_lower()!="dxf": path+=".dxf"
		var outcome=Exchange.write_text(path,result.text)
		feedback.text="CAD floor saved in centimetres." if outcome.has("saved") else "Could not save the CAD floor. Check folder permissions."
		if not outcome.has("saved"): Sound.refused(self,feedback.text)
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(680,480))

func stage_import(outcome: Dictionary) -> void:
	staged.clear()
	get_ok_button().disabled=true
	feedback.text=""
	preview.text="Choose a layout file to preview."
	if outcome.has("error"):
		feedback.text=Sound.refused(self,outcome.error)
		return
	var result=Layout.decode(outcome.text)
	if result.has("error"):
		feedback.text=Sound.refused(self,result.error)
		return
	var draft: Dictionary=editor.read_draft(false)
	if draft.is_empty():
		feedback.text=editor.feedback.text
		return
	var checked=Layout.apply_layout(draft,result.layout)
	if checked.has("error"):
		feedback.text=Sound.refused(self,L.t("Layout cannot be applied. ")+checked.error)
		return
	staged=checked.draft
	original_text=editor.source.text
	var model=checked.model
	preview.text=L.f("%d × %d tiles · %d machines · %d belts or handoffs\nReceiving %s · Dispatch %s",[
		model.site_width(),model.site_height(),model.s.stations.size(),model.s.links.size(),
		str(model.receiving_cell()),str(model.dispatch_cell())])
	feedback.text="Apply replaces the current floor, machines and belts in this draft."
	get_ok_button().disabled=false
	get_ok_button().grab_focus()

func apply() -> void:
	if staged.is_empty(): return
	if original_text!=editor.source.text:
		staged.clear()
		get_ok_button().disabled=true
		preview.text="Choose a layout file to preview."
		feedback.text=Sound.refused(self,"The scenario changed. Open the layout again to check it against the current draft.")
		return
	editor.write_draft(staged)
	editor.feedback.text="Layout applied. Review it before starting the scenario."
	close()

func close() -> void:
	hide()
	queue_free()
	if is_instance_valid(opener): opener.call_deferred("grab_focus")


# ---------------------------------------------------------------- Sandbox goal presets (PX-039)

## Each preset names one metric the simulation already records, how it is compared and a target.
## Metric definitions live in METRICS so an edited preset keeps exactly what it measures.
const METRICS={
	"wait_per_order":{"label":"Average waiting minutes per order","better":"lower"},
	"on_time_percent":{"label":"Delivered orders on time (%)","better":"higher"},
	"deliveries_per_person":{"label":"Deliveries per crew member","better":"higher"},
	"late_orders":{"label":"Late deliveries","better":"lower"},
	"cash":{"label":"Cash at the end of the shift","better":"higher"}
}
const GOAL_PRESETS={
	"layout_efficiency":{"name":"Layout efficiency","metric":"wait_per_order","target":20},
	"logistics":{"name":"Logistics","metric":"on_time_percent","target":90},
	"staffing":{"name":"Staffing","metric":"deliveries_per_person","target":2},
	"disruption":{"name":"Disruption recovery","metric":"late_orders","target":1},
	"cash":{"name":"Cash","metric":"cash","target":5000}
}

static func goal_preset(id: String) -> Dictionary:
	if not GOAL_PRESETS.has(id): return {}
	var goal: Dictionary=GOAL_PRESETS[id].duplicate(true)
	goal.preset=id
	goal.better=METRICS[goal.metric].better
	return goal

## Starts (or edits) the Sandbox goal: a preset with optional "name" and "target" edits. The metric and
## its comparison come from the preset and cannot be edited into something the game does not measure.
static func set_goal(model, id: String, edits: Dictionary={}) -> String:
	var goal: Dictionary=goal_preset(id)
	if goal.is_empty(): return "Choose a goal preset."
	if edits.has("name"):
		var item_name: String=str(edits.name).strip_edges()
		if item_name.is_empty() or item_name.length()>40: return "Goal names need 1 to 40 characters."
		goal.name=item_name
	if edits.has("target"):
		var target=edits.target
		if not (target is int or target is float) or not is_finite(float(target)) or float(target)<0 or float(target)>1000000: return "Goal targets are numbers from 0 to 1,000,000."
		@warning_ignore("incompatible_ternary")
		goal.target=int(target) if float(target)==floorf(float(target)) else float(target)
	model.set_record("sandbox_goal",goal)
	return ""

static func goal_value(model, metric: String) -> float:
	var s: Dictionary=model.s
	match metric:
		"wait_per_order":
			var jobs: Array=s.jobs
			if jobs.is_empty(): return 0.0
			return float(jobs.reduce(func(sum,job): return sum+int(job.get("wait",0)),0))/jobs.size()
		"on_time_percent": return 100.0*model.on_time()/maxf(1.0,float(s.completed))
		"deliveries_per_person":
			var crew: int=s.workers.filter(func(worker): return not worker.has("departed")).size()
			return float(s.completed)/maxf(1.0,float(crew))
		"late_orders": return float(s.late)
		"cash": return float(s.cash)
	return 0.0

## {"name","metric","label","value","target","better","met"} for the current goal, or {} when none.
static func goal_status(model) -> Dictionary:
	var goal=model.s.get("sandbox_goal",{})
	if not goal is Dictionary or not METRICS.has(goal.get("metric","")): return {}
	var value: float=goal_value(model,goal.metric)
	var lower: bool=METRICS[goal.metric].better=="lower"
	return {"name":goal.name,"metric":goal.metric,"label":METRICS[goal.metric].label,"value":value,"target":float(goal.target),
		"better":METRICS[goal.metric].better,"met":value<=float(goal.target) if lower else value>=float(goal.target)}
