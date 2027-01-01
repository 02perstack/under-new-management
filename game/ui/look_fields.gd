extends RefCounted
## #1940: the pickers for the look of a room and for the company colour. A choice shows on the floor at once.

const SiteLook=preload("res://game/sim/site_look.gd")
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const Company=preload("res://game/sim/company.gd")
const L=preload("res://game/ui/localization.gd")
const NO_COLOUR="No company colour"


static func picker(box: Control, caption: String, rows: Array, chosen: int, pick: Callable) -> OptionButton:
	var label=Label.new()
	label.text=L.t(caption)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)
	var list=OptionButton.new()
	list.accessibility_name=L.t(caption)
	# The theme tints button icons with the ink colour, which would hide the swatch.
	for state in ["normal","hover","pressed","focus","hover_pressed","disabled"]: list.add_theme_color_override("icon_%s_color" % state,Color.WHITE)
	for row in rows:
		var swatch=Image.create(20,20,false,Image.FORMAT_RGBA8)
		swatch.fill(row[1])
		list.add_icon_item(ImageTexture.create_from_image(swatch),L.t(row[0]))
	list.select(chosen)
	list.item_selected.connect(pick)
	box.add_child(list)
	return list


static func room(box: Control, current: Callable, find_room: Callable, shown: Callable) -> void:
	for part in PlannerRooms.FINISHES:
		var finishes: Dictionary=PlannerRooms.FINISHES[part]
		var ids: Array=[""]+finishes.keys()
		var rows: Array=[["As its kind of room has it",Color("f1dcbc")]]+finishes.values().map(func(finish): return [finish.name,finish.colour])
		picker(box,{"floor":"Floor of the room","wall":"Walls of the room"}[part],rows,maxi(0,ids.find(str(find_room.call().get("look",{}).get(part,"")))),func(index: int):
			SiteLook.set_room(current.call(),find_room.call(),part,ids[index])
			shown.call())


static func colour(box: Control, current: Callable, shown: Callable) -> void:
	picker(box,"Company colour: signs, vehicles and clothing",[[NO_COLOUR,Color("f1dcbc")]]+Company.SIGNS,SiteLook.colour_index(current.call().s)+1,func(index: int):
		SiteLook.set_colour(current.call(),index-1)
		shown.call())
