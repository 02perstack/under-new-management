extends PanelContainer

## #321: one shop-floor-whiteboard board for a case debrief: Prediction | Outcome | Ghost for delivery, cash, quality and
## travel, a small bar chart per row, a "Show on the floor" link for each difference and a full-screen toggle for a room.
const Board=preload("res://game/sim/debrief_data.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")
const Flow=preload("res://game/sim/flow_metrics.gd")
const Record=preload("res://game/sim/learner_record.gd")
const Report=preload("res://game/sim/experiment_report.gd")
const DocumentExchange=preload("res://game/ui/document_exchange.gd")
const Talk=preload("res://game/ui/debrief_talk.gd")
const LiveUi=preload("res://game/ui/live_exercise_ui.gd")
## Limit: the page lists this many orders, late and open ones first, so it stays one page.
const PAGE_ORDERS=18

signal turned # another page of the talk: its controls are new
var plan_of: Callable
var ghost_of: Callable
var cover: Callable # closes the report and pauses, before the board opens
var show_report: Callable
var jump: Callable # (recorded event)
var set_status: Callable
var grid: GridContainer
var scroll: ScrollContainer
var base_font: int=16
var fullscreen: bool=false
var top: float=96.0 # just under the floor's top strip
var bottom: float=0.0 # where a running workshop's bar begins, 0 without one
const LEAST_ROOM=420.0 # with less than this the board covers that bar
var full_button: Button
var data: Dictionary={}
## Epic #1522: the talk above the comparison (debrief_talk.gd).
var talk: VBoxContainer
var content: VBoxContainer
var teams_of: Callable # the imported results of the case that is open
var mode: String="" # "", "moment" or "lines"
var moments: Array=[]
var picked: int=0
var own_shift: bool=true
var class_only: bool=false # opened from the team results or a lesson: no shift of its own to compare
var verdict: Label # who won the race, above both days
var race: Dictionary={} # #1658: two crews side by side, from crew_race_ui.gd: {"title","heads","verdict","note","rows","actions"}
var lines: Array=[] # {"text","turn"}, never written to a file
var lines_shown: bool=false
var prompt: int=0
var leave: Callable # where Back goes when the board was not opened from the shift report

class Bars extends Control:
	var values: Array=[]
	var colours: Array=[]
	var names: Array=[] # one word under each bar, so the pair never depends on colour
	func _draw() -> void:
		var font: Font=get_theme_font("font","Label")
		var font_size: int=get_theme_font_size("font_size","Label")
		var foot: float=font_size+6.0
		var top: float=maxf(1.0,float(values.max())) if not values.is_empty() else 1.0
		var low: float=minf(0.0,float(values.min())) if not values.is_empty() else 0.0
		var span: float=top-low
		for index in values.size():
			var height: float=maxf(2.0,(float(values[index])-low)/span*(size.y-foot-2.0))
			var slot: float=size.x/values.size()
			draw_rect(Rect2(index*slot+2.0,size.y-foot-height,slot-4.0,height),colours[index])
			draw_string(font,Vector2(index*slot+2.0,size.y-4.0),names[index],HORIZONTAL_ALIGNMENT_CENTER,slot-4.0,font_size,UiTheme.INK)

## #80: the board works from the plan, the Ghost and these callbacks and never sees the main scene. It joins `parent`.
func setup(parent: Control, plan: Callable, ghost: Callable, cover_report: Callable, report: Callable, jump_to: Callable, status: Callable) -> void:
	plan_of=plan
	ghost_of=ghost
	cover=cover_report
	show_report=report
	jump=jump_to
	set_status=status
	name="DebriefBoard"
	add_theme_stylebox_override("panel",UiTheme.panel_style(Color("f7f3e8"),12,UiTheme.INK,3,12))
	var page=VBoxContainer.new()
	page.add_theme_constant_override("separation",8)
	add_child(page)
	var title=Label.new()
	title.name="Title"
	title.theme_type_variation="HeadingLabel"
	page.add_child(title)
	scroll=ScrollContainer.new()
	scroll.name="BoardScroll"
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	page.add_child(scroll)
	grid=GridContainer.new()
	grid.name="Board"
	grid.columns=4
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	# Wrapped cells know their height only once they have a width.
	content=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	content.minimum_size_changed.connect(func(): if visible: place.call_deferred())
	verdict=cell("")
	verdict.name="Verdict"
	verdict.add_theme_font_override("font",UiTheme.heading_font())
	content.add_child(verdict)
	talk=VBoxContainer.new()
	talk.name="Talk"
	content.add_child(talk)
	content.add_child(grid)
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",8)
	scroll.add_child(content)
	var actions=HFlowContainer.new()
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
		if leave.is_valid(): leave.call()
		else: show_report.call())
	actions.add_child(close)
	var save=Button.new()
	save.name="ExportPage"
	save.text=L.t("Save one-page debrief")
	save.pressed.connect(export_page)
	actions.add_child(save)
	parent.add_child(self)
	base_font=close.get_theme_font_size("font_size")
	parent.resized.connect(func(): if visible: place())
	hide()

