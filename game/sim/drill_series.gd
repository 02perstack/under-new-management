extends RefCounted
## #1733: drills repeated until they hold. Reads the rows that finished drills left (first_minute.gd:data), says what the next
## alarm changes, sets each drill beside the one before and names the weak point to practise next. The same rows always give
## the same answer.

const Minute=preload("res://game/sim/first_minute.gd")
const HOLD=2 # good drills in a row
const LOOK_BACK=3

static func texts() -> Dictionary:
	return Minute.texts().repeat

static func rows(model, part: String) -> Array:
	return Minute.data(model).rows.filter(func(row): return row.part==part)

## The next alarm: the hour and the detail that were drilled least, and never those of the last drill.
static func next_turn(model) -> Dictionary:
	var done: Array=rows(model,"minute")
	var hour: String=rarest(done,"hour",Minute.HOURS)
	return {"hour":hour,"detail":rarest(done,"detail",details(model,hour))}

## Many floors have one door for everything; there no second one can be locked. Nor where that would shut somebody in.
static func details(model, hour: String="now") -> Array:
	return Minute.DETAILS.filter(func(id): return id!="door" or model.receiving_cell()!=model.dispatch_cell() and Minute.hindrance(model,{"hour":hour,"detail":"door"})!=Minute.NO_WAY)

static func rarest(done: Array, field: String, all: Array) -> String:
	var used=func(id): return done.filter(func(row): return row.get(field,all[0])==id).size()
	var best: String=""
	for id in all:
		if not done.is_empty() and done.back().get(field,all[0])==id: continue
		if best=="" or used.call(id)<used.call(best): best=id
	return best

static func untried(model) -> bool:
	var done: Array=rows(model,"minute")
	return Minute.HOURS.any(func(id): return not done.any(func(row): return row.get("hour","now")==id)) or details(model).any(func(id): return not done.any(func(row): return row.get("detail","none")==id))

## Nobody missed, and not by luck (a silent name or an empty cab that nobody asked about), nor because nothing was started, nobody said yes, somebody went in too early, the order to leave was never given or "everybody is out" came too early.
static func good(row: Dictionary) -> bool:
	return int(row.missed)==0 and row.get("next","good") not in ["off","yes","clear","leave","claim","silent","cab"]

static func in_a_row(list: Array) -> int:
	var sum: int=0
	for at in range(list.size()-1,-1,-1):
		if not good(list[at]): break
		sum+=1
	return sum

## Alike: the same hour and detail, or the same people inside. Rows of older saves are the plain minute and the first count. The
## return to work changes its faults by itself.
static func alike(one: Dictionary, other: Dictionary) -> bool:
	return one.part!="restart" and [one.get("hour","now"),one.get("detail","none"),int(one.get("case",0))]==[other.get("hour","now"),other.get("detail","none"),int(other.get("case",0))]

## Two drills that are alike show only that one of them can be repeated.
static func holds(list: Array) -> bool:
	return in_a_row(list)>=HOLD and not alike(list[-1],list[-2])

## What to practise next: {"part","key","times","of"}. `key` is a text of that part, or one of the series' own.
static func weak(model) -> Dictionary:
	var worst: Dictionary={}
	var most: float=-1.0
	for part in Minute.PARTS:
		var done: Array=rows(model,part)
		if done.is_empty() or good(done.back()): continue
		var share: float=float(done.back().missed)/maxf(1.0,float(done.back().people))
		if share>most:
			most=share
			worst=point(part,str(done.back().get("next","good")),done)
	if not worst.is_empty(): return worst
	for part in Minute.PARTS: if rows(model,part).is_empty(): return point(part,"never",[])
	for part in Minute.PARTS: if not holds(rows(model,part)): return point(part,"again",[])
	for part in Minute.PARTS:
		var done: Array=rows(model,part)
		if done.back().get("next","good")!="good": return point(part,str(done.back().next),done)
	return point("minute","untried" if untried(model) else "holds",[])

static func point(part: String, key: String, done: Array) -> Dictionary:
	var last: Array=done.slice(-LOOK_BACK)
	return {"part":part,"key":key,"times":last.filter(func(row): return row.get("next","")==key).size(),"of":last.size()}
