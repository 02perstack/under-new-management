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
const SHORT={"layout":["Access","Routes"],"equipment":["Equipment","Machines"],"materials":["Materials","Batch"],"organisation":["Workload","Crew"],"exposure":["Exposure","Clock"]}
const FOUND=Color("2e8b57")
const MISSED=Color("c0392b")
const PLANT_MS=260
const REVEAL_MS=220 # between two machines in the debrief
const CLOSE_ZOOM=2.0 # near enough to see a spill or an open guard

var main
var prefix: String="Hazard" # of the names of this walk's controls; claim_hunt.gd is a second walk on the same floor
var section: VBoxContainer
var intro: Label
var kinds: GridContainer
var buttons: Dictionary={}
var reason: LineEdit
var bar: PanelContainer
var bar_text: Label
var bar_title: Label
var finish_button: Button
var close_button: Button
## The walk whose debrief stands on the floor, and the model it belongs to.
var shown=null
var last: Dictionary={} # the last result on this floor, so a second walk has something to beat
var walked=null # the model `last` belongs to
var noted: Array=[-1,""] # the newest note: machine and kind; its reason can be written on the card
var planted_ms: int=-PLANT_MS
var back_button: Button
## The debrief by machine: {"found","unproven","missed"}, in the order the floor shows it.
var results: Dictionary={}
var result: Dictionary={}
var finished_ms: int=0
## Stepping up to a machine: the one looked at, the view to go back to, and the view the hunt set.
var near: int=-1
var home: Array=[]
var goal: Array=[]
var glide: Tween

func _init(host) -> void: main=host

func walking() -> bool: return Walk.active(main.model)
## The buttons on a machine's card: short name and icon by kind.
func sorts() -> Dictionary: return SHORT
func debriefing() -> bool: return shown!=null and shown==main.model and main.model.s.has(Walk.KEY) and main.model.s[Walk.KEY].closed

func on_floor() -> bool: return walking() or debriefing()

## The section goes under the name on the machine card; the bar stands on the HUD.
func build(stack: VBoxContainer, root: Control) -> void:
	section=VBoxContainer.new()
	section.name=prefix+"Hunt"
	section.add_theme_constant_override("separation",6)
	stack.add_child(section)
	stack.move_child(section,1)
	intro=Label.new()
	intro.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	section.add_child(intro)
	kinds=GridContainer.new()
	kinds.columns=2
	section.add_child(kinds)
	for kind in sorts():
		var button:=Button.new()
		button.name=prefix+kind.capitalize()
		button.icon=main.hud.hud_icon(sorts()[kind][1],22)
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.pressed.connect(press.bind(kind))
		kinds.add_child(button)
		buttons[kind]=button
	back_button=Button.new()
	back_button.name=prefix+"Back"
	back_button.icon=main.hud.hud_icon("Close",22)
	back_button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	back_button.pressed.connect(main.hud.close_inspector)
	kinds.add_child(back_button)
	reason=LineEdit.new()
	reason.name=prefix+"Reason"
	reason.max_length=40
	reason.text_changed.connect(explain)
	reason.text_submitted.connect(func(_text): reason.release_focus())
	section.add_child(reason)
	bar=PanelContainer.new()
	bar.name=prefix+"HuntBar"
	bar.theme_type_variation="ChipPanel"
	bar.minimum_size_changed.connect(bar.reset_size) # wrapped text asks for a tall box before it knows its width
	bar.resized.connect(centre_bar)
	root.add_child(bar)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	bar.add_child(row)
	var words:=VBoxContainer.new()
	words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	words.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	bar_title=Label.new() # the answer in one line, above its reasons
	bar_title.name=prefix+"Title"
	bar_title.add_theme_font_override("font",UiTheme.heading_font())
	bar_title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	bar_title.hide()
	words.add_child(bar_title)
	bar_text=Label.new()
	words.add_child(bar_text)
	finish_button=Button.new()
	finish_button.name=prefix+"HuntFinish"
	finish_button.theme_type_variation="AccentButton"
	finish_button.pressed.connect(func():
		if walking(): finish()
		else: start())
	row.add_child(finish_button)
	close_button=Button.new()
	close_button.name=prefix+"HuntClose"
	close_button.pressed.connect(func(): close())
	row.add_child(close_button)
	bar.hide()

