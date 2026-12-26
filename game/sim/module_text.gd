extends RefCounted
## Text in method-module data is either a plain English string or {"en": ..., "es": ...}. The simulation never reads
## the player's language: callers pass "en" or "es" (UI code passes "es" when the Spanish locale is selected).
## A missing Spanish value falls back to English, and module_issue() in method_module.gd reports it as a gap.
const LANGS=["en","es"]

static func pick(value, lang: String="en") -> String:
	if value is Dictionary: return str(value.get(lang,value.get("en","")))
	return str(int(value)) if value is float and value==floorf(value) else str(value) # JSON reads 30 as 30.0

## True when a text has both languages (a plain string counts as English only).
static func has_both(value) -> bool:
	return value is Dictionary and str(value.get("en","")).strip_edges()!="" and str(value.get("es","")).strip_edges()!=""

static func has_english(value) -> bool:
	return (value is String and value.strip_edges()!="") or (value is Dictionary and str(value.get("en","")).strip_edges()!="")

## The places of `count` answers in a mixed order. The same key always gives the same order, so a list stands still while it is read;
## callers put the number of tries in the key, so the next try has another order.
static func mixed(count: int, key: Array) -> Array:
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(key)
	var out: Array=range(count)
	for i in range(count-1,0,-1):
		var j: int=rng.randi_range(0,i)
		var held=out[i]
		out[i]=out[j]
		out[j]=held
	return out
