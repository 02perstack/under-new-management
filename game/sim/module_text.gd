extends RefCounted
## Text in method-module data is either a plain English string or {"en": ..., "es": ...}. The simulation never reads
## the player's language: callers pass "en" or "es" (UI code passes "es" when the Spanish locale is selected).
## A missing Spanish value falls back to English, and module_issue() in method_module.gd reports it as a gap.
const LANGS=["en","es"]

static func pick(value, lang: String="en") -> String:
	if value is Dictionary: return str(value.get(lang,value.get("en","")))
	return str(value)

## True when a text has both languages (a plain string counts as English only).
static func has_both(value) -> bool:
	return value is Dictionary and str(value.get("en","")).strip_edges()!="" and str(value.get("es","")).strip_edges()!=""

static func has_english(value) -> bool:
	return (value is String and value.strip_edges()!="") or (value is Dictionary and str(value.get("en","")).strip_edges()!="")
