extends RefCounted
## ACC-301 (#30): one improvement-project record shared by PDCA, DMAIC, A3 and 8D (#32, #232-#234).
## The optional state section `projects` is an Array of projects: method tag, ordered step records on the shared
## clock (the minute of each step is the model's minute), evidence links, and at closing a PROCESS score (four
## criteria, 0-2 each, from the learner's decisions) kept apart from an OUTCOME score (0-2, from what happened).
## A save without the section is unchanged. Each method module owns STEPS, check(), score() and outcome();
## the record enforces order, bounds and that stored scores equal the recomputed ones.

const KEY="projects"
const MAX_PROJECTS=8
const MAX_EVIDENCE=12
const EVIDENCE_KINDS=["ghost","adoption","ncr","event","measure"]
const PASS_TOTAL=6
const PATHS={"pdca":"res://game/sim/pdca_method.gd","dmaic":"res://game/sim/dmaic_method.gd",
	"a3":"res://game/sim/a3_method.gd","8d":"res://game/sim/eightd_method.gd","standard":"res://game/sim/standard_change.gd"}
const Lot=preload("res://game/sim/lot_corrective_action.gd")
const Units=preload("res://game/sim/units.gd")

# Methods load lazily: they preload this file for the shared helpers below.
static func method(name):
	return load(PATHS[name]) if name is String and PATHS.has(name) else null

static func open(model, method_name: String, title: String, owner: String, case_data: Dictionary={}) -> String:
	if method(method_name)==null: return "Choose PDCA, DMAIC, A3, 8D or a standard work change."
	if not Lot.valid_note(title) or not Lot.valid_note(owner): return "Give the project a title and an owner in 1-160 characters."
	if not safe(case_data,0): return "The case data is not valid."
	var list: Array=model.s.get(KEY,[])
	if list.size()>=MAX_PROJECTS: return "Close or archive a project before opening another."
	list.append({"method":method_name,"title":title.strip_edges(),"owner":owner.strip_edges(),"case":case_data.duplicate(true),
		"opened_at":int(model.s.minute),"steps":[],"evidence":[],"process":[],"outcome":-1,"closed":false})
	model.s[KEY]=list
	return ""

static func step(model, id: int, name: String, data: Dictionary) -> String:
	var list: Array=model.s.get(KEY,[])
	if id<0 or id>=list.size(): return "Open the project first."
	var p: Dictionary=list[id]
	var m=method(p.method)
	if p.closed: return "This project is closed."
	if name!=m.STEPS[p.steps.size()]: return "The next step is %s." % m.STEPS[p.steps.size()]
	if not safe(data,0): return "The step record is not valid."
	var minute: int=int(model.s.minute)
	# This method's measures come from the floor; a typed "measured" is overwritten.
	if p.method=="standard": data=data.merged({"measured":m.observe(model)},true)
	var error: String=m.check(p,name,data,minute)
	if not error.is_empty(): return error
	p.steps.append({"step":name,"minute":minute,"data":data.duplicate(true)})
	if p.steps.size()==m.STEPS.size():
		p.process=m.score(p)
		p.outcome=m.outcome(p)
		p.closed=true
	return ""

static func link(model, id: int, kind: String, ref: String) -> String:
	var list: Array=model.s.get(KEY,[])
	if id<0 or id>=list.size(): return "Open the project first."
	var p: Dictionary=list[id]
	if kind not in EVIDENCE_KINDS or not Lot.valid_note(ref): return "Link evidence of a known kind with a 1-160 character reference."
	if p.evidence.size()>=MAX_EVIDENCE: return "This project holds %d evidence links already." % MAX_EVIDENCE
	p.evidence.append({"kind":kind,"ref":ref.strip_edges()})
	return ""

## A project passes on its decision process alone: closed, no criterion at 0, total at least PASS_TOTAL of 8.
## A lucky outcome without that process fails; a sound process with bad luck passes.
static func passed(p: Dictionary) -> bool:
	if not p.get("closed",false) or p.process.size()!=4: return false
	var total := 0
	for score in p.process:
		if int(score)<1: return false
		total+=int(score)
	return total>=PASS_TOTAL

static func summary(p: Dictionary) -> String:
	var m=method(p.get("method"))
	var line: String="%s · %s · owner %s · %d/%d steps" % [str(p.get("method")).to_upper(),p.get("title",""),p.get("owner",""),p.get("steps",[]).size(),m.STEPS.size() if m!=null else 0]
	if p.get("closed",false):
		line+=" · process %s = %d/8 (%s) · outcome %d/2" % [",".join(p.process.map(func(s): return str(int(s)))),p.process.reduce(func(a,b): return a+int(b),0),"passed" if passed(p) else "not passed",int(p.outcome)]
	return line

# ---- helpers the methods share -------------------------------------------------------------

