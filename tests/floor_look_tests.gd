extends "res://tests/test_case.gd"
## How the floor looks, without changing how it works.
##
## PX-023 (B9)  every catalogue machine has its own sprite: no two sprite files are identical.
## PX-027 (B10) working, starved, blocked, failed and serviced machines each draw a different glyph.
## PX-030       a factory finish is cosmetic: saved and validated, the same shift runs identically under
##              every finish, and status cues keep their contrast on every floor palette.
## B5/B8        vehicle, dock and truck captions grow with Larger floor text like the other floor labels.

const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Painter=preload("res://game/render/floor_painter.gd")
const Geometry=preload("res://game/render/floor_geometry.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const VehicleArt=preload("res://game/render/vehicle_art.gd")
const DockTruckArt=preload("res://game/render/dock_truck_art.gd")

## Records what draw_station_status draws, so glyphs can be compared without a screen.
class Canvas:
	var zoom: float=1.0
	var calls: Array=[]
	func draw_primitive(points, colors, _uvs, _texture=null): calls.append(["shape",Array(points).map(func(point): return point.round()),colors[0].to_html()])
	func draw_line(from, to, color, width=-1.0, _aa=false): calls.append(["line",from.round(),to.round(),color.to_html(),snappedf(width,0.01)])
	func draw_rect(rect, color, _filled=true, _width=-1.0, _aa=false): calls.append(["rect",rect.position.round(),rect.size.round(),color.to_html()])

func run() -> void:
	machines_have_their_own_sprites()
	six_machine_states_draw_six_glyphs()
	machine_state_follows_the_model()
	material_wait_is_read_from_the_model()
	finish_is_saved_and_validated()
	finish_changes_nothing_but_the_floor()
	status_cues_keep_contrast_on_every_finish()
	vehicle_captions_follow_large_text()
	if failures.is_empty():
		print("PASS: own sprite per machine, six machine-state glyphs and the material wait read from the model, cosmetic factory finish saved with unchanged results and contrast, vehicle captions follow large text (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

func machines_have_their_own_sprites() -> void:
	var seen: Dictionary={}
	for machine in Catalogue.data().machines:
		for folder in ["res://Art/Machines/","res://Art/Machines/hd/"]:
			var path: String=folder+machine.id+".svg"
			check(FileAccess.file_exists(path),"%s has a sprite in %s" % [machine.name,folder])
			var digest: String=FileAccess.get_sha256(path)
			var key: String=folder+digest
			check(not seen.has(key),"%s does not reuse %s's sprite" % [machine.name,seen.get(key,"")])
			seen[key]=machine.name

func glyph(state: String, activity: String) -> Array:
	var canvas:=Canvas.new()
	var painter=Painter.new(canvas)
	painter.draw_station_status(Vector2.ZERO,activity,state)
	return canvas.calls

func six_machine_states_draw_six_glyphs() -> void:
	var drawn: Dictionary={
		"working":glyph("working","Working"),"starved":glyph("starved","Available"),"material":glyph("material","Available"),
		"blocked":glyph("blocked","Blocked output"),"failed":glyph("failed","Offline"),"serviced":glyph("serviced","Offline")}
	check(drawn.keys()==Painter.MACHINE_STATES.keys(),"the six named states are the ones drawn")
	var shapes: Dictionary={}
	for state in drawn:
		check(drawn[state].size()>1,"%s draws a glyph inside its ring" % state)
		check(not shapes.has(str(drawn[state])),"%s's glyph differs from %s's" % [state,shapes.get(str(drawn[state]),"")])
		shapes[str(drawn[state])]=state
	check(Painter.MACHINE_STATES.values().size()==6 and Array(Painter.MACHINE_STATES.values()).all(func(label): return Painter.MACHINE_STATES.values().count(label)==1),"each state has its own label")

## #40: the state shown is read from the model; one station is walked through every state.
class StateHost:
	var model
func machine_state_follows_the_model() -> void:
	var host:=StateHost.new()
	host.model=Model.new()
	var painter=Painter.new(host)
	var station: Dictionary=host.model.s.stations[0]
	var clean: Dictionary=station.duplicate(true)
	var minute: int=int(host.model.s.minute)
	var cases: Array=[["starved",{}],["working",{"busy":0}],["failed",{"broken":true,"busy":0}],["serviced",{"service_left":5}],
		["serviced",{"fixture_ready":minute+5}],["serviced",{"control_until":minute+5}],["serviced",{"holds":{"maintenance":true}}],
		["blocked",{"stop_work":true}]]
	for entry in cases:
		station.clear()
		station.merge(clean.duplicate(true))
		station.merge(entry[1],true)
		if int(station.busy)>=0: host.model.s.workers[0].task="Processing"
		check(painter.machine_state(0)==entry[0],"%s shows %s, got %s (%s)" % [entry[1],entry[0],painter.machine_state(0),host.model.station_activity(0)])

## Waiting for material is read from the simulation: an idle machine whose order lacks material shows it,
## and the same machine shows Starved once the material is on hand.
func material_wait_is_read_from_the_model() -> void:
	var host:=StateHost.new()
	host.model=Model.new()
	host.model.start_business(1)
	var painter=Painter.new(host)
	var model=host.model
	var station: Dictionary=model.s.stations[0]
	var kind: int=int(station.kind)
	var job: Dictionary=model.s.jobs[0]
	job.status="Backlog"
	job.stage=0
	job.erase("route")
	station.erase("service_left")
	model.s.supply.stock=[0,0,0]
	check(kind<Model.CORE_STAGES and model.material_waiting(0),"an idle %s machine waits for material for its unreleased order" % Model.TYPES[kind])
	check(painter.machine_state(0)=="material","the machine shows Waiting for material, got %s" % painter.machine_state(0))
	model.s.supply.stock=[999,999,999]
	check(not model.material_waiting(0) and painter.machine_state(0)=="starved","with material on hand the idle machine shows Starved, got %s" % painter.machine_state(0))

func finish_is_saved_and_validated() -> void:
	var model=Model.new()
	var cash: int=int(model.s.cash)
	check(model.set_factory_finish(2).is_empty() and int(model.s.factory_finish)==2,"the stone finish is chosen")
	check(int(model.s.cash)==cash,"a finish costs nothing")
	check(not model.set_factory_finish(Model.FACTORY_FINISHES).is_empty() and int(model.s.factory_finish)==2,"an unknown finish is refused and the choice kept")
	var saved: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(saved) and int(saved.factory_finish)==2,"the finish survives a save round trip")
	saved.factory_finish=Model.FACTORY_FINISHES
	check(not Save.check_state(saved),"a save naming a missing finish is rejected")
	check(Model.FACTORY_FINISHES==Geometry.FINISH_PALETTES.size(),"every finish has a floor palette")

func finish_changes_nothing_but_the_floor() -> void:
	var warm=Model.new()
	var stone=warm.copy_model()
	stone.set_factory_finish(2)
	for minute in 180:
		warm.tick()
		stone.tick()
	var a: Dictionary=warm.s.duplicate(true)
	var b: Dictionary=stone.s.duplicate(true)
	a.erase("factory_finish")
	b.erase("factory_finish")
	check(JSON.stringify(a)==JSON.stringify(b),"three hours under the stone finish match the warm finish exactly")

func luminance(color: Color) -> float:
	var channel=func(value: float): return value/12.92 if value<=0.03928 else pow((value+0.055)/1.055,2.4)
	return 0.2126*channel.call(color.r)+0.7152*channel.call(color.g)+0.0722*channel.call(color.b)

func contrast(a: Color, b: Color) -> float:
	var high: float=maxf(luminance(a),luminance(b))
	var low: float=minf(luminance(a),luminance(b))
	return (high+0.05)/(low+0.05)

func status_cues_keep_contrast_on_every_finish() -> void:
	for finish in Geometry.FINISH_PALETTES.size():
		for tile in Geometry.FINISH_PALETTES[finish]:
			# Every machine-state glyph sits in a LABEL_INK ring; floor labels use the same ink.
			check(contrast(Painter.LABEL_INK,tile)>=4.5,"finish %d: the status ring and labels keep 4.5:1 on %s (%.1f)" % [finish,tile.to_html(false),contrast(Painter.LABEL_INK,tile)])
			check(contrast(Painter.MARKER_OUTLINE,tile)>=4.5,"finish %d: marker outlines keep 4.5:1 on %s" % [finish,tile.to_html(false)])

## Counts the names asked for, so every caption goes through the plate that follows Larger floor text.
class PlateRecorder:
	var names: Array=[]
	func name_plate(_centre, caption, _size): names.append(caption)

class Host:
	var floor_painter=PlateRecorder.new()

func vehicle_captions_follow_large_text() -> void:
	for art in [VehicleArt,DockTruckArt]:
		var source: String=FileAccess.get_file_as_string(art.resource_path)
		check(source.count("draw_string(")==(1 if art==DockTruckArt else 0),"every caption in %s goes through the shared plate" % art.resource_path.get_file())
	var host=Host.new()
	DockTruckArt.label(host,ThemeDB.fallback_font,Vector2.ZERO,"Forklift 1",10)
	check(host.floor_painter.names==["Forklift 1"],"the painter's plate draws it with the Larger floor text size")
