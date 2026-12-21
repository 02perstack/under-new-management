extends ConfirmationDialog
const Sound=preload("res://game/audio/workshop_audio.gd")
## Measured yard/ramp authoring uses the same site record and validation as scenario/save import.
const LengthBox=preload("res://game/ui/length_box.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Terrain=preload("res://game/sim/planner_terrain.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const Units=preload("res://game/sim/units.gd")
const L=preload("res://game/ui/localization.gd")
const Nodes=preload("res://game/ui/nodes.gd")
var editor
var opener: Control
var draft: Dictionary
var starting_text: String
var regions: ItemList
var region_name: LineEdit
var kind: OptionButton
var surface: OptionButton
var direction: OptionButton
var rise: LineEdit
var fields: Dictionary={}
var measured: Label
var feedback: Label
var vehicle: OptionButton
var machine: OptionButton
var route_summary: Label
var route_grid: GridContainer
var last_assessment: Dictionary={}
var vehicle_ids: Array=[]
var selected_index: int=-1

static func open(host, button: Control) -> void:
	var data: Dictionary=host.read_draft(false)
	if data.is_empty(): return
	var parsed=Scenario.parse(JSON.stringify(data))
	if parsed.has("error"):
		host.feedback.text=Sound.refused(host,L.dynamic(parsed.error))
		return
	if int(data.site.get("tile_cm",0))<=0:
		host.feedback.text=Sound.refused(host,L.t("Set a measured tile size before adding yards or ramps."))
		return
	var dialog=new()
	host.add_child(dialog)
	dialog.setup(host,button,data)
	dialog.popup_centered(Vector2i(640,640))
	dialog.region_name.grab_focus.call_deferred()

func setup(host, button: Control, data: Dictionary) -> void:
	editor=host
	opener=button
	draft=data.duplicate(true)
	starting_text=host.source.text
	title=L.t("Measured yards and ramps")
	ok_button_text=L.t("Apply terrain")
	dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	add_child(body)
	var scroll=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(590,520)
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var content=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	label(content,L.t("Regions stay inside the measured floor. Keep a region, then Apply terrain to save the draft."))
	regions=ItemList.new()
	regions.name="TerrainRegions"
	regions.custom_minimum_size.y=85
	regions.item_selected.connect(load_region)
	content.add_child(regions)
	var form=GridContainer.new()
	form.columns=2
	content.add_child(form)
	label(form,L.t("Region name"))
	region_name=LineEdit.new()
	region_name.name="TerrainName"
	region_name.max_length=48
	region_name.accessibility_name=L.t("Region name")
	form.add_child(region_name)
	kind=picker(form,"TerrainKind",L.t("Region kind"),[L.t("Yard"),L.t("Ramp")])
	surface=picker(form,"TerrainSurface",L.t("Surface"),[L.t("Paved"),L.t("Gravel")])
	for field in [["x","Left tile"],["y","Top tile"],["w","Width in tiles"],["h","Depth in tiles"]]:
		fields[field[0]]=number(form,"Terrain"+field[0],L.t(field[1]),0 if field[0] in ["x","y"] else 1,48,0 if field[0] in ["x","y"] else 1)
		fields[field[0]].value_changed.connect(func(_value): update_measurement())
	direction=picker(form,"TerrainDirection",L.t("Uphill direction"),[L.t("East"),L.t("West"),L.t("North"),L.t("South")])
	label(form,L.t("Ramp rise (include units)"))
	rise=LineEdit.new()
	rise.name="TerrainRise"
	rise.text="0.2 m"
	rise.accessibility_name=L.t("Ramp rise (include units)")
	rise.tooltip_text=L.t("Accepts m, cm, mm, ft or in. Stored to the nearest whole centimetre.")
	form.add_child(rise)
	kind.item_selected.connect(func(_index): update_measurement())
	direction.item_selected.connect(func(_index): update_measurement())
	rise.text_changed.connect(func(_text): update_measurement())
	measured=label(content,"")
	var actions=HFlowContainer.new()
	content.add_child(actions)
	button_for(actions,"KeepTerrain",L.t("Keep region"),keep_region)
	button_for(actions,"NewTerrain",L.t("New region"),new_region)
	button_for(actions,"RemoveTerrain",L.t("Remove selected region"),remove_region)
	feedback=label(content,"")
	feedback.name="TerrainFeedback"
	label(content,L.t("Receiving-to-machine route assessment"))
	var route_form=GridContainer.new()
	route_form.columns=2
	content.add_child(route_form)
	vehicle_ids=Vehicles.driven_types()
	var vehicle_names: Array=[]
	for id in vehicle_ids: vehicle_names.append(L.row_text(Vehicles.row(id),"name"))
	vehicle=picker(route_form,"TerrainVehicle",L.t("Handling unit"),vehicle_names)
	var machines: Array=[]
	for index in draft.stations.size(): machines.append(str(index+1)+" - "+str(draft.stations[index].get("name",Scenario.Model.TYPES[int(draft.stations[index].kind)])))
	machine=picker(route_form,"TerrainMachine",L.t("Target machine"),machines)
	fields.kg=number(route_form,"TerrainLoadKg",L.t("Load mass (kg)"),1,40000,60)
	fields.cm=LengthBox.apply(number(route_form,"TerrainLoadCm",L.t(LengthBox.caption("Load length (cm)")),1,2000,120))
	fields.width_cm=LengthBox.apply(number(route_form,"TerrainLoadWidth",L.t(LengthBox.caption("Load width (cm)")),0,2000,0))
	button_for(content,"AssessTerrainRoute",L.t("Assess route on staged terrain"),assess_route)
	route_summary=label(content,"")
	route_summary.name="TerrainRouteResult"
	label(content,L.t("Grade and surface limits are game assumptions, not a calibrated safety assessment. No live moves are dispatched by this preview."))
	route_grid=GridContainer.new()
	route_grid.columns=int(draft.site.width)
	content.add_child(route_grid)
	confirmed.connect(apply)
	canceled.connect(close)
	close_requested.connect(close)
	refresh_regions()
	new_region()

func label(parent: Control, text: String) -> Label:
	var node=Label.new()
	node.text=text
	node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	node.custom_minimum_size.x=260 if parent is GridContainer else 560
	parent.add_child(node)
	return node

func number(parent: Control, key: String, caption: String, low: int, high: int, value: int) -> SpinBox:
	label(parent,caption)
	var node=SpinBox.new()
	node.name=key
	node.min_value=low
	node.max_value=high
	node.value=value
	node.get_line_edit().accessibility_name=caption
	node.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(node)
	return node

func picker(parent: Control, key: String, caption: String, choices: Array) -> OptionButton:
	label(parent,caption)
	var node=OptionButton.new()
	node.name=key
	node.accessibility_name=caption
	for choice in choices: node.add_item(choice)
	parent.add_child(node)
	return node

func button_for(parent: Control, key: String, caption: String, action: Callable) -> void:
	var node=Button.new()
	node.name=key
	node.text=caption
	node.pressed.connect(action)
	parent.add_child(node)

func record_from_form() -> Dictionary:
	var record={"name":region_name.text.strip_edges(),"kind":"yard" if kind.selected==0 else "ramp","bounds":[int(fields.x.value),int(fields.y.value),int(fields.w.value),int(fields.h.value)],"surface":"paved" if surface.selected==0 else "gravel"}
	if kind.selected==1:
		var parsed=Units.parse_length(rise.text)
		if parsed.has("error"): return {"error":L.t("Enter a ramp rise with a length unit, for example 20 cm or 8 in.")}
		record.rise_cm=roundi(float(parsed.mm)/10.0)
		record.direction=["east","west","north","south"][direction.selected]
	return record

func update_measurement() -> void:
	if measured==null: return
	direction.disabled=kind.selected!=1
	rise.editable=kind.selected==1
	var pitch=int(draft.site.tile_cm)
	measured.text=L.f("Measured region: %.2f m wide by %.2f m deep.",[fields.w.value*pitch/100.0,fields.h.value*pitch/100.0])
	if kind.selected==1:
		var record=record_from_form()
		if record.has("error"): measured.text+=" "+record.error
		else: measured.text+=" "+L.f("Stored rise: %d cm. Grade: %.1f%%.",[record.rise_cm,Terrain.grade(draft.site,record)])

func refresh_regions() -> void:
	regions.clear()
	for record in draft.site.get("terrain",[]):
		regions.add_item(record.name+" - "+L.t("Yard" if record.kind=="yard" else "Ramp"))

func new_region() -> void:
	selected_index=-1
	regions.deselect_all()
	region_name.text=""
	kind.select(0)
	surface.select(0)
	for key in ["x","y"]: fields[key].value=0
	for key in ["w","h"]: fields[key].value=1
	direction.select(0)
	rise.text="0.2 m"
	update_measurement()
	region_name.grab_focus()

func load_region(index: int) -> void:
	var records: Array=draft.site.get("terrain",[])
	if index<0 or index>=records.size(): return
	selected_index=index
	var record: Dictionary=records[index]
	region_name.text=record.name
	kind.select(0 if record.kind=="yard" else 1)
	surface.select(0 if record.surface=="paved" else 1)
	for i in 4: fields[["x","y","w","h"][i]].value=record.bounds[i]
	direction.select(["east","west","north","south"].find(record.get("direction","east")))
	rise.text=L.f("%s cm",[str(record.get("rise_cm",20))])
	update_measurement()

func keep_region() -> void:
	var record=record_from_form()
	if record.has("error"):
		feedback.text=Sound.refused(self,record.error)
		return
	var candidate=draft.duplicate(true)
	var error=Terrain.set_region(candidate.site,record,selected_index)
	if not error.is_empty():
		feedback.text=Sound.refused(self,L.dynamic(error))
		return
	var parsed=Scenario.parse(JSON.stringify(candidate))
	if parsed.has("error"):
		feedback.text=Sound.refused(self,L.dynamic(parsed.error))
		return
	draft=candidate
	if selected_index<0: selected_index=draft.site.terrain.size()-1
	refresh_regions()
	regions.select(selected_index)
	feedback.text=L.t("Region kept in the preview. Apply terrain to save it.")
	last_assessment={}
	route_summary.text=""

func remove_region() -> void:
	if Terrain.remove_region(draft.site,selected_index):
		refresh_regions()
		new_region()
		last_assessment={}
		route_summary.text=""

func assess_route() -> void:
	var parsed=Scenario.parse(JSON.stringify(draft))
	if parsed.has("error"):
		route_summary.text=Sound.refused(self,L.dynamic(parsed.error))
		return
	var model=parsed.model
	last_assessment=Terrain.assess(model,vehicle_ids[vehicle.selected],model.service_cell(machine.selected),int(fields.kg.value),LengthBox.cm(fields.cm),LengthBox.cm(fields.width_cm))
	route_summary.text=L.t("Route available on this staged plan.") if last_assessment.ok else L.t("Route blocked on this staged plan.")
	route_summary.text+=" "+L.dynamic(str(last_assessment.get("reason","")))
	route_summary.text+=" "+L.f("Vehicle grade assumption: %.1f%%.",[float(last_assessment.get("grade_limit",0))])
	Nodes.clear_children(route_grid)
	var route: Array=last_assessment.get("route",[]).map(func(tile): return Vector2i(int(tile[0]),int(tile[1])))
	for y in model.site_height():
		for x in model.site_width():
			var cell=Vector2i(x,y)
			var tile=Label.new()
			tile.custom_minimum_size=Vector2(24,20)
			tile.text="S" if cell==model.receiving_cell() else ("M" if cell==model.service_cell(machine.selected) else ("+" if cell in route else ("#" if model.blocked(cell) else ".")))
			tile.accessibility_name=L.f("Route tile %d, %d: %s",[x,y,tile.text])
			route_grid.add_child(tile)

func apply() -> void:
	if editor.source.text!=starting_text:
		feedback.text=Sound.refused(self,L.t("The scenario changed. Reopen yards and ramps to edit the current draft."))
		return
	var parsed=Scenario.parse(JSON.stringify(draft))
	if parsed.has("error"):
		feedback.text=Sound.refused(self,L.dynamic(parsed.error))
		return
	editor.write_draft(draft)
	close()

func close() -> void:
	hide()
	queue_free()
	if is_instance_valid(opener): opener.grab_focus.call_deferred()
