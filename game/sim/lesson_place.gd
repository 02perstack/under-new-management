extends RefCounted
## #1689: where the learner stopped in a lesson, a case file, a role day or a dilemma. It is written after every decision to a
## small file of its own, because a lesson opened from the menu belongs to no saved factory. Only unfinished work is here; what is
## finished goes to the learner record. Data: {"version", "places": {"<kind>/<id>": {"of": hash of the lesson, ...}}}, the latest last.
const Session=preload("res://game/sim/market_session.gd")
const FOLDER="user://"
const NAME="lesson_place.save"
const KEPT=8

static func read() -> Dictionary:
	for name in [NAME,NAME+".backup"]: # a cut while the file is written costs one decision and not the lesson
		var found=Session.read(FOLDER+name)
		if found!=null and found.get("places") is Dictionary: return found.places
	return {}

static func write(places: Dictionary) -> String:
	if Session.read(FOLDER+NAME)!=null: DirAccess.copy_absolute(FOLDER+NAME,FOLDER+NAME+".backup")
	var store=Session.new()
	store.folder=FOLDER
	return "" if store.write(NAME,{"version":Session.VERSION,"places":places}) else "Your place in this lesson could not be saved. Check free disk space."

## `content` is the lesson itself. Returns "" or what to tell the player.
static func keep(key: String, content, place: Dictionary) -> String:
	var all: Dictionary=read()
	all.erase(key)
	all[key]=place.merged({"of":hash(content)})
	while all.size()>KEPT: all.erase(all.keys()[0])
	return write(all)

## The place in this lesson, {} when there is none or when the lesson has changed since.
static func at(key: String, content) -> Dictionary:
	var place=read().get(key,{})
	return place if place is Dictionary and place.get("of")==hash(content) else {}

## The file of a learner who has left this computer.
static func aside(learner: String) -> String: return FOLDER+"lesson_place_%s.save" % learner.sha256_text().left(16)

## The places belong to the learner who left them: the next one on this computer starts without any, and nothing is deleted.
static func set_aside(learner: String) -> void:
	for ending in ["",".backup"]:
		if FileAccess.file_exists(FOLDER+NAME+ending): DirAccess.rename_absolute(FOLDER+NAME+ending,aside(learner)+ending)

static func drop(key: String) -> void:
	var all: Dictionary=read()
	if all.erase(key): write(all)
