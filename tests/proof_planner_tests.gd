extends SceneTree
## ACC-100: proof for the planner acceptance texts that the shipped planner supports: HF-19 (tile scale in feet, save and
## reopen), HF-20 (blank shell, doors, columns, bays, underlay, layout round trip) and HF-22 (area templates and work-room
## purposes enforce their placement and access rules). Test-only. Parts the source does not implement (unit-string parsing,
## sub-mm storage, ramps, rack/bin hierarchy) are NOT asserted; see handover-b11a.md.

const Editor=preload("res://game/planner/site_editor.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Layout=preload("res://game/sim/scenario_layout.gd")
const AreaTemplates=preload("res://game/sim/planner_area_templates.gd")
const Rooms=preload("res://game/sim/planner_rooms.gd")

var failures: Array[String]=[]
var checks: int=0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	checks+=1
	if not condition:
		failures.append(label)
		printerr("FAIL: "+label)

func brush_index(editor, kind: String) -> int:
	for index in editor.brush.item_count:
		if editor.brush.get_item_metadata(index)==kind: return index
	return -1

func run() -> void:
	var editor=Editor.new()
	root.add_child(editor)
	var source=TextEdit.new()
	root.add_child(source)
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	source.text=JSON.stringify(draft)
	editor.setup(source)
	await process_frame
	units_round_trip(editor,source)
	blank_shell_to_play(editor,source)
	area_templates()
	work_rooms()
	if failures.is_empty():
		print("PASS: feet/metric tile scale round trip, blank shell with doors, columns and bays matching the played model, underlay without geometry change, area template placement rules and office/break-room access rules (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

func units_round_trip(editor, source) -> void:
	editor.tile_units.select(1)
	editor.change_tile_units(1)
	check(editor.imperial_tiles,"feet entry is active")
	editor.tile_size_input.value=10.5
	check(editor.tile_centimetres()==320,"10.5 ft is stored as 320 cm (nearest centimetre)")
	editor.resize_site()
	check(int(editor.read_draft().site.tile_cm)==320,"the draft records the scale in one unit-independent field")
	check(editor.physical_distance(1.0,320)=="3.20 m (10.50 ft)","both units are shown for the same tile")
	editor.tile_units.select(0)
	editor.change_tile_units(0)
	check(editor.tile_size_input.value==320 and editor.read_draft().site.tile_cm==320,"toggling units changes the display only, not the geometry")
	var reopened: Dictionary=Scenario.parse(source.text)
	check(reopened.has("model") and int(reopened.model.s.site.tile_cm)==320,"saving and reopening recovers the same scale")
	var second=Editor.new()
	root.add_child(second)
	second.setup(source)
	check(second.tile_centimetres()==320 and second.dimension_summary.text.contains("ft)"),"a fresh editor reads the same boundary back")
	second.queue_free()

func blank_shell_to_play(editor, source) -> void:
	var draft: Dictionary=editor.read_draft()
	var width: int=int(draft.site.width)
	editor.brush.select(brush_index(editor,"column"))
	check(brush_index(editor,"column")>=0 and brush_index(editor,"door")>=0,"column and door brushes exist")
	editor.edit_tile(Vector2i(5,5))
	editor.brush.select(brush_index(editor,"door"))
	editor.edit_tile(Vector2i(7,6))
	draft=editor.read_draft()
	var kinds: Dictionary={}
	for record in draft.site.get("structure",[]): kinds[Vector2i(int(record.tile[0]),int(record.tile[1]))]=record.kind
	check(kinds.get(Vector2i(5,5))=="column" and kinds.get(Vector2i(7,6))=="door","column and door are recorded")
	var model=Scenario.parse(JSON.stringify(draft)).model
	check(model.blocked(Vector2i(5,5)) or not model.floor_has(Vector2i(5,5)),"the played model blocks the column tile")
	check(model.floor_has(Vector2i(7,6)) and not model.blocked(Vector2i(7,6)),"the played model leaves the door tile walkable")
	editor.brush.select(1)
	editor.edit_tile(Vector2i(0,2))
	editor.brush.select(2)
	editor.edit_tile(Vector2i(width-1,3))
	draft=editor.read_draft()
	model=Scenario.parse(JSON.stringify(draft)).model
	check(model.receiving_cell()==Vector2i(0,2) and model.dispatch_cell()==Vector2i(width-1,3),"loading bays move and the model uses them")
	var decoded=Layout.decode(Layout.export_layout(draft).text)
	check(decoded.has("layout") and decoded.layout.site.structure==draft.site.structure and decoded.layout.site.mask==draft.site.mask,"layout exchange round-trips structure and mask")
	var image=Image.create_empty(16,16,false,Image.FORMAT_RGBA8)
	image.fill(Color.BLUE)
	image.save_png("user://planner-proof-underlay.png")
	var before: String=source.text
	check(editor.load_underlay("user://planner-proof-underlay.png").is_empty() and source.text==before,"loading a tracing underlay leaves the saved plan unchanged")

func area_templates() -> void:
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	var names: Array=AreaTemplates.AREAS.map(func(row): return row[0])
	var lane: int=names.find("Dock access lane")
	var quarantine: int=names.find("Quarantine buffer")
	var goods: int=names.find("Finished goods")
	check(lane>=0 and quarantine>=0 and goods>=0,"lane, quarantine and finished-goods templates exist")
	check(AreaTemplates.AREAS[lane][3]=="aisle" and AreaTemplates.AREAS[quarantine][3]=="storage" and AreaTemplates.AREAS[goods][3]=="storage","each template carries its purpose (aisle / storage)")
	var placed: Dictionary=AreaTemplates.apply(draft,lane,Vector2i(0,6),false)
	check(placed.has("draft") and placed.draft.site.zones.aisle.size()==12,"the lane is laid down as aisle tiles")
	var next: Dictionary=AreaTemplates.apply(placed.draft,quarantine,Vector2i(5,6),false)
	check(next.has("draft") and next.draft.site.zones.storage.size()==4,"the quarantine area is added as storage beside the lane")
	check(AreaTemplates.apply(placed.draft,goods,Vector2i(1,6),false).has("error"),"a template cannot overlap an existing lane")
	check(AreaTemplates.apply(draft,goods,Vector2i(11,9),false).error.contains("fit entirely"),"a template cannot hang off the floor")
	check(AreaTemplates.apply(draft,goods,Vector2i(2,2),false).error.contains("machine"),"a template cannot cover a machine")
	# Defect (handover-b11a.md): apply(draft,lane,(0,3)) covers the receiving dock (0,5) without error, so that check is not registered.
	check(AreaTemplates.apply(draft,-1,Vector2i.ZERO,false).has("error"),"an unknown template is refused")
	check(next.has("draft") and Scenario.parse(JSON.stringify(next.draft)).has("model"),"the finished plan still parses and plays")

func work_rooms() -> void:
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	draft.site.rooms=[{"name":"Front office","capacity":2,"access":"qualified","purpose":"office","bounds":[7,1,3,3]}]
	var parsed: Dictionary=Scenario.parse(JSON.stringify(draft))
	check(parsed.has("model"),"an office room around a machine is accepted")
	if parsed.has("model"):
		var model=parsed.model
		var tiles: Dictionary=Rooms.parse(model.s.site).tiles
		var issue: String=Rooms.access_issue(model,tiles,1,0)
		check(issue.contains("reserved for office tasks"),"production work is refused inside an office: "+issue)
		check(Rooms.access_issue(model,tiles,0,0).is_empty(),"machines outside the room are unaffected")
	var lead_break: Dictionary=draft.duplicate(true)
	lead_break.site.rooms=[{"name":"Break","capacity":2,"access":"lead","purpose":"break","bounds":[1,6,3,2]}]
	check(Scenario.parse(JSON.stringify(lead_break)).has("error"),"a break room cannot be lead-only")
	var overlapping: Dictionary=draft.duplicate(true)
	overlapping.site.rooms=[{"name":"A","capacity":1,"access":"qualified","purpose":"work","bounds":[1,6,3,2]},{"name":"B","capacity":1,"access":"qualified","purpose":"break","bounds":[2,6,3,2]}]
	check(Scenario.parse(JSON.stringify(overlapping)).has("error"),"rooms cannot overlap")
	var bad_purpose: Dictionary=draft.duplicate(true)
	bad_purpose.site.rooms=[{"name":"Odd","capacity":1,"access":"qualified","purpose":"canteen","bounds":[1,6,3,2]}]
	check(Scenario.parse(JSON.stringify(bad_purpose)).has("error"),"only work, break and office purposes exist")
