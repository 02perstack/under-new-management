extends RefCounted
## #75: a number box for a length stored in centimetres. With feet chosen it shows and takes feet;
## callers read and write centimetres through here, so the stored value never changes.
const L=preload("res://game/ui/localization.gd")
const CM_PER_FOOT=30.48

## Switches a box already set up in centimetres to the player's unit. Returns it.
static func apply(box: SpinBox) -> SpinBox:
	if not L.feet: return box
	var low: float=box.min_value
	var high: float=box.max_value
	var value: float=box.value
	box.set_meta("feet",true)
	box.step=0.01
	box.min_value=low/CM_PER_FOOT
	box.max_value=high/CM_PER_FOOT
	box.value=value/CM_PER_FOOT
	box.suffix="ft"
	return box

static func cm(box: SpinBox) -> int:
	return roundi(box.value*CM_PER_FOOT) if box.has_meta("feet") else int(box.value)

static func set_cm(box: SpinBox, value: int) -> void:
	box.set_value_no_signal(value/CM_PER_FOOT if box.has_meta("feet") else float(value))

static func caption(text: String) -> String:
	return text.replace("(cm","(ft").replace("centimetres","feet") if L.feet else text
