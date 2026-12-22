extends VBoxContainer
## GRAPH screen (#989), used for the operations of the player's own product (production_surface.gd) and by method modules: the player picks two boxes and adds a link, removes links, and sees the diagram drawn left to
## right. The list of links is the text equivalent of the drawing; every control is an ordinary focusable control, so
## keyboard and controller work. Boxes are placed by how many links lead to them; position is never scored.
const L=preload("res://game/ui/localization.gd")
const Diagram=preload("res://game/sim/diagram.gd")
const Text=preload("res://game/sim/module_text.gd")
const TARGET=44

## The links changed, or were first shown.
signal changed

var task: Dictionary={}
var links: Array=[]
var names: Dictionary={}
var from_pick: OptionButton
var to_pick: OptionButton
var message: Label
var listed: VBoxContainer
var drawing: Control

func setup(diagram_task: Dictionary) -> void:
	task=diagram_task
	read_names()
	var row:=HBoxContainer.new()
	add_child(row)
	from_pick=picker(row,"From",L.t("From"))
	to_pick=picker(row,"To",L.t("To"))
	var add:=Button.new()
	add.name="AddLink"
	add.text=L.t("Add link")
	add.custom_minimum_size.y=TARGET
	add.pressed.connect(func(): link(str(from_pick.get_selected_metadata()),str(to_pick.get_selected_metadata())))
	row.add_child(add)
	message=Label.new()
	add_child(message)
	drawing=Control.new()
	drawing.name="Drawing"
	drawing.draw.connect(paint)
	add_child(drawing)
	listed=VBoxContainer.new()
	listed.name="Links"
	add_child(listed)
	refresh()

func picker(row: Control, node_name: String, text: String) -> OptionButton:
	var label:=Label.new()
	label.text=text
	row.add_child(label)
	var p:=OptionButton.new()
	p.name=node_name
	p.accessibility_name=text
	p.custom_minimum_size=Vector2(160,TARGET)
	fill(p)
	row.add_child(p)
	return p

func fill(p: OptionButton) -> void:
	p.clear()
	for n in task.nodes:
		p.add_item(names[str(n.id)])
		p.set_item_metadata(p.item_count-1,str(n.id))

## The boxes changed: a box was added or taken away. The caller passes the links that go with them.
func set_nodes(nodes: Array, new_links: Array) -> void:
	task.nodes=nodes
	links=new_links
	read_names()
	fill(from_pick)
	fill(to_pick)
	message.text=""
	refresh()

func read_names() -> void:
	names.clear()
	for n in task.nodes: names[str(n.id)]=Text.pick(n.label,"es" if L.spanish() else "en")

func link(from: String, to: String) -> void:
	var refusal: String=Diagram.add_link(task,links,from,to)
	message.text="" if refusal=="" else L.t(refusal)
	refresh()

func refresh() -> void:
	for c in listed.get_children():
		listed.remove_child(c)
		c.queue_free()
	if links.is_empty():
		var none:=Label.new()
		none.text=L.t("No links yet.")
		listed.add_child(none)
	for l in links:
		var b:=Button.new()
		b.name="remove_%s_%s" % [l[0],l[1]]
		b.text=L.f("Remove %s → %s",[names[l[0]],names[l[1]]])
		b.custom_minimum_size.y=TARGET
		var pair: Array=l
		b.pressed.connect(func():
			links.erase(pair)
			message.text=""
			refresh()
			from_pick.grab_focus.call_deferred())
		listed.add_child(b)
	var ends: Array=boxes().values().map(func(r): return r.end)
	drawing.custom_minimum_size=Vector2(ends.map(func(e): return e.x).max(),ends.map(func(e): return e.y).max())+Vector2(8,8) # a long chain widens the drawing so it scrolls
	drawing.queue_redraw()
	changed.emit()

## {id: Rect2}: a column per step along the longest chain of links into the box, stacked within the column.
func boxes() -> Dictionary:
	var column: Dictionary={}
	for n in task.nodes: column[str(n.id)]=0
	for pass_index in task.nodes.size(): # bounded, so a feedback loop cannot spin
		for l in links: column[l[1]]=mini(maxi(column[l[1]],column[l[0]]+1),task.nodes.size()-1)
	var used: Dictionary={}
	var out: Dictionary={}
	for id in column:
		var c: int=column[id]
		var at: int=used.get(c,0)
		used[c]=at+1
		out[id]=Rect2(8+c*170,8+at*52,130,TARGET)
	return out

func paint() -> void:
	var rects: Dictionary=boxes()
	var ink: Color=get_theme_color("font_color","Label")
	var font: Font=get_theme_default_font()
	for l in links:
		var a: Vector2=rects[l[0]].get_center()+Vector2(65,0)
		var b: Vector2=rects[l[1]].get_center()-Vector2(65,0)
		drawing.draw_line(a,b,ink,2.0)
		var back: Vector2=(a-b).normalized()*10.0
		drawing.draw_colored_polygon(PackedVector2Array([b,b+back.rotated(0.5),b+back.rotated(-0.5)]),ink)
	for id in rects:
		drawing.draw_rect(rects[id],ink,false,2.0)
		drawing.draw_string(font,rects[id].position+Vector2(6,27),names[id],HORIZONTAL_ALIGNMENT_LEFT,118,14,ink)
