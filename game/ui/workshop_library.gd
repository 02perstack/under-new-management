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
## Planned minutes with a group, inside the 30 to 45 minutes a case of Training/Workshop.md: brief, predict, run, debrief.
const PLANNED={"Introductory":30,"Intermediate":40,"Advanced":45}
## The roles of Training/Workshop.md that this case gives something to do: operations and finance always, supply and quality
## when the case has their work. One person can hold more than one role, so this is the most, not the least.
const SUPPLY_WORK=["receiving","supply","warehouse","network","timeline"]
const QUALITY_WORK=["quality_gates","poka_yoke","hazards","safety_incidents","stock_inspection"]

static func roles(file: String) -> Array:
	var catalogue=JSON.parse_string(FileAccess.get_file_as_string("res://Training/curriculum-catalogue.json"))
	for entry in catalogue.cases:
		if entry.scenario==file.get_file()+".json": return entry.tracks
	for pair in [["frontline",FRONTLINE],["executive",EXECUTIVE],["mba",MBA]]:
		if file.get_file() in pair[1]: return [pair[0]]
	return ["manager"]

## {"roles","minutes","group","difficulty","focus"} for one case's scenario data.
static func card(file: String, scenario: Dictionary) -> Dictionary:
	var disruptions: int=0
	for row in scenario.get("stations",[])+scenario.get("workers",[]):
		disruptions+=row.get("outages",[]).size()+row.get("incident_absences",[]).size()+row.get("absences",[]).size()
	var focus: Array=[]
	for pair in FOCUS:
		if scenario.has(pair[0]) and not pair[1] in focus and focus.size()<2: focus.append(pair[1])
	if focus.is_empty(): focus=["Flow and delivery"]
	# One point per order, station, disruption and extra system the learner has to watch.
	var load: int=scenario.get("orders",[]).size()+scenario.get("stations",[]).size()+disruptions*2+FOCUS.filter(func(pair): return scenario.has(pair[0])).size()
	var difficulty: String="Introductory" if load<=9 else ("Intermediate" if load<=15 else "Advanced")
	var need: Array=[0,0,0]
	for order in scenario.get("orders",[]): need[clampi(int(order.get("material",0)),0,2)]+=int(order.get("units",0))
	var short: bool=range(3).any(func(kind): return need[kind]>int(scenario.get("stock",[0,0,0])[kind])) # somebody has to buy
	return {"roles":roles(file),"minutes":PLANNED[difficulty],"group":2+int(short or SUPPLY_WORK.any(func(key): return scenario.has(key)))+int(QUALITY_WORK.any(func(key): return scenario.has(key))),"difficulty":difficulty,"focus":focus}

## The second line of a case in the list. A campaign the player made has no tags of ours (T-117), only its length.
static func facts(info: Dictionary) -> String:
	if info.has("about"): # #1703: a shared case says who looks after it and whether anybody checked it
		return " · ".join([L.t("Shared") if info.shared else L.t("Imported"),L.f("%d min",[int(info.about.minutes)]),
			L.f("checked by %d",[info.checks.size()]) if not info.checks.is_empty() else L.t("not checked"),L.f("Maintainer: %s",[info.maintainer])])
	if info.has("stages"): return L.f("Campaign · %d scenarios",[info.stages])
	return L.f("%d min · up to %d people · %s",[info.minutes,info.group,", ".join(info.focus.slice(0,1).map(func(item): return L.t(item)))]) # the first topic fits one line; all stand below the list

static func summary(info: Dictionary) -> String:
	if info.has("stages"): return ""
	return L.f("Plan %d min with a group of up to %d · %s · Focus: %s · For: %s",[info.minutes,info.group,L.t(info.difficulty),
		", ".join(info.focus.map(func(item): return L.t(item))),", ".join(info.roles.map(func(role): return L.t(ROLE_NAMES.get(role,role))))])

## `search` matches the title, the problem or the focus, in the language shown.
static func matches(title: String, purpose: String, info: Dictionary, search: String, role: String) -> bool:
	if not role.is_empty() and not info.has("stages") and not role in info.roles: return false
	var text: String=" ".join([title,purpose,L.t(title),L.t(purpose),summary(info),facts(info) if info.has("about") else ""]).to_lower()
	for word in search.to_lower().split(" ",false):
		if not text.contains(word): return false
	return true
