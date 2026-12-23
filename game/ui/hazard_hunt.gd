extends RefCounted
## #533: the safety walk played on the floor. While a walk is under way a machine's card offers the five kinds of
## hazard, and one press plants a flag there. After the walk the floor itself is the debrief: a tick where something was
## found, an open ring where something was missed, and the reason on the machine's card. Rules: safety_walk.gd.
const Batched=preload("res://game/render/batched.gd")
const Walk=preload("res://game/sim/safety_walk.gd")
const Work=preload("res://game/sim/safety_work.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")

const FULL={"layout":"Layout and access","equipment":"Equipment and energy","materials":"Materials on the floor or in the air","organisation":"How the work is organised","exposure":"Time spent at a hazard"}
## Short name and HUD icon of each kind, for the card's buttons.
const SHORT={"layout":["Access","Routes"],"equipment":["Equipment","Machines"],"materials":["Materials","Batch"],"organisation":["Work pace","Crew"],"exposure":["Exposure","Clock"]}
const FOUND=Color("2e8b57")
const MISSED=Color("c0392b")
const PLANT_MS=260

var main
var section: VBoxContainer
var intro: Label
var kinds: GridContainer
var buttons: Dictionary={}
var reason: LineEdit
var bar: PanelContainer
var bar_text: Label
var finish_button: Button
var close_button: Button
## The walk whose debrief stands on the floor, and the model it belongs to.
var shown=null
var last: Dictionary={} # the last result on this floor, so a second walk has something to beat
var walked=null # the model `last` belongs to
var noted: Array=[-1,""] # the newest note: machine and kind; its reason can be written on the card
var planted_ms: int=-PLANT_MS

func _init(host) -> void: main=host

func walking() -> bool: return Walk.active(main.model)
func debriefing() -> bool: return shown!=null and shown==main.model and main.model.s.has(Walk.KEY) and main.model.s[Walk.KEY].closed

## The section goes under the name on the machine card; the bar stands on the HUD.
func build(stack: VBoxContainer, root: Control) -> void:
	section=VBoxContainer.new()
	section.name="HazardHunt"
	section.add_theme_constant_override("separation",6)
	stack.add_child(section)
	stack.move_child(section,1)
	intro=Label.new()
	intro.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	section.add_child(intro)
	kinds=GridContainer.new()
	kinds.columns=2
	section.add_child(kinds)
	for kind in Work.CATEGORIES:
		var button:=Button.new()
		button.name="Hazard"+kind.capitalize()
		button.icon=main.hud.hud_icon(SHORT[kind][1],22)
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.pressed.connect(press.bind(kind))
		kinds.add_child(button)
		buttons[kind]=button
	reason=LineEdit.new()
	reason.name="HazardReason"
	reason.max_length=40
	reason.text_changed.connect(explain)
	reason.text_submitted.connect(func(_text): reason.release_focus())
	section.add_child(reason)
	bar=PanelContainer.new()
	bar.name="HazardHuntBar"
	bar.theme_type_variation="ChipPanel"
	root.add_child(bar)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	bar.add_child(row)
	bar_text=Label.new()
	bar_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	bar_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar_text.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(bar_text)
	finish_button=Button.new()
	finish_button.name="HazardHuntFinish"
	finish_button.theme_type_variation="AccentButton"
	finish_button.pressed.connect(func():
		if walking(): finish()
		else: start())
	row.add_child(finish_button)
	close_button=Button.new()
	close_button.name="HazardHuntClose"
	close_button.pressed.connect(close)
	row.add_child(close_button)
	bar.hide()

func start() -> String:
	var message: String=Walk.start(main.model)
	noted=[-1,""]
	shown=null
	main.workshop_audio.play_cue("confirm")
	main.set_status(L.t("Safety walk: press a machine and note what looks wrong."))
	main.refresh()
	return message

## The debrief stays on the floor until it is closed or the next walk starts.
func finish() -> void:
	var before: Dictionary=last if walked==main.model else {}
	last=Walk.finish(main.model)
	if not before.is_empty(): last.merge({"before":before.found,"before_total":before.total})
	walked=main.model
	shown=main.model
	main.workshop_audio.play_cue("complete")
	main.refresh()

