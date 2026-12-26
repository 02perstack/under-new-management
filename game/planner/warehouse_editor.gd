extends "res://game/planner/scenario_editor_dialog.gd"
const L=preload("res://game/ui/localization.gd")

const MAX_RACKS=8

var draft: Dictionary
var layout
var warehouse: Dictionary
var selected_tile=Vector2i(-1,-1)
var tiles: Dictionary={}
var reserved: Dictionary={}
var racks: OptionButton
var name_input: LineEdit
var rack_capacity: SpinBox
var intake: SpinBox
var travel: SpinBox
var rack_scroll: ScrollContainer
var stock_locations: Array[OptionButton]=[]
var save_rack: Button
var remove_rack: Button
var tile_label: Label

static func open(host, source: Dictionary, button: Control) -> void:
	var geometry=source.duplicate(true)
	geometry.erase("warehouse")
	if geometry.get("input_sources") is Dictionary: geometry.input_sources.erase("warehouse")
	var result=Scenario.parse(JSON.stringify(geometry))
	if not result.has("model"):
		host.feedback.text=Sound.refused(host,result.get("error","Could not load the floor geometry."))
		return
	var existing=source.get("warehouse",{})
	if not existing is Dictionary or not existing.get("locations",[]) is Array or not existing.get("opening_locations",[]) is Array:
		host.feedback.text=Sound.refused(host,"Repair the warehouse object in the scenario JSON before editing it.")
		return
	for location in existing.get("locations",[]):
		if not location is Dictionary or not location.get("name") is String or not location.get("cell") is Array:
			host.feedback.text=Sound.refused(host,"Repair the rack name and tile records before editing the warehouse.")
			return
		if location.cell.size()!=2 or location.cell.any(func(value): return not (value is int or value is float)):
			host.feedback.text=Sound.refused(host,"Repair the rack tile coordinates before editing the warehouse.")
			return
	var dialog=new()
	host.add_child(dialog)
	dialog.setup(host,source,result.model,button)
	dialog.popup_centered(Vector2i(650,570))
	dialog.racks.grab_focus()

