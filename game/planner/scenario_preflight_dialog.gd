extends AcceptDialog
const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")

const Checks=preload("res://game/sim/scenario_preflight.gd")
const ALL="All findings"

var editor
var opener: Control
var findings: Array[Dictionary]=[]
var category: OptionButton
var list: ItemList
var summary: Label
var detail: Label
var action: Button
var reviewed_text: String

static func open(host, button: Control) -> void:
	var dialog=new()
	host.add_child(dialog)
	dialog.setup(host,button)
	dialog.popup_centered(Vector2i(580,423))
	if dialog.list.item_count>0: dialog.list.grab_focus()

## Small windows shrink everything under the canvas_items stretch, so the dialog raises its own text the way
## the Casual Factory orders dialog does (ACC-085): the effective size stays at least `base`.
static func scale_factor(window: Vector2i) -> float:
	return maxf(0.1,minf(window.x/1440.0,window.y/900.0))

static func text_size(window: Vector2i, base: int) -> int:
	var factor: float=scale_factor(window)
	return base if factor>=0.72 else ceili(float(base)/factor)

func setup(host, button: Control) -> void:
	editor=host
	opener=button
	var window_size: Vector2i=UiTheme.window_pixels(host.get_tree().root)
	if scale_factor(window_size)<0.72:
		theme=Theme.new()
		theme.default_font_size=maxi(16,text_size(window_size,13))
	title="Sandbox preflight"
	ok_button_text="Close"
	var body=VBoxContainer.new()
	add_child(body)
	summary=wrapped(body,"")
	category=OptionButton.new()
	category.name="PreflightCategory"
	category.accessibility_name="Preflight category"
	category.item_selected.connect(func(_index): refresh_list())
	body.add_child(category)
	list=ItemList.new()
	list.name="PreflightFindings"
	list.accessibility_name="Preflight findings"
	list.custom_minimum_size=Vector2(515,153)
	list.item_selected.connect(select_issue)
	list.item_activated.connect(func(_index): open_selected())
	body.add_child(list)
	detail=wrapped(body,"")
	detail.name="PreflightDetail"
	var toolbar=HBoxContainer.new()
	body.add_child(toolbar)
	action=Button.new()
	action.name="PreflightAction"
	action.text="Review selected finding"
	action.pressed.connect(open_selected)
	toolbar.add_child(action)
	var refresh=Button.new()
	refresh.text="Run checks again"
	refresh.pressed.connect(inspect)
	toolbar.add_child(refresh)
	var scope=wrapped(body,"Checks use tile geometry, declared routes, qualifications and schedules. Check clearance and Study traffic offer deeper layout analysis.")
	scope.add_theme_font_size_override("font_size",text_size(window_size,12))
	confirmed.connect(func(): close(true))
	canceled.connect(func(): close(true))
	close_requested.connect(func(): close(true))
	inspect()

func wrapped(parent: Control, text: String) -> Label:
	var label=Label.new()
	label.custom_minimum_size.x=515
	label.size.x=515
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.text=text
	parent.add_child(label)
	return label

func inspect() -> void:
	reviewed_text=editor.source.text
	findings=Checks.inspect(reviewed_text)
	var blockers=findings.filter(func(issue): return issue.blocking).size()
	summary.text=L.f("%d validation blockers · %d planning findings",[blockers,findings.size()-blockers])
	category.clear()
	category.add_item("%s (%d)" % [ALL,findings.size()])
	for group in Checks.GROUPS:
		var count=findings.filter(func(issue): return issue.group==group).size()
		if count==0: continue
		category.add_item("%s (%d)" % [group,count])
		category.set_item_metadata(category.item_count-1,group)
	category.select(0)
	refresh_list()

func refresh_list() -> void:
	list.clear()
	var group=category.get_item_metadata(category.selected)
	for issue in findings:
		if group!=null and issue.group!=group: continue
		var label=L.dynamic("%s · %s · %s" % ["Blocker" if issue.blocking else "Review",issue.group,issue.text])
		list.add_item(label)
		list.set_item_tooltip(list.item_count-1,label)
		list.set_item_metadata(list.item_count-1,issue)
	if list.item_count>0:
		list.select(0)
		select_issue(0)
	else:
		detail.text="No findings in these checks."
		action.disabled=true

func select_issue(index: int) -> void:
	var issue: Dictionary=list.get_item_metadata(index)
	var tile: Vector2i=issue.tile
	detail.text=issue.text
	if tile!=Checks.NO_TILE: detail.text+=L.f("\nTile (%d, %d)",[tile.x,tile.y])
	if issue.action=="source" and tile!=Checks.NO_TILE:
		detail.text+=L.t(" · The matching floor tile will be highlighted. Crew settings are in the scenario text.")
	action.text=editor.preflight_action_label(issue)
	action.disabled=false

func open_selected() -> void:
	var selected=list.get_selected_items()
	if selected.is_empty(): return
	if reviewed_text!=editor.source.text:
		inspect()
		detail.text="The draft changed. Select a finding from the new results."
		return
	var issue: Dictionary=list.get_item_metadata(selected[0])
	close(false)
	editor.review_preflight_issue.call_deferred(issue)

func close(restore_focus: bool) -> void:
	hide()
	queue_free()
	if restore_focus and is_instance_valid(opener): opener.call_deferred("grab_focus")