func close() -> void:
	shown=null
	main.refresh()

func notes_at(station: int) -> Array:
	return main.model.s[Walk.KEY].notes.filter(func(row): return int(row.station)==station)

## One press notes a kind at the selected machine; pressing it again takes the flag away.
func press(kind: String) -> void:
	var at: int=main.selected_station
	var notes: Array=main.model.s[Walk.KEY].notes
	for row in notes:
		if int(row.station)==at and row.category==kind:
			notes.erase(row)
			noted=[-1,""]
			main.workshop_audio.play_cue("ui")
			main.refresh()
			return
	var message: String=Walk.note(main.model,at,kind,L.t("Seen on the walk"))
	if message!="Noted.":
		main.refuse(L.t(message))
		return
	noted=[at,kind]
	reason.text=""
	planted_ms=Time.get_ticks_msec()
	main.workshop_audio.play_cue("placement")
	main.set_status(L.f("Noted at %s: %s.",[L.t(main.model.station_name(main.model.s.stations[at])),L.t(FULL[kind])]))
	main.refresh()

func explain(text: String) -> void:
	for row in main.model.s[Walk.KEY].notes:
		if int(row.station)==noted[0] and row.category==noted[1]: row.reason=text.strip_edges() if Safety.note_ok(text) else L.t("Seen on the walk")

## What the debrief knows about one machine: the kinds found, noted without evidence, and missed.
func result_at(station: int) -> Dictionary:
	var walk: Dictionary=main.model.s[Walk.KEY]
	var here: Array=notes_at(station)
	return {"found":here.filter(func(row): return Walk.points(walk,row)>0),"unproven":here.filter(func(row): return Walk.points(walk,row)==0),
		"missed":Walk.debrief(main.model).missed.filter(func(row): return int(row.station)==station)}

## The kind missed most often says where to look next time.
func advice(result: Dictionary) -> String:
	if result.total==0: return L.t("The game had no evidence of a hazard on this floor. That is not the same as safe.")
	if result.missed.is_empty(): return L.t("Nothing missed. Walk again when the floor has changed.")
	var count: Dictionary={}
	for row in result.missed: count[row.category]=int(count.get(row.category,0))+1
	var most: String=result.missed[0].category
	for kind in count: if count[kind]>count[most]: most=kind
	return L.f("Next time: %s",L.t(Walk.WHY[most]))

func sync() -> void:
	if bar==null: return
	var hud=main.hud
	var on: bool=walking()
	var after: bool=debriefing()
	bar.visible=(on or after) and not main.build_mode and not hud.desk_open()
	if bar.visible:
		if on: bar_text.text=L.f("Safety walk · Notes: %d",main.model.s[Walk.KEY].notes.size())
		else:
			var result: Dictionary=Walk.debrief(main.model)
			bar_text.text=L.f("You found %d of %d.",[result.found,result.total])
			if last.has("before"): bar_text.text+=" "+L.f("The walk before: %d of %d.",[last.before,last.before_total])
			bar_text.text+=" "+advice(result)
		finish_button.text=L.t("Finish" if on else "Walk again")
		close_button.text=L.t("Close")
		close_button.visible=after
		place_bar()
	section.visible=hud.card_kind=="machine" and (on or after)
	if not section.visible: return
	# The walk is about looking: the card's own readouts and actions step back, only Close stays.
	for node in hud.worker_section+[hud.ask_button,hud.card_hint]: node.visible=false
	for proxy in hud.machine_proxies: if proxy.has_meta("source"): proxy.visible=false
	kinds.visible=on
	reason.visible=on and noted[0]==main.selected_station
	if on: show_kinds()
	else: show_result()

func show_kinds() -> void:
	intro.text=L.t("What is wrong here? One press notes it, another takes it back.")
	var here: Array=notes_at(main.selected_station).map(func(row): return row.category)
	for kind in buttons:
		var button: Button=buttons[kind]
		var flagged: bool=kind in here
		button.text=L.t(SHORT[kind][0])
		button.theme_type_variation="ChipButtonAccent" if flagged else ""
		UiTheme.set_accessible(button,L.t(FULL[kind])+(" · "+L.t("Noted.") if flagged else ""),L.t(Walk.WHY[kind]))
		button.tooltip_text=L.t(FULL[kind])
	reason.placeholder_text=L.t("What did you see? (optional)")
	reason.tooltip_text=reason.placeholder_text

