extends RefCounted
## PX-028: floor callouts for the selected machine and up to three urgent alerts. Each
## callout is a HUD label placed by status_vocabulary.gd:place_callouts so it stays inside the floor
## view, off every visible HUD control and off neighbouring machines. Callouts that find no free spot
## are counted in one overflow chip beside the Alerts button rather than drawn over anything.

const Status=preload("res://game/ui/status_vocabulary.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")
const SafetyWork=preload("res://game/sim/safety_work.gd")

var main
var labels: Array=[]
var overflow_label: Label
## Last placement: {"placed": [...], "overflow": [...]} (tests read it).
var last: Dictionary={"placed":[],"overflow":[]}
## HUD rectangles of the last update; the floor painter keeps its names off them without walking the tree again.
var avoid: Array=[]
var drawn_around: int=0

func _init(host) -> void:
	main=host

## Callout text size: the base size plus the Larger floor text setting, read live from the player's
## settings so labels made after launch and a mid-session toggle agree. floor_callouts.gd:font_size
func font_size() -> int:
	return Status.CALLOUT_FONT+main.floor_text_extra()

## main.gd:apply_floor_text resizes labels by its own step and trims with an ellipsis; the callouts
## reassert the one size their boxes were measured for, so the text is never cut off.
func fit_label(label: Label) -> void:
	label.add_theme_font_size_override("font_size",font_size())
	label.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING

func make_label() -> Label:
	var label=Label.new()
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	fit_label(label)
	label.add_theme_color_override("font_color",UiTheme.INK)
	var style=StyleBoxFlat.new()
	style.bg_color=Color("f4ecd8")
	style.border_color=Color("263438")
	style.set_border_width_all(2)
	style.set_content_margin_all(5)
	label.add_theme_stylebox_override("normal",style)
	label.hide()
	main.ui.add_child(label)
	return label

func ensure_labels() -> void:
	if not labels.is_empty() and is_instance_valid(labels[0]): return
	labels.clear()
	for index in 1+Status.MAX_ALERT_CALLOUTS: labels.append(make_label())
	overflow_label=make_label()

func is_callout(control: Control) -> bool:
	return control in labels or control==overflow_label

## The floor is drawn before this update, so its names used the previous rectangles. Draw once more when they
## moved; a paused floor would otherwise keep a covered name until its next periodic redraw.
func redraw_if_moved() -> void:
	var around: int=hash([avoid,last.placed])
	if around==drawn_around: return
	drawn_around=around
	main.queue_redraw()

## Rectangles of visible HUD controls the callouts must not cover.
## floor_callouts.gd:control_rects
func control_rects() -> Array:
	var rects: Array=[]
	var view: Vector2=main.get_viewport_rect().size
	collect(main,rects,view)
	return rects

func collect(node: Node, rects: Array, view: Vector2) -> void:
	for child in node.get_children():
		if child is Control:
			var control: Control=child
			if not control.is_visible_in_tree() or is_callout(control): continue
			var rect: Rect2=control.get_global_rect()
			var interactive: bool=control is BaseButton or control is Range or control is LineEdit or control is ItemList
			var surface: bool=(control is Panel or control is PanelContainer) and rect.size.x<view.x*0.8 and rect.size.y<view.y*0.8
			if (interactive or surface or control==main.overlay_legend) and rect.size.x>0 and rect.size.y>0:
				rects.append(rect)
				if interactive: continue
		if child is CanvasItem and not (child as CanvasItem).visible: continue
		collect(child,rects,view)

func station_point(index: int) -> Vector2:
	var cell: Array=main.model.s.stations[index].cell
	return main.floor_camera.iso(Vector2(cell[0],cell[1]))

func callout_size(text: String) -> Vector2:
	var font: Font=main.font
	var width: float=0.0
	var lines: PackedStringArray=text.split("\n")
	for line in lines: width=maxf(width,font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size()).x)
	return Vector2(width,lines.size()*font.get_height(font_size()))+Status.CALLOUT_PAD*2.0

