extends RefCounted
## #1948: finished places the builder keeps: a picture, a name, the date, the results of that moment and the floor as a plan
## for the site designer. Each is one file of its own, so nothing here reads or writes a save, the blueprint library or the
## shift on the floor.
const Scenario=preload("res://game/sim/scenario_io.gd")
const Layout=preload("res://game/sim/scenario_layout.gd")
const Units=preload("res://game/sim/units.gd")
const Partial=preload("res://game/sim/partial_blueprints.gd")
const PictureFile=preload("res://game/sim/picture_file.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const L=preload("res://game/ui/localization.gd")
const FOLDER="user://gallery"
const FORMAT="work-in-motion-place"
## Room in the storage of a browser: at most 24 files of 1 MiB. Most are about a tenth of that.
const LIMIT=24
const MAX_BYTES=1048576
const LONGEST_SIDE=960
const RESULTS=["shift","minute","orders","delivered","on_time","machines","crew","cash"]
const SITE_KEYS=Layout.SITE_FIELDS+["utilities","areas","locked","underlay"]
const WORKER_KEYS=["name","skills","role","licences"]

## {"places": newest first, "skipped": names of the files that are no places}. A skipped file is never changed.
static func read_all(folder: String=FOLDER) -> Dictionary:
	var found: Dictionary={"places":[],"skipped":[]}
	if not DirAccess.dir_exists_absolute(folder): return found
	for file in DirAccess.get_files_at(folder):
		var place: Dictionary=read(folder.path_join(file))
		if place.is_empty(): found.skipped.append(file)
		else: found.places.append(place)
	found.places.sort_custom(func(a,b): return a.date>b.date or a.date==b.date and a.path>b.path)
	return found

## One place with its picture as an Image, or {} when the file is damaged, too large or something else.
static func read(path: String) -> Dictionary:
	var file=FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()>MAX_BYTES: return {}
	var json=JSON.new()
	if json.parse(file.get_buffer(file.get_length()).get_string_from_utf8())!=OK: return {}
	var place=json.data
	if not place is Dictionary or str(place.get("format"))!=FORMAT or not Units.whole(place.get("version"),1,1): return {}
	if not Scenario.valid_name(place.get("name")) or not place.get("date") is String or not place.get("results") is Dictionary: return {}
	if RegEx.create_from_string("^\\d{4}-\\d\\d-\\d\\d \\d\\d:\\d\\d$").search(place.date)==null: return {}
	for key in RESULTS:
		if not Units.whole(place.results.get(key),-1000000000 if key=="cash" else 0,1000000000): return {}
	if not place.get("plan") is String or not Scenario.draft_problem(place.plan).is_empty(): return {}
	if not place.get("picture") is String or place.picture.length()%4!=0 or RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$").search(place.picture)==null: return {}
	var picture: Dictionary=PictureFile.read(Marshalls.base64_to_raw(place.picture),LONGEST_SIDE)
	if picture.has("error"): return {}
	return {"path":path,"name":place.name,"date":place.date,"results":place.results,"plan":place.plan,"picture":picture.image}

## Writes one more place and reads it back. {"path"} or {"error"}: nothing that was kept before is touched.
static func keep(name: String, model, picture: Image, folder: String=FOLDER) -> Dictionary:
	if not Scenario.valid_name(name): return {"error":L.t("Give the place a name of up to 60 characters.")}
	if picture==null or picture.is_empty(): return {"error":L.t("There is no picture to keep.")}
	if read_all(folder).places.size()>=LIMIT: return {"error":full()}
	var plan: String=plan_of(model,name.strip_edges())
	if not Scenario.draft_problem(plan).is_empty(): return {"error":L.t("This floor is too large to keep as a plan.")}
	var small: Image=picture.duplicate()
	var share: float=float(LONGEST_SIDE)/maxi(small.get_width(),small.get_height())
	if share<1.0: small.resize(maxi(1,int(small.get_width()*share)),maxi(1,int(small.get_height()*share)),Image.INTERPOLATE_LANCZOS)
	var date: String=Time.get_datetime_string_from_system(false,true).left(16)
	var text: String=JSON.stringify({"format":FORMAT,"version":1,"name":name.strip_edges(),"date":date,"results":results_of(model),"plan":plan,
		"picture":Marshalls.raw_to_base64(small.save_jpg_to_buffer(0.85))})
	if text.to_utf8_buffer().size()>MAX_BYTES: return {"error":L.t("The picture is too large to keep.")}
	DirAccess.make_dir_recursive_absolute(folder)
	var stem: String=folder.path_join("place_"+date.replace(":","-").replace(" ","_"))
	var number: int=1
	while FileAccess.file_exists("%s_%03d.json" % [stem,number]): number+=1
	var path: String="%s_%03d.json" % [stem,number]
	var file=FileAccess.open(path,FileAccess.WRITE) # always a new file, and it is read back
	if file!=null:
		file.store_string(text)
		file.close()
	if read(path).is_empty():
		DirAccess.remove_absolute(path)
		return {"error":L.t("The place could not be written. Free some disk space, then try again.")}
	return {"path":path}

static func full() -> String: return L.f("The gallery holds %d places and is full. Delete one to make room; nothing is deleted for you.",[LIMIT])

static func remove(path: String) -> bool:
	if DirAccess.remove_absolute(path)!=OK: return false
	if OS.has_feature("web"): # a browser stores the folder after a file was written, not after one was removed
		var touched: String=path+".tmp"
		FileAccess.open(touched,FileAccess.WRITE)
		DirAccess.remove_absolute(touched)
	return true

static func results_of(model) -> Dictionary:
	return {"shift":int(model.s.get("business",{}).get("shift",1)),"minute":int(model.s.minute),"orders":model.s.jobs.size(),"delivered":int(model.s.completed),
		"on_time":int(model.on_time()),"machines":model.s.stations.size(),"crew":Wellbeing.active_count(model.s.workers),"cash":int(model.s.cash)}

## The floor as a draft for the site designer: building, machines, belts and crew, with the sample orders of a new plan.
## Shelves and other site items have no place in a plan; rooms do.
static func plan_of(model, name: String) -> String:
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	draft.name=name
	var site: Dictionary=Layout.pick_fields(model.s.get("site",{}),SITE_KEYS).duplicate(true)
	var entry: Vector2i=model.receiving_cell()
	var way_out: Vector2i=model.dispatch_cell()
	site.merge({"width":model.site_width(),"height":model.site_height(),"receiving":[entry.x,entry.y],"dispatch":[way_out.x,way_out.y]},true)
	if site.get("mask",[]).is_empty(): site.mask=range(model.site_height()).map(func(_row): return ".".repeat(model.site_width()))
	for room in site.get("rooms",[]): room.erase("closed") # works are not part of the plan
	draft.site=site
	draft.stations=model.s.stations.map(func(station):
		var item: Dictionary={"kind":int(station.kind),"x":int(station.cell[0]),"y":int(station.cell[1]),"rotation":int(station.get("rotation",0))}
		for key in Partial.COPY_KEYS+["tool_pool"]: if station.has(key) and key!="cost": item[key]=station[key]
		return item)
	draft.links=model.s.get("links",[]).map(func(link): return Layout.pick_fields(link,Layout.LINK_FIELDS))
	if draft.links.is_empty(): draft.erase("links")
	var minutes=model.s.get("workplace",{}).get("process_minutes")
	if minutes!=null: draft.process_minutes=minutes
	# Everybody stands on a free tile of their own, the nearest to where they are now.
	var free: Array=[]
	for y in model.site_height():
		for x in model.site_width():
			var tile=Vector2i(x,y)
			if model.floor_has(tile) and not model.blocked(tile) and tile!=entry and tile!=way_out: free.append(tile)
	draft.workers=[]
	for worker in model.s.workers:
		if Wellbeing.departed(worker): continue
		if free.is_empty() or draft.workers.size()>=Scenario.MAX_WORKERS: break
		var at: Vector2i=model.cell_vec(worker.cell)
		var to: Vector2i=free.reduce(func(best,tile): return tile if tile.distance_squared_to(at)<best.distance_squared_to(at) else best)
		free.erase(to)
		draft.workers.append(Layout.pick_fields(worker,WORKER_KEYS).merged({"x":to.x,"y":to.y,"hourly_wage":clampi(roundi(float(worker.get("wage",0.5))*60.0),0,1000)}))
	return JSON.stringify(draft)
