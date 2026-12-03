extends RefCounted

var width: int
var height: int
var mask: Array=[]
var turn: int=0
var finish: int=0
var mesh: ArrayMesh
var seams=PackedVector2Array()
const TILE_A=Color("f1e3cb")
const TILE_B=Color("eadabd")
const TILE_EDGE=Color("8f7a5e")
## PX-030: warm, cool and stone floor finishes (two alternating tiles each). Cosmetic only.
const FINISH_PALETTES=[[TILE_A,TILE_B],[Color("e2e8e5"),Color("d4dfdb")],[Color("e9e2d8"),Color("ddd5c9")]]

## Builds the floor mesh; `quarter_turns` turns the floor with the camera (0 keeps the original view).
func prepare(columns: int, rows: int, floor_mask: Array, quarter_turns: int=0, style: int=0) -> void:
	style=clampi(style,0,FINISH_PALETTES.size()-1)
	if mesh!=null and columns==width and rows==height and floor_mask==mask and quarter_turns==turn and style==finish: return
	finish=style
	width=columns
	height=rows
	turn=quarter_turns
	mask=floor_mask.duplicate()
	seams.clear()
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inset=[Vector2(0,-15.5),Vector2(31,0),Vector2(0,15.5),Vector2(-31,0)]
	for layer in 2:
		for y in height:
			for x in width:
				if not mask.is_empty() and mask[y][x]!=".": continue
				var view=view_cell(x,y)
				var center=Vector2((view.x-view.y)*31,(view.x+view.y)*15.5)
				var color: Color=TILE_EDGE if layer==0 else FINISH_PALETTES[finish][(x+y)%2]
				var offset=Vector2(0,7) if layer==0 else Vector2.ZERO
				for vertex in [0,1,2,0,2,3]:
					var point: Vector2=center+inset[vertex]+offset
					surface.set_color(color)
					surface.add_vertex(Vector3(point.x,point.y,0))
				if layer==0: continue
				for edge in 4:
					seams.append(center+inset[edge])
					seams.append(center+inset[(edge+1)%4])
	mesh=surface.commit()

func view_cell(x: int, y: int) -> Vector2:
	match turn:
		1: return Vector2(height-1-y,x)
		2: return Vector2(width-1-x,height-1-y)
		3: return Vector2(y,width-1-x)
	return Vector2(x,y)
