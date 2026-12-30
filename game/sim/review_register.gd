extends RefCounted
## Epic #1488: the one place where a review by a qualified person is recorded, game/data/reviews.json. The game says "reviewed" only
## when the newest record for a lesson approves it and the lesson is still the text that was read. Code never writes a record.
## harness/reviews.py reads the file the same way and refuses one without a name, a job and a date.

const L=preload("res://game/ui/localization.gd")
const LegalBasis=preload("res://game/sim/safety_basis.gd")
const FILE="res://game/data/reviews.json"
const NOT_READ=["review","basis","challenges","run","places"] # what a reviewer does not judge, so it does not end a review; `places` holds other versions

## Replaced by tests only.
static var records: Array=_read()

## #1533: a group that needs reviewed content closes every hazard lesson without a signature. shell.gd reads it from the settings.
static var only: bool=false

static func _read() -> Array:
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return parsed.reviews if parsed is Dictionary and parsed.get("reviews") is Array else []

## Changes with anything in a lesson that a reviewer judges. The same as in harness/reviews.py; both tests hold one fixed value.
static func digest(entry: Dictionary) -> String:
	var parts: PackedStringArray=[]
	var judged: Dictionary=entry.duplicate()
	for key in NOT_READ: judged.erase(key)
	_add(judged,parts)
	return "\n".join(parts).sha256_text().left(16)

static func _add(value, parts: PackedStringArray) -> void:
	if value is Dictionary:
		var keys: Array=value.keys()
		keys.sort()
		for key in keys:
			parts.append(str(key))
			_add(value[key],parts)
	elif value is Array: for part in value: _add(part,parts)
	elif value is float or value is int: parts.append("%.4f" % value)
	else: parts.append("" if value==null else str(value))

## The record that lets the game call this lesson reviewed, {} while it is a draft. A hazard lesson is signed for each place apart,
## so an approval in one country never counts in another.
static func signed(subject: String, entry: Dictionary, place: String="") -> Dictionary:
	var mine: Array=records.filter(func(record): return record.get("subject","")==subject and str(record.get("place",""))==place)
	if mine.is_empty(): return {}
	var last: Dictionary=mine.back()
	for key in ["reviewer","job","date"]: if str(last.get(key,"")).strip_edges().is_empty(): return {}
	if last.get("verdict","")!="approved" or last.get("digest","")!=digest(LegalBasis.version_for(entry,place)): return {}
	return {} if LegalBasis.needs_review(place,int(last.get("place_version",0))) else last

## Who reviewed the lesson, or `draft`: the words this screen shows while nobody has.
static func line(subject: String, entry: Dictionary, draft: String, place: String="") -> String:
	var record: Dictionary=signed(subject,entry,place)
	return draft if record.is_empty() else L.f("Reviewed by %s, %s, on %s.",[record.reviewer,record.job,record.date])

## #1541: the place whose version of a lesson the learner reads: their own when one is written or signed for it, else the one the
## lesson has, which is the general one for most. Never the version of another country in its stead.
static func place_for(subject: String, entry: Dictionary) -> String:
	var here: String=LegalBasis.here
	if not here.is_empty() and (entry.get("places",{}).has(here) or not signed(subject,entry,here).is_empty()): return here
	return str(entry.get("place","generic"))

## What the place means for this learner, in one plain sentence.
static func place_line(subject: String, entry: Dictionary) -> String:
	var shown: String=place_for(subject,entry)
	var here: String=LegalBasis.here
	if shown==here: return L.f("This version is for: %s.",[L.t(LegalBasis.PROFILES[here].title)])
	if shown!="generic": return L.f("This lesson is written for one place only: %s. The law where you work may say something else.",[L.t(LegalBasis.profile(shown).get("title",shown))])
	if here.is_empty(): return L.t("This is the general version. The law where you work may say something else. Say where you work under Settings.")
	if not LegalBasis.supported(here): return L.t("There is no version of this lesson for the place where you work. This is the general version, and the law there may say something else. Ask somebody who knows it.")
	return L.f("There is no version of this lesson for %s. This is the general version, and the law there may say something else. Ask somebody who knows it.",[L.t(LegalBasis.PROFILES[here].title)])

## The label of a lesson that rests on a place: who signed the version on the screen, or `draft`.
static func status(subject: String, entry: Dictionary, draft: String) -> String:
	return line(subject,entry,draft,place_for(subject,entry))

## #1541: every place this lesson was ever read for: {place: "signed", "changed" since then, or "not approved"}.
static func places(subject: String, entry: Dictionary) -> Dictionary:
	var out: Dictionary={}
	for record in records:
		if record.get("subject","")!=subject: continue
		var place: String=str(record.get("place",""))
		out[place]="signed" if not signed(subject,entry,place).is_empty() else "changed" if record.get("verdict","")=="approved" else "not approved"
	return out
