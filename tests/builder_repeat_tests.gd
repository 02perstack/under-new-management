extends "res://tests/test_case.gd"

## #1901, ACC-6504: one key or button picks up a copy of a machine, a person or an area; what was placed last stands
## first on the shelf; saved groups are pictures there; and the site designer and the running floor share one library.
const Editor=preload("res://game/planner/site_editor.gd")
const LayoutTools=preload("res://game/planner/layout_tools.gd")
const Group=preload("res://game/planner/plan_group.gd")
const GroupPicture=preload("res://game/ui/group_picture.gd")
const UsedParts=preload("res://game/ui/used_parts.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")

var editor: Editor
var source: TextEdit
var game

func plan() -> Dictionary: return JSON.parse_string(source.text)

func press_tile(cell: Vector2i) -> void: editor.grid.tile_at(cell).pressed.emit()

func key(code: int, control: bool=false) -> void:
	var event=InputEventKey.new()
	event.keycode=code
	event.ctrl_pressed=control
	event.pressed=true
	root.push_input(event)

func hover(cell: Vector2i) -> void: point_to(editor.grid.get_global_transform_with_canvas()*editor.grid.iso(Vector2(cell)))

func point_to(at: Vector2) -> void:
	var move=InputEventMouseMotion.new()
	move.position=at
	move.global_position=move.position
	root.push_input(move)

func free_spot() -> Vector2i:
	for index in editor.grid.get_child_count():
		var cell=Vector2i(index%editor.grid.columns,int(index/float(editor.grid.columns)))
		if editor.ghost_problem(cell).is_empty(): return cell
	return Vector2i(-1,-1)

func parts() -> Array: return editor.card_row.get_children().filter(func(card): return card is Button).map(func(card): return card.get_meta("part"))

func fresh() -> void:
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	draft.site.dispatch=[11,8]
	draft.site.zones={"storage":[[1,5],[2,5]],"aisle":[[6,8]]}
	draft.site.aisle_rules=[{"tile":[6,8],"direction":"east","width":2}]
	draft.stations=[{"kind":0,"x":2,"y":1,"process_minutes":7,"output_buffer":3},{"kind":1,"x":5,"y":1},{"kind":2,"name":"Digital caliper bench","x":9,"y":7}]
	draft.workers[0].merge({"x":2,"y":2,"hourly_wage":41},true)
	draft.links=[{"from":[2,2],"to":[5,2],"route":[[2,2],[3,2],[4,2],[5,2]],"buffer":2,"minutes":1,"capacity":1}]
	draft.stations[2].name=str(Editor.cards().filter(func(machine): return int(machine.stage)==2 and machine.footprint.all(func(side): return int(side)==1))[0].name)
	editor.open_plan(JSON.stringify(draft,"\t"))
	editor.use_tool("pick")
	check(Scenario.parse(source.text).has("model"),"The plan of this test starts: %s" % Scenario.parse(source.text).get("error",""))

## #2206
func taking() -> void:
	fresh()
	hover(Vector2i(2,1))
	key(KEY_I)
	check(editor.grid.ghost.get("group",{}).get("items",[]).size()==1,"The key takes what is under the mouse.")
	press_tile(Vector2i(7,4))
	var copy: Dictionary=plan().stations[-1]
	check(plan().stations.size()==4 and [int(copy.x),int(copy.y),int(copy.process_minutes),int(copy.output_buffer)]==[7,4,7,3],"A machine is copied with its settings: %s" % [copy])
	press_tile(Vector2i(9,4))
	check(plan().stations.size()==5,"It stays in the hand for the next one.")
	point_to(editor.undo_button.get_global_rect().get_center())
	editor.use_tool("wall")
	editor.grid.tile_at(Vector2i(2,2)).grab_focus()
	key(KEY_I)
	press_tile(free_spot())
	check(plan().workers.size()==5 and int(plan().workers[-1].hourly_wage)==41 and plan().workers[-1].name!="Mara","A person is copied from another tool, with another name: %s" % [plan().workers[-1]])
	hover(Vector2i(1,5))
	key(KEY_I)
	press_tile(Vector2i(7,6))
	check(plan().site.zones.storage.size()==4,"An area is copied whole.")
	hover(Vector2i(0,8))
	key(KEY_I)
	check(editor.feedback.text.contains("Nothing"),"Free floor has nothing to copy.")
	editor.let_go()
	editor.pick([])
	hover(Vector2i(0,0))
	var button: Button=editor.details.find_child("TakePicked",true,false)
	button.grab_focus()
	point_to(button.get_global_rect().get_center())
	button.pressed.emit()
	check(editor.choosing=="take","The button asks what to copy.")
	press_tile(Vector2i(5,1))
	press_tile(Vector2i(6,3))
	check(int(plan().stations[-1].kind)==1 and plan().stations.size()==6,"Then one click takes it and one places it: "+editor.feedback.text)

