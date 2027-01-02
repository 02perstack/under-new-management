extends RefCounted
## #1694: a lid with six settings of eight steps each. A fixed, hidden rule says what the bench shows: how many settings are at their
## right step, and not which. What a notebook rules out is worked out from its own rows, never from the rule. Nothing is saved.
const SETTINGS=["Rim height","Seal thickness","Clip length","Wall thickness","Corner radius","Hinge play"]
const STEPS=8
const RIGHT=[6,5,8,4,7,6] # hidden; none is the starting step 1, and one step at a time needs 30 trials from there

static func passes(design: Array) -> int:
	var count:=0
	for i in RIGHT.size(): count+=int(design[i]==RIGHT[i])
	return count

## Every design as a number, three bits for each setting.
static func possible(left: PackedInt32Array, design: Array, count: int) -> PackedInt32Array:
	var out:=PackedInt32Array()
	var wanted: Array=design.map(func(step): return step-1)
	var a: int=wanted[0]; var b: int=wanted[1]; var c: int=wanted[2]; var d: int=wanted[3]; var e: int=wanted[4]; var f: int=wanted[5]
	for code in left:
		if int((code&7)==a)+int((code>>3&7)==b)+int((code>>6&7)==c)+int((code>>9&7)==d)+int((code>>12&7)==e)+int((code>>15)==f)==count: out.append(code)
	return out

## For each setting, the steps that some design still possible has.
static func open_steps(left: PackedInt32Array) -> Array:
	var seen: Array=[0,0,0,0,0,0]
	for code in left:
		for i in 6: seen[i]|=1<<(code>>(3*i)&7)
	return seen.map(func(mask): return range(1,STEPS+1).filter(func(step): return mask&(1<<(step-1))))

## A notebook: {"rows": oldest first, "left": designs still possible, "open": their steps}. The first row is the lid as it stands.
static func fresh() -> Dictionary:
	var all:=PackedInt32Array(range(1<<18))
	return add({"rows":[],"left":all,"open":open_steps(all)},[1,1,1,1,1,1])

## The notebook with `design` tried. A row keeps the whole design, its result and what is newly known.
static func add(book: Dictionary, design: Array) -> Dictionary:
	var count: int=passes(design)
	var left: PackedInt32Array=possible(book.left,design,count)
	var now: Array=open_steps(left)
	var ruled: Array=[]
	var proven: Array=[]
	for i in SETTINGS.size():
		if now[i].size()==1 and book.open[i].size()>1: proven.append([i,now[i][0]])
		else:
			var gone: Array=book.open[i].filter(func(step): return not step in now[i])
			if not gone.is_empty(): ruled.append([i,gone])
	var row: Dictionary={"design":design.duplicate(),"count":count,"before":book.left.size(),"after":left.size(),"ruled":ruled,"proven":proven,
		"repeat":book.rows.any(func(old): return old.design==design)}
	return {"rows":book.rows+[row],"left":left,"open":now}

## One trial changes exactly one setting by one step; a step outside 1..STEPS is not a trial.
static func change(book: Dictionary, setting: int, by: int) -> Dictionary:
	var design: Array=book.rows[-1].design.duplicate()
	design[setting]+=by
	return add(book,design) if design[setting]>=1 and design[setting]<=STEPS else book
