extends RefCounted
## #1750: the moments of a shift that are worth talking about, because the groups chose differently there (or all the same, and
## nobody said why). `choices` reads one finished shift against its unchanged Ghost; `suggest` compares the groups.

const L=preload("res://game/ui/localization.gd")
const Report=preload("res://game/sim/experiment_report.gd")
const COUNT=3
const FIRST_ORDERS=3
## In the order in which they are taken when two moments differ as much. `ask` opens the talk.
const TOPICS=[
	{"id":"orders","label":"Which orders were started first","ask":"Why this order first, and which promise had to wait for it?"},
	{"id":"machines","label":"What was changed on the floor","ask":"What did you see on the floor that made you change it, or leave it?"},
	{"id":"people","label":"Who was trained or hired","ask":"What did you expect from it, and who had to do more in the meantime?"},
	{"id":"buying","label":"What was bought","ask":"What did you know about the stock at that minute, and what did you guess?"},
	{"id":"limit","label":"How much work was on the floor at once","ask":"What would have happened with half as much work on the floor?"},
	{"id":"policy","label":"Whose order went first in the queue","ask":"Which customer paid for this rule, and would you tell them so?"},
	{"id":"quality","label":"When work was held for quality","ask":"What would have left the building without it, and what did it cost?"}]

## {topic id: {"text", "minute", "event"}}. `minute` is -1 when the log does not say when; `event` is the row that shows it on the floor.
static func choices(model, ghost) -> Dictionary:
	var rows: Array=Report.event_timeline(model)
	var first=func(test: Callable) -> Dictionary:
		for row in rows: if test.call(str(row.text)): return row
		return {}
	var out:={}
	var add=func(id: String, text: String, event: Dictionary, minute: int=-1): out[id]={"text":text,"event":event,"minute":int(event.get("minute",minute))}
	var started: Array=model.s.jobs.filter(func(job): return int(job.started)>=0 and not job.has("component_for"))
	started.sort_custom(func(a,b): return int(a.id)<int(b.id) if int(a.started)==int(b.started) else int(a.started)<int(b.started))
	var released: Array=[] if started.is_empty() else rows.filter(func(row): return row.order==int(started[0].id) and row.text=="Released to production.")
	add.call("orders",L.t("No order was started.") if started.is_empty() else L.f("First: %s",", ".join(started.slice(0,FIRST_ORDERS).map(func(job): return L.job(job.name)))),
		{} if released.is_empty() else released[0],-1 if started.is_empty() else int(started[0].started))
	var floor_changes: Array=[]
	for kind in model.TYPES.size():
		var more: int=model.s.stations.filter(func(st): return int(st.kind)==kind).size()-ghost.s.stations.filter(func(st): return int(st.kind)==kind).size()
		if more!=0: floor_changes.append("%+d %s" % [more,L.t(model.TYPES[kind])])
	var moved: int=0
	for index in mini(model.s.stations.size(),ghost.s.stations.size()): moved+=int(model.s.stations[index].kind==ghost.s.stations[index].kind and model.s.stations[index].cell!=ghost.s.stations[index].cell)
	if moved>0: floor_changes.append(L.f("machines moved: %d",[moved]))
	add.call("machines",L.t("The floor stayed as it was.") if floor_changes.is_empty() else ", ".join(floor_changes),first.call(func(text): return text.begins_with("Installed ") or text.begins_with("Relocated station")))
	var people: Array=[]
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		if index>=ghost.s.workers.size(): people.append(L.f("%s was hired",[worker.name]))
		else:
			var learned: Array=worker.skills.filter(func(kind): return not kind in ghost.s.workers[index].skills)
			if int(worker.get("training",0))>0 and int(ghost.s.workers[index].get("training",0))==0: learned.append(worker.train_kind)
			if not learned.is_empty(): people.append("%s: %s" % [worker.name,", ".join(learned.map(func(kind): return L.t(model.TYPES[int(kind)])))])
	add.call("people",L.t("Nobody was trained or hired.") if people.is_empty() else ", ".join(people),first.call(func(text): return text.contains(" begins ") and text.ends_with(" training.")))
	var spent: int=int(model.s.get("supply",{}).get("spend",0))
	add.call("buying",L.t("No material was bought.") if spent==0 else L.f("Material for %s",[L.money(spent)]),first.call(func(text): return model.SUPPLIERS.any(func(supplier): return text.begins_with(str(supplier.name)+": "))))
	add.call("limit",L.f("Up to %d orders at once",[int(model.s.cap)]),{})
	add.call("policy",L.t("The highest value first") if model.s.policy=="High value" else L.t("The earliest promise first"),{})
	var held: bool=model.s.get("quality_hold",false) or model.s.get("quality_standard",false) or int(model.s.get("quality_review_due",0))>0 or model.s.get("supply",{}).get("lots",[]).any(func(lot): return lot.get("held",false))
	add.call("quality",L.t("Work was held and checked.") if held else L.t("Nothing was held."),first.call(func(text): return text.begins_with("Assembly setup review started") or (text.begins_with("Material lot ") and text.contains("hold"))))
	return out

## `teams` are {"team","on_time","choices"}. The three moments with the most different choices, {topic, label, reason, ask, minute, rows},
## and when fewer than three differ, moments where everybody did the same.
static func suggest(teams: Array) -> Array:
	if teams.size()<2: return []
	var found: Array=[]
	for topic in TOPICS:
		var groups:={} # what was chosen: the teams that chose it
		for team in teams: groups.get_or_add(team.choices[topic.id].text,[]).append(team)
		var largest: int=groups.values().map(func(group): return group.size()).max()
		var minutes: Array=teams.map(func(team): return int(team.choices[topic.id].minute)).filter(func(minute): return minute>=0)
		found.append({"topic":topic.id,"label":L.t(topic.label),"ask":L.t(topic.ask),"split":float(teams.size()-largest)/teams.size(),"different":groups.size(),"minute":-1 if minutes.is_empty() else minutes.min(),
			"reason":reason(teams,topic.id,groups.size()),"rows":teams.map(func(team): return {"team":team.team,"on_time":int(team.on_time),"text":team.choices[topic.id].text,"minute":int(team.choices[topic.id].minute),"event":team.choices[topic.id].event}),"at":found.size()})
	found.sort_custom(func(a,b): return [-a.split,-a.different,a.at]<[-b.split,-b.different,b.at])
	return found.slice(0,COUNT)

## Why a moment is worth the time. The results stand beside the choices; that one caused the other is for the group to argue.
static func reason(teams: Array, id: String, different: int) -> String:
	if different==1: return L.t("All plans are the same here. Ask who had another idea and did not say it.")
	var ranked: Array=teams.duplicate()
	ranked.sort_custom(func(a,b): return a.on_time>b.on_time)
	var best: Dictionary=ranked[0]
	var worst: Dictionary=ranked[-1]
	var said: String=L.f("Here %d plans went %d different ways.",[teams.size(),different])
	if best.on_time==worst.on_time: return said+" "+L.t("All of them delivered the same number of orders on time, so ask what else the choice cost.")
	if best.choices[id].text==worst.choices[id].text: return said+" "+L.t("The best and the weakest result came from the same choice, so something else mattered more.")
	return said+" "+L.f("%s had the most orders on time (%d) and %s the fewest (%d), and they chose differently here.",[best.team,best.on_time,worst.team,worst.on_time])
