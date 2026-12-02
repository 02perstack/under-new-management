extends RefCounted

const Scenario=preload("res://game/sim/scenario_io.gd")

static func export(draft: Dictionary) -> Dictionary:
	var checked=Scenario.parse(JSON.stringify(draft))
	if checked.has("error"): return checked
	var model=checked.model
	var scale: int=model.s.site.get("tile_cm",0)
	if scale<=0: return {"error":"Set the floor tile size before CAD export."}
	var text: PackedStringArray=PackedStringArray([
		"0","SECTION","2","HEADER","9","$ACADVER","1","AC1015","9","$INSUNITS","70","5",
		"0","ENDSEC","0","SECTION","2","TABLES","0","TABLE","2","LAYER","70","9"
	])
	for layer in ["FLOOR","WALL","COLUMN","DOOR","MACHINES","RECEIVING","DISPATCH","YARD","RAMP"]:
		text.append_array(["0","LAYER","100","AcDbSymbolTableRecord","100","AcDbLayerTableRecord","2",layer,"70","0","62","7","6","CONTINUOUS"])
	text.append_array(["0","ENDTAB","0","ENDSEC","0","SECTION","2","ENTITIES"])
	for y in model.site_height():
		for x in model.site_width():
			var cell=Vector2i(x,y)
			if not model.floor_has(cell): continue
			if not model.floor_has(cell+Vector2i.UP): line(text,"FLOOR",cell,cell+Vector2i.RIGHT,scale)
			if not model.floor_has(cell+Vector2i.DOWN): line(text,"FLOOR",cell+Vector2i.DOWN,cell+Vector2i.ONE,scale)
			if not model.floor_has(cell+Vector2i.LEFT): line(text,"FLOOR",cell,cell+Vector2i.DOWN,scale)
			if not model.floor_has(cell+Vector2i.RIGHT): line(text,"FLOOR",cell+Vector2i.RIGHT,cell+Vector2i.ONE,scale)
	for record in model.s.site.get("structure",[]):
		rectangle(text,str(record.kind).to_upper(),model.cell_vec(record.tile),Vector2i.ONE,scale)
	for terrain in model.s.site.get("terrain",[]):
		var bounds: Array=terrain.bounds
		var corner=Vector2i(int(bounds[0]),int(bounds[1]))
		var extent=Vector2i(int(bounds[2]),int(bounds[3]))
		rectangle(text,str(terrain.kind).to_upper(),corner,extent,scale)
		if terrain.kind=="ramp":
			var center=(Vector2(corner)+Vector2(extent)*0.5)*scale
			var axis: Vector2={"east":Vector2.RIGHT,"west":Vector2.LEFT,"north":Vector2.UP,"south":Vector2.DOWN}[terrain.direction]
			var half_run: float=(extent.x if axis.x!=0 else extent.y)*scale*0.5
			var low=center-axis*half_run
			var high=center+axis*half_run
			text.append_array(["0","LINE","100","AcDbEntity","8","RAMP","100","AcDbLine",
				"10",str(low.x),"20",str(-low.y),"30","0","11",str(high.x),"21",str(-high.y),"31",str(int(terrain.rise_cm))])
	for station in model.s.stations:
		rectangle(text,"MACHINES",model.cell_vec(station.cell),model.footprint_size(station),scale)
	rectangle(text,"RECEIVING",model.receiving_cell(),Vector2i.ONE,scale)
	rectangle(text,"DISPATCH",model.dispatch_cell(),Vector2i.ONE,scale)
	text.append_array(["0","ENDSEC","0","EOF",""])
	return {"text":"\r\n".join(text)}

static func rectangle(text: PackedStringArray, layer: String, corner: Vector2i, size: Vector2i, scale: int) -> void:
	var northeast=corner+Vector2i(size.x,0)
	var southwest=corner+Vector2i(0,size.y)
	var southeast=corner+size
	line(text,layer,corner,northeast,scale)
	line(text,layer,northeast,southeast,scale)
	line(text,layer,southeast,southwest,scale)
	line(text,layer,southwest,corner,scale)

static func line(text: PackedStringArray, layer: String, start: Vector2i, finish: Vector2i, scale: int) -> void:
	text.append_array([
		"0","LINE","100","AcDbEntity","8",layer,"100","AcDbLine",
		"10",str(start.x*scale),"20",str(-start.y*scale),"30","0",
		"11",str(finish.x*scale),"21",str(-finish.y*scale),"31","0"
	])
