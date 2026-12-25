extends RefCounted
## G-065, chapter 3: the hall grows by a bay with one crane, and heavy frames leave only through it, one lift at a time.
## State: business.crane={"free_at":minute} and, in the hall it was built in, site.crane_bay=[x,y,width,height]. A new building
## has a crane of its own that is not drawn. Campaigns started before this chapter never get any of it.
## A game rule with made-up times. No safety professional has reviewed it.
const Units=preload("res://game/sim/units.gd")
const Catalog=preload("res://game/sim/product_catalog.gd")
const KEY="crane"
const BAY_WIDTH=4
const LIFT_MINUTES=10 # for each frame in the order

static func record(state: Dictionary) -> Dictionary:
	return state.get("business",{}).get(KEY,{})

static func heavy(state: Dictionary, job: Dictionary) -> bool:
	return not record(state).is_empty() and int(job.get("sector",0))==Catalog.INDUSTRIAL_SECTOR

## Minutes the crane needs for this order; 0 when it leaves without the crane.
static func lift_minutes(state: Dictionary, job: Dictionary) -> int:
	return LIFT_MINUTES*int(job.get("product",{}).get("quantity",1)) if heavy(state,job) else 0

static func waits(state: Dictionary, job: Dictionary) -> bool:
	return heavy(state,job) and int(state.minute)<int(record(state).free_at)

## The bay opens with the chapter: four columns on the east side, with the way out at its far wall. A hall that is already
## as wide as a hall can be keeps its size and its way out, and its last columns become the bay.
static func open(model) -> void:
	if Catalog.chapter_steps(model.s)<Catalog.CRANE_CHAPTER or not record(model.s).is_empty(): return
	model.SitePlacement.ensure_site(model)
	var site: Dictionary=model.s.site
	if int(site.width)+BAY_WIDTH<=model.MAX_SITE_SIZE:
		site.width=int(site.width)+BAY_WIDTH
		if not site.get("mask",[]).is_empty(): site.mask=site.mask.map(func(row): return row+".".repeat(BAY_WIDTH))
		if not site.has("dispatch"):
			site.dispatch=[int(site.width)-1,model.receiving_cell().y]
			if not model.valid_layout(): site.erase("dispatch") # nobody could walk there: orders keep leaving the old way
		var owned: Dictionary=model.SiteMarket.record(model.s,model.SiteMarket.current(model.s))
		if not owned.is_empty(): owned.width=site.width
	site.crane_bay=[int(site.width)-BAY_WIDTH,0,BAY_WIDTH,int(site.height)]
	model.s.business[KEY]={"free_at":int(model.s.minute)}
	model.log_event("The crane bay is open. Heavy frames leave through it, one lift at a time.")

static func valid(state: Dictionary) -> bool:
	var business=state.get("business",{})
	if not business is Dictionary or not business.has(KEY): return true
	var kept=business[KEY]
	if not kept is Dictionary or not business.get("chapters") is Dictionary or not Units.whole(business.chapters.get("steps"),Catalog.CRANE_CHAPTER,Catalog.CRANE_CHAPTER): return false
	return Units.whole(kept.get("free_at"),0,2147483647)

static func bay(state: Dictionary) -> Rect2i:
	var tiles: Array=state.get("site",{}).get("crane_bay",[0,0,0,0])
	return Rect2i(int(tiles[0]),int(tiles[1]),int(tiles[2]),int(tiles[3]))

static func valid_bay(site: Dictionary) -> bool:
	if not site.has("crane_bay"): return true
	var tiles=site.crane_bay
	return tiles is Array and tiles.size()==4 and Units.whole(tiles[0],0,int(site.width)-1) and Units.whole(tiles[1],0,int(site.height)-1) \
		and Units.whole(tiles[2],1,int(site.width)-int(tiles[0])) and Units.whole(tiles[3],1,int(site.height)-int(tiles[1]))
