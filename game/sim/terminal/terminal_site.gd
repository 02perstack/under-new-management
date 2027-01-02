extends RefCounted
## #2223: the data file of a terminal: kinds of parts with their size and connection points, the parts on the ground, and one
## shift. Sizes and places are whole millimetres, times whole seconds since the shift began ("starts" is a time of day).
## Points: "road" and "rail" lie on the edge of the site, a crane lifts from one "lift" point to another. The size of a
## crane is the ground that it reaches. Nothing of a file is used before problem() has read all of it.

const FORMAT=1
const LARGEST=512*1024 # bytes
const LIFT="lift"
const EDGE={"gate":"road","track":"rail"} # the point that joins the part to the world outside
const KINDS=["gate","stack","track","crane"]
const MOST=1000000000
const WORK={"lift_seconds":[1,86400],"mm_per_second":[1,100000],"patience_seconds":[1,604800]}

## {"site"} or {"problem"}: one sentence, and then no site.
static func read(path: String) -> Dictionary:
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null: return {"problem":"The site file could not be read."}
	if file.get_length()>LARGEST: return {"problem":"The site file is too large."}
	return parse(file.get_as_text())

static func parse(text: String) -> Dictionary:
	var json:=JSON.new()
	if json.parse(text)!=OK: return {"problem":"The site file is damaged."}
	var site=whole(json.data)
	var found: String=problem(site)
	return {"site":site} if found.is_empty() else {"problem":found}

## JSON knows only numbers with a fraction; the yard counts in whole ones.
static func whole(value):
	if value is float and value==floorf(value) and absf(value)<=MOST: return int(value)
	if value is Array: return value.map(whole)
	if value is Dictionary:
		var out: Dictionary={}
		for key in value: out[key]=whole(value[key])
		return out
	return value

static func is_whole(value, least: int=0, most: int=MOST) -> bool: return value is int and value>=least and value<=most
static func is_spot(value, least: int=0) -> bool: return value is Array and value.size()==2 and is_whole(value[0],least) and is_whole(value[1],least)
static func is_text(value) -> bool: return value is Dictionary and value.get("en") is String and value.get("es") is String and not value.en.is_empty() and not value.es.is_empty()
static func is_list(value, least: int, most: int) -> bool: return value is Array and value.size()>=least and value.size()<=most and value.all(func(one): return one is Dictionary)

static func problem(site) -> String:
	if not site is Dictionary: return "The site file is damaged."
	if not is_whole(site.get("format")) or site.format!=FORMAT: return "This site file was made for another version of the game."
	if not site.get("id") is String or not is_text(site.get("title")) or not is_text(site.get("basis")): return "The site needs a title, and a sentence that says what is invented, in English and Spanish."
	if not is_spot(site.get("size_mm"),1): return "The size of the site is missing or wrong."
	for check in [kinds_problem,parts_problem,work_problem,shift_problem]:
		var found: String=check.call(site)
		if not found.is_empty(): return found
	return ""

static func kinds_problem(site: Dictionary) -> String:
	var kinds=site.get("kinds")
	if not kinds is Dictionary: return "The kinds of parts are missing."
	for kind in KINDS:
		var row=kinds.get(kind)
		if not row is Dictionary or not is_spot(row.get("size_mm"),1) or not is_list(row.get("points"),0,1000): return "The size or the points of this kind of part are missing: %s" % kind
		if not is_text(row.get("basis")): return "This kind of part does not say where its numbers come from: %s" % kind
		for point in row.points:
			if not point.get("id") is String or not is_spot(point.get("at_mm")) or point.at_mm[0]>row.size_mm[0] or point.at_mm[1]>row.size_mm[1]: return "A connection point lies outside its part: %s" % kind
		var needed: Array=[] if kind=="crane" else [LIFT]
		if EDGE.has(kind): needed.append(EDGE[kind])
		for id in needed: if not row.points.any(func(point): return point.id==id): return "A connection point is missing: %s" % kind
	if not is_whole(kinds.gate.get("lanes"),1,1000): return "The gate needs at least one lane."
	if not is_whole(kinds.stack.get("high"),1,10): return "A stack is 1 to 10 containers high."
	return ""

