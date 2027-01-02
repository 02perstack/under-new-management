extends RefCounted
## #1630: who got which chance: training, a post, overtime and a hearing. Each is counted once a shift for a person, so a second click changes
## nothing. A game year is sixteen shifts, as in insurance.gd. It lies on the person, moves with them to another site, and nothing in the game
## reads it: it describes what the player did and judges nobody. Overtime counts in the shift it is worked in, not when it is approved. State: worker.chances {year: {kind: [shifts, last shift]}}, this year and the last.
const Units=preload("res://game/sim/units.gd")
const YEAR=preload("res://game/sim/insurance.gd").YEAR
const KEY="chances"
const KINDS=["training","post","overtime","hearing"]
const SEEN=["here","away"] ## the shifts somebody was at work, and those they were off ill
const ENOUGH=4 ## shifts at work, or chances given, before the page speaks of a pattern

static func shift(model) -> int: return int(model.s.business.get("shift",1))
static func year(at: int) -> int: return (at-1)/YEAR+1

static func mark(model, worker: Dictionary, kind: String) -> void:
	if not model.s.has("business") or worker.has("temporary"): return
	var now: int=shift(model)
	var book: Dictionary=worker.get_or_add(KEY,{})
	for old in book.keys(): if int(old)<year(now)-1: book.erase(old)
	var entry: Array=book.get_or_add(str(year(now)),{}).get_or_add(kind,[0,0])
	if int(entry[1])==now: return
	entry[0]=int(entry[0])+1
	entry[1]=now

static func has_post(floor: Dictionary, roles: Dictionary, who: int) -> bool:
	return who in [int(roles.get("lead",-1)),int(roles.get("purchasing_backup",-1))] or floor.get("delegation",{}).get("roles",{}).values().any(func(role): return int(role.holder)==who)

static func has_overtime(worker: Dictionary, now: int) -> bool: return worker.get("overtime_log",[]).any(func(entry): return int(entry.shift)==now)

static func away(model, worker: Dictionary) -> bool:
	var request: Dictionary=worker.get("wellbeing",{}).get("request",{})
	return request.get("status","")=="sick" and int(request.shift)==shift(model)

## What the end of this shift adds for somebody who was here or off ill.
static func closing(model, floor: Dictionary, roles: Dictionary, who: int) -> Array:
	var worker: Dictionary=floor.workers[who]
	var ill: bool=away(model,worker)
	return ["away" if ill else "here"]+(["post"] if has_post(floor,roles,who) else [])+(["overtime"] if not ill and has_overtime(worker,shift(model)) else [])

## Every floor of the business as [its state, its roles, the name of its site], in the order the sites were opened; no name with one site only.
static func floors(model) -> Array:
	var sites: Dictionary=model.s.get("sites",{})
	if sites.get("list",[]).size()<2: return [[model.s,model.s.business,""]]
	return sites.list.filter(func(site): return site.id==sites.current or sites.parked.has(site.id)).map(func(site):
		if site.id==sites.current: return [model.s,model.s.business,str(site.name)]
		var floor: Dictionary=sites.parked[site.id].floor
		return [floor,floor.get("roles",{}),str(site.name)])

## What only the end of a shift can tell: who was here, who holds a post and who worked overtime. A post is counted here and not when it is given, because the
## button for the lead steps through everybody on its way. People at a site out of view are counted as well.
static func close_shift(model) -> void:
	for floor in floors(model):
		for who in floor[0].get("workers",[]).size():
			var worker: Dictionary=floor[0].workers[who]
			if worker.has("departed"): continue
			for kind in closing(model,floor[0],floor[1],who): mark(model,worker,kind)
	if shift(model)%YEAR==0: model.log_event("A year has ended. The culture page shows who got which chance.")

## One row for each person of every site who was here in that year: {"name","site" ("" with one site only),"left","here","away" and a number for each kind}. The running shift counts.
static func rows(model, of_year: int) -> Array:
	var out: Array=[]
	var now: int=shift(model)
	for floor in floors(model):
		for who in floor[0].get("workers",[]).size():
			var worker: Dictionary=floor[0].workers[who]
			var kept: Dictionary=worker.get(KEY,{}).get(str(of_year),{})
			var running: bool=of_year==year(now) and not worker.has("departed")
			if worker.has("temporary") or kept.is_empty() and not running: continue
			var row: Dictionary={"name":str(worker.name),"site":floor[2],"left":worker.has("departed")}
			for kind in SEEN+KINDS: row[kind]=int(kept.get(kind,[0,0])[0])
			if running:
				for kind in closing(model,floor[0],floor[1],who):
					if int(kept.get(kind,[0,0])[1])!=now: row[kind]+=1
			out.append(row)
	return out

## How many shifts of that year have begun, and how many of them the count has seen: an older save begins in the middle.
static func covered(model, of_year: int) -> Array:
	var begun: int=clampi(shift(model)-(of_year-1)*YEAR,0,YEAR)
	return [rows(model,of_year).reduce(func(most,row): return maxi(most,row.here+row.away),0),begun]

## What stands out in the numbers, as [what, kind or shifts, name]: one person with more than half of a chance that was given often enough,
## and people who were here and had none of the four. Few people or few shifts show no pattern, and then it says so.
static func pattern(table: Array) -> Array:
	var long: Array=table.filter(func(row): return row.here>=ENOUGH)
	if long.size()<3: return [["early",0,""]]
	var out: Array=[]
	for kind in KINDS:
		var total: int=table.reduce(func(sum,row): return sum+row[kind],0)
		for row in table: if total>=ENOUGH and row[kind]*2>total: out.append(["most",kind,row.name])
	for row in long: if not row.left and KINDS.all(func(kind): return row[kind]==0): out.append(["none",row.here,row.name])
	return out if not out.is_empty() else [["even",0,""]]

static func valid_state(state: Dictionary) -> bool:
	for worker in state.workers:
		if not worker.has(KEY): continue
		if not worker[KEY] is Dictionary or not state.get("business") is Dictionary: return false
		var now: int=int(state.business.get("shift",1))
		for of_year in worker[KEY]:
			if not str(of_year).is_valid_int() or int(of_year)<1 or int(of_year)>year(now) or not worker[KEY][of_year] is Dictionary: return false
			for kind in worker[KEY][of_year]:
				var entry=worker[KEY][of_year][kind]
				if kind not in SEEN+KINDS or not entry is Array or entry.size()!=2 or not Units.whole(entry[0],1,YEAR) or not Units.whole(entry[1],1,now): return false
	return true
