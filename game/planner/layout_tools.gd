extends PopupPanel

const Units=preload("res://game/sim/units.gd")
const Model=preload("res://game/sim/simulation.gd")
const Partial=preload("res://game/sim/partial_blueprints.gd")
const SitePlacement=preload("res://game/sim/site_placement.gd")
const L=preload("res://game/ui/localization.gd")
const DialogFit=preload("res://game/ui/dialog_fit.gd")
const Sound=preload("res://game/audio/workshop_audio.gd")
const Builder=preload("res://game/ui/builder_actions.gd")
const BLUEPRINT_PATH="user://factory_blueprint.json"
const LIBRARY_PATH="user://factory_blueprints.json"
const LIBRARY_LIMIT=32
var game: Control
var summary: Label
var blueprint_name: LineEdit
var apply_button: Button
var selector: OptionButton
var blueprints: Array=[]
var captured_region: Dictionary={}
var save_region_button: Button
var paste_button: Button
var return_focus: WeakRef
var edits:=HFlowContainer.new()

func _init(owner_game: Control) -> void:
	game=owner_game
	title=L.t("Factory blueprint library")
	var content=VBoxContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,16)
	add_child(content)
	var heading=Label.new()
	heading.text=L.t("BLUEPRINT LIBRARY")
	heading.theme_type_variation="RibbonLabel"
	content.add_child(heading)
	summary=Label.new()
	summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	summary.custom_minimum_size=Vector2(420,80)
	content.add_child(summary)
	# #1910: every action that works on the floor by a key has a button here too.
	content.add_child(edits)
	for action in Builder.ACTIONS:
		var edit=Button.new()
		edit.name="Edit_"+action
		edit.text=L.t(Builder.ACTIONS[action].text)
		edit.pressed.connect(func():
			hide()
			game.placement_tool.act(action,true))
		edits.add_child(edit)
	selector=OptionButton.new()
	selector.item_selected.connect(select_blueprint)
	content.add_child(selector)
	blueprint_name=LineEdit.new()
	blueprint_name.placeholder_text=L.t("Blueprint name")
	blueprint_name.max_length=48
	content.add_child(blueprint_name)
	var save_button=Button.new()
	save_button.text=L.t("Save current floor under this name")
	save_button.pressed.connect(capture)
	content.add_child(save_button)
	apply_button=Button.new()
	apply_button.text=L.t("Build saved blueprint on empty floor")
	apply_button.pressed.connect(apply_saved)
	content.add_child(apply_button)
	# PX-032: starter cells are placed like a paste, on any floor, at the tile the player clicks next.
	for id in STARTER_CELLS:
		var starter=Button.new()
		starter.name="Starter_"+id
		starter.text=L.t(STARTER_CELLS[id].name)
		starter.tooltip_text=L.t("Place this editable sample cell at a floor tile; each machine costs its normal price and can be moved or removed.")
		starter.pressed.connect(func():
			hide()
			game.placement_tool.begin_starter(id))
		content.add_child(starter)
	var select_region=Button.new()
	select_region.name="SelectRegion"
	select_region.text=L.t("Select a rectangle on the floor")
	select_region.tooltip_text=L.t("Choose two opposite corners by clicking, or use the floor cursor and Enter. Only enclosed machines and compatible internal links are copied.")
	select_region.pressed.connect(func():
		hide()
		game.placement_tool.begin_region_capture())
	content.add_child(select_region)
	save_region_button=Button.new()
	save_region_button.name="SaveRegion"
	save_region_button.text=L.t("Save selected rectangle under this name")
	save_region_button.pressed.connect(save_region)
	content.add_child(save_region_button)
	paste_button=Button.new()
	paste_button.name="PasteRegion"
	paste_button.text=L.t("Place saved partial blueprint")
	paste_button.pressed.connect(paste_saved)
	content.add_child(paste_button)
	var close=Button.new()
	close.text=L.t("Back to floor")
	close.pressed.connect(hide)
	popup_hide.connect(restore_focus)
	content.add_child(close)

func open_blueprints() -> void:
	var focused=game.get_viewport().gui_get_focus_owner()
	return_focus=weakref(focused) if focused!=null else null
	game.running=false
	game.cancel_tool()
	game.refresh()
	blueprints=load_library()
	refresh_selector(0)
	for edit in edits.get_children():
		var action: String=edit.name.trim_prefix("Edit_")
		edit.disabled=action in Builder.ON_SELECTION and game.selected.items.is_empty()
		edit.tooltip_text=Builder.key_hint(action,game.shell.builder_key(action))
	popup_centered(Vector2i(560,540))
	DialogFit.settle(weakref(self))
	blueprint_name.grab_focus.call_deferred()


