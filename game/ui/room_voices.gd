extends RefCounted
## #1945: now and then somebody in a room says what they like or miss there (room_remarks.gd). One sentence at most in GAP
## minutes, and each only once a day for a room. A press on it, or Room works, says where it comes from. Nothing is saved.

const L=preload("res://game/ui/localization.gd")
const Remarks=preload("res://game/sim/room_remarks.gd")
const Rooms=preload("res://game/sim/room_abilities.gd")
const Batched=preload("res://game/render/batched.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const SiteMarket=preload("res://game/sim/site_market.gd")
const GAP=60
const SHOW_MS=9000
const READ_MS=3000 # a sentence that ends sooner was not heard, and can be said again

var main
## The game and the site that the rest is about.
var place: Array=[]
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
	if place!=here() or minute<last_minute:
		place=here()
		last_minute=minute
		told.clear()
		speaking={}
	if not heard().is_empty() and Time.get_ticks_msec()-int(speaking.at)>SHOW_MS:
		speaking={}
		main.queue_redraw()
	# The clock can be fast: a sentence stays as long as it takes to read, and nobody talks while the time runs on.
	if main.running and main.advance_until<0 and speaking.is_empty() and minute-last_minute>=GAP and not main.floor_3d.reading(): speak()


func here() -> Array: return [main.model.get_instance_id(),SiteMarket.current(main.model.s)]


## The sentence of now, or {}. It ends when its speaker leaves the room, the room closes, the site changes or the time runs on.
func heard() -> Dictionary:
	if speaking.is_empty(): return speaking
	var model=main.model
	var stays: bool=place==here() and main.advance_until<0 and int(speaking.worker)<model.s.workers.size()
	if stays:
		var worker: Dictionary=model.s.workers[speaking.worker]
		var room: Dictionary=Rooms.room_at(model.s,worker.cell)
		stays=not worker.has("departed") and str(room.get("name",""))==speaking.room and not room.get("closed",false)
	if not stays:
		if Time.get_ticks_msec()-int(speaking.at)<READ_MS: told.erase([speaking.room,speaking.remark.id])
		speaking={}
		main.queue_redraw()
	return speaking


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
			if [str(room.name),remark.id] in told or not spot(index,remark).has_area(): continue
			told.append([str(room.name),remark.id])
			speaking={"worker":index,"room":str(room.name),"remark":remark,"at":Time.get_ticks_msec()}
			main.queue_redraw()
			return


func explain() -> String:
	if heard().is_empty(): return ""
	return L.f("%s in %s: %s",[main.model.s.workers[speaking.worker].name,L.site_name(speaking.room),sentence(speaking.remark)])+" "+why(speaking.remark)


func click(point: Vector2) -> bool:
	if heard().is_empty() or not plate.has_point(point): return false
	var said: String=explain()
	main.select_worker(int(speaking.worker))
	main.set_status(said)
	return true


func text_size() -> int: return 14+main.floor_painter.floor_text_extra()


func feet_of(worker: int) -> Vector2: return main.floor_camera.worker_screen_position(main.model.s.workers[worker])


## Where the sentence can be read beside its speaker: on the screen and clear of cards, buttons, callouts and names. Empty
## when there is no such place, and then somebody else speaks.
func spot(worker: int, remark: Dictionary) -> Rect2:
	var painter=main.floor_painter
	var feet: Vector2=feet_of(worker)
	var extent:=Vector2(main.font.get_string_size(sentence(remark),HORIZONTAL_ALIGNMENT_LEFT,-1,text_size()).x+16.0,text_size()+12.0)
	var at:=Vector2(clampf(feet.x-extent.x*0.5,4.0,maxf(4.0,main.size.x-extent.x-4.0)),feet.y-62.0*main.zoom-extent.y)
	var taken: Array[Rect2]=painter.caption_rects+painter.dock_labels+painter.icon_rects
	for cover in painter.label_obstacles()+painter.name_rects: taken.append(cover)
	for edge in [Rect2(-1e4,-1e4,1e4,2e4),Rect2(main.size.x,-1e4,1e4,2e4),Rect2(-1e4,-1e4,2e4,1e4),Rect2(-1e4,main.size.y,2e4,1e4)]: taken.append(edge)
	return painter.free_spot(Rect2(at,extent),taken)


## After the names of the floor, so the sentence finds a place beside them.
func draw() -> void:
	plate=Rect2()
	if heard().is_empty() or main.build_mode: return
	plate=spot(speaking.worker,speaking.remark)
	if not plate.has_area(): return
	main.floor_painter.caption_rects.append(plate)
	var size: int=text_size()
	var text: String=sentence(speaking.remark)
	var feet: Vector2=feet_of(speaking.worker)
	Batched.line(main,Vector2(clampf(feet.x,plate.position.x+8,plate.end.x-8),plate.end.y if plate.end.y<feet.y else plate.position.y),feet+Vector2(0,-40)*main.zoom,UiTheme.INK,2.0,true)
	main.draw_rect(plate,UiTheme.CREAM)
	Batched.rect(main,plate,UiTheme.INK,false,1.5)
	main.draw_string(main.font,plate.position+Vector2(8,size+3),text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,UiTheme.INK)