## #2207
func used_first() -> void:
	fresh()
	var machines: Array=Editor.cards()
	check(editor.used_heading.visible==false and parts()[0]==str(machines[0].name),"Nothing was used yet: the usual order.")
	for id in ["m50","m04"]:
		editor.use_tool("machine:"+id)
		press_tile(free_spot())
	var names: Array=["m04","m50"].map(func(id): return str(machines.filter(func(machine): return str(machine.id)==id)[0].name))
	check(parts().slice(0,2)==names and editor.used_heading.visible and parts().size()==machines.size(),"The last two placed stand first: %s" % [parts().slice(0,3)])
	check(not source.text.contains("used"),"The plan says nothing about it.")
	for part in 8: UsedParts.add("kind%d" % part)
	check(UsedParts.list().size()==UsedParts.MOST,"Only a few are kept.")
	editor.arrange_cards()
	check(parts()[0]==str(machines[0].name) and not editor.used_heading.visible,"A part that is not among them goes back to its place.")
	for name in names: UsedParts.add(name)

## #2208, #2209: from the designer to the library.
func saving() -> void:
	fresh()
	editor.select([["workers",0]])
	check(editor.details.find_child("SaveGroup",true,false)==null,"People alone are no group to save.")
	editor.select([["stations",0],["stations",1],["workers",0],["zones",Vector2i(6,8)]])
	editor.details.find_child("SaveGroup",true,false).pressed.emit()
	var dialog: ConfirmationDialog=editor.get_child(-1)
	dialog.confirmed.emit()
	check(LayoutTools.load_library().is_empty() and dialog.get_child(0).get_child(1).text.contains("name"),"A group needs a name.")
	dialog.find_child("GroupName",true,false).text="Belt pair"
	dialog.confirmed.emit()
	var library: Array=LayoutTools.load_library()
	check(library.size()==1 and library[0].stations.size()==2 and library[0].links.size()==1 and library[0].links[0].route.size()==4 and library[0].zones.aisle.size()==1 and library[0].aisle_rules[0].direction=="east","Machines, belt and area are in the library: %s" % [library])
	var card: Button=editor.card_row.find_child("Group*",true,false)
	check(card!=null and card.text.begins_with("Belt pair") and card.icon is GroupPicture and editor.saved_heading.visible,"It is a picture with its name.")
	var before: String=source.text
	editor.use_tool("saved:Belt pair")
	check(editor.grid.ghost.group.items.size()==3,"The picture puts it in the hand.")
	editor.open_plan(before)
	editor.select([["stations",0],["stations",1],["zones",Vector2i(6,8)]])
	editor.remove_picked()
	editor.use_tool("saved:Belt pair")
	press_tile(Vector2i(2,1))
	check(plan().stations.size()==3 and int(plan().stations[1].process_minutes)==7 and plan().links[0].route.size()==4 and plan().site.aisle_rules[0].direction=="east","It comes back as it was: "+editor.feedback.text)
	check(parts()[0]=="saved:Belt pair","A saved group counts as a part that was used.")
	editor.select([["stations",0]])
	check(editor.save_group("Bench").is_empty(),"One machine can be saved too.")
	for id in ["a","b"]: check(editor.save_group("Bench").is_empty() and LayoutTools.load_library().size()==2,"The same name replaces it.")

## The picture shows each machine and area, drawn without an error at several sizes.
func pictures() -> void:
	for saved in LayoutTools.load_library()+[LayoutTools.starter_cell("u_cell").merged({"name":"U"})]:
		var picture=GroupPicture.new(saved)
		var card=Button.new()
		card.icon=picture
		root.add_child(card)
		for frame in 2: await process_frame
		picture.draw_rect(card.get_canvas_item(),Rect2(10,10,128,96),false)
		var inside: bool=true
		for corner in [Vector2(-0.5,-0.5),Vector2(picture.group.size.x-0.5,-0.5),Vector2(-0.5,picture.group.size.y-0.5),Vector2(picture.group.size)-Vector2(0.5,0.5)]: inside=inside and Rect2(9,9,130,98).has_point(picture.iso(corner))
		check(inside and picture.get_size()==Vector2(128,96),"%s fits its picture." % saved.name)
		card.queue_free()

