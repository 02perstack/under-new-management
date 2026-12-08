extends RefCounted
## Optional end-of-shift reflection (#216). Lives in the optional state section `reflection`; a save without it is
## unchanged. Nothing in scoring, goals or reports reads it, and the text is saved locally only.

const LIMIT=280

static func valid(state: Dictionary) -> bool:
	if not state.has("reflection"): return true
	var record=state.reflection
	return record is Dictionary and record.get("text") is String and record.text.length()<=LIMIT and not record.text.is_empty() \
		and (record.get("minute") is int or record.get("minute") is float) and float(record.minute)>=0

## Returns "" when stored, otherwise the reason.
static func record(model, text: String) -> String:
	text=text.strip_edges()
	if text.is_empty(): return "Write a reflection, or close this window to skip it."
	if text.length()>LIMIT: return "Keep the reflection to 280 characters or fewer."
	model.set_record("reflection",{"text":text,"minute":int(model.s.minute)})
	return ""

## Only for a trainer-run workshop exercise at shift end with the trainer's switch on; sandbox and ordinary play are never asked.
static func offered(model) -> bool:
	return model.shift_ended() and not model.is_sandbox() and model.s.has("workshop_guide") and model.s.workshop_guide.get("reflection_on",false)

## The trainer's switch lives in the guide record; off by default so a workshop run alone never prompts.
static func set_enabled(model, on: bool) -> void:
	if model.s.has("workshop_guide"): model.s.workshop_guide.reflection_on=on