func restore_focus() -> void:
	var target=return_focus.get_ref() if return_focus!=null else null
	if target is Control and is_instance_valid(target) and target.is_visible_in_tree(): target.grab_focus()

func receive_region(area: Rect2i) -> void:
	captured_region=Partial.capture(game.model,"Selection",area)
	if captured_region.is_empty():
		game.refuse(L.t("The rectangle has no complete machines or zones. Select both corners around the entire footprint."))
		return
	blueprints=load_library()
	refresh_selector(0)
	blueprint_name.text=""
	popup_centered(Vector2i(560,540))
	DialogFit.settle(weakref(self))
	blueprint_name.grab_focus.call_deferred()
	update_summary()

func save_region() -> void:
	var chosen_name=blueprint_name.text.strip_edges()
	if chosen_name.is_empty():
		update_summary(Sound.refused(self,L.t("Enter a blueprint name.")))
		return
	if captured_region.is_empty(): return
	var blueprint=captured_region.duplicate(true)
	blueprint.name=chosen_name
	var updated=blueprints.duplicate(true)
	var index=upsert(updated,blueprint)
	if index<0:
		update_summary(Sound.refused(self,L.t("Library is full. Reuse a name to replace an existing blueprint.")))
		return
	if not write_library(updated):
		update_summary(Sound.refused(self,L.t("Could not save the library. Existing blueprints were retained.")))
		return
	blueprints=updated
	captured_region={}
	refresh_selector(index)
	update_summary(L.t("Blueprint saved."))

func paste_saved() -> void:
	var saved=selected_blueprint()
	if saved.is_empty() or not bool(saved.get("partial",false)): return
	hide()
	game.placement_tool.begin_paste(saved,"saved:"+saved.name)

func refresh_selector(index: int) -> void:
	selector.clear()
	for blueprint in blueprints: selector.add_item(blueprint.name)
	selector.disabled=blueprints.is_empty()
	if blueprints.is_empty():
		selector.add_item(L.t("No saved blueprints"))
		select_blueprint(0)
	else:
		selector.select(index)
		select_blueprint(index)

func select_blueprint(index: int) -> void:
	blueprint_name.text=blueprints[index].name if index<blueprints.size() else ""
	update_summary()

func selected_blueprint() -> Dictionary:
	var index: int=selector.selected
	return blueprints[index] if index>=0 and index<blueprints.size() else {}

func update_summary(message: String="") -> void:
	var saved=selected_blueprint()
	var detail=L.t("No saved blueprint.")
	if not saved.is_empty():
		var cost=paste_cost(game.model,saved)
		detail=L.f("%s | %d stations | %s to build",[saved.name,saved.stations.size(),L.money(cost)])
	summary.text=detail+"\n"+L.t("Build on an empty site. Use a new name to add a blueprint or reuse a name to replace it.")
	if not message.is_empty(): summary.text+="\n"+L.dynamic(message)
	apply_button.disabled=saved.is_empty() or bool(saved.get("partial",false)) or not game.model.s.stations.is_empty()
	paste_button.disabled=saved.is_empty() or not bool(saved.get("partial",false))
	save_region_button.disabled=captured_region.is_empty()
	if not saved.is_empty() and int(saved.get("version",1))==2:
		summary.text=L.f("%s · %d machines · %d links · %d zones · %s",[saved.name,saved.stations.size(),saved.links.size(),saved.zones.size(),L.money(paste_cost(game.model,saved))])+"\n"+L.t("Place on any compatible floor. R rotates; Escape cancels. One undo reverses the whole paste.")
		if not message.is_empty(): summary.text+="\n"+L.dynamic(message)
	var retimed: int=0 if saved.is_empty() else Partial.retimed(game.model,saved)
	if retimed>0: summary.text+="\n"+L.f("Machines that get the catalogue's working time: %d.",[retimed])
	if not captured_region.is_empty(): summary.text+="\n"+L.f("Selected rectangle: %d × %d tiles, %d machines. Enter a name and save it.",[captured_region.size[0],captured_region.size[1],captured_region.stations.size()])

