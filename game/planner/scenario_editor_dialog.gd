extends ConfirmationDialog
const Sound=preload("res://game/audio/workshop_audio.gd")
## Shared ending for the scenario authoring dialogs: each edits a copy of the scenario draft, checks the whole
## scenario still parses, writes it back to the site editor and returns focus to the button that opened it.

const Scenario=preload("res://game/sim/scenario_io.gd")

var editor
var opener: Control
var feedback: Label

## Writes `draft` back when the whole scenario still parses; otherwise shows why and keeps the dialog open.
func commit_draft(draft: Dictionary, fallback: String="") -> void:
	var result: Dictionary=Scenario.parse(JSON.stringify(draft))
	if not result.has("model"):
		feedback.text=Sound.refused(self,result.get("error",fallback))
		return
	editor.write_draft(draft)
	close()

## Shared scrolling column for scenario editor pages.
func page(parent: Control, page_name: String="", min_size: Vector2=Vector2.ZERO) -> VBoxContainer:
	var scroll=ScrollContainer.new()
	if not page_name.is_empty(): scroll.name=page_name
	scroll.custom_minimum_size=min_size
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var column=VBoxContainer.new()
	column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	return column

func close() -> void:
	hide()
	queue_free()
	if is_instance_valid(opener): opener.call_deferred("grab_focus")

## A named button added to `parent` that runs `callback`.
func action(parent: Control, key: String, label: String, callback: Callable) -> Button:
	var control=Button.new()
	control.name=key
	control.text=label
	control.pressed.connect(callback)
	parent.add_child(control)
	return control
