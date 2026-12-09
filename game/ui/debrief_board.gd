extends PanelContainer

## #321: one shop-floor-whiteboard board for a case debrief: Prediction | Outcome | Ghost for delivery, cash, quality and
## travel, a small bar chart per row, a "Show on the floor" link for each difference and a full-screen toggle for a room.
const Board=preload("res://game/sim/debrief_board.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")

var main
var grid: GridContainer
var fullscreen: bool=false
var full_button: Button
var data: Dictionary={}

class Bars extends Control:
	var values: Array=[]
	var colours: Array=[]
	func _draw() -> void:
		var top: float=maxf(1.0,float(values.max())) if not values.is_empty() else 1.0
		var low: float=minf(0.0,float(values.min())) if not values.is_empty() else 0.0
		var span: float=top-low
		for index in values.size():
			var height: float=maxf(2.0,(float(values[index])-low)/span*(size.y-2.0))
			draw_rect(Rect2(index*(size.x/values.size())+2.0,size.y-height,size.x/values.size()-4.0,height),colours[index])

func setup(game) -> void:
	main=game
	name="DebriefBoard"
	add_theme_stylebox_override("panel",UiTheme.panel_style(Color("f7f3e8"),12,UiTheme.INK,3,12))
	var page=VBoxContainer.new()
	page.add_theme_constant_override("separation",8)
	add_child(page)
	var title=Label.new()
	title.name="Title"
	title.theme_type_variation="HeadingLabel"
	page.add_child(title)
	grid=GridContainer.new()
	grid.name="Board"
	grid.columns=4
	grid.size_flags_vertical=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",8)
	page.add_child(grid)
	var actions=HBoxContainer.new()
	page.add_child(actions)
	full_button=Button.new()
	full_button.name="FullScreen"
	full_button.pressed.connect(toggle_fullscreen)
	actions.add_child(full_button)
	var close=Button.new()
	close.name="BoardBack"
	close.text=L.t("Back to the report")
	close.pressed.connect(func():
		hide()
		main.show_report())
	actions.add_child(close)
	main.ui.add_child(self)
	hide()

func prediction_note() -> String:
	return str(main.model.s.get("workshop_guide",{}).get("notes",{}).get("prediction",""))

func open() -> void:
	main.report_panel.hide()
	main.running=false
	data=Board.gather(main.model,main.ghost,prediction_note())
	rebuild()
	show()
	place()

func place() -> void:
	var logical: Vector2=main.ui.size
	if fullscreen:
		position=Vector2.ZERO
		size=logical
	else:
		size=Vector2(minf(logical.x-48.0,900.0),minf(logical.y-172.0,520.0))
		position=Vector2((logical.x-size.x)*0.5,96.0)

func toggle_fullscreen() -> void:
	fullscreen=not fullscreen
	rebuild()
	place()

func cell(text: String, caption: bool=false) -> Label:
	var label=Label.new()
	label.text=text
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color",UiTheme.INK)
	label.add_theme_font_size_override("font_size",(26 if fullscreen else 15) if not caption else (20 if fullscreen else 13))
	return label

func rebuild() -> void:
	find_child("Title",true,false).text=L.t("CASE DEBRIEF · prediction, outcome and unchanged Ghost")
	full_button.text=L.t("Exit full screen") if fullscreen else L.t("Show full screen")
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	for head in ["",L.t("PREDICTED"),L.t("OUTCOME"),L.t("GHOST (unchanged)")]: grid.add_child(cell(head,true))
	var note: String=data.prediction if not str(data.prediction).is_empty() else L.t("No prediction was recorded.")
	for index in data.rows.size():
		var row: Dictionary=data.rows[index]
		grid.add_child(cell(L.t(row.label)))
		# The prediction is the learner's own words, shown once, beside the first row.
		grid.add_child(cell(note if index==0 else "—"))
		var outcome=VBoxContainer.new()
		outcome.add_child(cell(row.outcome_text))
		grid.add_child(outcome)
		var ghost_cell=VBoxContainer.new()
		ghost_cell.add_child(cell(row.ghost_text))
		var chart=Bars.new()
		chart.name="Chart_"+row.id
		chart.custom_minimum_size=Vector2(120,36 if not fullscreen else 64)
		chart.values=[row.outcome,row.ghost]
		chart.colours=[UiTheme.TEAL_DARK,UiTheme.TANGERINE_DARK]
		ghost_cell.add_child(chart)
		if row.differs:
			var link=Button.new()
			link.name="Moment_"+row.id
			link.text=L.t("Show on the floor") if not row.moment.is_empty() else L.t("No floor moment recorded")
			link.disabled=row.moment.is_empty()
			var target: Dictionary=row.moment
			link.pressed.connect(func():
				hide()
				main.jump_to_event(target))
			ghost_cell.add_child(link)
		grid.add_child(ghost_cell)
