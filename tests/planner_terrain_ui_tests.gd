extends SceneTree
const Editor=preload("res://game/planner/site_editor.gd")
const Dialog=preload("res://game/planner/planner_terrain_editor.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Dxf=preload("res://game/sim/planner_dxf.gd")
var failures: Array=[]
var editor
var source: TextEdit

func _initialize() -> void:
	if not preload("res://tests/test_case.gd").isolated_profile(self): return
	call_deferred("run")
func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		printerr("FAIL: "+message)
func settle() -> void:
	await process_frame
	await process_frame
func dialog():
	return editor.get_children().filter(func(node): return node is Dialog)[0]
func open_dialog():
	editor.find_child("TerrainSetup",true,false).pressed.emit()
	await settle()
	return dialog()
func set_region(form, name: String, type: int, bounds: Array, rise: String="20 cm") -> void:
	form.new_region()
	form.region_name.text=name
	form.kind.select(type)
	for index in 4: form.fields[["x","y","w","h"][index]].value=bounds[index]
	form.rise.text=rise
	form.update_measurement()
	form.find_child("KeepTerrain",true,false).pressed.emit()

func run() -> void:
	root.size=Vector2i(1440,900)
	editor=Editor.new()
	root.add_child(editor)
	source=TextEdit.new()
	root.add_child(source)
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	draft.site.tile_cm=100
	source.text=JSON.stringify(draft)
	editor.setup(source)
	var before=source.text
	var form=await open_dialog()
	set_region(form,"Outside",0,[10,0,5,2])
	check(not form.feedback.text.is_empty() and not form.draft.site.has("terrain") and source.text==before,"invalid bounds rejected with reason and no draft mutation")
	set_region(form,"Receiving ramp",1,[1,0,1,10],"20 cm")
	check(form.draft.site.get("terrain",[]).size()==1 and form.measured.text.contains("20.0%"),"measured ramp authored with grade")
	form.find_child("AssessTerrainRoute",true,false).pressed.emit()
	check(not form.last_assessment.ok and form.last_assessment.reason.contains("grade"),"route to machine blocked by ramp grade with reason")
	check(source.text==before,"preview does not save or dispatch")
	form.load_region(0)
	form.rise.text="0.02 m"
	form.find_child("KeepTerrain",true,false).pressed.emit()
	form.find_child("AssessTerrainRoute",true,false).pressed.emit()
	check(form.last_assessment.ok and not form.last_assessment.route.is_empty(),"editing ramp rise opens route")
	var expected: Dictionary=form.last_assessment.duplicate(true)
	form.fields.width_cm.value=1001
	form.find_child("AssessTerrainRoute",true,false).pressed.emit()
	check(not form.last_assessment.ok and form.last_assessment.reason.contains("narrower"),"a loaded unit cannot traverse a ramp narrower than the load")
	form.fields.width_cm.value=0
	set_region(form,"Loading yard",0,[0,0,1,2])
	check(form.draft.site.terrain.size()==2,"yard and ramp both staged")
	set_region(form,"Overlapping yard",0,[1,0,1,2])
	check(form.feedback.text.contains("overlap") and form.draft.site.terrain.size()==2,"overlap rejected preserving both regions")
	form.confirmed.emit()
	await settle()
	check(source.text!=before and Scenario.parse(source.text).has("model"),"Apply saves valid measured terrain")
	var saved=source.text
	var file=FileAccess.open("user://terrain-ui.json",FileAccess.WRITE)
	file.store_string(saved)
	file.close()
	source.text=FileAccess.get_file_as_string("user://terrain-ui.json")
	form=await open_dialog()
	check(form.regions.item_count==2,"saved JSON reopens both regions")
	form.find_child("AssessTerrainRoute",true,false).pressed.emit()
	check(form.last_assessment==expected,"same route assessment survives save and reopen")
	var exported=Dxf.export(JSON.parse_string(source.text))
	check(exported.has("text"),"measured terrain CAD export succeeds")
	if exported.has("text"):
		var cad: String=exported.text
		check(cad.contains("8\r\nYARD\r\n") and cad.contains("8\r\nRAMP\r\n"),"CAD has yard and ramp entities")
		check(cad.contains("31\r\n2\r\n"),"CAD ramp centreline ends at authored 2 cm rise")
	form.load_region(1)
	form.find_child("RemoveTerrain",true,false).pressed.emit()
	check(form.draft.site.terrain.size()==1,"remove edits staged regions")
	form.canceled.emit()
	await settle()
	check(source.text==saved,"cancel discards staged removal")
	editor.tile_size_input.value=0
	editor.resize_site()
	check(source.text==saved and not editor.feedback.text.is_empty(),"cannot silently remove measurement from authored terrain")
	editor.undo_button.pressed.emit()
	check(source.text==before,"one editor undo restores pre-terrain draft")
	editor.redo_button.pressed.emit()
	check(source.text==saved,"redo restores complete terrain draft")
	form=await open_dialog()
	source.text=source.text+" "
	var changed=source.text
	form.confirmed.emit()
	check(source.text==changed and form.feedback.text.contains("changed"),"stale dialog cannot overwrite concurrent draft edit")
	form.canceled.emit()
	await settle()
	editor.queue_free()
	source.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: terrain UI authors, rejects, edits, saves and reopens measured yards, ramps, machine routes and elevated CAD.")
	quit(0 if failures.is_empty() else 1)
