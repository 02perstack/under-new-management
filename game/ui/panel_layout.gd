extends RefCounted

## #327: the build catalogue's list / cards / detail arrangement for the management panels. It uses the catalogue's
## own parts and names (a "Categories" scroll list on the left, the "Cards" container in the middle, a "SelectedItem"
## detail panel on the right, NoteTint, HeadingLabel) so every panel scans the same way as Build.
const SHORT_TEXT=600
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")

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
	var disclosure=Button.new()
	disclosure.name="DetailToggle"
	disclosure.toggle_mode=true
	disclosure.custom_minimum_size.y=UiTheme.TARGET
	disclosure.toggled.connect(func(expanded: bool):
		detail_panel.visible=expanded or not row.vertical
		if row.vertical:
			scroll_summary.call_deferred(disclosure,expanded)
		disclosure.text=("- " if expanded else "+ ")+L.t("DETAILS"))
	row.add_child(disclosure)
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
	detail.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	detail.reparent(detail_panel,false) if detail.get_parent()!=null else detail_panel.add_child(detail)
	return row

static func scroll_summary(button: Button,expanded: bool) -> void:
	if not is_instance_valid(button) or not button.is_visible_in_tree(): return
	var parent=button.get_parent()
	while parent!=null and not parent is ScrollContainer:
		parent=parent.get_parent()
	if parent!=null:
		var offset=button.global_position.y-parent.global_position.y
		parent.scroll_vertical=parent.scroll_vertical+roundi(offset) if expanded else 0

## Put figures and optional detail before the long action list in compact layouts.
static func fit(row: BoxContainer, width: float, large_text: bool) -> void:
	var stacked: bool=large_text or width<700.0
	row.vertical=stacked
	var figures=row.get_node("CardsColumn/Cards")
	var list=row.get_node("Categories")
	var detail=row.get_node("SelectedItem")
	var has_cards: bool=figures.visible
	row.get_node("CardsColumn").visible=has_cards
	# Report actions are wrapped in a VBox. An empty wrapper needs no column.
	list.visible=list.get_children().any(func(child):
		return child.visible and (not child is VBoxContainer and not child is GridContainer or child.get_child_count()>0))
	detail.size_flags_horizontal=Control.SIZE_FILL if has_cards else Control.SIZE_EXPAND_FILL
	detail.size_flags_stretch_ratio=1.7 if list.visible else 1.0
	detail.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	var disclosure: Button=row.get_node("DetailToggle")
	# #71: with no figures above it, a short text is the page itself ("What is happening?"), so it never folds away.
	var answer: bool=not has_cards and detail.get_child_count()>0 and detail.get_child(0) is Label and (detail.get_child(0).text.length()<=SHORT_TEXT or detail.get_child(0).get_meta("story",false))
	disclosure.visible=stacked and (has_cards or list.visible) and not answer
	disclosure.text=("- " if disclosure.button_pressed else "+ ")+L.t("DETAILS")
	row.get_node("SelectedItem").visible=not disclosure.visible or disclosure.button_pressed
	# A page whose answer already stands above its long text keeps its next steps above that text too.
	var links_first: bool=detail.get_child_count()>0 and detail.get_child(0).get_meta("links_first",false)
	row.move_child(row.get_node("Categories"),3 if stacked and not links_first else 0)
	row.move_child(disclosure,1 if stacked else 3)
	row.get_node("CardsColumn/Cards").columns=2 if stacked else 1
	row.get_node("Categories").custom_minimum_size.x=0.0 if stacked else LIST_WIDTH
	row.get_node("SelectedItem").custom_minimum_size.x=0.0 if stacked else DETAIL_WIDTH
	# Long action names wrap inside the narrow list instead of widening it.
	for button in row.get_node("Categories").find_children("*","Button",true,false):
		button.clip_text=not (button.get_parent() is HFlowContainer)
