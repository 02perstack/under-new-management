extends RefCounted
## #1945: now and then somebody in a room says what they like or miss there (room_remarks.gd). One sentence at most in GAP
## minutes, and each only once a day for a room. A press on it, or Room works, says where it comes from. Nothing is saved.

const L=preload("res://game/ui/localization.gd")
const Remarks=preload("res://game/sim/room_remarks.gd")
const Rooms=preload("res://game/sim/room_abilities.gd")
const Batched=preload("res://game/render/batched.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const GAP=60
const SHOW_MS=9000

var main
var model_id: int=0
var day: int=-1
var last_minute: int=0
## What was said today: [room, remark].
var told: Array=[]
## The sentence on the floor: {"worker","room","remark","at"}; {} when nobody speaks.
var speaking: Dictionary={}
var plate: Rect2=Rect2()


func _init(host) -> void:
	main=host


static func sentence(remark: Dictionary) -> String: return "“%s”" % L.t(Remarks.SAID[remark.id][0])


static func why(remark: Dictionary) -> String:
	var row: Array=Remarks.SAID[remark.id]
	return (L.f(row[1],remark.values)+" "+(L.t(row[2]) if not row[2].is_empty() else "")).strip_edges()


func watch() -> void:
	var minute: int=int(main.model.s.minute)
	if model_id!=main.model.get_instance_id() or minute<last_minute:
		model_id=main.model.get_instance_id()
		last_minute=minute
		told.clear()
		speaking={}
	if not speaking.is_empty() and Time.get_ticks_msec()-int(speaking.at)>SHOW_MS:
		speaking={}
		main.queue_redraw()
	if main.running and minute-last_minute>=GAP and not main.floor_3d.reading(): speak()


func speak() -> void:
	var model=main.model
	last_minute=int(model.s.minute)
	var today: int=int(model.calendar_snapshot().day)
	if today!=day: told.clear()
	day=today
	var crew: int=model.s.workers.size()
	for step in crew: # another person begins each time
		var index: int=(step+last_minute/GAP)%crew
		var worker: Dictionary=model.s.workers[index]
		if worker.has("departed") or not model.within_worker_calendar(worker): continue
		var room: Dictionary=Rooms.room_at(model.s,worker.cell)
		for remark in Remarks.remarks(model,room):
			if [str(room.name),remark.id] in told: continue
			told.append([str(room.name),remark.id])
			speaking={"worker":index,"room":str(room.name),"remark":remark,"at":Time.get_ticks_msec()}
			main.queue_redraw()
			return


func explain() -> String:
	return L.f("%s in %s: %s",[main.model.s.workers[speaking.worker].name,L.site_name(speaking.room),sentence(speaking.remark)])+" "+why(speaking.remark)


func click(point: Vector2) -> bool:
	if speaking.is_empty() or not plate.has_point(point): return false
	var said: String=explain()
	main.select_worker(int(speaking.worker))
	main.set_status(said)
	return true


## After the names of the floor, so the sentence finds a place beside them.
func draw() -> void:
	plate=Rect2()
	if speaking.is_empty() or main.build_mode or int(speaking.worker)>=main.model.s.workers.size(): return
	var painter=main.floor_painter
	var size: int=14+painter.floor_text_extra()
	var text: String=sentence(speaking.remark)
	var feet: Vector2=main.floor_camera.worker_screen_position(main.model.s.workers[speaking.worker])
	var extent:=Vector2(main.font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x+16.0,size+12.0)
	var at:=Vector2(clampf(feet.x-extent.x*0.5,4.0,maxf(4.0,main.size.x-extent.x-4.0)),feet.y-62.0*main.zoom-extent.y)
	plate=painter.reserve_caption(Rect2(at,extent))
	Batched.line(main,Vector2(clampf(feet.x,plate.position.x+8,plate.end.x-8),plate.end.y if plate.end.y<feet.y else plate.position.y),feet+Vector2(0,-40)*main.zoom,UiTheme.INK,2.0,true)
	main.draw_rect(plate,UiTheme.CREAM)
	Batched.rect(main,plate,UiTheme.INK,false,1.5)
	main.draw_string(main.font,plate.position+Vector2(8,size+3),text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,UiTheme.INK)
