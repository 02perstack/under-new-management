extends RefCounted
## ACC-305 (#234): 8D = containment first, then a verified cause AND escape point. D3 containment must exist
## before any cause step (steps are ordered) and is judged against the affected quantity from D2. D4 needs
## separate occurrence and escape causes. D6 verifies in a DECLARED LATER WINDOW (review_from after D5, counts
## from window_start); a truncated history is not success. Closure must follow the verification.
## Notes reuse lot_corrective_action.gd's note rule; NCR custody stays in quality_gates.gd (link the NCR id).

const R=preload("res://game/sim/project_record.gd")
const Lot=preload("res://game/sim/lot_corrective_action.gd")
const STEPS=["d1_team","d2_problem","d3_containment","d4_cause","d5_correction","d6_verify","d7_prevent","d8_close"]
const CRITERIA=["Proportionate containment","Occurrence and escape causes","Verification window","Prevention and closure decision"]
const MIN_WINDOW=20

static func check(p: Dictionary, name: String, data: Dictionary, minute: int) -> String:
	match name:
		"d1_team":
			var team=data.get("team")
			if not team is Array or team.size()<2 or not team.all(func(t): return Lot.valid_note(t)) or R.txt(data,"leader").is_empty(): return "Name a team of at least two and a leader."
		"d2_problem":
			if R.txt(data,"ncr").is_empty() or R.txt(data,"problem").is_empty() or R.num(data,"affected")<=0.0: return "Link the NCR, describe the problem and count the affected units."
		"d3_containment":
			if R.num(data,"contained")<0.0 or not data.has("contained") or R.txt(data,"hold").is_empty(): return "Record the hold and the units contained."
		"d4_cause":
			if R.txt(data,"occurrence").is_empty() or R.txt(data,"escape").is_empty(): return "Give why it happened and why it escaped."
		"d5_correction":
			if R.txt(data,"action").is_empty() or R.txt(data,"command").is_empty(): return "Name the permanent action and the game command that makes it."
		"d6_verify":
			var n: int=int(R.num(data,"n"))
			if n<=0 or R.num(data,"fails")<0.0 or R.num(data,"fails")>n or data.get("truncated") is not bool: return "Record the window's tests, failures and whether history was truncated."
			if R.num(data,"review_from")<=R.step_minute(p,"d5_correction") or R.num(data,"window_start")<R.num(data,"review_from") or minute<R.num(data,"window_start"): return "Verify in a declared window that starts after the correction."
		"d7_prevent":
			var spread=data.get("spread")
			if R.txt(data,"prevent").is_empty() or not spread is Array or spread.is_empty(): return "Say how recurrence is prevented and where else it could spread."
		"d8_close":
			if data.get("decision") not in ["close","keep_open"]: return "Close or keep open."
	return ""

static func verified(p: Dictionary) -> bool:
	var v: Dictionary=R.step_data(p,"d6_verify")
	return int(R.num(v,"n"))>=MIN_WINDOW and not v.get("truncated",true) and R.num(v,"fails")==0.0

static func score(p: Dictionary) -> Array:
	var affected: float=R.num(R.step_data(p,"d2_problem"),"affected")
	var contained: float=R.num(R.step_data(p,"d3_containment"),"contained")
	var contain := 2 if contained>=affected else (1 if contained>0.0 else 0)
	var cause: Dictionary=R.step_data(p,"d4_cause")
	var occ: String=R.txt(cause,"occurrence").to_lower()
	var esc: String=R.txt(cause,"escape").to_lower()
	var causes := 2 if not occ.is_empty() and not esc.is_empty() and occ!=esc else (1 if (occ.is_empty())!=(esc.is_empty()) else 0)
	var v: Dictionary=R.step_data(p,"d6_verify")
	var window := 2 if int(R.num(v,"n"))>=MIN_WINDOW and not v.get("truncated",true) else (1 if int(R.num(v,"n"))>=MIN_WINDOW/2 else 0)
	var closure := 0
	var prevent: Dictionary=R.step_data(p,"d7_prevent")
	if not R.txt(prevent,"prevent").is_empty() and prevent.get("spread",[]) is Array and not prevent.get("spread",[]).is_empty(): closure+=1
	if (R.step_data(p,"d8_close").get("decision")=="close")==verified(p): closure+=1
	return [contain,causes,window,closure]

## 2 = verified clean in a valid window; 1 = at most one failure in the window; 0 otherwise.
static func outcome(p: Dictionary) -> int:
	var v: Dictionary=R.step_data(p,"d6_verify")
	return 2 if verified(p) else (1 if R.num(v,"fails")<=1.0 else 0)
