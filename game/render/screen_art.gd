extends RefCounted
## Build 13C screen illustrations (PX-029): one illustration each for the title, campaign, Sandbox and Review
## screens, drawn from the same UiTheme tokens and the same frame so they read as one UI system while each one
## signals its purpose through composition (title: a factory and a conveyor loop, campaign: a map of plots and
## a route, Sandbox: a blueprint grid with a ghost footprint, Review: a chart and a tick). Layers are plain
## data in unit coordinates (0..1 of the target rectangle) so tests can compare them. The screens themselves
## are wired by main.gd/shell.gd (hook request in the build 13C hand-over note).

const UiTheme=preload("res://game/ui/ui_theme.gd")
const KINDS=["title","campaign","sandbox","review"]
## Tokens an illustration may use: UiTheme constants only, never ad-hoc colours.
const TOKENS=["INK","TEAL","TEAL_DARK","TEAL_TINT","TANGERINE","PEACH","BUTTER","LEAF","SAND","PAPER","CREAM","STONE","CORAL","GROUND"]


static func rect(x: float, y: float, w: float, h: float, c: String) -> Dictionary:
	return {"t":"rect","r":Rect2(x,y,w,h),"c":c}

static func poly(points: Array, c: String) -> Dictionary:
	return {"t":"poly","p":PackedVector2Array(points),"c":c}

static func line(a: Vector2, b: Vector2, c: String, w: float=2.0) -> Dictionary:
	return {"t":"line","a":a,"b":b,"c":c,"w":w}

static func circle(c0: Vector2, r: float, c: String) -> Dictionary:
	return {"t":"circle","o":c0,"r":r,"c":c}

static func ring(c0: Vector2, r: float, c: String, w: float) -> Dictionary:
	return {"t":"ring","o":c0,"r":r,"c":c,"w":w}


static func layers(kind: String) -> Array:
	var out: Array=[]
	match kind:
		"title":
			out.append(rect(0,0,1,1,"PEACH"))
			out.append(rect(0,0.78,1,0.22,"SAND"))
			for i in 4:
				var x: float=0.08+i*0.21
				out.append(poly([Vector2(x,0.52),Vector2(x,0.30),Vector2(x+0.21,0.52)],"TEAL_DARK"))
			out.append(rect(0.08,0.52,0.84,0.30,"TEAL"))
			out.append(rect(0.12,0.62,0.16,0.20,"PAPER"))
			out.append(rect(0.72,0.62,0.16,0.20,"PAPER"))
			out.append(ring(Vector2(0.5,0.68),0.17,"TANGERINE",0.035))
			out.append(poly([Vector2(0.5,0.56),Vector2(0.58,0.62),Vector2(0.5,0.68),Vector2(0.42,0.62)],"BUTTER"))
			out.append(poly([Vector2(0.42,0.62),Vector2(0.5,0.68),Vector2(0.5,0.78),Vector2(0.42,0.72)],"TANGERINE"))
			out.append(circle(Vector2(0.84,0.12),0.07,"BUTTER"))
		"campaign":
			out.append(rect(0,0,1,1,"GROUND"))
			var sites: Array=[Vector2(0.17,0.56),Vector2(0.43,0.32),Vector2(0.76,0.40),Vector2(0.85,0.76)]
			var plots: Array=["BUTTER","LEAF","STONE","PEACH"]
			var roofs: Array=["TANGERINE","TEAL","TEAL_DARK","CORAL"]
			for i in 3: out.append(line(sites[i],sites[i+1],"INK",2.0))
			for i in sites.size():
				var s: Vector2=sites[i]
				out.append(poly([s+Vector2(0,-0.12),s+Vector2(0.11,0),s+Vector2(0,0.12),s+Vector2(-0.11,0)],plots[i]))
				out.append(rect(s.x-0.04,s.y-0.08,0.08,0.07,roofs[i]))
		"sandbox":
			out.append(rect(0,0,1,1,"TEAL_TINT"))
			for i in range(1,10):
				out.append(line(Vector2(i*0.1,0),Vector2(i*0.1,1),"STONE",1.0))
				out.append(line(Vector2(0,i*0.1),Vector2(1,i*0.1),"STONE",1.0))
			out.append(poly([Vector2(0.5,0.18),Vector2(0.78,0.42),Vector2(0.5,0.66),Vector2(0.22,0.42)],"PEACH"))
			out.append(rect(0.40,0.34,0.20,0.16,"BUTTER"))
			out.append(line(Vector2(0.10,0.90),Vector2(0.90,0.90),"INK",2.0))
			for i in 9: out.append(line(Vector2(0.10+i*0.1,0.88),Vector2(0.10+i*0.1,0.92),"INK",2.0))
		"review":
			out.append(rect(0,0,1,1,"PAPER"))
			out.append(rect(0,0,1,0.16,"TEAL_DARK"))
			var heights: Array=[0.30,0.46,0.38,0.62,0.54,0.72]
			for i in heights.size():
				var h: float=heights[i]
				out.append(rect(0.10+i*0.13,0.86-h,0.09,h,"CORAL" if i==3 else "TEAL"))
			out.append(line(Vector2(0.07,0.86),Vector2(0.93,0.86),"INK",2.0))
			out.append(line(Vector2(0.07,0.24),Vector2(0.07,0.86),"INK",2.0))
			out.append(circle(Vector2(0.84,0.30),0.08,"LEAF"))
			out.append(line(Vector2(0.80,0.30),Vector2(0.83,0.34),"INK",3.0))
			out.append(line(Vector2(0.83,0.34),Vector2(0.89,0.26),"INK",3.0))
	return out