func show_result() -> void:
	var here: Dictionary=result_at(main.selected_station)
	var lines: Array=here.found.map(func(row): return L.f("Found: %s",L.t(FULL[row.category])))
	for row in here.missed: lines.append(L.f("Missed: %s. %s",[L.t(FULL[row.category]),L.t(row.why)]))
	for row in here.unproven: lines.append(L.f("No evidence in the game for: %s. Worth asking about all the same.",L.t(FULL[row.category])))
	intro.text="\n".join(lines) if not lines.is_empty() else L.t("You noted nothing here, and the game knows of nothing here.")

## Under the top strip, in the middle, clear of the rail and the card column.
func place_bar() -> void:
	var hud=main.hud
	var size: int=maxi(20,hud.least_text+1) if hud.compact else 14
	for control in [bar_text,finish_button,close_button]: control.add_theme_font_size_override("font_size",size+hud.text_extra)
	for button in [finish_button,close_button]: button.custom_minimum_size.y=hud.rail[0].size.y if hud.compact else UiTheme.TARGET
	for control in buttons.values()+[reason]:
		control.add_theme_font_size_override("font_size",maxi(16,hud.least_text)+hud.text_extra)
		control.custom_minimum_size.y=hud.machine_proxies[0].custom_minimum_size.y
	intro.add_theme_font_size_override("font_size",maxi(16,hud.least_text)+hud.text_extra)
	var left: float=hud.rail[0].get_global_rect().end.x+14.0
	var right: float=hud.worker_card.position.x-14.0
	var width: float=minf(right-left,420.0 if walking() else 620.0)
	bar.custom_minimum_size.x=width
	bar.size=Vector2(width,0)
	bar.position=Vector2(left+(right-left-width)*0.5,hud.strip_under+4.0)

## Flags while walking; ticks and rings afterwards. Shape differs as well as colour.
func draw() -> void:
	if main.build_mode or not (walking() or debriefing()): return
	var z: float=main.zoom
	for index in main.model.s.stations.size():
		var foot: Vector2=main.floor_camera.iso(Vector2(main.model.cell_vec(main.model.s.stations[index].cell)))+Vector2(20,4)*z
		if walking():
			var count: int=notes_at(index).size()
			if count==0: continue
			var grown: float=1.0
			if index==noted[0] and not main.reduced_motion:
				grown=clampf(float(Time.get_ticks_msec()-planted_ms)/PLANT_MS,0.0,1.0)
				if grown<1.0: main.queue_redraw()
			flag(foot-Vector2(0,(1.0-grown)*40.0*z),z,count)
		else:
			var here: Dictionary=result_at(index)
			var at: Vector2=foot-Vector2(0,60)*z
			if not here.found.is_empty():
				Batched.circle(main,at,12*z,UiTheme.INK)
				Batched.circle(main,at,10*z,FOUND)
				Batched.polyline(main,PackedVector2Array([at+Vector2(-5,0)*z,at+Vector2(-1,4)*z,at+Vector2(5,-4)*z]),Color.WHITE,2.6*z,true)
				at.x+=26*z
			if not here.missed.is_empty():
				Batched.circle(main,at,12*z,UiTheme.INK)
				Batched.circle(main,at,10*z,MISSED)
				Batched.circle(main,at,6*z,UiTheme.CREAM)

func flag(foot: Vector2, z: float, count: int) -> void:
	var top: Vector2=foot-Vector2(0,66)*z
	Batched.line(main,foot,top,UiTheme.INK,3.0*z,true)
	Batched.polygon(main,PackedVector2Array([top,top+Vector2(30,10)*z,top+Vector2(0,20)*z]),UiTheme.INK)
	Batched.polygon(main,PackedVector2Array([top+Vector2(1,3)*z,top+Vector2(25,10)*z,top+Vector2(1,17)*z]),UiTheme.TANGERINE_DARK)
	for dot in mini(count,3): Batched.circle(main,top+Vector2(5+dot*6,10)*z,2.0*z,UiTheme.CREAM)
