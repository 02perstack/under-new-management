extends RefCounted

const MAX_NOTE=160

## PX-076 (sweep): an optional accountable owner and follow-up measure. Older
## records without them stay valid; when present each is a short note.
static func start(lot: Dictionary, action: String, minute: int, next_shift: int, owner: String="", measure: String="") -> String:
	if not lot.get("simulated_sample_failed",false) and lot.get("sample_review",{}).get("failures",0)==0:
		return "Record a failed lot check before opening a corrective action."
	if lot.has("corrective_action"): return "This lot already has a corrective action."
	action=action.strip_edges()
	if action.is_empty() or action.length()>MAX_NOTE: return "Describe the corrective action in 1–160 characters."
	owner=owner.strip_edges()
	measure=measure.strip_edges()
	if owner.length()>MAX_NOTE or measure.length()>MAX_NOTE: return "Keep the owner and follow-up measure within 160 characters."
	lot.corrective_action={"action":action,"opened_at":minute,"review_from":next_shift,"reviews":[]}
	if not owner.is_empty(): lot.corrective_action.owner=owner
	if not measure.is_empty(): lot.corrective_action.measure=measure
	return ""

## Assign or change the owner and follow-up measure of an open action.
static func assign(lot: Dictionary, owner: String, measure: String) -> String:
	var record: Dictionary=lot.get("corrective_action",{})
	if record.is_empty(): return "Open a corrective action first."
	if not record.reviews.is_empty() and record.reviews[-1].effective: return "This action is already verified."
	owner=owner.strip_edges()
	measure=measure.strip_edges()
	if not valid_note(owner): return "Name the owner in 1–160 characters."
	if not valid_note(measure): return "Describe the follow-up measure in 1–160 characters."
	record.owner=owner
	record.measure=measure
	return ""

## Reopen a verified action when later evidence shows it no longer holds.
static func reopen(lot: Dictionary, evidence: String, minute: int, next_shift: int) -> String:
	var record: Dictionary=lot.get("corrective_action",{})
	if record.is_empty(): return "Open a corrective action first."
	var reviews: Array=record.reviews
	if reviews.is_empty() or not reviews[-1].effective: return "Only a verified action can be reopened."
	if reopened_after_review(record)==reviews.size(): return "This action is already reopened."
	if reviews[-1].minute>=minute: return "Advance time before reopening the action."
	evidence=evidence.strip_edges()
	if not valid_note(evidence): return "Describe the evidence in 1–160 characters."
	var history: Array=record.get("reopened",[])
	history.append({"minute":minute,"evidence":evidence,"after_review":reviews.size()})
	record.reopened=history
	record.review_from=maxi(next_shift,minute+1)
	return ""

## Summary used by reports: state, owner, measure and the review count.
static func summary(lot: Dictionary) -> Dictionary:
	var record: Dictionary=lot.get("corrective_action",{})
	if record.is_empty(): return {"state":"none"}
	var reviews: Array=record.reviews
	var state="awaiting_review"
	if not reviews.is_empty(): state="verified" if reviews[-1].effective else "needs_work"
	if state=="verified" and reopened_after_review(record)==reviews.size(): state="reopened"
	return {"state":state,"owner":record.get("owner",""),"measure":record.get("measure",""),"reviews":reviews.size(),"review_from":record.review_from,"reopened":record.get("reopened",[]).size()}

static func review(lot: Dictionary, evidence: String, effective: bool, minute: int) -> String:
	var record: Dictionary=lot.get("corrective_action",{})
	if record.is_empty(): return "Open a corrective action first."
	if minute<record.review_from: return "Review the action in a later shift."
	var reviews: Array=record.reviews
	var reopened_after: int=reopened_after_review(record)
	if not reviews.is_empty() and reviews[-1].effective and reopened_after<reviews.size(): return "This action already has a successful review."
	if not reviews.is_empty() and reviews[-1].minute==minute: return "Advance time before recording another review."
	evidence=evidence.strip_edges()
	if evidence.is_empty() or evidence.length()>MAX_NOTE: return "Describe the evidence in 1–160 characters."
	reviews.append({"minute":minute,"effective":effective,"evidence":evidence})
	return ""

static func valid(value, minute: int) -> bool:
	if not value is Dictionary: return false
	if not valid_note(value.get("action")) or not whole_minute(value.get("opened_at"),0,minute): return false
	if not whole_minute(value.get("review_from"),value.opened_at+1,2147483647): return false
	for key in ["owner","measure"]:
		if value.has(key) and not valid_note(value[key]): return false
	var reviews=value.get("reviews")
	if not reviews is Array: return false
	var reopened=value.get("reopened",[])
	if not reopened is Array: return false
	var reopen_at: Dictionary={}
	for entry in reopened:
		if not entry is Dictionary or not valid_note(entry.get("evidence")) or not whole_minute(entry.get("minute"),0,minute): return false
		if not whole_minute(entry.get("after_review"),1,reviews.size()) or reopen_at.has(entry.after_review): return false
		reopen_at[entry.after_review]=entry.minute
	var next_minute: int=value.opened_at+1 if not reopened.is_empty() else value.review_from
	var closed=false
	var index=0
	for check in reviews:
		if closed or not check is Dictionary or not whole_minute(check.get("minute"),next_minute,minute): return false
		if not check.get("effective") is bool or not valid_note(check.get("evidence")): return false
		index+=1
		next_minute=check.minute+1
		closed=check.effective
		if reopen_at.has(index):
			if not closed or reopen_at[index]<next_minute: return false
			next_minute=reopen_at[index]+1
			closed=false
	return true

static func valid_note(value) -> bool:
	return value is String and not value.strip_edges().is_empty() and value.length()<=MAX_NOTE

static func whole_minute(value, minimum: int, maximum: int) -> bool:
	return value is int and value>=minimum and value<=maximum

static func reopened_after_review(record: Dictionary) -> int:
	var history: Array=record.get("reopened",[])
	return -1 if history.is_empty() else int(history[-1].get("after_review",-1))
