extends ConfirmationDialog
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
		feedback.text=result.get("error",fallback)
		return
	editor.write_draft(draft)
	close()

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