## Selected machine first, then the most severe machine issues on screen.
## floor_callouts.gd:requests
func requests(view: Rect2) -> Array:
	var found: Array=[]
	var stations: Array=main.model.s.stations
	var selected: int=main.selected_station
	if selected>=0 and selected<stations.size() and view.has_point(station_point(selected)):
		var issue: String=main.hud_panels.machine_issue(selected)
		var text: String=Status.machine_line((L.machine_name(stations[selected]) if stations[selected].has("catalogue_id") else L.dynamic(main.model.station_name(stations[selected])))+Status.twin_number(main.model,selected),main.model.station_activity(selected),issue,true)
		# #62: a line too long for the gap beside the machine puts the warning on a second line, so it still finds room.
		if callout_size(text).x>500.0: text=text.substr(0,text.rfind(" · "))+"\n"+text.substr(text.rfind(" · ")+3)
		# Recognition never replaces an active machine warning.
		if issue.is_empty():
			var credits: Array=SafetyWork.worker_credits(main.model,selected)
			if not credits.is_empty(): text+="\n"+L.f("Safety improvement: %s",[L.t(credits.back().name)])
		found.append({"station":selected,"kind":"selected","text":text})
	var alerts: Array=[]
	for index in stations.size():
		if index==selected: continue
		var issue: String=main.hud_panels.machine_issue(index)
		if issue.is_empty() or not view.has_point(station_point(index)): continue
		alerts.append({"station":index,"kind":"alert","severity":Status.severity_for(issue),
			"text":"%s · %s · %s" % [Status.severity_text(Status.severity_for(issue)),L.t(issue),L.dynamic(main.model.station_name(stations[index]))+Status.twin_number(main.model,index)]})
	alerts.sort_custom(func(a,b): return a.severity>b.severity if a.severity!=b.severity else a.station<b.station)
	found.append_array(alerts)
	for request in found:
		request.anchor=Status.station_rect(station_point(request.station),main.zoom)
		request.size=callout_size(request.text)
	return found

## floor_callouts.gd:update
func update() -> void:
	if main.ui==null: return
	ensure_labels()
	var view: Rect2=main.get_viewport_rect()
	# #62: an open desk owns the screen; a callout would draw over its figures.
	var show: bool=not main.floor_3d.eyes and not main.build_mode and not main.moving and not (main.hud!=null and main.hud.desk_open()) and not main.report_panel.visible and (main.shell==null or not main.shell.is_open())
	# #533: a safety walk is for looking; tags would hide its flags and marks.
	if main.hud!=null and main.hud.hunts.any(func(walk): return walk.on_floor()): show=false
	for label in labels+[overflow_label]:
		label.hide()
		fit_label(label)
	avoid=control_rects()
	if main.foreman.bubble.has_area(): avoid.append(main.foreman.bubble)
	if main.hud!=null: avoid.append(main.hud.notice_rect) # the whole line: the next message can be longer (#62)
	if main.hud!=null and main.hud.bar_height>0.0: avoid.append(Rect2(0,900.0-main.hud.bar_height,view.size.x,main.hud.bar_height)) # of a workshop
	if not show:
		last={"placed":[],"overflow":[]}
		redraw_if_moved()
		return
	var stations: Array=[]
	for index in main.model.s.stations.size(): stations.append(Status.station_rect(station_point(index),main.zoom))
	var wanted: Array=requests(view)
	var selected: Array=wanted.filter(func(r): return r.kind=="selected")
	var alerts: Array=wanted.filter(func(r): return r.kind=="alert")
	var capped: Array=selected+alerts.slice(0,Status.MAX_ALERT_CALLOUTS)
	last=Status.place_callouts(capped,view,avoid,stations)
	last.overflow.append_array(alerts.slice(Status.MAX_ALERT_CALLOUTS))
	for index in last.placed.size():
		var spot: Dictionary=last.placed[index]
		var label: Label=labels[index]
		label.text=spot.text
		label.position=spot.rect.position
		label.size=spot.rect.size
		label.show()
	redraw_if_moved()
	var hidden_alerts: int=last.overflow.filter(func(r): return r.kind=="alert").size()
	if hidden_alerts>0 and main.alerts_button!=null and main.alerts_button.is_visible_in_tree():
		var text: String=L.f("+%d more machine alerts · open Alerts",hidden_alerts)
		var chip: Dictionary=Status.place_callouts([{"station":-1,"kind":"overflow","text":text,"anchor":main.alerts_button.get_global_rect(),"size":callout_size(text)}],view,avoid,[])
		if not chip.placed.is_empty():
			overflow_label.text=text
			overflow_label.position=chip.placed[0].rect.position
			overflow_label.size=chip.placed[0].rect.size
			overflow_label.show()
			last.overflow_chip=chip.placed[0].rect