func prediction_note() -> String:
	return str(plan_of.call().s.get("workshop_guide",{}).get("notes",{}).get("prediction",""))

func open() -> void:
	cover.call()
	race={}
	data=Board.gather(plan_of.call(),ghost_of.call(),prediction_note())
	var teams: Array=teams_of.call() if teams_of.is_valid() else []
	own_shift=teams.size()<2
	begin(Talk.own(plan_of.call(),ghost_of.call()) if own_shift else teams,false,Callable())

## Without a shift of its own: the results of a class, or only the lines after a lesson.
func open_class(teams: Array, back: Callable, at: String="") -> void:
	race={}
	show_class(teams,back,at)

## #1658: the two days of a race, and under them the three moments in which the crews differ most.
func open_race(sheet: Dictionary, crews: Array, back: Callable) -> void:
	race=sheet
	show_class(crews,back)
	turned.emit() # the actions of this race are new

func show_class(teams: Array, back: Callable, at: String="") -> void:
	cover.call()
	own_shift=false
	begin(teams,true,back)
	if not at.is_empty(): turn_to(at,"LineField")

func begin(teams: Array, only_class: bool, back: Callable) -> void:
	moments=Talk.Moments.suggest(teams)
	class_only=only_class
	leave=back
	mode=""
	rebuild()
	show()
	place()

## Another page of the talk, with the keyboard on `focus` or on its first control.
func turn_to(page_name: String, focus: String="") -> void:
	mode=page_name
	rebuild()
	place()
	scroll.scroll_vertical=0
	var controls: Array=talk.get_children().filter(func(child): return child.focus_mode==Control.FOCUS_ALL)
	var wanted: Array=controls.filter(func(child): return child.name==focus)
	if not controls.is_empty(): (wanted if not wanted.is_empty() else controls)[0].grab_focus()
	turned.emit()

func place() -> void:
	var logical: Vector2=get_parent_control().size
	if fullscreen:
		position=Vector2.ZERO
		size=logical
	else:
		var width: float=minf(logical.x-48.0,900.0*text_scale())
		var wanted: float=get_combined_minimum_size().y+content.get_combined_minimum_size().y+8.0
		position=Vector2((logical.x-width)*0.5,top)
		size=Vector2(width,minf((bottom if bottom-position.y>=LEAST_ROOM else logical.y-24.0)-position.y,wanted))

## The canvas shrinks with a small window; the board's words shrink less, as on the report pages.
func text_scale() -> float:
	var pixels: Vector2=Vector2(UiTheme.window_pixels(get_window())) if is_inside_tree() else Vector2(1440,900)
	return clampf(1.0/maxf(minf(pixels.x/1440.0,pixels.y/900.0),0.01),1.0,1.5)

func size_buttons() -> void:
	for button in find_children("*","Button",true,false).filter(func(made): return not talk.is_ancestor_of(made)): button.add_theme_font_size_override("font_size",roundi(base_font*text_scale()))

func toggle_fullscreen() -> void:
	fullscreen=not fullscreen
	rebuild()
	place()

func words(caption: bool=false) -> int:
	return (20 if caption else 26) if fullscreen else roundi((13 if caption else 15)*text_scale())

func cell(text: String, caption: bool=false) -> Label:
	var label=Label.new()
	label.text=text
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color",UiTheme.INK)
	label.add_theme_font_size_override("font_size",words(caption))
	return label

## The record's figure in the player's language; the record itself stays as saved.
func shown(id: String, value: int, text: String) -> String:
	if id=="cash" and text.begins_with("$"): return L.money(value)
	var parts: PackedStringArray=text.split(" of ")
	return text if parts.size()<2 else L.f("%d of %d",[int(parts[0]),int(parts[1])])

