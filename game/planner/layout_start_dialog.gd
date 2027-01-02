extends AcceptDialog
## "New plan" in the site designer: a floor to start from, or a challenge with the player's own records on its card.
const Challenges=preload("res://game/sim/layout_challenges.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")
const Trial=preload("res://game/sim/layout_trial.gd")
const Gallery=preload("res://game/sim/place_gallery.gd")
const DuelUi=preload("res://game/planner/layout_duel_ui.gd")
const WORKSHOP="res://Training/showcase-small-fabrication.json"
const WIDTH=680.0
var editor
var body=VBoxContainer.new()

func _init(owner_editor, first_plan: String) -> void:
	editor=owner_editor
	name="LayoutStart"
	title="New plan"
	ok_button_text="Keep my plan"
	var scroller=ScrollContainer.new()
	scroller.follow_focus=true
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroller.custom_minimum_size=Vector2(WIDTH,minf(420,editor.get_tree().root.get_visible_rect().size.y-140)) # a low window keeps its button in sight
	add_child(scroller)
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroller.add_child(body)
	heading("Start from a floor")
	card("StartSmall","Small workshop","Three machines and a small crew, ready to test.",first_plan)
	card("StartFull","Fabrication workshop","Nine machines and six people who already work together. Can you do better?",FileAccess.get_file_as_string(WORKSHOP))
	card("StartEmpty","Empty hall","The same crew and orders. You place every machine.",empty_hall(first_plan))
	heading("Or take a challenge")
	for challenge in Challenges.LIST:
		card("Challenge_"+challenge.id,challenge.name,Challenges.task(challenge),JSON.stringify(Challenges.plan(challenge),"\t"),records(Challenges.best(challenge.id)))
	DuelUi.start_card(self)
	var earlier: Array=Trial.earlier()
	if not earlier.is_empty(): heading("Your earlier plans")
	for entry in earlier: earlier_card(entry)
	var others: Array=Trial.no_plans()
	if not others.is_empty():
		var left: Label=load("res://game/ui/gallery_ui.gd").words(L.f("Left alone, because they are damaged or are not plans of this game: %s",[", ".join(PackedStringArray(others))]))
		left.name="Skipped"
		body.add_child(left)
	canceled.connect(queue_free)
	confirmed.connect(queue_free)

static func empty_hall(first_plan: String) -> String:
	var draft: Dictionary=JSON.parse_string(first_plan)
	draft.stations=[]
	return JSON.stringify(draft,"\t")

static func records(best: Dictionary) -> String:
	if best.is_empty(): return L.t("Not done yet.")
	return L.f("Your records: all out in %d min · %d steps · machines for %s",[best.minutes,best.steps,L.money(best.cost)])

func heading(words: String) -> void:
	var label=Label.new()
	label.text=words
	label.add_theme_font_override("font",UiTheme.strong_font())
	body.add_child(label)

## #1948: a plan that gave way to another one.
func earlier_card(entry: Dictionary) -> void:
	var row: HBoxContainer=card("Earlier_"+entry.path.get_file().get_basename(),entry.name,L.f("Put aside on %s. Machines: %d.",[entry.date,entry.machines]),entry.plan)
	var choose: Button=row.get_child(0)
	choose.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED # the name is the player's own
	choose.accessibility_name="%s, %s" % [entry.name,entry.date]
	choose.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var delete: Button=editor.tool_button(row,"DeleteEarlier","Delete…")
	delete.accessibility_name="%s %s, %s" % [L.t("Delete…"),entry.name,entry.date]
	delete.pressed.connect(func(): load("res://game/ui/gallery_ui.gd").ask(self,L.f("Delete your plan “%s” of %s? It is gone for good.",[entry.name,entry.date]),"Delete",func():
		if not Gallery.remove(entry.path):
			editor.feedback.text=editor.Sound.refused(editor,"The entry could not be deleted. Close programs using the file, then try again.")
			return
		editor.known_plan="" # the designer may hold the only one now
		row.queue_free()
		get_ok_button().grab_focus()))

func card(key: String, caption: String, brief: String, plan: String, below: String="", press: Callable=Callable()) -> HBoxContainer:
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	body.add_child(row)
	var words=Label.new()
	words.text=L.t(brief)+("" if below.is_empty() else "\n"+below)
	words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var choose: Button=editor.tool_button(row,key,caption)
	choose.custom_minimum_size.x=WIDTH*0.34
	if press.is_valid(): choose.pressed.connect(press)
	else: choose.pressed.connect(func():
		editor.open_plan(plan,true,L.t("Undo edit brings your earlier plan back."))
		hide()
		queue_free())
	row.add_child(words)
	return row