func capture() -> void:
	if game.model.s.stations.is_empty():
		update_summary(Sound.refused(self,"Build a floor before saving it."))
		return
	var item_name=blueprint_name.text.strip_edges()
	if item_name.is_empty():
		update_summary(Sound.refused(self,"Enter a blueprint name."))
		return
	var updated=blueprints.duplicate()
	var index=upsert(updated,from_model(game.model,item_name))
	if index<0:
		update_summary(Sound.refused(self,"Library is full. Reuse a name to replace an existing blueprint."))
		return
	if not write_library(updated):
		update_summary(Sound.refused(self,"Could not save the library. Existing blueprints were retained."))
		return
	blueprints=updated
	refresh_selector(index)
	update_summary("Blueprint saved.")

func apply_saved() -> void:
	var error=apply_to(game.model,selected_blueprint())
	if not error.is_empty():
		update_summary(Sound.refused(self,error))
		return
	game.set_status("Blueprint built. Ctrl+Z undoes the whole layout before time advances.")
	game.refresh()
	hide()

static func upsert(library: Array, blueprint: Dictionary) -> int:
	var key: String=blueprint.name.to_lower()
	for i in library.size():
		if library[i].name.to_lower()==key:
			library[i]=blueprint
			return i
	if library.size()>=LIBRARY_LIMIT: return -1
	library.append(blueprint)
	return library.size()-1

# The library, else its backup when the library is damaged, else the legacy single blueprint.
static func load_library(path: String=LIBRARY_PATH, legacy_path: String=BLUEPRINT_PATH) -> Array:
	for candidate in [path,path+".backup"]:
		var library=read_library(candidate)
		if library!=null: return library
	if not FileAccess.file_exists(legacy_path): return []
	var legacy=JSON.parse_string(FileAccess.get_file_as_string(legacy_path))
	return [legacy] if valid_blueprint(legacy) else []

## The valid blueprints in a library file, or null when the file is missing or unreadable.
static func read_library(path: String):
	if not FileAccess.file_exists(path): return null
	var parser=JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path))!=OK: return null
	var data=parser.data
	if not data is Dictionary or not Units.whole(data.get("version"),1,1) or not data.get("blueprints") is Array: return null
	var library: Array=[]
	for blueprint in data.blueprints:
		if valid_blueprint(blueprint): upsert(library,blueprint)
	return library

# Keeps the last readable library as .backup, so one damaged write never loses every blueprint. A file that cannot be
# read stays as it is under the name .damaged.
static func write_library(library: Array, path: String=LIBRARY_PATH) -> bool:
	var kept: String=path+(".damaged" if read_library(path)==null else ".backup")
	if FileAccess.file_exists(path) and DirAccess.copy_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(kept))!=OK:
		return false
	var temporary=path+".pending"
	var file=FileAccess.open(temporary,FileAccess.WRITE)
	if file==null: return false
	file.store_string(JSON.stringify({"version":1,"blueprints":library}))
	file.flush()
	var error=file.get_error()
	file.close()
	if error!=OK: return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),ProjectSettings.globalize_path(path))==OK

## Adds one blueprint to the library on disk. Returns why not, or "".
static func keep(blueprint: Dictionary) -> String:
	var library: Array=load_library()
	if upsert(library,blueprint)<0: return "Library is full. Reuse a name to replace an existing blueprint."
	return "" if write_library(library) else "Could not save the library. Existing blueprints were retained."

static func from_model(model, item_name: String) -> Dictionary:
	var stations: Array=[]
	for station in model.s.stations:
		var design={"kind":station.kind,"cell":station.cell.duplicate(),"rotation":station.get("rotation",0)}
		for key in ["footprint","shape","name","process_minutes","infeed","outfeed","utilities","attachment"]:
			if station.has(key): design[key]=station[key].duplicate() if station[key] is Array else station[key]
		stations.append(design)
	return {"version":1,"name":item_name,"stations":stations}

