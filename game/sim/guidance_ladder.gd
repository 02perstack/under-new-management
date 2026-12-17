extends RefCounted
## #434 Stage 56: the same diagnosis task across three shifts with less help each time. An authored case may carry
## "guidance":{"level":1..3,"evidence":"…","question":"…","hints":["…"]}. Level 1 names the evidence source, level 2
## offers an optional question, level 3 shows neither and gives hints only on request; every hint taken is counted
## and goes into the learner record as hints_used. Nothing here picks the answer: the case keeps its own gates.

const Units=preload("res://game/sim/units.gd")

const KEY="guidance"
const EVIDENCE=1
const QUESTION=2
const ON_REQUEST=3
const TEXT_LIMIT=240
const HINT_LIMIT=5

## The record for state, or {} when the authored case has no valid guidance block.
static func from_case(authored) -> Dictionary:
	if not authored is Dictionary or not authored.get(KEY) is Dictionary: return {}
	var g: Dictionary=authored[KEY]
	var record={"level":g.get("level"),"evidence":g.get("evidence",""),"question":g.get("question",""),"hints":g.get("hints",[]),"used":0}
	if g.has("always"): record.always=g.always
	return record if valid_record(record) else {}

static func valid_record(g) -> bool:
	if not g is Dictionary or not Units.whole(g.get("level"),EVIDENCE,ON_REQUEST) or not g.get("always",false) is bool: return false
	for k in ["evidence","question"]:
		if not g.get(k) is String or g[k].length()>TEXT_LIMIT: return false
	var hints=g.get("hints")
	if not hints is Array or hints.size()>HINT_LIMIT or not hints.all(func(h): return h is String and not h.is_empty() and h.length()<=TEXT_LIMIT): return false
	return Units.whole(g.get("used"),0,hints.size())

static func valid_state(state: Dictionary) -> bool:
	return not state.has(KEY) or valid_record(state[KEY])

static func level(state: Dictionary) -> int:
	return int(state.get(KEY,{}).get("level",0))

## What the card shows before any request: the evidence source at level 1, the optional question at 1 and 2.
static func prompt(state: Dictionary) -> String:
	var g: Dictionary=state.get(KEY,{})
	match level(state):
		EVIDENCE: return "%s\n%s" % [g.evidence,g.question] if not g.question.is_empty() else g.evidence
		QUESTION: return g.question
	return ""

## Hints are given on request at level 3, and at any level when the case says help is always available.
static func hints_left(state: Dictionary) -> int:
	if level(state)!=ON_REQUEST and not state.get(KEY,{}).get("always",false): return 0
	return state[KEY].hints.size()-int(state[KEY].used)

## Reveals the next hint and counts it; "" when none is left.
static func take_hint(state: Dictionary) -> String:
	if hints_left(state)<=0: return ""
	var g: Dictionary=state[KEY]
	g.used=int(g.used)+1
	return g.hints[g.used-1]

static func hints_used(state: Dictionary) -> int:
	return int(state.get(KEY,{}).get("used",0))

static func shown_hints(state: Dictionary) -> Array:
	var g: Dictionary=state.get(KEY,{})
	return g.get("hints",[]).slice(0,int(g.get("used",0)))