static func step_data(p: Dictionary, name: String) -> Dictionary:
	for entry in p.get("steps",[]):
		if entry is Dictionary and entry.get("step")==name and entry.get("data") is Dictionary: return entry.data
	return {}

static func step_minute(p: Dictionary, name: String) -> int:
	for entry in p.get("steps",[]):
		if entry is Dictionary and entry.get("step")==name: return int(entry.get("minute",0))
	return -1

static func num(data: Dictionary, key: String) -> float:
	var v=data.get(key)
	return float(v) if v is int or v is float else 0.0

static func txt(data: Dictionary, key: String) -> String:
	var v=data.get(key)
	return v.strip_edges() if v is String else ""

static func rate(d, n) -> float:
	return float(d)/float(n) if float(n)>0.0 else 0.0

## Lower three-sigma p-chart limit of the baseline rate d/n, for a later sample of at_n units.
static func lower_limit(d, n, at_n) -> float:
	var p: float=rate(d,n)
	return p-3.0*sqrt(p*(1.0-p)/maxf(1.0,float(at_n)))

## Strata are [[name, defects, units], ...]: unique names, 0 <= defects <= units, units > 0.
static func strata_ok(strata) -> bool:
	if not strata is Array or strata.is_empty() or strata.size()>6: return false
	var seen: Dictionary={}
	for row in strata:
		if not row is Array or row.size()!=3 or not row[0] is String or seen.has(row[0]): return false
		if not Units.whole(row[1],0,1000000) or not Units.whole(row[2],1,1000000) or int(row[1])>int(row[2]): return false
		seen[row[0]]=true
	return true

static func totals(strata: Array) -> Array:
	var d := 0
	var n := 0
	for row in strata:
		d+=int(row[1])
		n+=int(row[2])
	return [d,n]

static func same_strata(a: Array, b: Array) -> bool:
	var names_a: Array=a.map(func(r): return r[0])
	var names_b: Array=b.map(func(r): return r[0])
	names_a.sort()
	names_b.sort()
	return names_a==names_b

## The later rate re-weighted to the baseline mix (direct standardisation), so a mix shift is not an improvement.
static func adjusted_rate(base: Array, after: Array) -> float:
	var weights: float=float(totals(base)[1])
	var sum := 0.0
	for row in base:
		for other in after:
			if other[0]==row[0]: sum+=float(row[2])/weights*rate(other[1],other[2])
	return sum

# ---- validation ----------------------------------------------------------------------------

## JSON-safe, bounded step data: short strings, numbers, bools, small arrays and dictionaries.
static func safe(value, depth: int) -> bool:
	if depth>3: return false
	if value is String: return value.length()<=Lot.MAX_NOTE
	if value is bool or value is int or value is float: return true
	if value is Array:
		return value.size()<=8 and value.all(func(v): return safe(v,depth+1))
	if value is Dictionary:
		if value.size()>10: return false
		for key in value:
			if not (key is String or key is StringName) or str(key).length()>32 or not safe(value[key],depth+1): return false
		return true
	return false

static func valid_state(state) -> bool:
	if not state.has(KEY): return true
	var list=state[KEY]
	if not list is Array or list.size()>MAX_PROJECTS: return false
	for p in list:
		if not valid_project(p,int(state.get("minute",0))): return false
	return true

static func valid_project(p, minute: int) -> bool:
	if not p is Dictionary or method(p.get("method"))==null: return false
	var m=method(p.method)
	if not Lot.valid_note(p.get("title")) or not Lot.valid_note(p.get("owner")): return false
	if not Units.whole(p.get("opened_at"),0,minute) or not p.get("case") is Dictionary or not safe(p.case,0): return false
	var steps=p.get("steps")
	if not steps is Array or steps.size()>m.STEPS.size() or not p.get("closed") is bool: return false
	var last: int=int(p.opened_at)
	for i in steps.size():
		var entry=steps[i]
		if not entry is Dictionary or entry.get("step")!=m.STEPS[i] or not Units.whole(entry.get("minute"),last,minute): return false
		if not entry.get("data") is Dictionary or not safe(entry.data,0): return false
		last=int(entry.minute)
	var evidence=p.get("evidence")
	if not evidence is Array or evidence.size()>MAX_EVIDENCE: return false
	for e in evidence:
		if not e is Dictionary or e.get("kind") not in EVIDENCE_KINDS or not Lot.valid_note(e.get("ref")): return false
	if p.closed!=(steps.size()==m.STEPS.size()): return false
	if not p.closed: return p.get("process")==[] and Units.whole(p.get("outcome"),-1,-1)
	# Stored scores must equal the recomputed ones: a save cannot award itself a pass.
	var process=p.get("process")
	var expected: Array=m.score(p)
	if not process is Array or process.size()!=4 or not Units.whole(p.get("outcome"),0,2): return false
	for i in 4:
		if not Units.whole(process[i],0,2) or int(process[i])!=int(expected[i]): return false
	return int(p.outcome)==m.outcome(p)