## #2209: one library for both, old files too; what cannot be read stays.
func sharing() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 3: await process_frame
	game.restart()
	game.shell.enter_session()
	game.set_build_mode(true)
	set_cash(game.model,500000)
	game.placement_tool.open_family(0)
	var shelf=game.hud.shelf
	var card: Button=shelf.cards.get_child(0)
	check(card.get_meta("part")=="saved:Belt pair" and card.icon is GroupPicture and card.text.contains("$"),"The group of the designer is on the shelf of the floor with its price: "+card.text)
	card.pressed.emit()
	var name: String=str(game.pending_paste.name)
	check(name=="Belt pair" and not shelf.visible,"A click takes it up.")
	var count: int=game.model.s.stations.size()
	var spot: Vector2i=first_fit(game.pending_paste)
	check(spot.x>=0,"There is room for it.")
	if spot.x>=0:
		game.placement_tool.paste_at(spot)
		check(game.model.s.stations.size()==count+2,"It is built: "+game.status.text)
	var own: Dictionary=LayoutTools.Partial.capture(game.model,"From the floor",Rect2i(spot,Vector2i(6,5)))
	check(LayoutTools.keep(own).is_empty(),"The floor saves a group.")
	editor.show_saved_groups()
	fresh()
	check(parts().has("saved:From the floor"),"The designer shows it.")
	editor.use_tool("saved:From the floor")
	check(editor.grid.ghost.group.items.size()>=2,"And takes it up.")
	# the same key on the floor
	game.set_build_mode(true)
	game.hover=game.model.cell_vec(game.model.s.stations[-1].cell)
	var event=InputEventKey.new()
	event.keycode=KEY_I
	event.pressed=true
	game.floor_camera._unhandled_key_input(event)
	check(game.pending_paste.stations.size()==1 and game.pending_paste.stations[0].kind==game.model.s.stations[-1].kind,"The key takes a machine of the running floor.")
	game.floor_camera.rotate_tool()
	check(int(game.pending_paste.stations[0].rotation)==(int(game.model.s.stations[-1].rotation)+1)%4,"R turns it.")
	game.cancel_tool()
	# catalogue prices follow a machine of the designer
	editor.select([["stations",2]])
	check(editor.save_group("Named").is_empty(),"A named machine is saved.")
	var named: Dictionary=LayoutTools.load_library().filter(func(saved): return saved.name=="Named")[0]
	var row: Array=load("res://game/sim/workplace_catalogue.gd").process_templates().filter(func(spec): return spec[0]==named.stations[0].name)[0]
	check(LayoutTools.paste_cost(game.model,named)==row[8],"The floor asks the catalogue price for it.")
	# files: the first format, and a damaged one
	var old: Dictionary={"version":1,"name":"Old floor","stations":[{"kind":0,"cell":[3,4],"rotation":1},{"kind":3,"cell":[6,4],"rotation":0}]}
	var group: Dictionary=Group.from_blueprint(JSON.parse_string(JSON.stringify(old)))
	check(LayoutTools.valid_blueprint(old) and group.size==Vector2i(4,1) and group.items[0].item.x==0,"A floor saved in the first format opens as a group.")
	for path in [LayoutTools.LIBRARY_PATH,LayoutTools.LIBRARY_PATH+".backup"]:
		var file=FileAccess.open(path,FileAccess.WRITE)
		file.store_string("{ damaged")
		file.close()
	editor.show_saved_groups()
	check(parts().filter(func(part): return part.begins_with("saved:")).is_empty() and FileAccess.get_file_as_string(LayoutTools.LIBRARY_PATH)=="{ damaged","A damaged file is not opened and not changed.")
	check(LayoutTools.keep(old).is_empty() and FileAccess.get_file_as_string(LayoutTools.LIBRARY_PATH+".damaged")=="{ damaged" and LayoutTools.load_library().size()==1,"The next group is saved beside it.")

func first_fit(blueprint: Dictionary) -> Vector2i:
	for y in game.model.site_height():
		for x in game.model.site_width():
			if LayoutTools.paste_at(game.model.copy_model(),blueprint,Vector2i(x,y)).is_empty(): return Vector2i(x,y)
	return Vector2i(-1,-1)

func run() -> void:
	root.size=Vector2i(1440,900)
	for path in [LayoutTools.LIBRARY_PATH,LayoutTools.LIBRARY_PATH+".backup",UsedParts.PATH]: DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	source=TextEdit.new()
	source.text=Scenario.template()
	root.add_child(source)
	source.hide()
	editor=Editor.new()
	root.add_child(editor)
	editor.setup(source)
	editor.size=Vector2(1200,640)
	for frame in 4: await process_frame
	taking()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(UsedParts.PATH))
	editor.arrange_cards()
	used_first()
	saving()
	await pictures()
	await sharing()
	if failures.is_empty(): print("PASS: ACC-6504 builder repeat %d checks" % checks)
	quit(0 if failures.is_empty() else 1)
