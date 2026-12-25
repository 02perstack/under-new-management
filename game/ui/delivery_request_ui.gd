extends AcceptDialog
## #440: the learner handles one delivery request as supervisor, plant manager and chief executive.
## It runs its own copy of the business (delivery_request.gd); the player's shift is not touched or saved.

const Request=preload("res://game/sim/delivery_request.gd")
const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const WIDE=820.0

var choices: Dictionary={}
var advice: Dictionary={} # level -> the date that level advised
var level:=0
var body: VBoxContainer
var scroll: ScrollContainer

static func open(parent: Node) -> void:
	var dialog=load("res://game/ui/delivery_request_ui.gd").new()
	parent.add_child(dialog)
	dialog.popup_centered(Vector2i(880,620))

func _init() -> void:
	name="DeliveryRequest"
	title=L.t("One delivery request, three levels")
	ok_button_text=L.t("Close")
	visibility_changed.connect(func():
		if not visible: queue_free())
	scroll=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(WIDE+20,520)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	add_child(scroll)
	body=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	_show()

func _say(text: String) -> void:
	var label:=Label.new()
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x=WIDE
	label.text=text
	body.add_child(label)

const OUTCOME_HEADS=["Bed rails ready","The clinic pays","Other orders late","Cash and money owed","The clinic afterwards"]

func _figures(result: Dictionary) -> Array:
	return [L.t("minute %d for minute %d, %s") % [result.rails,result.date,L.t("kept") if result.kept else L.t("missed")],L.money(result.price),str(result.others_late),L.money(result.money),
		"%s\n%s" % [L.dynamic(result.standing),L.t("%+d%% on later prices") % result.price_percent]]

## Choices one under the other with the same figures in every column (T-092).
func _table(heads: Array, rows: Array) -> void:
	var table:=GridContainer.new()
	table.columns=heads.size()
	table.add_theme_constant_override("h_separation",12)
	table.add_theme_constant_override("v_separation",8)
	body.add_child(table)
	for at in [heads]+rows:
		for text in at:
			var cell:=Label.new()
			cell.text=text
			cell.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			cell.custom_minimum_size.x=(WIDE-12.0*heads.size())/heads.size()
			if is_same(at,heads): cell.add_theme_font_override("font",UiTheme.heading_font())
			table.add_child(cell)

func _button(text: String, pressed: Callable) -> void:
	var button:=Button.new()
	button.text=text
	button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	button.pressed.connect(pressed)
	body.add_child(button)

func _show() -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	[_supervisor,_plant_manager,_chief_executive,_result][level].call()
	scroll.scroll_vertical=0

func _decide(key: String, value) -> void:
	choices[key]=value
	level+=1
	_show()

## A level that advises a date does so before it decides; the levels above see what was advised.
func _advice_picker(text: String) -> void:
	_say(text)
	var picker:=OptionButton.new()
	picker.name="Advice"
	for date in Request.DATES: picker.add_item(L.t("Minute %d") % date)
	picker.select(Request.DATES.find(advice.get(level,Request.BOOKED)))
	picker.item_selected.connect(func(index): advice[level]=Request.DATES[index])
	if not advice.has(level): advice[level]=Request.BOOKED
	body.add_child(picker)

func _heading(role: String, authority: String) -> void:
	_say(L.t(role))
	_say(L.t("Your horizon: up to minute %d.") % Request.HORIZON[level])
	_say(L.t(authority))
	_say(L.t("Harbour Clinic booked 3 bed rails for minute 200 and now asks for them at minute 130."))

func _supervisor() -> void:
	_heading("Level 1 of 3 · Frontline supervisor","You decide which order the floor works on first. You advise on a date; you cannot agree one, move money or change how much work is released.")
	var model=Request.play({},0).model
	for job in model.s.jobs:
		_say(L.t("%s: %d units, promised for minute %d.") % [L.job(job.name),job.units,job.due])
	for worker in model.s.workers:
		_say("%s: %s" % [worker.name,", ".join(worker.skills.map(func(kind): return L.t(model.TYPES[kind])))])
	for floor in Request.FLOORS:
		var done: Array=[]
		for job in Request.play({"floor":floor},Request.HORIZON[0]).model.s.jobs:
			if job.finished>=0: done.append(L.t("%s at minute %d") % [L.job(job.name),job.finished])
		_say(L.t("Forecast, %s: finished by minute 100: %s.") % [_floor_name(floor),", ".join(done)])
	_say(L.t("Plant manager proposes: \"Work to the promised dates. Those customers booked first.\""))
	_say(L.t("Chief executive proposes: \"The bed rails are our largest order. Put it first.\""))
	_advice_picker(L.t("Date you advise the plant manager:"))
	for floor in Request.FLOORS:
		_button(L.t("Floor works %s") % _floor_name(floor),func(): _decide("floor",floor))

func _floor_name(floor: String) -> String:
	return L.t("earliest promise first") if floor==Request.FLOORS[0] else L.t("highest-value order first")

