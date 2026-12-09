extends RefCounted

## #327: the build catalogue's list / cards / detail arrangement for the management panels. It uses the catalogue's
## own parts and names (a "Categories" scroll list on the left, the "Cards" container in the middle, a "SelectedItem"
## detail panel on the right, NoteTint, HeadingLabel) so every panel scans the same way as Build.
const UiTheme=preload("res://game/ui/ui_theme.gd")

const LIST_WIDTH=230
const DETAIL_WIDTH=280

## Wraps `content`'s children in the three columns. Children named in `keep` (the panel header) stay above. `cards` is
## the figures container and `detail` the panel's text; every other child becomes the list. Returns the layout row.
static func arrange(content: Container, keep: Array, cards: Container, detail: Control) -> BoxContainer:
	var row=BoxContainer.new()
	row.name="PanelLayout"
	row.size_flags_vertical=Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation",16)
	# The panel already scrolls, so the list is not a second scroll area.
	var list=VBoxContainer.new()
	list.name="Categories"
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.custom_minimum_size.x=LIST_WIDTH
	list.add_theme_constant_override("separation",6)
	row.add_child(list)
	var centre=VBoxContainer.new()
	centre.name="CardsColumn"
	centre.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(centre)
	cards.name="Cards"
	var detail_panel=PanelContainer.new()
	detail_panel.name="SelectedItem"
	detail_panel.theme_type_variation="NoteTint"
	detail_panel.custom_minimum_size.x=DETAIL_WIDTH
	row.add_child(detail_panel)
	var movers: Array=[]
	for child in content.get_children():
		if child!=cards and child!=detail and not child in keep: movers.append(child)
	var at: int=0
	at=0
	for child in keep: at=maxi(at,child.get_index()+1)
	content.add_child(row)
	content.move_child(row,at)
	for child in movers: child.reparent(list,false)
	if cards.get_parent()!=null: cards.reparent(centre,false)
	else: centre.add_child(cards)
	detail.reparent(detail_panel,false) if detail.get_parent()!=null else detail_panel.add_child(detail)
	return row

## Three columns when the panel is wide and the text ordinary; stacked (list, cards, detail) for large text or a narrow panel.
static func fit(row: BoxContainer, width: float, large_text: bool) -> void:
	var stacked: bool=large_text or width<700.0
	row.vertical=stacked
	row.get_node("Categories").custom_minimum_size.x=0.0 if stacked else LIST_WIDTH
	row.get_node("SelectedItem").custom_minimum_size.x=0.0 if stacked else DETAIL_WIDTH
	# Long action names wrap inside the narrow list instead of widening it.
	for button in row.get_node("Categories").find_children("*","Button",true,false): button.clip_text=true
