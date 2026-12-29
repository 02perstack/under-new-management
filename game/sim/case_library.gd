extends RefCounted
## #1703: the cases that people share. Each is one pack in Training/library with an `about` part: its setting, how long it takes, its
## licence and who looks after it (#1716: and who took part in writing it, in the words each of them chose). Who has checked a case never
## stands in the pack itself, because its author wrote that; it stands in checks.json, beside a digest, so a changed case needs a new check.
const Pack=preload("res://game/sim/content_pack.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const FOLDER="res://Training/library"
const CHECKS="checks.json"
## Proposed, waiting for the owner (#1703): licences that let everybody play, change and pass on a case, for any purpose.
const LICENCES={"MIT":"MIT","CC-BY-4.0":"Creative Commons Attribution 4.0","CC0-1.0":"Creative Commons Zero 1.0"}
const LONGEST_RUN=1440 # minutes of a shift that the check plays

static var _shared=null

## The packs that come with the game, in the order of their names; a damaged one is left out here and fails the project's own check.
static func shared() -> Array:
	if _shared==null:
		_shared=[]
		for file in files():
			var checked: Dictionary=Pack.parse(FileAccess.get_file_as_string(FOLDER.path_join(file)))
			if checked.has("pack") and checked.pack.has("about"): _shared.append(checked.pack)
	return _shared

static func files() -> Array:
	return Array(DirAccess.get_files_at(FOLDER)).filter(func(file): return file.ends_with(".json") and file!=CHECKS)

## What the player can start: the installed packs, then the shared ones that no installed pack replaces.
static func available() -> Array:
	var installed: Array=Pack.load_installed().packs
	return installed+shared().filter(func(pack): return not installed.any(func(own): return own.id==pack.id))

## A case that somebody saved as one scenario file, as a pack that can be shared.
static func of_scenario(scenario: Dictionary) -> Dictionary:
	var pack: Dictionary=Pack.PlayerCampaign.make(scenario.name,[{"name":scenario.name,"scenario":scenario}],available().map(func(row): return row.id))
	pack.erase("campaign") # a campaign needs two scenarios
	pack.version=1
	return pack

static func is_shared(pack: Dictionary) -> bool:
	return shared().any(func(row): return row.id==pack.id and digest(row)==digest(pack))

static func digest(pack: Dictionary) -> String:
	return Pack.PlayerCampaign.digest(pack)

## The people who checked this pack as it is now: [{"id","digest","name","did","on"}]. Entries are written by the maintainer, by hand.
static func checks(pack: Dictionary, rows=null) -> Array:
	if rows==null: rows=JSON.parse_string(FileAccess.get_file_as_string(FOLDER.path_join(CHECKS))).checks
	return rows.filter(func(row): return row.id==pack.id and row.digest==digest(pack))

## Everything that keeps a pack out of the shared library: [{"text","detail"?}], empty when the automatic check passes. A person still
## has to read the case: this finds what a computer can find.
static func problems(pack: Dictionary) -> Array:
	var found: Array=[]
	if not pack.has("about"): found.append({"text":"It does not say its setting, licence and maintainer yet."})
	var address: String=contact(pack)
	if not address.is_empty(): found.append({"text":"It holds an address: %s. A shared case is public, so leave out ways to reach somebody.","detail":address})
	for entry in pack.scenarios:
		var model=Scenario.parse(JSON.stringify(entry.scenario)).model
		for minute in mini(int(model.s.workplace.get("run_minutes",Scenario.Model.SHIFT_LENGTH)),LONGEST_RUN): model.tick()
		if not model.validate_state(): found.append({"text":"The scenario %s cannot be played to its end.","detail":entry.name})
	return found

## The first text with an e-mail or web address, or "".
static func contact(value) -> String:
	if value is Dictionary or value is Array:
		for item in (value.values() if value is Dictionary else value):
			var found: String=contact(item)
			if not found.is_empty(): return found
	elif value is String:
		for word in value.replace("\n"," ").split(" ",false):
			if word.contains("@") and word.contains(".") or word.to_lower().begins_with("www."): return word
	return ""