func _measure_name(measure: String) -> String:
	return L.t({"none":"Change nothing","train":"Cross-train the free cutter ($300)",
		"release":"Release more work (4 orders at once)","hold":"Hold work back (2 orders at once)"}[measure])

func _plant_manager() -> void:
	_heading("Level 2 of 3 · Plant manager","You decide on training and on how much work is released, and you recommend a date. You see work and training cost, not the clinic's price or the cash.")
	_say(L.t("Carried forward: the supervisor set the floor to %s and advised minute %d.") % [_floor_name(choices.floor),advice[0]])
	var now=Request.play(choices,Request.MEASURE_AT).model
	for worker in now.s.workers:
		_say(L.t("%s is busy at minute 20.") % worker.name if worker.job!=-1 else L.t("%s is free at minute 20.") % worker.name)
	var rows: Array=[]
	for measure in Request.MEASURES:
		var row: Array=[_measure_name(measure)]
		for date in Request.DATES:
			var result:=Request.outcome({"floor":choices.floor,"measure":measure,"commit":date})
			row.append(L.t("ready at minute %d\nother orders late: %d") % [result.rails,result.others_late])
		rows.append(row)
	_say(L.t("When the bed rails are ready, for each date you could promise:"))
	_table([L.t("Your choice")]+Request.DATES.map(func(date): return L.t("Promise minute %d") % date),rows)
	_say(L.t("Supervisor proposes: \"Give me one more person who can assemble.\""))
	_say(L.t("Chief executive proposes: \"Start more work now so nobody stands idle.\""))
	_advice_picker(L.t("Date you recommend to the chief executive:"))
	for measure in Request.MEASURES:
		_button(_measure_name(measure),func(): _decide("measure",measure))

func _date_name(date: int) -> String:
	return L.t({130:"Accept minute 130",150:"Counter with minute 150",200:"Keep the booked minute 200"}[date])

func _chief_executive() -> void:
	_heading("Level 3 of 3 · Chief executive","You answer the clinic: accept, negotiate or keep the booked date. You see price, money and what the customer will remember. You do not direct the floor.")
	_say(L.t("Carried forward: the floor works %s; the plant manager chose: %s.") % [_floor_name(choices.floor),_measure_name(choices.measure)])
	_say(L.t("Advised: supervisor minute %d, plant manager minute %d.") % [advice[0],advice[1]])
	_say(L.t("The clinic pays $2,350 for minute 130 or $2,100 for minute 150, only if that date is kept. Otherwise it pays the booked $1,900."))
	_table([L.t("Your answer")]+OUTCOME_HEADS.map(L.t),Request.DATES.map(func(date): return [_date_name(date)]+_figures(Request.outcome({"floor":choices.floor,"measure":choices.measure,"commit":date}))))
	_say(L.t("These forecasts come from the same simulation and assume nothing else goes wrong."))
	for date in Request.DATES:
		_button(_date_name(date),func(): _decide("commit",date))

func _summary(result: Dictionary) -> String:
	var rails: String=L.t("kept") if result.kept else L.t("missed")
	return L.t("rails at minute %d for minute %d (%s), clinic pays $%d, other orders late %d by %d minutes, cash and money owed $%d, clinic: %s.") % [
		result.rails,result.date,rails,result.price,result.others_late,result.late_minutes,result.money,L.dynamic(result.standing)]

func _result() -> void:
	var result:=Request.outcome(choices)
	_say(L.t("What happened, and which decision did it"))
	_say(L.t("Minute 0, supervisor: floor works %s; advised minute %d.") % [_floor_name(choices.floor),advice[0]])
	var training: String=""
	if choices.measure=="train":
		training=" "+(L.t("%s went on the course.") % result.trained if not result.trained.is_empty() else L.t("Nobody was free, so no course ran."))
	_say(L.t("Minute 20, plant manager: %s; recommended minute %d.") % [_measure_name(choices.measure),advice[1]]+training)
	_say(L.t("Minute 40, chief executive: %s.") % _date_name(choices.commit))
	_say(L.t("Result: %s") % _summary(result))
	_say(L.t("Change one decision and keep the other two:"))
	var levels:=[["floor",Request.FLOORS,_floor_name],["measure",Request.MEASURES,_measure_name],["commit",Request.DATES,_date_name]]
	var rows: Array=[[L.t("What you chose")]+_figures(result)]
	for entry in levels:
		for value in entry[1]:
			if value==choices[entry[0]]: continue
			var other: Dictionary=choices.duplicate()
			other[entry[0]]=value
			rows.append([entry[2].call(value)]+_figures(Request.outcome(other)))
	_table([L.t("Change")]+OUTCOME_HEADS.map(L.t),rows)
	_say(L.t("At work: before you agree to an earlier date, ask which promises it moves, who is free to help, and what the customer will do if you miss it."))
	_button(L.t("Start again from the supervisor"),func():
		choices={}
		advice={}
		level=0
		_show())