func setup(host, source: Dictionary, model, button: Control) -> void:
	editor=host
	opener=button
	draft=source.duplicate(true)
	layout=model
	warehouse={"intake_capacity":100,"transfer_minutes":5,"locations":[],"opening_locations":[-1,-1,-1]}
	warehouse.merge(draft.get("warehouse",{}),true)
	if warehouse.opening_locations.size()!=Scenario.Model.MATERIALS.size():
		warehouse.opening_locations=[-1,-1,-1]

	title="Warehouse setup"
	ok_button_text="Apply warehouse"
	dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	add_child(body)
	var hint=Label.new()
	hint.custom_minimum_size.x=600
	hint.size.x=600
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	hint.text="Select a free tile for a rack. Add the rack, then choose where opening stock is stored."
	body.add_child(hint)
	var receiving=HBoxContainer.new()
	body.add_child(receiving)
	add_caption(receiving,"Receiving capacity")
	intake=number(receiving,1,10000,warehouse.intake_capacity)
	intake.name="Intake"
	intake.tooltip_text="Maximum units held at Receiving."
	add_caption(receiving,"Transfer (min)")
	travel=number(receiving,1,Scenario.Model.SHIFT_LENGTH,warehouse.transfer_minutes)
	travel.name="Travel"
	travel.tooltip_text="Simulated minutes for a transfer from Receiving to storage."

	var edit=HBoxContainer.new()
	body.add_child(edit)
	racks=OptionButton.new()
	racks.name="RackPicker"
	racks.custom_minimum_size.x=180
	racks.fit_to_longest_item=false
	racks.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	racks.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	edit.add_child(racks)
	name_input=LineEdit.new()
	name_input.name="RackName"
	name_input.max_length=60
	name_input.custom_minimum_size.x=140
	name_input.placeholder_text="Rack name"
	name_input.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	edit.add_child(name_input)
	add_caption(edit,"Capacity")
	rack_capacity=number(edit,1,10000,100)
	rack_capacity.name="RackCapacity"

	var actions=HBoxContainer.new()
	body.add_child(actions)
	save_rack=Button.new()
	save_rack.name="KeepRack"
	save_rack.pressed.connect(keep_rack)
	actions.add_child(save_rack)
	remove_rack=Button.new()
	remove_rack.name="RemoveRack"
	remove_rack.text="Remove rack"
	remove_rack.pressed.connect(erase_rack)
	actions.add_child(remove_rack)
	tile_label=Label.new()
	actions.add_child(tile_label)

	rack_scroll=ScrollContainer.new()
	rack_scroll.follow_focus=true
	rack_scroll.custom_minimum_size=Vector2(600,202)
	body.add_child(rack_scroll)
	var grid=GridContainer.new()
	grid.name="WarehouseTiles"
	grid.columns=layout.site_width()
	rack_scroll.add_child(grid)
	reserved[layout.receiving_cell()]="R"
	reserved[layout.dispatch_cell()]="D"
	for index in layout.s.stations.size():
		reserved[layout.service_cell(index)]="M"
	for y in layout.site_height():
		for x in layout.site_width():
			var cell=Vector2i(x,y)
			var tile=Button.new()
			tile.custom_minimum_size=Vector2(22,22)
			tile.disabled=reserved.has(cell) or layout.blocked(cell)
			tile.toggle_mode=not tile.disabled
			tile.pressed.connect(func(): select_tile(cell))
			grid.add_child(tile)
			tiles[cell]=tile
	add_caption(body,"R Receiving · D Dispatch · M machine service · ■ blocked")
	var origins=GridContainer.new()
	origins.columns=2
	body.add_child(origins)
	for material in Scenario.Model.MATERIALS.size():
		add_caption(origins,L.f("%s · %d opening units",[L.t(Scenario.Model.MATERIALS[material]),draft.stock[material]]))
		var pick=OptionButton.new()
		pick.name="Stock%d" % material
		pick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		pick.fit_to_longest_item=false
		pick.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		pick.item_selected.connect(func(index: int): warehouse.opening_locations[material]=index-1)
		origins.add_child(pick)
		stock_locations.append(pick)
	feedback=Label.new()
	feedback.name="Error"
	feedback.custom_minimum_size.x=600
	feedback.size.x=600
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(feedback)
	racks.item_selected.connect(load_rack)
	confirmed.connect(apply)
	canceled.connect(close)
	close_requested.connect(close)
	refresh_pickers(0)

func number(parent: Control, low: int, high: int, value) -> SpinBox:
	var field=SpinBox.new()
	field.custom_minimum_size.x=82
	field.min_value=low
	field.max_value=high
	field.value=value if value is int or value is float else low
	parent.add_child(field)
	return field

func add_caption(parent: Control, title_text: String) -> void:
	var label=Label.new()
	label.text=title_text
	parent.add_child(label)

func refresh_pickers(selection: int) -> void:
	racks.clear()
	racks.add_item("New rack")
	for index in warehouse.locations.size():
		racks.add_item("%d · %s" % [index+1,warehouse.locations[index].name])
	racks.select(selection)
	for material in stock_locations.size():
		var pick: OptionButton=stock_locations[material]
		pick.clear()
		pick.add_item("Receiving")
		for index in warehouse.locations.size():
			pick.add_item(warehouse.locations[index].name)
		var previous=warehouse.opening_locations[material]
		var index: int=int(previous) if previous is int or previous is float else -1
		if index<-1 or index>=warehouse.locations.size(): index=-1
		warehouse.opening_locations[material]=index
		pick.select(index+1)
	load_rack(selection)

func load_rack(selection: int) -> void:
	var exists=selection>0
	var location: Dictionary=warehouse.locations[selection-1] if exists else {}
	name_input.text=location.get("name","")
	var capacity=location.get("capacity",100)
	rack_capacity.set_value_no_signal(int(capacity) if capacity is int or capacity is float else 100)
	selected_tile=layout.cell_vec(location.cell) if exists else Vector2i(-1,-1)
	save_rack.text="Update rack" if exists else "Add rack"
	remove_rack.disabled=not exists
	feedback.text=""
	refresh_map()
	if tiles.has(selected_tile): rack_scroll.ensure_control_visible.call_deferred(tiles[selected_tile])