## One walk at a time: another one under way must end first, and its debrief makes room.
func clear_floor() -> bool:
	for other in main.hud.hunts:
		if other!=self and other.walking():
			main.refuse(L.t("Finish the walk under way first."))
			return false
		if other!=self: other.shown=null
	return true

func start() -> String:
	if not clear_floor(): return ""
	var message: String=Walk.start(main.model)
	noted=[-1,""]
	shown=null
	main.workshop_audio.play_cue("confirm")
	main.set_status(L.t("Safety walk: press a machine and note what looks wrong." if main.floor_3d.wanted or not main.floor_3d.Scene.available()
		else "The flat floor does not draw hazards. Choose Lenses, then 3D floor, to see them."))
	main.refresh()
	return message

## The debrief stays on the floor until it is closed or the next walk starts.
func finish() -> void:
	var before: Dictionary=last if walked==main.model else {}
	last=Walk.finish(main.model)
	if not before.is_empty(): last.merge({"before":before.found,"before_total":before.total})
	walked=main.model
	shown=main.model
	finished_ms=Time.get_ticks_msec()
	main.workshop_audio.play_cue("confirm")
	main.set_status(L.t("Walk finished. Press a marked machine to see what was there." if last.total>0 else "Walk finished."))
	main.refresh()
	settle()

func settle() -> void:
	if not home.is_empty(): travel(home) # the whole floor is the debrief
	# The same buttons start the next walk or clear this debrief: a double press must not.
	for button in [finish_button,close_button]: button.disabled=true
	main.get_tree().create_timer(0.6).timeout.connect(func():
		for button in [finish_button,close_button]: button.disabled=false
		main.hud.update_focus_chain()) # Tab passes a button that was disabled when the order was made

func close() -> void:
	shown=null
	main.refresh()

func notes_at(station: int) -> Array:
	return main.model.s[Walk.KEY].notes.filter(func(row): return int(row.station)==station)

## First person draws no flags, so the name of the machine you look at carries its notes.
func noted_at(station: int) -> String:
	if not walking() or station<0: return ""
	return "".join(notes_at(station).map(func(row): return " · "+L.t(SHORT[row.category][0])))

## One press notes a kind at the selected machine; pressing it again takes the flag away.
func press(kind: String) -> void:
	var at: int=main.selected_station
	if Walk.take_back(main.model,at,kind):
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
	main.workshop_audio.play_cue("action")
	main.set_status(L.f("Noted at %s: %s.",[L.dynamic(main.model.station_name(main.model.s.stations[at])),L.t(FULL[kind])]))
	main.refresh()

func explain(text: String) -> void:
	Walk.explain(main.model,noted[0],noted[1],text if Safety.note_ok(text) else L.t("Seen on the walk"))

## The debrief once per refresh, not once per machine and frame.
func tally() -> void:
	results.clear()
	if not debriefing(): return
	var walk: Dictionary=main.model.s[Walk.KEY]
	result=Walk.debrief(main.model)
	for index in main.model.s.stations.size(): results[index]={"found":[],"unproven":[],"missed":[]}
	for row in walk.notes: results[int(row.station)]["found" if Walk.points(walk,row)>0 else "unproven"].append(row)
	for row in result.missed: results[int(row.station)].missed.append(row)
	for index in results.keys(): if results[index].values().all(func(rows): return rows.is_empty()): results.erase(index)

## The kind missed most often says where to look next time.
func advice() -> String:
	if result.missed.is_empty(): return L.t("Nothing missed. Walk again when the floor has changed.")
	var count: Dictionary={}
	for row in result.missed: count[row.category]=int(count.get(row.category,0))+1
	var most: String=result.missed[0].category
	for kind in count: if count[kind]>count[most]: most=kind
	return L.f("Next time: %s",L.t(Walk.WHY[most]))