## Shared frame: every illustration sits in the same rounded INK border with the same TANGERINE footer strip.
static func frame() -> Array:
	return [rect(0,0.965,1,0.035,"TANGERINE")]


## What the picture is built around: the one composition fact a screen's information hierarchy leans on.
static func focal(kind: String) -> Vector2:
	match kind:
		"title": return Vector2(0.5,0.68)
		"campaign": return Vector2(0.43,0.32)
		"sandbox": return Vector2(0.5,0.42)
		"review": return Vector2(0.84,0.30)
	return Vector2(0.5,0.5)


static func token_colour(name: String) -> Color:
	var map: Dictionary=(UiTheme as GDScript).get_script_constant_map()
	return map[name] if name in TOKENS and map.has(name) else Color.MAGENTA


static func draw(canvas: CanvasItem, area: Rect2, kind: String) -> void:
	var every: Array=layers(kind)+frame()
	for layer in every:
		var colour: Color=token_colour(str(layer.c))
		match layer.t:
			"rect":
				var r: Rect2=layer.r
				canvas.draw_rect(Rect2(area.position+r.position*area.size,r.size*area.size),colour)
			"poly":
				var points: PackedVector2Array=PackedVector2Array()
				for point in layer.p: points.append(area.position+point*area.size)
				canvas.draw_colored_polygon(points,colour)
			"line": canvas.draw_line(area.position+layer.a*area.size,area.position+layer.b*area.size,colour,layer.w,true)
			"circle": canvas.draw_circle(area.position+layer.o*area.size,layer.r*area.size.x,colour)
			"ring": canvas.draw_arc(area.position+layer.o*area.size,layer.r*area.size.x,0.0,TAU,40,colour,layer.w*area.size.x,true)
	canvas.draw_rect(area,UiTheme.INK,false,2.0)


## Decorative only: never receives input or displaces a focus target.
static func attach(parent: Control, kind: String) -> Control:
	var picture=Control.new()
	picture.name="ScreenIllustration"
	picture.set_meta("illustration_kind",kind)
	picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
	picture.custom_minimum_size=Vector2(0,80)
	picture.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(picture)
	picture.draw.connect(func():
		var width: float=minf(200.0,picture.size.x)
		draw(picture,Rect2(Vector2((picture.size.x-width)/2.0,0),Vector2(width,80)),kind))
	picture.resized.connect(picture.queue_redraw)
	return picture
