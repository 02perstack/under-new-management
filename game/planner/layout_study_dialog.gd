extends AcceptDialog
## The frame of the windows behind a tested layout: one scrolling column, Close, and the focus back where it came from.
const UiTheme=preload("res://game/ui/ui_theme.gd")
const Nodes=preload("res://game/ui/nodes.gd")
const L=preload("res://game/ui/localization.gd")
const KEYS={"ui_down":60,"ui_up":-60,"ui_page_down":400,"ui_page_up":-400}
var editor
var opener: Control
var scroller=ScrollContainer.new()
var body=VBoxContainer.new()

func _init(owner_editor, from: Control, caption: String, room: Vector2) -> void:
	editor=owner_editor
	opener=from
	title=caption
	ok_button_text="Close"
	scroller.name="StudyScroll"
	scroller.follow_focus=true
	scroller.focus_mode=Control.FOCUS_ALL # words have no focus of their own, so the arrow keys scroll them from here
	scroller.draw_focus_border=true
	scroller.gui_input.connect(scroll_by_key)
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroller.custom_minimum_size=room
	add_child(scroller)
	var edge=MarginContainer.new() # keeps the words clear of the scroll bar
	edge.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	edge.add_theme_constant_override("margin_right",14)
	scroller.add_child(edge)
	edge.add_child(body)
	confirmed.connect(close)
	canceled.connect(close)

func scroll_by_key(event: InputEvent) -> void:
	for key in KEYS:
		if not event.is_action_pressed(key,true): continue
		scroller.scroll_vertical+=KEYS[key]
		scroller.accept_event()

func close() -> void:
	hide()
	queue_free()
	if is_instance_valid(opener) and opener.is_visible_in_tree(): opener.grab_focus.call_deferred()

func words(text: String, parent: Control=body, strong: bool=false) -> Label:
	var label=Label.new()
	label.text=text
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if strong: label.add_theme_font_override("font",UiTheme.strong_font())
	parent.add_child(label)
	return label

## Closes the window and marks one tile on the plan behind it.
func show_on_plan(cell: Vector2i) -> void:
	close()
	editor.grid.marked=cell
	editor.grid.queue_redraw()
