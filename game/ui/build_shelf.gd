extends PanelContainer
## Picture cards for the machine family being placed, along the bottom so the floor stays in view.
const UiTheme=preload("res://game/ui/ui_theme.gd")
const MachineArt=preload("res://game/render/machine_art.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Templates=preload("res://game/sim/planner_equipment_templates.gd")
const L=preload("res://game/ui/localization.gd")
const UsedParts=preload("res://game/ui/used_parts.gd")
const GroupPicture=preload("res://game/ui/group_picture.gd")
const LayoutTools=preload("res://game/planner/layout_tools.gd")

var host
## The kind of machine whose cards are out, or -1.
var family: int=-1
var text_size: int=14
var compare_button: Button
var cards:=HBoxContainer.new()
var shown: int=-1
const ROOMS:=100
## The Rooms button keeps the room types on the shelf, so several rooms can be drawn in a row.
var rooms_open: bool=false
const SitePlacement=preload("res://game/sim/site_placement.gd")
const Openings=preload("res://game/sim/wall_openings.gd")

func setup(game) -> void:
	host=game
	name="BuildShelf"
	visible=false
	var scroll:=ScrollContainer.new()
	scroll.follow_focus=true
	scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	add_child(row)
	row.add_child(scroll)
	cards.add_theme_constant_override("separation",8)
	scroll.add_child(cards)
	# G-122: the catalogue has the crew skill, power and side-by-side comparison that a card has no room for.
	compare_button=Button.new()
	compare_button.theme_type_variation="AccentButton"
	compare_button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	compare_button.pressed.connect(func(): host.open_build_catalogue("site:rooms" if shown==ROOMS else "stage:%d" % shown))
	row.add_child(compare_button)

## `kind` is the family being placed, or -1 for no shelf.
func sync(kind: int) -> void:
	visible=kind>=0
	if kind<0:
		shown=-1
		return
	compare_button.text=L.t("Compare in the catalogue")
	if kind!=shown: fill(kind)
	for card in cards.get_children():
		if kind==ROOMS: continue
		var reason: String=host.build_catalogue.site_blocker(card.get_meta("cost",host.model.PRICES[kind])) if not card.has_meta("template") else host.build_catalogue.place_blocker(Templates.all_process()[card.get_meta("template")])
		card.disabled=not reason.is_empty()
		card.tooltip_text=str(card.get_meta("facts"))+("" if reason.is_empty() else "\n"+reason)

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
		for id in Openings.KINDS:
			var card:=add_card(host.build_catalogue.art_texture("y06",false),"%s\n%s" % [L.t(Openings.KINDS[id].name),L.money(Openings.KINDS[id].price)])
			card.set_meta("opening",id)
			card.tooltip_text=L.t("Click a floor tile beside a wall. R or a right click chooses the next wall.")
			card.pressed.connect(func(): host.begin_site_build(id))
		return
	# The plain station takes any size of work; the others are cheapest first.
	var all: Array=Catalogue.machines()
	var offers: Array=[[int(host.model.PRICES[kind]),-1]]
	for index in all.size():
		if int(all[index].stage)==kind: offers.append([Catalogue.game_price(all[index]),index])
	offers.sort()
	for offer in offers:
		var index: int=offer[1]
		if index<0:
			var plain:=add_card(MachineArt.texture(MachineArt.machine_id({"kind":kind})),"%s\n%s\n%s" % [L.f("Standard %s station",L.t(host.model.TYPES[kind])),L.money(offer[0]),L.f("%d min · any size",int(host.model.DURATIONS[kind]))])
			plain.set_meta("part","kind%d" % kind)
			plain.set_meta("facts",L.t("Takes work of any weight and length."))
			plain.pressed.connect(func(): host.placement_tool.begin_build(kind))
			continue
		var template: int=Templates.PROCESS.size()+index
		var spec: Array=Templates.all_process()[template]
		var card:=add_card(MachineArt.texture(str(all[index].id)),"%s\n%s\n%s" % [L.row_text(all[index],"name"),L.money(offer[0]),L.f("%d min · up to %d kg",[spec[4],spec[5]])])
		card.set_meta("template",template)
		card.set_meta("part",str(all[index].name))
		card.set_meta("facts","%s · %d × %d · %s" % [L.row_text(all[index],"name"),spec[2],spec[3],L.f("Up to %d kg and %d cm",[spec[5],spec[6]])])
		card.pressed.connect(func(): host.placement_tool.begin_catalogue_build(spec))
	# #1901: saved groups with a machine of this kind, or with areas only; then what was placed last goes to the front.
	for saved in LayoutTools.load_library():
		if not saved.get("partial",false) or not saved.stations.is_empty() and not saved.stations.any(func(station): return int(station.kind)==kind): continue
		var cost: int=LayoutTools.paste_cost(host.model,saved)
		var card:=add_card(GroupPicture.new(saved),"%s\n%s\n%s" % [saved.name,L.money(cost),L.f("Machines: %d",saved.stations.size())])
		card.set_meta("part","saved:"+saved.name)
		card.set_meta("cost",cost)
		card.set_meta("facts",L.f("Saved group: %s",saved.name))
		card.pressed.connect(func():
			host.placement_tool.begin_paste(saved,"saved:"+saved.name)
			host.refresh())
	UsedParts.to_front(cards)

## The shelf follows the Build bar's text size.
func fit(body: int, width: float) -> float:
	text_size=body
	for card in cards.get_children()+[compare_button]: size_card(card)
	size=Vector2(width,card_height()+18)
	return size.y

func card_height() -> float: return 52.0+ceilf(text_size*1.4)*4

func size_card(card: Button) -> void:
	card.custom_minimum_size=Vector2(text_size*12.5,card_height())
	card.add_theme_font_size_override("font_size",text_size)

func add_card(picture: Texture2D, caption: String) -> Button:
	var card:=Button.new()
	card.icon=picture
	card.text=caption
	card.expand_icon=true
	card.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	card.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
	card.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART # G-125: a long name takes a second line
	size_card(card)
	for state in ["normal","hover","pressed","focus","hover_pressed","disabled"]:
		card.add_theme_color_override("icon_"+state+"_color",Color(1,1,1,0.4) if state=="disabled" else Color.WHITE)
	cards.add_child(card)
	return card