## The bar, after the card is up to date.
func sync() -> void:
	var on: bool=walking()
	var after: bool=debriefing()
	bar.visible=(on or after) and not main.build_mode and not main.hud.desk_open() and main.active_drawer!="orders"
	if bar.visible:
		fill_bar(on)
		place_bar()
	approach()

func fill_bar(on: bool) -> void:
	if on: bar_text.text=L.f("Safety walk · Notes: %d",main.model.s[Walk.KEY].notes.size())
	else:
		if result.total==0: bar_text.text=L.t(Walk.NOTHING) # T-015: nothing to find is not a score
		else: bar_text.text=L.f("You found %d of %d.",[result.found,result.total])
		if last.get("before_total",0)>0: bar_text.text+=" "+L.f("The walk before: %d of %d.",[last.before,last.before_total])
		if result.total>0: bar_text.text+=" "+advice()
	finish_button.text=L.t("Finish" if on else "Walk again")
	close_button.text=L.t("Close")
	close_button.visible=not on

## Whether the bar's text needs more than one line.
func wraps() -> bool: return not walking()

## Runs inside every update of the card, which first shows all of its own parts again; so nothing hidden here stays hidden.
func sync_card() -> void:
	tally()
	section.visible=main.hud.card_kind=="machine" and on_floor()
	var close: Button=main.hud.machine_proxies.back()
	close.custom_minimum_size=Vector2.ONE*(maxf(42.0,target()) if main.hud.hunts.any(func(walk): return walk.section.visible) else 42.0)
	if not section.visible: return
	# The walk is about looking: the card's own readouts and actions step back, only Close stays.
	for node in main.hud.worker_section+[main.hud.ask_button,main.hud.card_hint]: node.visible=false
	for proxy in main.hud.machine_proxies: if proxy.has_meta("source") or walking(): proxy.visible=false
	kinds.visible=walking()
	reason.visible=walking() and noted[0]==main.selected_station
	if walking(): show_kinds()
	else: show_result()

func show_kinds() -> void:
	intro.text=heard()
	# Told until the first note, which then makes room for its reason on a phone.
	if main.model.s[Walk.KEY].notes.is_empty(): intro.text=L.t("What is wrong here? One press notes it, another takes it back.")+"\n"+intro.text
	var here: Array=notes_at(main.selected_station).map(func(row): return row.category)
	for kind in buttons:
		var button: Button=buttons[kind]
		var flagged: bool=kind in here
		button.text=("✓ " if flagged else "")+L.t(SHORT[kind][0])
		button.theme_type_variation="ChipButtonAccent" if flagged else ""
		UiTheme.set_accessible(button,L.t(FULL[kind])+(" · "+L.t("Noted.") if flagged else ""),L.t(Walk.WHY[kind]))
		button.tooltip_text=L.t(FULL[kind])
	back_button.text=L.t("Close")
	reason.placeholder_text=L.t("What did you see? (optional)")
	reason.tooltip_text=reason.placeholder_text

## What a picture cannot show and a walk would tell you. Said of every machine alike, and never which kind it is.
func heard() -> String:
	var loud: bool=Work.area_kinds(main.model,main.selected_station).any(func(area): return area.kind=="noise")
	return L.t("You must raise your voice." if loud else "You can talk normally here.")+" "+L.f("In use: %d min.",int(main.model.s.stations[main.selected_station].worked))