func rebuild() -> void:
	find_child("Title",true,false).text=race.title if not race.is_empty() else L.t("CLASS DEBRIEF") if class_only else L.t("CASE DEBRIEF · prediction, outcome and unchanged Ghost")
	find_child("BoardBack",true,false).text=L.t("Back") if class_only else L.t("Back to the report")
	find_child("ExportPage",true,false).visible=not class_only
	Talk.fill(self)
	grid.visible=mode.is_empty() and (not class_only or not race.is_empty())
	content.move_child(talk,1 if race.is_empty() else 2)
	verdict.visible=mode.is_empty() and not race.is_empty()
	verdict.text="\n".join([race.get("note",""),race.get("verdict","")]).strip_edges()
	verdict.add_theme_font_size_override("font_size",words())
	fill_race_actions()
	if class_only and race.is_empty():
		size_buttons()
		return
	full_button.text=L.t("Exit full screen") if fullscreen else L.t("Show full screen")
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	grid.columns=4 if race.is_empty() else maxi(1,race.heads.size())
	if not race.is_empty():
		fill_race()
		size_buttons()
		return
	for head in ["",L.t("PREDICTED"),L.t("OUTCOME"),L.t("GHOST (unchanged)")]: grid.add_child(cell(head,true))
	var note: String=data.prediction if not str(data.prediction).is_empty() else L.t("No prediction was recorded.")
	for index in data.rows.size():
		var row: Dictionary=data.rows[index]
		var measure: Label=cell(L.t(row.label))
		measure.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		measure.add_theme_font_override("font",UiTheme.heading_font())
		grid.add_child(measure)
		# The prediction is the learner's own words, shown once, beside the first row.
		var predicted: Label=cell(note if index==0 else "—")
		predicted.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		grid.add_child(predicted)
		var outcome=VBoxContainer.new()
		outcome.add_child(cell(shown(row.id,row.outcome,row.outcome_text)))
		grid.add_child(outcome)
		var ghost_cell=VBoxContainer.new()
		ghost_cell.add_child(cell(shown(row.id,row.ghost,row.ghost_text)))
		var chart=Bars.new()
		chart.name="Chart_"+row.id
		chart.custom_minimum_size=Vector2(120,58 if not fullscreen else 92)
		chart.names=[L.t("OUTCOME"),L.t("GHOST")]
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
				jump.call(target))
			ghost_cell.add_child(link)
		grid.add_child(ghost_cell)
	for row in LiveUi.board_rows(plan_of.call(),ghost_of.call()): # #1569, #1584
		for text in row.slice(0,4): grid.add_child(cell(text))
		if row[4].is_empty(): continue
		var link=Button.new()
		link.text=L.t("Show on the floor")
		link.pressed.connect(func():
			hide()
			jump.call(row[4]))
		var place_of: VBoxContainer=VBoxContainer.new()
		var words: Control=grid.get_child(-1)
		grid.remove_child(words)
		place_of.add_child(words)
		place_of.add_child(link)
		grid.add_child(place_of)
	size_buttons()

func fill_race_actions() -> void:
	var actions: Container=full_button.get_parent()
	for child in actions.get_children():
		if not child.has_meta("race"): continue
		actions.remove_child(child)
		child.queue_free()
	for row in race.get("actions",[]):
		var made=Button.new()
		made.name=row[0]
		made.text=row[1]
		made.set_meta("race",true)
		made.pressed.connect(row[2])
		actions.add_child(made)

func fill_race() -> void:
	for head in race.heads: grid.add_child(cell(head,true))
	for row in race.rows:
		for index in row.size():
			var part: Label=cell(row[index])
			part.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
			if index==0: part.add_theme_font_override("font",UiTheme.heading_font())
			grid.add_child(part)

func export_page() -> void:
	DocumentExchange.save_text(get_parent(),"shift_debrief.html",page(plan_of.call(),ghost_of.call(),prediction_note()),func(outcome: Dictionary):
		set_status.call(outcome.get("error",L.t("Debrief page saved. Open it in a browser to print."))))

