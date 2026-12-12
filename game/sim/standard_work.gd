extends RefCounted
## Standard work (#247): takt, a work-element sequence with cycle and standard in-process stock, and adherence-driven variation.
## Elements: {name, kind manual|check|walk|machine|wait, from, to, unattended (machine only), offset 0 current unit | -1 previous unit}.
const Draws=preload("res://game/sim/draws.gd")
const OPERATOR_KINDS=["manual","check","walk"]
## Authored assumption: each unit of non-adherence widens the cycle-time half-width by this fraction of the base cycle. The mean is untouched.
const WIDTH_PER_DEVIATION=0.5

static func takt(available: int, demand: int) -> Dictionary:
	if available<=0 or demand<=0: return {"error":"Takt needs positive available time and demand."}
	return {"takt":float(available)/demand}

## Line balancing (LE13): fill stations in the given order without passing takt. Content, line cycle (slowest station),
## efficiency = content / (stations x line cycle) and idle seconds per unit. An element longer than takt cannot be placed.
static func balance(times: Array, takt_value: float) -> Dictionary:
	if times.is_empty() or takt_value<=0.0: return {"error":"Balancing needs work elements and a positive takt."}
	var loads: Array=[0.0]
	var content: float=0.0
	for t in times:
		if float(t)>takt_value: return {"error":"An element of %s s is longer than takt (%s s): split it or add parallel stations." % [t,takt_value]}
		if loads[-1]+float(t)>takt_value+1e-9: loads.append(0.0)
		loads[-1]+=float(t)
		content+=float(t)
	var cycle: float=loads.max()
	return {"loads":loads,"stations":loads.size(),"content":content,"line_cycle":cycle,"efficiency":content/(loads.size()*cycle),"idle":loads.size()*cycle-content}

static func check_sequence(elements: Array) -> Dictionary:
	var cycle: int=0
	var issues: Array[String]=[]
	var operator_spans: Array=[]
	var has_check: bool=false
	var serial: int=0
	var lo: int=1<<30
	var hi: int=-(1<<30)
	for e in elements:
		cycle=maxi(cycle,int(e.to))
		if e.kind=="check": has_check=true
		if e.kind!="wait": serial+=int(e.to)-int(e.from)
		if e.kind in OPERATOR_KINDS or (e.kind=="machine" and not e.get("unattended",false)): operator_spans.append(e)
	for e in elements:
		if e.kind in ["manual","check","machine"]:
			var shift: int=-int(e.get("offset",0))*cycle
			lo=mini(lo,int(e.from)+shift)
			hi=maxi(hi,int(e.to)+shift)
	operator_spans.sort_custom(func(a,b): return int(a.from)<int(b.from))
	var operator_minutes: int=0
	for i in operator_spans.size():
		operator_minutes+=int(operator_spans[i].to)-int(operator_spans[i].from)
		if i>0 and int(operator_spans[i].from)<int(operator_spans[i-1].to):
			issues.append("%s overlaps %s: one operator cannot do two things at once." % [operator_spans[i].name,operator_spans[i-1].name])
	if not has_check: issues.append("No quality check in the sequence.")
	if cycle<=0: issues.append("The sequence is empty.")
	var lifetime: int=hi-lo if hi>lo else 0
	return {"cycle":cycle,"serial_cycle":serial,"operator_minutes":operator_minutes,"issues":issues,"feasible":issues.is_empty(),
		"lifetime":lifetime,"standard_stock":(lifetime+cycle-1)/cycle if cycle>0 else 0}

## Cycle times for one worker/process: base cycle +/- a half-width set by adherence (1 = follows the standard exactly).
static func cycles(base: float, adherence: float, count: int, seed: int, entity: String) -> Array:
	var half: float=base*clampf(1.0-adherence,0.0,1.0)*WIDTH_PER_DEVIATION
	var out: Array=[]
	for i in count: out.append(base+(2.0*Draws.unit(seed,"standard_work_cycle",entity,i)-1.0)*half)
	return out

static func stats(samples: Array, takt_value: float) -> Dictionary:
	if samples.is_empty(): return {"error":"No cycles observed."}
	var sum: float=0.0
	var lo: float=samples[0]
	var hi: float=samples[0]
	var over: int=0
	for x in samples:
		sum+=x; lo=minf(lo,x); hi=maxf(hi,x)
		if x>takt_value: over+=1
	var mean: float=sum/samples.size()
	var sq: float=0.0
	for x in samples: sq+=(x-mean)*(x-mean)
	return {"mean":mean,"min":lo,"max":hi,"sd":sqrt(sq/samples.size()),"over_takt":float(over)/samples.size()}

static func describe(available: int, demand: int, per_process: Array, sequence: Array) -> String:
	var lines: Array[String]=["STANDARD WORK · takt, cycle and standard stock"]
	var t: Dictionary=takt(available,demand)
	if t.has("error"): lines.append(t.error)
	else:
		lines.append("Takt = %d available min / %d demand = %.1f min per unit." % [available,demand,t.takt])
		for p in per_process:
			var need: float=float(p.cycle)/maxi(1,int(p.machines))
			lines.append("%s: cycle %.1f min on %d machine(s) = one unit per %.1f min · %s takt." % [p.id,p.cycle,p.machines,need,"meets" if need<=t.takt else "misses"])
	var c: Dictionary=check_sequence(sequence)
	lines.append("Reference combination chart: cycle %d min (serial %d min), operator busy %d min, standard in-process stock %d units. %s" % [c.cycle,c.serial_cycle,c.operator_minutes,c.standard_stock,"Feasible." if c.feasible else " ".join(c.issues)])
	if not t.has("error"):
		for adherence in [1.0,0.8]:
			var s: Dictionary=stats(cycles(float(c.cycle),adherence,200,1,"reference"),t.takt)
			lines.append("Adherence %.0f%%: cycle %.2f min on average, range %.2f to %.2f, %.0f%% of cycles over takt." % [adherence*100.0,s.mean,s.min,s.max,s.over_takt*100.0])
	lines.append("Less adherence widens the spread; it never changes the mean. A standard that cannot be met is revised and documented with the operator, not punished.")
	return "\n".join(lines)