func select_tile(cell: Vector2i) -> void:
	selected_tile=cell
	refresh_map()

func refresh_map() -> void:
	var occupied: Dictionary={}
	for index in warehouse.locations.size():
		occupied[layout.cell_vec(warehouse.locations[index].cell)]=index+1
	tile_label.text=L.f("Tile (%d, %d)",[selected_tile.x,selected_tile.y]) if tiles.has(selected_tile) else "Select a free tile"
	save_rack.disabled=not tiles.has(selected_tile) or reserved.has(selected_tile) or layout.blocked(selected_tile)
	for cell in tiles:
		var tile: Button=tiles[cell]
		tile.text=reserved.get(cell,"■" if tile.disabled else str(occupied[cell]) if occupied.has(cell) else "·")
		tile.tooltip_text=L.f("Tile (%d, %d)",[cell.x,cell.y])
		if not tile.disabled: tile.set_pressed_no_signal(cell==selected_tile)

func keep_rack() -> void:
	if save_rack.disabled: return
	if layout.path_between(layout.receiving_cell(),selected_tile).is_empty():
		feedback.text=Sound.refused(self,"Choose a rack tile reachable from Receiving.")
		return
	var title_text=name_input.text.strip_edges()
	if not Scenario.valid_name(title_text):
		feedback.text=Sound.refused(self,"Enter a rack name from 1 to 60 characters.")
		return
	var index: int=racks.selected-1
	if index<0 and warehouse.locations.size()>=MAX_RACKS:
		feedback.text=Sound.refused(self,"A warehouse supports up to eight racks.")
		return
	var point=[selected_tile.x,selected_tile.y]
	for other in warehouse.locations.size():
		if other==index: continue
		var existing: Dictionary=warehouse.locations[other]
		if existing.cell==point or existing.name.nocasecmp_to(title_text)==0:
			feedback.text=Sound.refused(self,"Choose a different rack name and tile.")
			return
	var record={"name":title_text,"cell":point,"capacity":int(rack_capacity.value)}
	if index<0:
		warehouse.locations.append(record)
		index=warehouse.locations.size()-1
	else:
		warehouse.locations[index]=record
	refresh_pickers(index+1)

func erase_rack() -> void:
	var index: int=racks.selected-1
	if index<0: return
	warehouse.locations.remove_at(index)
	var moved=false
	for material in warehouse.opening_locations.size():
		var assigned: int=warehouse.opening_locations[material]
		if assigned==index:
			warehouse.opening_locations[material]=-1
			moved=true
		elif assigned>index: warehouse.opening_locations[material]=assigned-1
	refresh_pickers(0)
	if moved: feedback.text="Opening stock assigned to the removed rack now starts at Receiving."

func apply() -> void:
	var index: int=racks.selected-1
	if index<0:
		if not name_input.text.strip_edges().is_empty() or tiles.has(selected_tile):
			feedback.text=Sound.refused(self,"Add the new rack before applying the warehouse.")
			return
	else:
		var current: Dictionary=warehouse.locations[index]
		if current.name!=name_input.text.strip_edges() or current.cell!=[selected_tile.x,selected_tile.y] or current.get("capacity")!=int(rack_capacity.value):
			feedback.text=Sound.refused(self,"Update the selected rack before applying the warehouse.")
			return
	if warehouse.locations.is_empty():
		draft.erase("warehouse")
		if draft.get("input_sources",{}).has("warehouse"): draft.input_sources.erase("warehouse")
	else:
		warehouse.intake_capacity=int(intake.value)
		warehouse.transfer_minutes=int(travel.value)
		draft.warehouse=warehouse
	commit_draft(draft,"Could not apply the warehouse.")