func show_result() -> void:
	var here: Dictionary=results.get(main.selected_station,{"found":[],"unproven":[],"missed":[]})
	# With several, each keeps to what was there, which names its kind too: the card must fit a phone.
	var several: bool=here.found.size()+here.missed.size()>1
	var evidence: Array=Work.assess_station(main.model,main.selected_station).evidence if main.selected_station in results else []
	var there: Callable=func(kind: String) -> Array:
		var names: Array=[]
		var texts: Array=[]
		for entry in evidence:
			if entry.category!=kind: continue
			if several and not entry.args.is_empty() and entry.args[0] is String: names.append(L.t(entry.args[0]))
			else: texts.append(L.f(Work.T[entry.key],entry.args.map(func(value): return L.t(value) if value is String else value)))
		return texts if names.is_empty() else ["%s: %s" % [L.t(SHORT[kind][0]),", ".join(names)]]+texts
	var lines: Array=[]
	for row in here.found:
		var seen: Array=there.call(row.category)
		lines.append_array(seen.map(func(text): return L.f("Found · %s",text)) if several and not seen.is_empty() else [L.f("Found: %s",L.t(FULL[row.category]))]+seen)
	for row in here.missed:
		var seen: Array=there.call(row.category)
		lines.append_array(seen.map(func(text): return L.f("Missed · %s",text)) if several and not seen.is_empty() else [L.f("Missed: %s. %s",[L.t(FULL[row.category]),L.t(row.why)])]+seen)
	for row in here.unproven: lines.append(L.f("No evidence in the game for: %s. Worth asking about all the same.",L.t(FULL[row.category])))
	intro.text="\n".join(lines) if not lines.is_empty() else L.t("You noted nothing here, and the game knows of nothing here.")

func target() -> float:
	return maxf(UiTheme.TARGET,UiTheme.on_screen(44.0,UiTheme.window_pixels(main.get_window()))) if main.hud.compact else float(UiTheme.TARGET)

## Under the top strip, in the middle, clear of the rail and the card column.
func place_bar() -> void:
	var hud=main.hud
	var size: int=maxi(20,hud.least_text+1) if hud.compact else 14
	bar_title.add_theme_font_size_override("font_size",size+4+hud.text_extra)
	for control in [bar_text,finish_button,close_button]: control.add_theme_font_size_override("font_size",size+hud.text_extra)
	for button in [finish_button,close_button]:
		button.custom_minimum_size.y=target()
		button.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	kinds.columns=3 if UiTheme.phone_window(UiTheme.window_pixels(main.get_window())) else 2 # a phone has no height for three rows
	for control in buttons.values()+[back_button,reason]:
		control.add_theme_font_size_override("font_size",maxi(16,hud.least_text)+hud.text_extra)
		control.custom_minimum_size.y=target()
	intro.add_theme_font_size_override("font_size",maxi(16,hud.least_text)+hud.text_extra)
	bar_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART if wraps() else TextServer.AUTOWRAP_OFF
	var room: Vector2=span()
	bar.custom_minimum_size.x=0.0 if not wraps() else minf(room.y-room.x,900.0 if hud.compact else 620.0)
	bar.reset_size()
	centre_bar()

## Left and right of the free floor. The right side is where an open card would start, so the bar does not move when one opens.
func span() -> Vector2:
	var card: Control=main.hud.worker_card
	var right: float=1422.0+main.extra_width-card.custom_minimum_size.x
	if card.visible: right=minf(right,card.position.x)
	return Vector2(main.hud.rail[0].get_global_rect().end.x+14.0,right-14.0)

## Again whenever its size settles: a wrapped text is as wide as one line until the next frame.
func centre_bar() -> void:
	var room: Vector2=span()
	bar.position=Vector2(maxf(room.x,(room.x+room.y-bar.size.x)*0.5),main.hud.strip_under+4.0)

## The middle of a machine, so a mark never stands over the machine behind it.
func centre(index: int) -> Vector2:
	var cells: Array=main.model.station_cells(main.model.s.stations[index])
	return cells.reduce(func(sum,cell): return sum+Vector2(cell),Vector2.ZERO)/cells.size()

## A pressed machine is looked at from near by; closing its card steps back, unless the player moved the view.
func approach() -> void:
	var at: int=main.selected_station if section.visible and main.hud.worker_card.visible and not main.floor_3d.eyes else -1
	if at==near: return
	near=at
	if at<0:
		if not home.is_empty() and ((glide!=null and glide.is_running()) or goal==[main.zoom,main.pan]): travel(home)
		home=[]
		return
	if home.is_empty(): home=[main.zoom,main.pan]
	var middle: Vector2=(centre(at)+Vector2(main.model.service_cell(at)))*0.5
	var zoom: float=maxf(main.zoom,CLOSE_ZOOM)
	var room: Vector2=Vector2((span().x+span().y)*0.5,main.size.y*0.52)
	travel([zoom,room-main.origin-(main.floor_camera.iso(middle)-main.origin-main.pan)/main.zoom*zoom])

