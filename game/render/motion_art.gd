extends RefCounted
## Process and handoff motion (PX-025, PX-026, HC-29). Pure geometry first so it can be tested;
## the draw helper is called from floor_painter.gd. Motion runs only while a station is Working. When motion
## is off (paused, reduced motion) the pose follows the job's progress alone, so a still frame still reads
## as "before" or "after".
const Batched=preload("res://game/render/batched.gd")

## One motion per production stage, in the order of Simulation.TYPES.
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
static var MOTIONS: Array=Catalogue.stage_column("motion")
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
	if animate: p=fposmod(p+maxf(time_s,0.0)*0.65,1.0)
	return p


## A single eased approach, contact dwell and return per cycle. Stills follow
## completion directly so opposite ends of a job never share a mirrored pose.
static func stroke(ph: float, contact: float, release: float, animate: bool) -> float:
	if not animate: return ph
	if ph < contact: return smoothstep(0.0,contact,ph)
	return 1.0-smoothstep(release,1.0,ph)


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
			var head: Vector2=Vector2(0,8*stroke(ph,0.42,0.58,animate)-4)
			out.a=head-Vector2(0,5); out.b=head+Vector2(0,4); out.width=3.0
		2: # scan: probe sweeps across the part
			var scan: Vector2=Vector2(7*travel,1)
			out.a=scan+Vector2(-4,-2); out.b=scan+Vector2(4,2); out.colour="69d4bd"
		3: # form: bending leaf lifts and drops
			var lift: float=stroke(ph,0.58,0.72,animate)*6.0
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
			var depth:=stroke(ph,0.32,0.68,animate)
			out.contact=depth>=0.99
			var dip: Vector2=Vector2(0,4*depth)
			out.a=dip+Vector2(-5,-6); out.b=dip+Vector2(0,1); out.colour="e8c35a"
	return out


## Draws a station's moving part on top of its sprite. `point` is the machine's screen anchor.
static func draw(canvas: CanvasItem, point: Vector2, zoom: float, kind: int, activity: String, progress: float, time_s: float, animate: bool, spark_tick: int=0) -> void:
	var shape: Dictionary=pose(kind,activity,progress,time_s,animate)
	if shape.is_empty(): return
	var centre: Vector2=point+Vector2(-1,-32)*zoom
	var colour: Color=Color(str(shape.colour))
	var tip: Vector2=centre+shape.b*zoom
	var heel: Vector2=centre+shape.a*zoom
	var steel=Color("34484e")
	# The stock beneath the moving tool advances with completed work, even when paused.
	var feed=centre+Vector2(8.0*clampf(progress,0,1)-4.0,7.0)*zoom
	var span=Vector2(10,-2)*zoom
	Batched.line(canvas,feed-span,feed+span,steel,5.0*zoom,true)
	Batched.line(canvas,feed-span,feed+span,Color("538b69" if kind==7 else "c1d1ce"),3.0*zoom,true)
	if kind in [0,3,4]:
		Batched.line(canvas,feed-Vector2(1,2)*zoom,feed+Vector2(1,2)*zoom,Color("e48b39"),2*zoom,true)
	match kind:
		0:
			var hub: Vector2=(heel+tip)*0.5
			Batched.circle(canvas,hub,5.6*zoom,steel)
			Batched.circle(canvas,hub,4.5*zoom,Color("c0d0cf"))
			var angle: float=TAU*shape.phase
			var spoke=Vector2(cos(angle),sin(angle))*4*zoom
			Batched.line(canvas,hub-spoke,hub+spoke,Color("697f80"),1.5*zoom,true)
		1:
			for x in [-6,6]:
				var rail=centre+Vector2(x,0)*zoom
				Batched.line(canvas,rail-Vector2.DOWN*10*zoom,rail+Vector2.DOWN*8*zoom,steel,2*zoom,true)
			Batched.line(canvas,tip-Vector2.RIGHT*6*zoom,tip+Vector2.RIGHT*6*zoom,Color("ebb357"),4*zoom,true)
		2,6:
			var apex=centre-Vector2(0,10)*zoom if kind==2 else heel
			var spread=Vector2(5,0)*zoom
			Batched.polygon(canvas,PackedVector2Array([apex,tip+spread,tip-spread]),Color(0.39,0.96,0.83,0.44))
			Batched.circle(canvas,apex,2.8*zoom,steel)
		3,4:
			Batched.circle(canvas,heel if kind==3 else centre,4.0*zoom,steel)
			Batched.circle(canvas,heel if kind==3 else centre,2.5*zoom,Color("ffc561"))
		5,7:
			if kind==5 or shape.contact:
				Batched.circle(canvas,tip,5*zoom,Color(1.0,0.73,0.22,0.28))
				Batched.circle(canvas,tip,2.4*zoom,Color("fff4bc"))
	Batched.line(canvas,centre+shape.a*zoom,centre+shape.b*zoom,Color("263c40"),(float(shape.width)+2.0)*zoom,true)
	Batched.line(canvas,centre+shape.a*zoom,centre+shape.b*zoom,colour,float(shape.width)*zoom,true)
	if not animate: return
	for i in int(shape.sparks):
		var jitter: float=float((spark_tick+i*5)%7)-3.0
		Batched.circle(canvas,centre+shape.b*zoom+Vector2(jitter*1.4,float(i)*2.0-1.0)*zoom,1.2*zoom,colour)


## PX-025: non-worker handoffs. A crate that changes cell in a frame while nobody carries it (a machine
## output dropping to its cart or handoff point, an automated link delivering) glides from its old cell to
## the new one instead of jumping. main.gd records the moves after each frame's ticks; the painter eases.
const HANDOFF_SECONDS=0.45

## {job id: [cell, carried]} before the frame's ticks; carried is true when a person holds the order.
static func job_cells(model) -> Dictionary:
	var carried: Dictionary={}
	for worker in model.s.workers:
		if int(worker.job)>=0: carried[int(worker.job)]=true
	var out: Dictionary={}
	for job in model.floor_jobs(): out[int(job.id)]=[Vector2(model.cell_vec(job.cell)),carried.has(int(job.id))]
	return out

## Adds a handoff for every order that moved cell with nobody carrying it before or after, and drops
## finished ones. `into` maps job id to {"from": cell, "at": seconds}.
static func record_handoffs(before: Dictionary, model, now_s: float, into: Dictionary) -> void:
	for id in into.keys():
		if now_s-float(into[id].at)>=HANDOFF_SECONDS: into.erase(id)
	var carried: Dictionary={}
	for worker in model.s.workers:
		if int(worker.job)>=0: carried[int(worker.job)]=true
	for job in model.floor_jobs():
		var id: int=int(job.id)
		if not before.has(id) or before[id][1] or carried.has(id): continue
		var cell: Vector2=Vector2(model.cell_vec(job.cell))
		if cell!=before[id][0]: into[id]={"from":before[id][0],"at":now_s}

## Where a crate is drawn: eased from its old point to its new one. Still frames (paused or reduced
## motion) show the new point at once.
static func handoff_point(from: Vector2, to: Vector2, elapsed_s: float, animate: bool) -> Vector2:
	if not animate or elapsed_s>=HANDOFF_SECONDS or elapsed_s<0.0: return to
	var t: float=elapsed_s/HANDOFF_SECONDS
	return from.lerp(to,t*t*(3.0-2.0*t))
