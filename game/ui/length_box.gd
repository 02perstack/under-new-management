extends RefCounted
## #75: a number box for a length stored in centimetres. With feet chosen it shows and takes feet;
## callers read and write centimetres through here, so the stored value never changes.
const L=preload("res://game/ui/localization.gd")
const Units=preload("res://game/sim/units.gd")
const CM_PER_FOOT=30.48

## Units.parse_length for text a player typed: its numbers are read the way the chosen language writes them.
static func typed(text: String) -> Dictionary:
	var found: Array[RegExMatch]=RegEx.create_from_string("[.,]?\\d[\\d.,]*").search_all(text)
	for index in range(found.size()-1,-1,-1):
		var entry: String=found[index].get_string()
		if entry.is_valid_int(): continue # also the halves of 1/2
		var value: Variant=L.typed_number(entry)
		if value==null: return {"error":L.number_help(entry)}
		text=text.substr(0,found[index].get_start())+str(value)+text.substr(found[index].get_end())
	return Units.parse_length(text)

## Units.format_mm in the chosen language: "3,200.4 mm", in Spanish "3.200,4 mm".
static func shown(tenths: int) -> String:
	var text: String=Units.format_mm(tenths)
	return text if L.decimal_mark()=="." else text.replace(",","_").replace(".",",").replace("_",".")

## Godot reads every comma in a number box as a decimal mark, so "1,200" became 1. What was typed is read once more, after Godot.
static func watch_typing(box: SpinBox) -> void:
	var edit: LineEdit=box.get_line_edit()
	var typed_text: Array=[""]
	var still: WeakRef=weakref(box) # an entry can redraw the page, and then the box is gone before it is read
	var read: Callable=func():
		var here: SpinBox=still.get_ref()
		if here==null: return
		var text: String=typed_text[0].trim_suffix(here.suffix).strip_edges()
		typed_text[0]=""
		var value: Variant=L.typed_whole(text) if here.step==floorf(here.step) else L.typed_number(text)
		if value!=null: here.value=value
	edit.text_changed.connect(func(text: String): typed_text[0]=text)
	edit.text_submitted.connect(func(_text): read.call(),CONNECT_DEFERRED) # Godot's own reading is deferred too, and comes first
	edit.editing_toggled.connect(func(on: bool): if not on: read.call(),CONNECT_DEFERRED)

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