func travel(view: Array) -> void:
	goal=view
	if glide!=null: glide.kill()
	if main.reduced_motion:
		look(1.0,view)
		return
	glide=main.create_tween()
	glide.tween_method(look.bind(view,[main.zoom,main.pan]),0.0,1.0,0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func look(part: float, view: Array, from: Array=[1.0,Vector2.ZERO]) -> void:
	main.zoom=view[0] if part>=1.0 else lerpf(from[0],view[0],part)
	main.pan=view[1] if part>=1.0 else from[1].lerp(view[1],part)
	main.queue_redraw()

## Flags while walking; then every flagged or missed machine turns into its result, one after another.
## A tick was found, a ring was missed, a question mark is worth asking about: shapes differ as well as colours.
func draw() -> void:
	if main.build_mode or not on_floor(): return
	var z: float=main.zoom
	var size: float=maxf(z,1.6 if main.hud.compact else 1.0)
	var order: int=0
	for index in main.model.s.stations.size():
		var foot: Vector2=main.floor_camera.iso(centre(index))+Vector2(20,4)*z
		var since: int=0
		if not walking():
			if not results.has(index): continue
			since=Time.get_ticks_msec()-finished_ms-order*REVEAL_MS
			order+=1
		if walking() or (since<0 and not main.reduced_motion):
			if not walking(): main.queue_redraw()
			var count: int=notes_at(index).size()
			if count==0: continue
			var grown: float=1.0
			if index==noted[0] and not main.reduced_motion:
				grown=clampf(float(Time.get_ticks_msec()-planted_ms)/PLANT_MS,0.0,1.0)
				if grown<1.0: main.queue_redraw()
			flag(foot-Vector2(0,(1.0-grown)*40.0*z),z,size,count)
			continue
		var pop: float=1.0
		if not main.reduced_motion and since<PLANT_MS:
			pop=ease(float(since)/PLANT_MS,0.4)
			main.queue_redraw()
		mark(foot-Vector2(0,60)*z,size*pop,results[index])

func mark(at: Vector2, u: float, here: Dictionary) -> void:
	for kind in ["found","missed","unproven"]:
		if here[kind].is_empty(): continue
		Batched.circle(main,at,13*u,UiTheme.INK)
		Batched.circle(main,at,11*u,{"found":FOUND,"missed":MISSED,"unproven":UiTheme.CREAM}[kind])
		match kind:
			"found": Batched.polyline(main,PackedVector2Array([at+Vector2(-5,0)*u,at+Vector2(-1,4)*u,at+Vector2(6,-4)*u]),Color.WHITE,2.8*u,true)
			"missed": Batched.circle(main,at,6*u,UiTheme.CREAM)
			"unproven": main.draw_string(main.font,at+Vector2(-11,6)*u,"?",HORIZONTAL_ALIGNMENT_CENTER,22*u,maxi(1,int(17*u)),UiTheme.INK)
		at.x+=28*u

func flag(foot: Vector2, z: float, u: float, count: int) -> void:
	var top: Vector2=foot-Vector2(0,66)*z
	Batched.line(main,foot,top,UiTheme.INK,3.0*u,true)
	Batched.polygon(main,PackedVector2Array([top,top+Vector2(30,10)*u,top+Vector2(0,20)*u]),UiTheme.INK)
	Batched.polygon(main,PackedVector2Array([top+Vector2(1,3)*u,top+Vector2(25,10)*u,top+Vector2(1,17)*u]),UiTheme.TANGERINE_DARK)
	for dot in mini(count,3): Batched.circle(main,top+Vector2(5+dot*6,10)*u,2.0*u,UiTheme.CREAM)
