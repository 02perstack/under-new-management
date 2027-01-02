extends ScrollContainer
## "Test this layout" in the site designer: plays the simulated shift on the plan, then shows this version against the
## last one, in the place of the tools. The strip under the plan replays it and chooses what the floor shows.
const LayoutTest=preload("res://game/sim/layout_trial.gd")
const Challenges=preload("res://game/sim/layout_challenges.gd")
const DuelUi=preload("res://game/planner/layout_duel_ui.gd")
const BadDaysDialog=preload("res://game/planner/layout_bad_days_dialog.gd")
const WalkDialog=preload("res://game/planner/layout_walk_dialog.gd")
const VoicesDialog=preload("res://game/planner/layout_voices_dialog.gd")
const SheetDialog=preload("res://game/planner/layout_sheet_dialog.gd")
const Sound=preload("res://game/audio/workshop_audio.gd")
const Nodes=preload("res://game/ui/nodes.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")
const RECORD_NAMES={"minutes":"time","steps":"steps","cost":"cost"}
const LAYERS=[["walking","Walking"],["machines","Machines"],["","Nothing"]]

## The version tested last. It outlives the page, so a plan that was tried on the floor can still be compared.
static var last: Dictionary={}
var editor
var body=VBoxContainer.new()
var strip=HFlowContainer.new()
var clock=Label.new()
var again=Button.new()
var choices: Dictionary={}
var result: Dictionary={}
var before: Dictionary={}
## The bad days this version went through: {"plan","rows"}, or empty.
var days: Dictionary={}
## Set by the page for players who turned movement off: the result shows at once.
var still: bool=false

func _init(owner_editor) -> void:
	editor=owner_editor
	name="TestResult"
	horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus=true
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var edge=MarginContainer.new() # keeps the figures clear of the scroll bar
	edge.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	edge.add_theme_constant_override("margin_right",14)
	add_child(edge)
	edge.add_child(body)
	strip.name="TestStrip"
	again.name="ReplayTest"
	again.pressed.connect(func(): editor.grid.play(result.frames,editor.grid.pace>0.0))
	strip.add_child(again)
	clock.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	strip.add_child(clock)
	var caption=Label.new()
	caption.text="Show on the floor:"
	strip.add_child(caption)
	var group=ButtonGroup.new()
	for row in LAYERS:
		var choice=Button.new()
		choice.name="Layer"+row[1]
		choice.text=row[1]
		choice.toggle_mode=true
		choice.button_group=group
		choice.pressed.connect(show_layer.bind(row[0]))
		strip.add_child(choice)
		choices[row[0]]=choice
	hide()
	strip.hide()
	editor.grid.played.connect(follow)

func start() -> void:
	var tested: Dictionary=LayoutTest.run(editor.source.text)
	if tested.has("error"):
		close()
		editor.feedback.text=Sound.refused(editor,L.f("This plan cannot run yet. %s",[L.dynamic(tested.error)]))
		return
	if not last.is_empty() and last.plan!=tested.plan: before=last
	result=tested
	last=tested.duplicate()
	last.erase("frames")
	editor.feedback.text=""
	editor.stop_moving()
	editor.grid.picked=[]
	editor.grid.walked=tested.walked
	editor.grid.notes={}
	for index in tested.stations.size(): editor.grid.notes[index]=L.f("%d min at work",tested.stations[index].busy)
	custom_minimum_size.x=editor.side.custom_minimum_size.x
	for part in [editor.side,editor.rail,editor.tray]: part.hide()
	show()
	strip.show()
	Nodes.clear_children(body)
	var waiting=Label.new()
	waiting.text="One shift on your floor, played fast."
	waiting.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(waiting)
	show_layer("")
	editor.grid.play(tested.frames,still)
	if again.is_inside_tree() and not still: again.grab_focus()

## Every minute of the replay: the clock, and the result once the last one is reached.
func follow(minute: int) -> void:
	if not visible: return
	var over: bool=editor.grid.pace<=0.0
	again.text="Watch again" if over else "Skip"
	clock.text=L.f("Minute %d · %d of %d orders out",[minute,result.frames[minute].out,result.orders])
	if over and body.get_node_or_null("Finding")==null: show_result()

func show_layer(layer: String) -> void:
	for key in choices: choices[key].set_pressed_no_signal(key==layer)
	editor.grid.layer=layer
	editor.grid.marked=Vector2i(-1,-1)
	editor.grid.queue_redraw()

