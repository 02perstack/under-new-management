extends RefCounted
## The parts a builder placed last, the newest first, for the site designer and the running floor (#1901). They are kept
## with the view settings and never in a plan. A part is the name of a machine, "kind0" and so on for a plain station,
## or "saved:" and the name of a saved group. A card on a shelf carries its part as the meta "part".
const PATH="user://view_settings.cfg"
const MOST=6

static func list() -> Array:
	var settings=ConfigFile.new()
	settings.load(PATH)
	var used=settings.get_value("build","used",[])
	return used.filter(func(part): return part is String) if used is Array else []

static func add(part: String) -> void:
	var settings=ConfigFile.new()
	settings.load(PATH)
	settings.set_value("build","used",([part]+list().filter(func(other): return other!=part)).slice(0,MOST))
	settings.save(PATH)

static func of(station: Dictionary) -> String: return str(station.get("name","kind%d" % int(station.kind)))

## Moves the cards of these parts to place `at` of their row. Returns how many there are.
static func to_front(row: Container, at: int=0) -> int:
	var moved: int=0
	for part in list():
		for card in row.get_children():
			if str(card.get_meta("part",""))!=part: continue
			row.move_child(card,at+moved)
			moved+=1
	return moved