## #63: the printable shift debrief, built only from the model's records and the Ghost's.
static func page(model, ghost, prediction: String) -> String:
	var start: int=model.shift_start()
	var horizon: int=int(model.s.minute)
	# Both branches are compared over the same period or not at all.
	if ghost!=null and int(ghost.s.minute)!=horizon: ghost=null
	var body: Array=["<p>%s</p>" % L.f("From %s to %s on the shift clock (simulated).",[L.clock(start),L.clock(horizon)])]
	var actual: Dictionary=preload("res://game/ui/report_insights.gd").totals(model)
	body.append(Record.table(["Shipped","On time","Late","Overdue"],[[str(model.s.completed),str(actual.on_time),str(actual.late),str(actual.overdue)]]))
	if not prediction.is_empty(): body.append("<p><strong>%s</strong> " % L.t("Prediction")+Report.escape(prediction)+"</p>")
	body.append("<h2>%s</h2>" % L.t("Work in progress")+wip_chart(model,ghost,start,horizon))
	body.append("<h2>%s</h2>" % L.t("Order timeline")+order_timeline(model,start,horizon))
	body.append("<h2>%s</h2>" % L.t("Comparison with Ghost"))
	if ghost==null:
		body.append("<p>%s</p>" % L.t("No Ghost covering the same period was recorded."))
	else:
		var rows: Array=Board.gather(model,ghost,prediction).rows.map(func(row): return [row.label,row.outcome_text,row.ghost_text].map(func(cell): return L.dynamic(str(cell))))
		body.append(Record.table(["Metric","Your shift","Ghost (unchanged)"],rows))
	for part in LiveUi.sections(model): body.append("<h2>%s</h2><ul>%s</ul>" % [Report.escape(part[0]),"".join(part[1].map(func(line): return "<li>%s</li>" % Report.escape(line)))])
	return Record.printable(L.t("Shift debrief"),body)

static func wip_chart(model, ghost, start: int, horizon: int) -> String:
	var mine: Array=Flow.wip_series(model,horizon)
	if mine.is_empty():
		var average=Flow.capture(model).average_wip
		return "<p>%s</p>" % L.t("No minute-by-minute history was recorded.")+("" if average==null else "<p>%s</p>" % L.f("Average work in progress: %s.",[L.num(snappedf(average,0.1))]))
	var theirs: Array=[] if ghost==null else Flow.wip_series(ghost,horizon)
	var top: int=1
	for point in mine+theirs: top=maxi(top,point[1])
	var span: float=maxf(1.0,horizon-start)
	var total: int=0
	for point in mine: total+=point[1]
	var out: String='<svg viewBox="0 0 600 130" role="img" aria-label="%s"><path d="M30 5V110H595" fill="none" stroke="#666"/><text x="2" y="12">%d</text><text x="2" y="112">0</text><text x="30" y="124">%s</text><text x="560" y="124">%s</text>' % [L.t("Work in progress by minute"),top,L.clock(start),L.clock(horizon)]
	for line in [[theirs,'stroke="#b4561f" stroke-dasharray="4 3"'],[mine,'stroke="#11615c"']]:
		# A gap in the record lifts the pen: nothing is drawn across minutes nobody observed.
		var d: String=""
		var last: int=-2
		for point in line[0]:
			var at: String="%.1f %.1f" % [30.0+565.0*(point[0]-start)/span,110.0-105.0*point[1]/top]
			d+=("L"+at) if point[0]==last+1 else ("M"+at+"h1")
			last=point[0]
		if not d.is_empty(): out+='<path d="%s" fill="none" stroke-width="2" %s/>' % [d,line[1]]
	return out+"</svg><p>%s</p>" % L.f("Solid: your shift. Dashed: Ghost. %d minutes recorded, average %s, highest %d.",[mine.size(),L.num(snappedf(float(total)/mine.size(),0.1)),mine.map(func(p): return p[1]).max()])

static func order_timeline(model, start: int, horizon: int) -> String:
	var orders: Array=model.s.jobs.filter(func(job): return not job.has("component_for"))
	var trouble=func(job) -> bool: return int(job.finished)>int(job.due) or (int(job.finished)<0 and int(job.due)<=horizon)
	orders.sort_custom(func(a,b):
		if trouble.call(a)!=trouble.call(b): return trouble.call(a)
		return int(a.due)<int(b.due))
	var rows: Array=orders.slice(0,PAGE_ORDERS).map(func(job):
		var finished: int=int(job.finished)
		var done: bool=finished>=0 and finished<=horizon
		var result: String=("on time" if finished<=int(job.due) else "late") if done else ("Overdue" if int(job.due)<=horizon else "still open")
		return ["%02d %s" % [int(job.id)+1,L.job(job.name)],L.t("not released") if int(job.started)<0 else L.clock(int(job.started)),
			L.clock(int(job.due)),L.clock(finished) if done else "-",L.t(result)])
	var out: String=Record.table(["Order","Released","Due","Delivered","Result"],rows)
	if orders.size()>rows.size(): out+="<p>%s</p>" % L.f("%d more orders are not listed.",[orders.size()-rows.size()])
	return out
