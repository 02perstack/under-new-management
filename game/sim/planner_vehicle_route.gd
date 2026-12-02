extends RefCounted

const HEADINGS=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]

static func find_route(model, start: Vector2i, finish: Vector2i, width_cm: int, length_cm: int) -> Array[Vector2i]:
	var pitch: int=model.s.get("site",{}).get("tile_cm",0)
	if pitch<=0 or width_cm<=0 or length_cm<=0: return []
	var across=tile_radius(width_cm,pitch)
	var along=tile_radius(length_cm,pitch)
	var turn=tile_radius(sqrt(float(width_cm)*width_cm+float(length_cm)*length_cm),pitch)
	var blocked: Dictionary={}
	for y in model.site_height():
		for x in model.site_width():
			var cell=Vector2i(x,y)
			if model.blocked(cell): blocked[cell]=true
	var extent=Vector2i(model.site_width(),model.site_height())
	var frontier: Array[Vector3i]=[]
	var predecessor: Dictionary={}
	var stop=Vector3i(-1,-1,-1)
	for index in HEADINGS.size():
		if not fits(blocked,extent,start,straight_radius(index,along,across)): continue
		var state=Vector3i(start.x,start.y,index)
		frontier.append(state)
		predecessor[state]=stop
	var cursor=0
	while cursor<frontier.size():
		var state=frontier[cursor]
		cursor+=1
		var cell=Vector2i(state.x,state.y)
		if cell==finish:
			var route: Array[Vector2i]=[]
			while state!=stop:
				var point=Vector2i(state.x,state.y)
				if route.is_empty() or route.back()!=point: route.append(point)
				state=predecessor[state]
			route.reverse()
			return route
		var forward: Vector2i=cell+HEADINGS[state.z]
		if fits(blocked,extent,forward,straight_radius(state.z,along,across)):
			enqueue(frontier,predecessor,Vector3i(forward.x,forward.y,state.z),state)
		if fits(blocked,extent,cell,Vector2i(turn,turn)):
			for change in [-1,1]:
				enqueue(frontier,predecessor,Vector3i(cell.x,cell.y,posmod(state.z+change,4)),state)
	return []

static func enqueue(frontier: Array[Vector3i], predecessor: Dictionary, next: Vector3i, previous: Vector3i) -> void:
	if predecessor.has(next): return
	predecessor[next]=previous
	frontier.append(next)

static func tile_radius(size_cm: float, pitch_cm: int) -> int:
	return maxi(0,ceili((size_cm-pitch_cm)/(2.0*pitch_cm)))

static func straight_radius(index: int, along: int, across: int) -> Vector2i:
	return Vector2i(along,across) if index%2==0 else Vector2i(across,along)

static func fits(blocked: Dictionary, extent: Vector2i, centre: Vector2i, radius: Vector2i) -> bool:
	if centre.x-radius.x<0 or centre.y-radius.y<0 or centre.x+radius.x>=extent.x or centre.y+radius.y>=extent.y:
		return false
	for y in range(centre.y-radius.y,centre.y+radius.y+1):
		for x in range(centre.x-radius.x,centre.x+radius.x+1):
			if blocked.has(Vector2i(x,y)): return false
	return true