func show_result() -> void:
	Nodes.clear_children(body)
	var title=Label.new()
	title.text="How this layout works" if before.is_empty() else "This version against your last"
	title.add_theme_font_override("font",UiTheme.strong_font())
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(title)
	for row in LayoutTest.compare(result,before):
		var line=HFlowContainer.new()
		line.name="Row_"+row.key
		body.add_child(line)
		var caption=Label.new()
		caption.text=row.caption
		caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		line.add_child(caption)
		var value=Label.new()
		value.text=worded(row.key,row.value)
		value.add_theme_font_override("font",UiTheme.strong_font())
		line.add_child(value)
		if row.change==0: continue
		var change=Label.new()
		change.name="Change"
		change.text=("+" if row.change>0 else "−")+worded(row.key,absi(row.change),true)+" · "+L.t("better" if row.better>0 else "worse")
		change.add_theme_color_override("font_color",UiTheme.TEAL_DARK if row.better>0 else UiTheme.TANGERINE_DARK)
		line.add_child(change)
	show_challenge()
	body.add_child(HSeparator.new())
	var finding=Label.new()
	finding.name="Finding"
	finding.text=result.finding.text
	finding.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(finding)
	var actions=HFlowContainer.new()
	body.add_child(actions)
	if result.finding.has("cell"):
		editor.tool_button(actions,"ShowFinding","Show me where").pressed.connect(func():
			show_layer(result.finding.layer)
			editor.grid.marked=result.finding.cell)
	var on: Button=editor.tool_button(actions,"KeepBuilding","Keep building")
	on.theme_type_variation="AccentButton"
	on.pressed.connect(func():
		close()
		editor.test_button.grab_focus())
	if not before.is_empty():
		editor.tool_button(actions,"BackToLast","Back to the last version").pressed.connect(func():
			var earlier: Dictionary=before
			if not editor.open_plan(earlier.plan,false): return
			last=earlier
			before={}
			editor.test_button.grab_focus())
	show_studies()
	show_layer(result.finding.layer)
	if is_inside_tree(): on.grab_focus()

## What else can be asked of a plan that has been tested.
func show_studies() -> void:
	body.add_child(HSeparator.new())
	var title=Label.new()
	title.text="Look closer before you build"
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_override("font",UiTheme.strong_font())
	body.add_child(title)
	var studies=HFlowContainer.new()
	body.add_child(studies)
	study(studies,"Walk","Walk one shift",WalkDialog)
	study(studies,"BadDays","Ten bad days",BadDaysDialog)
	study(studies,"Voices","What the crew says",VoicesDialog)
	study(studies,"Sheet","Print one sheet",SheetDialog)
	DuelUi.offer(self,studies)

func study(row: Control, key: String, caption: String, window: Script) -> void:
	var button: Button=editor.tool_button(row,"Open"+key,caption)
	button.pressed.connect(func():
		var dialog=window.new(editor,button,result)
		editor.add_child(dialog)
		dialog.popup_centered())

## In a challenge: whether the goal is reached, and which of the player's own records this version broke.
func show_challenge() -> void:
	var draft: Dictionary=JSON.parse_string(result.plan)
	if DuelUi.show_outcome(self,draft): return
	var challenge: Dictionary=Challenges.of(draft)
	if challenge.is_empty(): return
	var words=Label.new()
	words.name="Challenge"
	words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(words)
	var broken: String=Challenges.broken_rule(challenge,draft)
	if not broken.is_empty():
		words.text=broken
		return
	if not Challenges.reached(challenge,result):
		words.text=L.f("%s: not reached yet. %s",[L.t(challenge.name),Challenges.task(challenge)])
		return
	var first: bool=Challenges.best(challenge.id).is_empty()
	var records: Array=Challenges.record(challenge.id,result)
	words.text=L.f("%s: done.",[L.t(challenge.name)])
	if first: words.text+=" "+L.t("Now beat your own time, steps or cost.")
	elif not records.is_empty(): words.text+=" "+L.f("New record: %s.",[", ".join(records.map(func(key): return L.t(RECORD_NAMES[key])))])

func worded(key: String, amount: int, change: bool=false, of: Dictionary=result) -> String:
	match key:
		"on_time": return str(amount) if change else L.f("%d of %d",[amount,of.orders])
		"minutes": return L.f("%d min",amount) if change or of.out==of.orders else L.t("Not all out")
		"cost": return L.money(amount)
	return str(amount)

## The next test stands alone: a version with other orders says nothing about this plan.
func forget() -> void:
	last={}
	before={}

## Back to the tools: any change to the plan ends the replay, because it no longer shows this plan.
func close() -> void:
	if not visible: return
	hide()
	strip.hide()
	editor.grid.stop_play()
	editor.grid.marked=Vector2i(-1,-1)
	for part in [editor.side,editor.rail,editor.tray]: part.show()
