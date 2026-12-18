extends Node2D
## #61: the title backdrop, a miniature workshop on a morning table, drawn from the workshop's own sprites. No live shift is running.
const Floor=preload("res://game/render/floor_art.gd")
const Machine=preload("res://game/render/machine_art.gd")
const Ink=Color("203637")
const STAGE=Vector2(1440,900)
## The model sits in the right of the stage: the menu card and the first-launch sign own the left 44%.
const ORIGIN=Vector2(1016,304)
const TILE=Vector2(45,22.5)
const N=9
const WALL=224.0
const CAP=12.0
const PLINTH=58.0

static func mount(target: TextureRect) -> void:
	var stage=SubViewport.new()
	stage.size=Vector2i(STAGE)
	stage.disable_3d=true
	stage.render_target_update_mode=SubViewport.UPDATE_ONCE
	target.add_child(stage)
	stage.add_child(new())
	target.texture=stage.get_texture()
	target.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR

## Stage pixels the whole model covers, walls and plinth included.
static func diorama_bounds() -> Rect2:
	return Rect2(ORIGIN-Vector2(N*TILE.x+CAP,WALL+CAP),Vector2(2*N*TILE.x+2*CAP,WALL+CAP+2*N*TILE.y+PLINTH))

static func point(x: float,y: float,z: float=0.0) -> Vector2:
	return ORIGIN+Vector2((x-y)*TILE.x,(x+y)*TILE.y-z)

func poly(points: Array,c: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points),c)

func shade(points: Array,colours: Array) -> void:
	draw_polygon(PackedVector2Array(points),PackedColorArray(colours))

func edge(points: Array,width: float=3.0) -> void:
	draw_polyline(PackedVector2Array(points+[points[0]]),Ink,width,true)

func sprite(tex: Texture2D,x: float,y: float,width: float,flip: bool=false) -> void:
	if tex==null: return  # a sprite missing from a build leaves a gap, not a half-drawn scene
	width*=1.2
	var h=width*tex.get_height()/tex.get_width()
	draw_set_transform(point(x,y),0,Vector2(-1 if flip else 1,1))
	draw_texture_rect(tex,Rect2(-width/2,-h,width,h),false)
	draw_set_transform(Vector2.ZERO)

func person(name: String,x: float,y: float,flip: bool=false) -> void:
	sprite(load("res://Art/Sprites/crew-%s.png" % name),x,y+0.35,112,flip)

## A rectangle on the back-right wall (side 0, along x) or the back-left wall (side 1, along y).
func on_wall(side: int,from: float,to: float,low: float,high: float) -> Array:
	var a=point(from,0) if side==0 else point(0,from)
	var b=point(to,0) if side==0 else point(0,to)
	return [a-Vector2(0,low),b-Vector2(0,low),b-Vector2(0,high),a-Vector2(0,high)]

func window(side: int,from: float,to: float) -> void:
	var pane=on_wall(side,from,to,100,190)
	shade(pane,[Color("fff0b8"),Color("fff0b8"),Color("9fd8d2"),Color("9fd8d2")])
	var mid=(from+to)*0.5
	var bar=on_wall(side,mid,mid,100,190)
	draw_line(bar[0],bar[3],Ink,3,true)
	draw_line(pane[0].lerp(pane[3],0.5),pane[1].lerp(pane[2],0.5),Ink,3,true)
	edge(pane,4)
	var sill=on_wall(side,from-0.1,to+0.1,90,100)
	poly(sill,Color("fffbf4"))
	edge(sill,2)

