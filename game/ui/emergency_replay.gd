extends "res://game/ui/page_chart.gd"
## #1721: the minute of a drill seen from above, on the player's own floor: who stands still, who walks and who is out at one
## second. Every part has its own shape or word, and the same minute is written out per person in the page's text.

const Minute=preload("res://game/sim/first_minute.gd")

var model
var run: Dictionary
var lives: Array
var smoke: Array # the tiles of the floor with smoke
var second: int=0
var moving: Tween

func _init(host_model, drill: Dictionary) -> void:
	model=host_model
	run=drill
	lives=Minute.play(run)
	smoke=Minute.smoke_tiles(run.smoke).keys().filter(model.floor_has)
	super("plan","",{})
	legend=[[0,0,L.t("Walks to the door")],[1,1,L.t("Has not set off")],[2,2,L.t("Contractor")],[3,6,L.t("You")]]
	show_second(0)

func outside() -> int:
	return range(lives.size()).filter(func(index): return Minute.where(run.people[index],lives[index],second)==null).size()

func show_second(to: int) -> void:
	second=clampi(to,0,Minute.SECONDS)
	title=L.f("Second %d of %d · %d of %d are out",[second,Minute.SECONDS,outside(),lives.size()])
	UiTheme.set_accessible(self,L.f("The floor from above. %s. The same minute is written in the text of this page.",title))
	queue_redraw()

## Six seconds of film for the whole minute; with reduced motion it stops at every tenth second instead of gliding.
func play(still: bool) -> void:
	if moving!=null: moving.kill()
	moving=create_tween()
	show_second(0)
	if still: for step in range(10,Minute.SECONDS+1,10): moving.tween_callback(show_second.bind(step)).set_delay(1.0)
	else: moving.tween_method(func(value: float): show_second(int(value)),0.0,float(Minute.SECONDS),6.0)

func step(by: int) -> void:
	if moving!=null: moving.kill()
	show_second(second+by)

func tile_size() -> float:
	return minf((size.x-24.0)/model.site_width(),line_height()*13.0/model.site_height())

func fit() -> void:
	if model==null: return
	var tall: float=ceilf(top()+tile_size()*model.site_height()+12.0)
	if not is_equal_approx(custom_minimum_size.y,tall): custom_minimum_size.y=tall
	queue_redraw()

func _draw() -> void:
	draw_style_box(UiTheme.panel_style(Color.WHITE,9,GRID,1,0),Rect2(Vector2.ZERO,size))
	write(title,Vector2(12.0,line_height()),size.x-24.0,HORIZONTAL_ALIGNMENT_LEFT,UiTheme.INK,UiTheme.heading_font())
	var places: Array=legend_places()
	for i in legend.size():
		var at: Vector2=places[i]+Vector2(0.0,line_height()*2.0)
		mark(legend[i][1],at+Vector2(words*0.6,-words*0.35),INKS[legend[i][0]])
		write(legend[i][2],at+Vector2(words*1.4,0.0))
	var side: float=tile_size()
	var origin:=Vector2((size.x-side*model.site_width())/2.0,top())
	var box=func(cell: Vector2i, tiles: Vector2i=Vector2i.ONE) -> Rect2: return Rect2(origin+Vector2(cell)*side,Vector2(tiles)*side)
	for y in model.site_height():
		for x in model.site_width():
			if model.floor_has(Vector2i(x,y)): draw_rect(box.call(Vector2i(x,y)).grow(-0.5),Color("eef1f0"))
	for station in model.s.stations:
		for cell in model.station_cells(station): draw_rect(box.call(cell),Color("b9c0bd"))
	for door in [model.receiving_cell(),model.dispatch_cell()]:
		draw_rect(box.call(door),UiTheme.INK,false,2.0)
		write(L.t("Locked") if door==model.dispatch_cell() and Minute.detail(run)=="door" else L.t("Door"),box.call(door).position+Vector2(0.0,-2.0))
	for cell in smoke: # a thick line round all of it
		var at: Rect2=box.call(cell)
		for side_of in 4:
			if cell+Minute.STEPS[side_of] in smoke: continue
			var corners: Array=[at.position,Vector2(at.end.x,at.position.y),at.end,Vector2(at.position.x,at.end.y)]
			draw_line(corners[(side_of+1)%4],corners[(side_of+2)%4],UiTheme.INK,3.0)
	if not smoke.is_empty(): write(L.t("Smoke"),box.call(smoke[0]).position+Vector2(0.0,-4.0))
	mark(6,box.call(Vector2i(int(run.you[0]),int(run.you[1]))).get_center(),INKS[3])
	for index in lives.size():
		var at=Minute.where(run.people[index],lives[index],second)
		if at==null: continue
		var spot: Vector2=box.call(Vector2i(int(at[0]),int(at[1]))).get_center()
		var walks: bool=lives[index].start>=0 and lives[index].start<second
		if run.people[index].kind=="contractor": mark(2,spot,INKS[2])
		else: mark(0 if walks else 1,spot,INKS[0 if walks else 1])
		write(str(run.people[index].name).left(1),spot+Vector2(words*0.6,words*0.35))
