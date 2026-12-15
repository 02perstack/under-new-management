extends PanelContainer
## Picture cards for the machine family being placed, along the bottom so the floor stays in view.
const UiTheme=preload("res://game/ui/ui_theme.gd")
const MachineArt=preload("res://game/render/machine_art.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Templates=preload("res://game/sim/planner_equipment_templates.gd")
const L=preload("res://game/ui/localization.gd")

var host
var cards:=HBoxContainer.new()
var shown: int=-1
const ROOMS:=100
## The Rooms button keeps the room types on the shelf, so several rooms can be drawn in a row.
var rooms_open: bool=false
const SitePlacement=preload("res://game/sim/site_placement.gd")

func setup(game) -> void:
	host=game
	name="BuildShelf"
	visible=false
	var scroll:=ScrollContainer.new()
	scroll.follow_focus=true
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	cards.add_theme_constant_override("separation",8)
	scroll.add_child(cards)

## `kind` is the family being placed, or -1 for no shelf.
func sync(kind: int) -> void:
	visible=kind>=0
	if kind<0:
		shown=-1
		return
	if kind!=shown: fill(kind)
	for card in cards.get_children():
		if kind==ROOMS: continue
		var spec: Array=Templates.all_process()[card.get_meta("template")]
		card.disabled=not host.build_catalogue.place_blocker(spec).is_empty()

func fill(kind: int) -> void:
	shown=kind
	for card in cards.get_children():
		cards.remove_child(card)
		card.queue_free()
	if kind==ROOMS:
		for id in SitePlacement.SPECS:
			if SitePlacement.layer(id)!="zone": continue
			var room_name: String=L.row_text(SitePlacement.row(id),"name")
			var card:=add_card(host.build_catalogue.art_texture(id,false),"%s\n%s" % [room_name,L.money(SitePlacement.price(id,SitePlacement.default_size(id)))])
			card.set_meta("room",id)
			card.tooltip_text=L.f("%s: drag across the floor tiles to draw it.",room_name)
			card.pressed.connect(func(): host.begin_site_build(id))
		return
	var all: Array=Catalogue.machines()
	for index in all.size():
		if int(all[index].stage)!=kind: continue
		var template: int=Templates.PROCESS.size()+index
		var spec: Array=Templates.all_process()[template]
		var card:=add_card(MachineArt.texture(str(all[index].id)),"%s\n%s" % [L.row_text(all[index],"name"),L.money(host.build_catalogue.install_cost(spec))])
		card.set_meta("template",template)
		card.tooltip_text="%s · %d × %d" % [L.row_text(all[index],"name"),spec[2],spec[3]]
		card.pressed.connect(func(): host.placement_tool.begin_catalogue_build(spec))

func add_card(picture: Texture2D, caption: String) -> Button:
	var card:=Button.new()
	card.icon=picture
	card.text=caption
	card.expand_icon=true
	card.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	card.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
	card.custom_minimum_size=Vector2(172,100)
	card.clip_text=true
	card.add_theme_font_size_override("font_size",14)
	for state in ["normal","hover","pressed","focus","hover_pressed","disabled"]:
		card.add_theme_color_override("icon_"+state+"_color",Color(1,1,1,0.4) if state=="disabled" else Color.WHITE)
	cards.add_child(card)
	return card