static func valid_blueprint(value) -> bool:
	if value is Dictionary and Units.whole(value.get("version"),2,2): return Partial.validate(value)
	if not value is Dictionary or not Units.whole(value.get("version"),1,1) or not value.get("name") is String: return false
	var stations=value.get("stations")
	if not stations is Array or stations.is_empty() or stations.size()>Model.MAX_SITE_SIZE*Model.MAX_SITE_SIZE: return false
	for station in stations:
		if not station is Dictionary: return false
		var cell=station.get("cell")
		if not cell is Array or cell.size()!=2: return false
		if not valid_integer(station.get("kind"),Model.PRICES.size()): return false
		if not valid_integer(station.get("rotation"),Model.SERVICE_DIRECTIONS.size()): return false
		if not valid_integer(cell[0],Model.MAX_SITE_SIZE) or not valid_integer(cell[1],Model.MAX_SITE_SIZE): return false
		if station.has("footprint"):
			var box_size=station.footprint
			if not box_size is Array or box_size.size()!=2 or not valid_integer(box_size[0],7) or not valid_integer(box_size[1],7) or box_size[0]<1 or box_size[1]<1: return false
		if station.has("name") and (not station.name is String or station.name.length()>60 or station.name.strip_edges().is_empty()): return false
		if station.has("process_minutes") and (not valid_integer(station.process_minutes,221) or station.process_minutes<1): return false
		if not Model.MachineServices.valid_station(station) or (station.has("shape") and not Model.valid_shape(station.shape,station.get("footprint",[1,1]))): return false
	return true

static func valid_integer(value, limit: int) -> bool:
	return (value is int or value is float) and value>=0 and value<limit and value==int(value)

# Test the complete plan on a copy before changing cash, assignments or undo state.
static func apply_to(model, blueprint: Dictionary) -> String:
	if bool(blueprint.get("partial",false)): return "Use partial blueprint placement for this selection."
	if not valid_blueprint(blueprint): return "Blueprint is missing or invalid."
	if not model.s.stations.is_empty(): return "A blueprint can only be built on an empty floor."
	var staged=model.copy_model()
	var before_cash: float=model.s.cash
	for station in blueprint.stations.map(Partial.sold):
		var cell=Vector2i(int(station.cell[0]),int(station.cell[1]))
		var box_size=staged.cell_vec(station.get("footprint",[1,1]))
		var message: String=staged.place(int(station.kind),cell,-1,int(station.rotation),false,box_size,int(station.get("cost",-1)))
		if not message.begins_with("Layout updated"):
			return "Blueprint could not be built: "+message
		for key in ["name","process_minutes","shape","infeed","outfeed","utilities","attachment"]:
			if station.has(key): staged.s.stations.back()[key]=station[key]
		for row in Partial.Catalogue.machines(int(station.kind)): # a saved floor does not hold these, and the machine was paid for (#1910)
			if row.name==station.get("name",""): staged.s.stations.back().merge({"max_workpiece":{"kg":int(row.max_kg),"cm":int(row.max_cm)},"output_buffer":clampi(int(row.output_buffer),0,8)},true)
	model.s=staged.s
	model.record_layout([],before_cash-model.s.cash)
	model.log_event("Built blueprint: "+blueprint.name)
	return ""


# ---------------------------------------------------------------- Partial blueprints and starter cells

## Station keys a copy carries so a pasted catalogue machine works and costs exactly like the original.
const COPY_KEYS=["footprint","shape","name","process_minutes","max_workpiece","output_buffer","cost","infeed","outfeed","utilities","attachment"]

## HF-23: a partial blueprint of the machines anchored inside `area`, with cells relative to its corner.
static func from_region(model, item_name: String, area: Rect2i) -> Dictionary:
	var stations: Array=[]
	for station in model.s.stations:
		var cell: Vector2i=model.cell_vec(station.cell)
		if not area.has_point(cell): continue
		var design={"kind":int(station.kind),"cell":[cell.x-area.position.x,cell.y-area.position.y],"rotation":int(station.get("rotation",0))}
		for key in COPY_KEYS:
			if station.has(key): design[key]=station[key].duplicate(true) if station[key] is Array or station[key] is Dictionary else station[key]
		stations.append(design)
	return {"version":1,"name":item_name,"stations":stations,"partial":true}

## HF-23 copy: one machine as a single-station partial blueprint, which R can turn.
static func copy_station(model, index: int) -> Dictionary:
	if index<0 or index>=model.s.stations.size(): return {}
	var station: Dictionary=model.s.stations[index]
	var copy: Dictionary=from_region(model,str(station.get("name",model.TYPES[int(station.kind)])).left(48),Rect2i(model.cell_vec(station.cell),Vector2i.ONE))
	copy.merge({"version":2,"size":Partial.pair(model.footprint_size(station)),"links":[],"zones":{},"aisle_rules":[]},true)
	return copy

## Total charged for pasting a blueprint: each machine's own price (catalogue cost or base price).
static func paste_cost(model, blueprint: Dictionary) -> int:
	if int(blueprint.get("version",1))==2: return Partial.cost(model,blueprint)
	var total: int=0
	for station in blueprint.get("stations",[]).map(Partial.sold):
		total+=int(station.get("cost",model.PRICES[int(station.kind)]))
	return total

