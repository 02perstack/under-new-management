extends RefCounted
## Build 13C process and handoff motion (PX-025, PX-026, HC-29). Pure geometry first so it can be tested;
## the draw helper is called from floor_painter.gd. Motion runs only while a station is Working. When motion
## is off (paused, reduced motion) the pose follows the job's progress alone, so a still frame still reads
## as "before" or "after".

## One motion per production stage, in the order of Simulation.TYPES.
const MOTIONS=["saw","press","scan","form","spindle","weld","spray","solder"]
## How far the animated part of each cycle swings, in sprite pixels at zoom 1 (before the progress term).
const SWING=6.0


static func motion_name(kind: int) -> String:
	return MOTIONS[kind] if kind>=0 and kind<MOTIONS.size() else ""


## True only while the station is actually Working.
static func moving(activity: String) -> bool:
	return activity=="Working"


## Phase of the current cycle in 0..1. `animate` is false when the game is paused or motion is reduced:
## the phase then comes from progress alone (no clock), so before and after states stay readable.
static func phase(progress: float, time_s: float, animate: bool) -> float:
	var p: float=clampf(progress,0.0,1.0)
	if animate: p+=fmod(maxf(time_s,0.0),1.0)*0.12
	return p


## Description of what the moving part draws, in offsets from the machine's work point (sprite pixels,
## unscaled). Empty when the station is not Working.
static func pose(kind: int, activity: String, progress: float, time_s: float, animate: bool) -> Dictionary:
	if not moving(activity) or motion_name(kind).is_empty(): return {}
	var ph: float=phase(progress,time_s,animate)
	# Running: the part cycles with the clock. Still (paused or reduced motion): it sits where the job is, sweeping
	# once from one end to the other as progress goes 0 to 1, so an early and a late frame never look alike.
	var travel: float=sin(TAU*ph) if animate else clampf(progress,0.0,1.0)*2.0-1.0
	var out: Dictionary={"motion":motion_name(kind),"phase":ph,"a":Vector2.ZERO,"b":Vector2.ZERO,"width":2.0,"colour":"edf0d6","sparks":0}
	match kind:
		0: # saw: blade slides along the cut
			var edge: Vector2=Vector2(SWING*travel,0)
			out.a=edge+Vector2(-6,3); out.b=edge+Vector2(6,-3)
		1: # press: ram strokes straight down and up
			var head: Vector2=Vector2(0,4*travel)
			out.a=head-Vector2(0,5); out.b=head+Vector2(0,4); out.width=3.0
		2: # scan: probe sweeps across the part
			var scan: Vector2=Vector2(7*travel,1)
			out.a=scan+Vector2(-4,-2); out.b=scan+Vector2(4,2); out.colour="69d4bd"
		3: # form: bending leaf lifts and drops
			var lift: float=absf(travel)*6.0
			out.a=Vector2(-7,2); out.b=Vector2(7,2-lift); out.width=2.5; out.colour="f7c979"
		4: # spindle: tool turns, drawn as a spinning bar through the work point
			var angle: float=TAU*ph*3.0 if animate else PI*clampf(progress,0.0,1.0)
			out.a=Vector2(cos(angle),sin(angle)*0.5)*6.0; out.b=-out.a; out.colour="cfd8dc"
		5: # weld: steady arc with flicker and sparks
			out.a=Vector2(-4,0); out.b=Vector2(4+2*travel,-1); out.width=2.0; out.colour="ffe9a8"; out.sparks=3
		6: # spray: nozzle sweeps and a fan of mist follows it
			var nozzle: Vector2=Vector2(8*travel,-2)
			out.a=nozzle; out.b=nozzle+Vector2(0,7); out.width=3.0; out.colour="8fd6cc"; out.sparks=2
		7: # solder: iron dips to the board and back
			var dip: Vector2=Vector2(0,3*absf(travel))
			out.a=dip+Vector2(-5,-6); out.b=dip+Vector2(0,1); out.colour="e8c35a"
	return out


## Draws a station's moving part on top of its sprite. `point` is the machine's screen anchor.
static func draw(canvas: CanvasItem, point: Vector2, zoom: float, kind: int, activity: String, progress: float, time_s: float, animate: bool, spark_tick: int=0) -> void:
	var shape: Dictionary=pose(kind,activity,progress,time_s,animate)
	if shape.is_empty(): return
	var centre: Vector2=point+Vector2(-1,-32)*zoom
	var colour: Color=Color(str(shape.colour))
	canvas.draw_line(centre+shape.a*zoom,centre+shape.b*zoom,colour,float(shape.width)*zoom,true)
	for i in int(shape.sparks):
		var jitter: float=float((spark_tick+i*5)%7)-3.0
		canvas.draw_circle(centre+shape.b*zoom+Vector2(jitter*1.4,float(i)*2.0-1.0)*zoom,1.2*zoom,colour)