func _draw() -> void:
	# Morning room: deep teal behind the menu, warming towards the model.
	shade([Vector2.ZERO,Vector2(520,0),Vector2(520,STAGE.y),Vector2(0,STAGE.y)],[Color("12343a"),Color("1f5254"),Color("1a4447"),Color("0e292e")])
	shade([Vector2(520,0),Vector2(STAGE.x,0),Vector2(STAGE.x,STAGE.y),Vector2(520,STAGE.y)],[Color("1f5254"),Color("e9b77e"),Color("a9705a"),Color("1a4447")])
	var sun=Vector2(1180,210)
	for slice in 48:
		var from=Vector2.from_angle(TAU*slice/48)*640
		var to=Vector2.from_angle(TAU*(slice+1)/48)*640
		shade([sun,sun+from,sun+to],[Color(1,0.87,0.58,0.45),Color(1,0.87,0.58,0),Color(1,0.87,0.58,0)])
	# Soft shadow of the model on the table.
	for ring in 14:
		var spread=ring*5.0
		poly([point(0,0,-PLINTH)+Vector2(0,-spread),point(N,0,-PLINTH)+Vector2(spread*2,8),point(N,N,-PLINTH)+Vector2(30,20+spread),point(0,N,-PLINTH)+Vector2(-spread*2+30,14)],Color(0.04,0.1,0.11,0.028))
	# Wooden plinth.
	var left=[point(0,N),point(N,N),point(N,N,-PLINTH),point(0,N,-PLINTH)]
	var right=[point(N,N),point(N,0),point(N,0,-PLINTH),point(N,N,-PLINTH)]
	poly(left,Color("a06a47"))
	poly(right,Color("7d4f37"))
	for grain in [0.3,0.62]:
		draw_line(left[0].lerp(left[3],grain),left[1].lerp(left[2],grain),Color("8a5839"),2,true)
		draw_line(right[0].lerp(right[3],grain),right[1].lerp(right[2],grain),Color("67402d"),2,true)
	edge(left)
	edge(right)
	# Floor.
	for i in N:
		for j in N:
			poly([point(i,j),point(i+1,j),point(i+1,j+1),point(i,j+1)],Color("f5e5c6") if (i+j)%2 else Color("ead6b5"))
	edge([point(0,0),point(N,0),point(N,N),point(0,N)],2)
	# Painted walkway.
	poly([point(4.0,0),point(5.3,0),point(5.3,N),point(4.0,N)],Color("cfe4d8"))
	for x in [4.0,5.3]: draw_line(point(x,0),point(x,N),Color("e5a93b"),4,true)
	# Two cut-away walls with a model-maker's cap.
	var back_right=on_wall(0,0,N,0,WALL)
	var back_left=on_wall(1,0,N,0,WALL)
	shade(back_left,[Color("f3c58a"),Color("e9ad72"),Color("f4cf98"),Color("fbe0ab")])
	shade(back_right,[Color("d98a58"),Color("c87847"),Color("dd9966"),Color("e7a875")])
	poly(on_wall(1,0,N,0,54),Color("537a75"))
	poly(on_wall(0,0,N,0,54),Color("416561"))
	for i in [0.55,2.65,6.05]: window(0,i,i+1.75)
	for j in [3.0,5.9]: window(1,j,j+2.0)
	# Clock between the windows.
	var clock=point(5.1,0,158)
	draw_circle(clock,30,Color("fffbf4"),true,-1,true)
	draw_arc(clock,30,0,TAU,48,Ink,4,true)
	draw_line(clock,clock+Vector2(-17,6),Ink,4,true)
	draw_line(clock,clock+Vector2(0,-23),Ink,3,true)
	edge(back_left)
	edge(back_right)
	poly([point(0,0,WALL),point(N,0,WALL),point(N,0,WALL)+Vector2(CAP,-CAP*0.5),point(0,0,WALL)+Vector2(0,-CAP)],Color("fffbf4"))
	poly([point(0,0,WALL),point(0,N,WALL),point(0,N,WALL)+Vector2(-CAP,-CAP*0.5),point(0,0,WALL)+Vector2(0,-CAP)],Color("fffbf4"))
	draw_polyline(PackedVector2Array([point(0,N,WALL),point(0,N,WALL)+Vector2(-CAP,-CAP*0.5),point(0,0,WALL)+Vector2(0,-CAP),point(N,0,WALL)+Vector2(CAP,-CAP*0.5),point(N,0,WALL)]),Ink,3,true)
	# Morning sun through the left windows.
	for j in [3.0,5.9]:
		shade([point(0,j),point(0,j+2.0),point(5.6,j+2.9),point(5.6,j+0.9)],[Color(1,0.93,0.55,0.42),Color(1,0.93,0.55,0.42),Color(1,0.93,0.55,0.04),Color(1,0.93,0.55,0.04)])
	# Contents, back to front.
	sprite(Floor.texture("s04",true),0.75,1.35,108,true)
	sprite(Floor.texture("s02",true),2.3,0.75,150)
	sprite(Floor.texture("s08",true),0.6,2.55,62)
	sprite(Floor.texture("p00",true),6.5,0.95,134)
	sprite(Floor.texture("s03",true),8.25,1.35,118)
	sprite(Machine.texture(Machine.machine_id({"kind":0}),true),1.9,3.55,176,true)
	person("0-work",3.25,3.55)
	sprite(Machine.texture(Machine.machine_id({"kind":1}),true),7.15,4.1,168)
	person("2",6.1,4.3,true)
	sprite(load("res://Art/Sprites/pallet.png"),1.35,6.75,80)
	sprite(Floor.texture("stack3",true),2.6,6.55,72)
	person("1-carry",4.65,6.2)
	sprite(Machine.texture(Machine.machine_id({"kind":2}),true),7.45,7.05,166)
	person("3-work",6.2,7.45,true)
	sprite(Floor.texture("stack2",true),1.2,8.2,66)
	sprite(load("res://Art/Sprites/pallet.png"),2.6,8.3,80)
	sprite(Floor.texture("s08",true),8.55,8.3,66)