## HF-23 / PX-032: places a (partial) blueprint with its corner at `anchor` on a floor that may already
## have machines, through model.place for every machine (same placement and cost rules as manual
## building). Staged on a copy: nothing changes unless every machine fits. One undo removes it all.
static func paste_at(model, blueprint: Dictionary, anchor: Vector2i) -> String:
	if int(blueprint.get("version",1))==2: return Partial.paste(model,blueprint,anchor)
	if not valid_blueprint(blueprint): return "Blueprint is missing or invalid."
	var staged=model.copy_model()
	var before: Array=model.s.stations.duplicate(true)
	var before_cash: float=model.s.cash
	for station in blueprint.stations.map(Partial.sold):
		var cell: Vector2i=anchor+Vector2i(int(station.cell[0]),int(station.cell[1]))
		var box_size: Vector2i=staged.cell_vec(station.get("footprint",[1,1]))
		var message: String=SitePlacement.machine_blocker(staged,cell,int(station.rotation),box_size)
		if message.is_empty(): message=staged.place(int(station.kind),cell,-1,int(station.rotation),false,box_size,int(station.get("cost",-1)))
		if not message.begins_with("Layout updated"): return "Blueprint could not be placed: "+message
		for key in COPY_KEYS:
			if station.has(key) and key!="footprint": staged.s.stations.back()[key]=station[key].duplicate(true) if station[key] is Array or station[key] is Dictionary else station[key]
	model.s=staged.s
	model.record_layout(before,before_cash-model.s.cash)
	model.replan_travel()
	model.log_event("Placed %s (%d machines)." % [blueprint.name,blueprint.stations.size()])
	return ""

## #1910: moves the machines of a blueprint that carries their places in the list as "move", each at the usual price of a
## move. Returns which one cannot stand there and why, or "". Some may have moved then: try it on a copy first.
## shortcut: they move one after another, so two that trade places are refused, move them over a free tile first.
static func move_together(model, blueprint: Dictionary, anchor: Vector2i) -> String:
	var waiting: Array=range(blueprint.move.size())
	while not waiting.is_empty():
		var refused: String=""
		var left: Array=[]
		for at in waiting:
			var design: Dictionary=blueprint.stations[at]
			var station: Dictionary=model.s.stations[blueprint.move[at]]
			var cell: Vector2i=anchor+Partial.vec(design.cell)
			if cell==model.cell_vec(station.cell) and int(design.rotation)==int(station.get("rotation",0)): continue
			var message: String=SitePlacement.machine_blocker(model,cell,int(design.rotation),Vector2i.ONE,blueprint.move[at])
			if message.is_empty(): message=model.place(int(station.kind),cell,blueprint.move[at],int(design.rotation))
			if message.begins_with("Layout updated"): continue
			if refused.is_empty(): refused=L.f("%s: %s",[L.dynamic(model.station_name(station)),L.dynamic(message)])
			left.append(at)
		if left.size()==waiting.size(): return refused
		waiting=left
	return ""

## PX-032: editable starter cells. Each is a partial blueprint of base machines (kinds 0-3: cutting,
## assembly, inspection, forming) laid out with the operator faces clear; placing one charges every machine's
## normal price and each machine can then be moved, rotated or dismantled like any other.
const STARTER_CELLS={
	"line":{"name":"Starter line cell","stations":[{"kind":0,"cell":[0,0],"rotation":0},{"kind":1,"cell":[2,0],"rotation":0},{"kind":2,"cell":[4,0],"rotation":0}]},
	"u_cell":{"name":"Starter U cell","stations":[{"kind":0,"cell":[0,0],"rotation":0},{"kind":1,"cell":[2,0],"rotation":0},{"kind":2,"cell":[2,3],"rotation":2},{"kind":3,"cell":[0,3],"rotation":2}]}
}

static func starter_cell(id: String) -> Dictionary:
	if not STARTER_CELLS.has(id): return {}
	var cell: Dictionary=STARTER_CELLS[id].duplicate(true)
	cell.version=1
	cell.partial=true
	return cell

static func place_starter(model, id: String, anchor: Vector2i) -> String:
	var blueprint: Dictionary=starter_cell(id)
	if blueprint.is_empty(): return "Choose a starter cell."
	return paste_at(model,blueprint,anchor)
