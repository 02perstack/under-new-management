extends RefCounted
## Game-term glossary (#215). One data file, Training/glossary.json, supplies every definition; any text that
## mentions a term gets a row of lookup buttons whose definition opens on hover, on keyboard focus and on press.

const L=preload("res://game/ui/localization.gd")
const PATH="res://Training/glossary.json"
static var cache: Array=[]

static func entries() -> Array:
	if cache.is_empty():
		var data=JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if data is Dictionary and data.get("terms") is Array: cache=data.terms
		else: push_error("glossary.json is missing or invalid")
	return cache

## Terms whose name (or either side of "A / B") appears as whole words in the text.
static func terms_in(text: String) -> Array:
	var found: Array=[]
	var lower: String=text.to_lower()
	for entry in entries():
		for alias in String(entry.term).to_lower().split(" / "):
			var rx:=RegEx.create_from_string("\\b"+alias.strip_edges()+"\\b")
			if rx.search(lower)!=null:
				found.append(entry)
				break
	return found

## Fills `row` with one button per term found in `text` and wires `definition` to show the focused or hovered one.
static func fill(row: Container, definition: Label, text: String) -> void:
	show_words(row,definition,terms_in(text).map(func(entry): return [L.t(entry.term),L.t(entry.definition)]))

## One button per [word, what it means], both already in the player's language.
static func show_words(row: Container, definition: Label, words: Array) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	definition.text=""
	for one in words:
		var button:=Button.new()
		button.text=one[0]
		button.tooltip_text=one[1]
		button.accessibility_name=L.f("Definition of %s",[one[0]])
		var show:=func(): definition.text="%s: %s" % one
		button.mouse_entered.connect(show)
		button.focus_entered.connect(show)
		button.pressed.connect(show)
		row.add_child(button)

## The lookup control: a wrapping row of term buttons above a definition line.
static func lookup() -> VBoxContainer:
	var box:=VBoxContainer.new()
	box.name="GlossaryLookup"
	var row:=HFlowContainer.new()
	row.name="Terms"
	box.add_child(row)
	var definition:=Label.new()
	definition.name="GlossaryDefinition"
	definition.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	definition.custom_minimum_size=Vector2(650,48)
	box.add_child(definition)
	return box
