extends RefCounted
## PX-018: what a library card says before a case is launched, and the search and role filter over the cards.
## Duration, difficulty and focus are read from the case file itself, so imported packs get them too.
const L=preload("res://game/ui/localization.gd")

const ROLES=["frontline","manager","executive","mba"]
const ROLE_NAMES={"frontline":"Frontline","manager":"Manager","executive":"Executive","mba":"MBA"}
## Cases outside the curriculum catalogue: anything not listed here is a manager case.
const FRONTLINE=["belt-clearance","changeover-floor","parts-at-the-bench","night-shift-fabrication","fit-check"]
const EXECUTIVE=["cash-commitment","live-regional-network","regional-supply-relay","heavy-equipment-reference"]
const MBA=["wrong-bottleneck","tempting-upgrade"]
## [scenario section, focus]: the first sections present name the focus.
const FOCUS=[["quality_gates","Quality"],["poka_yoke","Quality"],["hazards","Safety"],["network","Supply network"],["shipping","Shipping and docks"],
	["receiving","Receiving and stock"],["supply","Purchasing"],["warehouse","Warehouse"],["fleet","Material handling"],["workers","People and cover"]]
## Simulated minutes played per real minute at normal speed (main.gd SECONDS_PER_TICK = 0.3).
const MINUTES_PER_REAL_MINUTE=200.0

static func roles(file: String) -> Array:
	var catalogue=JSON.parse_string(FileAccess.get_file_as_string("res://Training/curriculum-catalogue.json"))
	for entry in catalogue.cases:
		if entry.scenario==file.get_file()+".json": return entry.tracks
	for pair in [["frontline",FRONTLINE],["executive",EXECUTIVE],["mba",MBA]]:
		if file.get_file() in pair[1]: return [pair[0]]
	return ["manager"]

## {"roles","minutes","difficulty","focus"} for one case's scenario data.
static func card(file: String, scenario: Dictionary) -> Dictionary:
	var close: int=0
	for order in scenario.get("orders",[]): close=maxi(close,int(order.get("due",0)))
	var disruptions: int=0
	for row in scenario.get("stations",[])+scenario.get("workers",[]):
		disruptions+=row.get("outages",[]).size()+row.get("incident_absences",[]).size()+row.get("absences",[]).size()
	var focus: Array=[]
	for pair in FOCUS:
		if scenario.has(pair[0]) and not pair[1] in focus and focus.size()<2: focus.append(pair[1])
	if focus.is_empty(): focus=["Flow and delivery"]
	# One point per order, station, disruption and extra system the learner has to watch.
	var load: int=scenario.get("orders",[]).size()+scenario.get("stations",[]).size()+disruptions*2+FOCUS.filter(func(pair): return scenario.has(pair[0])).size()
	return {"roles":roles(file),"minutes":maxi(1,ceili(close/MINUTES_PER_REAL_MINUTE)),
		"difficulty":"Introductory" if load<=9 else ("Intermediate" if load<=15 else "Advanced"),"focus":focus}

static func summary(info: Dictionary) -> String:
	return L.f("About %d min of running time · %s · Focus: %s · For: %s",[info.minutes,L.t(info.difficulty),
		", ".join(info.focus.map(func(item): return L.t(item))),", ".join(info.roles.map(func(role): return L.t(ROLE_NAMES.get(role,role))))])

## `search` matches the title, the problem or the focus, in the language shown.
static func matches(title: String, purpose: String, info: Dictionary, search: String, role: String) -> bool:
	if not role.is_empty() and not role in info.roles: return false
	var text: String=" ".join([title,purpose,L.t(title),L.t(purpose),summary(info)]).to_lower()
	for word in search.to_lower().split(" ",false):
		if not text.contains(word): return false
	return true