static func parts_problem(site: Dictionary) -> String:
	if not is_list(site.get("parts"),1,5000): return "The parts of the site are missing."
	var seen: Dictionary={}
	var solid: Array=[]
	for part in site.parts:
		if not is_whole(part.get("id"),1) or seen.has(part.id): return "Each part needs a number of its own."
		seen[part.id]=true
		if not part.get("kind") in KINDS or not is_spot(part.get("at_mm")): return "Part %d has no known kind or no place." % part.id
		var ground: Rect2i=area(site,part)
		if ground.end.x>site.size_mm[0] or ground.end.y>site.size_mm[1]: return "Part %d lies outside the site." % part.id
		if part.kind!="crane": solid.append([ground,part.id])
	if of_kind(site,"gate").size()!=1 or of_kind(site,"track").size()!=1: return "The site needs one gate and one track."
	if of_kind(site,"stack").is_empty() or of_kind(site,"crane").is_empty(): return "The site needs a stack and a crane."
	# Sorted by the left edge, so that a part is compared only with those it can touch.
	solid.sort_custom(func(a,b): return a[0].position.x<b[0].position.x if a[0].position.x!=b[0].position.x else a[1]<b[1])
	for i in solid.size():
		for j in range(i+1,solid.size()):
			if solid[j][0].position.x>=solid[i][0].end.x: break
			if solid[i][0].intersects(solid[j][0]): return "Part %d stands on another part." % solid[j][1]
	var reach: Array=of_kind(site,"crane").map(func(part): return area(site,part).grow(1)) # the far edge counts as reached
	for part in site.parts:
		if part.kind=="crane": continue
		for spot in spots(site,part,LIFT):
			if not reach.any(func(ground): return ground.has_point(spot)): return "No crane reaches part %d." % part.id
		if not EDGE.has(part.kind): continue
		for spot in spots(site,part,EDGE[part.kind]):
			if spot.x!=0 and spot.y!=0 and spot.x!=site.size_mm[0] and spot.y!=site.size_mm[1]: return "The road or the rail of part %d does not reach the edge of the site." % part.id
	return ""

static func work_problem(site: Dictionary) -> String:
	var work=site.get("work")
	if not work is Dictionary or not WORK.keys().all(func(key): return is_whole(work.get(key),WORK[key][0],WORK[key][1])): return "The times of the crane or the drivers are missing or wrong."
	return ""

static func shift_problem(site: Dictionary) -> String:
	var shift=site.get("shift")
	if not shift is Dictionary or not is_whole(shift.get("starts"),0,86399) or not is_whole(shift.get("lasts"),60,604800) or not is_list(shift.get("trains"),1,26): return "The times of the shift are missing or wrong."
	if not is_whole(shift.get("trucks_from"),0,shift.lasts) or not is_whole(shift.get("trucks_until_before_cutoff"),0,shift.lasts): return "The times of the trucks are missing or wrong."
	if not shift.get("one_problem_at_a_time",false) is bool: return "“One problem at a time” is either true or false." # need not be there
	var letters: Dictionary={}
	var free: int=0
	var standing: int=0
	var wagons: int=site.kinds.track.points.filter(func(point): return point.id==LIFT).size()
	for train in shift.trains:
		if not train.get("letter") is String or train.letter.length()!=1 or train.letter<"A" or train.letter>"Z" or letters.has(train.letter) or not train.get("to") is String or train.to.is_empty(): return "Each train needs a letter of its own and a destination."
		letters[train.letter]=true
		if not ["arrives","cutoff","leaves"].all(func(key): return is_whole(train.get(key),0,shift.lasts)) or train.arrives<free or train.cutoff<=train.arrives or train.leaves<train.cutoff: return "Train %s needs an arrival, then a cut-off, then a departure, and the track to itself." % train.letter
		free=train.leaves+1
		if not is_whole(train.get("boxes"),1,wagons) or not is_whole(train.get("in_yard"),0,train.boxes): return "Train %s has more containers than places." % train.letter
		if train.boxes>train.in_yard and train.cutoff-shift.trucks_until_before_cutoff<shift.trucks_from: return "The trucks for train %s have no time to arrive." % train.letter
		standing+=train.in_yard
	var road=shift.get("road")
	if not road is Dictionary or not road.get("letter") is String or road.letter.length()!=1 or road.letter<"A" or road.letter>"Z" or letters.has(road.letter) or not is_whole(road.get("boxes"),0,1000): return "The containers that leave by road need a letter of their own and a number."
	if not is_whole(road.get("from"),0,shift.lasts) or not is_whole(road.get("until"),road.from,shift.lasts) or not is_list(road.get("busy"),0,24): return "The times of the drivers who collect are missing or wrong."
	var last: int=road.from
	for hour in road.busy:
		if not is_whole(hour.get("from"),last,road.until) or not is_whole(hour.get("until"),hour.from+1,road.until) or not is_whole(hour.get("times"),1,100): return "The busy hours need an order, and a number that says how many times busier they are."
		last=hour.until
	standing+=road.boxes
	if standing>of_kind(site,"stack").size()*site.kinds.stack.high: return "More containers stand in the yard than it has places."
	return ""

static func of_kind(site: Dictionary, kind: String) -> Array: return site.parts.filter(func(part): return part.kind==kind)

static func area(site: Dictionary, part: Dictionary) -> Rect2i:
	var size: Array=site.kinds[part.kind].size_mm
	return Rect2i(part.at_mm[0],part.at_mm[1],size[0],size[1])

## The points of one sort of a part, on the ground of the site.
static func spots(site: Dictionary, part: Dictionary, id: String) -> Array:
	return site.kinds[part.kind].points.filter(func(point): return point.id==id).map(func(point): return Vector2i(part.at_mm[0]+point.at_mm[0],part.at_mm[1]+point.at_mm[1]))
