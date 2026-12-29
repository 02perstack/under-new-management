extends "res://game/planner/layout_study_dialog.gd"
## #1752: the words that the designer puts on the printed sheet, and saving it as a page for any browser and printer.
const Sheet=preload("res://game/sim/planner_sheet.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
var result: Dictionary
var sentence=LineEdit.new()
var names=LineEdit.new()
var said: Label

func _init(owner_editor, from: Control, tested: Dictionary) -> void:
	super(owner_editor,from,"Print one sheet",Vector2(680,380))
	name="Sheet"
	result=tested
	words("One A4 page for somebody who has never seen the game: the plan, the way the parts take, the numbers, the open questions and what the model leaves out.")
	field(sentence,"Sentence","The one sentence people should remember",Sheet.first_sentence(result),Sheet.MAX_SENTENCE)
	field(names,"Names","Who helped? Write only the names of people who agreed to it.","",Sheet.MAX_NAMES)
	var save: Button=editor.tool_button(body,"SaveSheet","Save the sheet")
	save.theme_type_variation="AccentButton"
	save.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	save.pressed.connect(func(): Exchange.save_text(self,"floor_plan.html",page(),func(outcome: Dictionary):
		said.text=outcome.get("error",L.t("Saved. Open the file in a browser and print it: A4, landscape, one page."))))
	said=words("")
	said.name="Outcome"
	if editor.test.days.get("plan","")!=result.plan: words("Run the ten bad days first if the sheet should say what breaks this plan.")

func field(input: LineEdit, key: String, caption: String, start: String, longest: int) -> void:
	words(caption)
	input.name=key
	input.accessibility_name=caption
	input.max_length=longest
	input.text=start
	body.add_child(input)

## An empty sentence falls back to the plain result, so the sheet never starts without one.
func page() -> String:
	return Sheet.html(result,sentence.text if not sentence.text.strip_edges().is_empty() else Sheet.first_sentence(result),names.text,
		editor.test.days.rows if editor.test.days.get("plan","")==result.plan else [])
