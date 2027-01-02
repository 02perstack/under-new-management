extends RefCounted
## #207: a campaign a player put together: the scenarios of one content pack, played in the pack's order. The pack
## holds its own copy of every scenario, so a campaign file is complete. The running shift remembers where the player
## is and a digest of every scenario, so a pack that was removed or changed since is noticed, not trusted.

const Units=preload("res://game/sim/units.gd")
const KEY="player_campaign"
const MIN_STAGES=2
const MAX_STAGES=16
const MAX_AMOUNT=1000000000

# load, not preload: the pack reader preloads the simulation, which preloads this file.
static func _packs() -> GDScript:
	return load("res://game/sim/content_pack.gd")

static func digest(scenario: Dictionary) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(scenario)),"",true).sha256_text()

## Why a pack's "campaign" value is refused, or "". `ids` are the scenario identifiers in the same pack.
static func problem(campaign, ids: Array) -> String:
	if not campaign is Dictionary or campaign.keys()!=["stages"] or not campaign.stages is Array \
		or campaign.stages.size()<MIN_STAGES or campaign.stages.size()>MAX_STAGES:
		return "A campaign needs only a list of 2–16 scenario identifiers, in playing order."
	for index in campaign.stages.size():
		if not campaign.stages[index] is String or not campaign.stages[index] in ids:
			return "Campaign scenario %d is not in this pack." % (index+1)
	return ""

## A version 2 pack from a name and [{"name","scenario"}] in playing order. `taken` are identifiers already in use.
static func make(name: String, entries: Array, taken: Array, season: Dictionary={}) -> Dictionary:
	var base: String=""
	for character in name.to_lower():
		base+=character if character in "abcdefghijklmnopqrstuvwxyz0123456789" else "-"
	base="-".join(base.split("-",false)).left(40).trim_suffix("-")
	if base.is_empty(): base="campaign"
	var id: String=base
	var copy: int=2
	while id in taken:
		id="%s-%d" % [base,copy]
		copy+=1
	var scenarios: Array=[]
	for index in entries.size():
		scenarios.append({"id":"scenario-%d" % (index+1),"name":entries[index].name,"scenario":entries[index].scenario})
	var pack: Dictionary={"format":_packs().FORMAT,"version":2,"id":id,"name":name,"scenarios":scenarios,"campaign":{"stages":scenarios.map(func(entry): return entry.id)}}
	# #1719: each entry brings its own part of the story, because the identifiers are numbered again here.
	var told: Dictionary=season.duplicate(true)
	var cases: Dictionary={}
	for index in entries.size():
		if not entries[index].get("season",{}).is_empty(): cases[scenarios[index].id]=entries[index].season
	if not cases.is_empty(): told.cases=cases
	if not told.is_empty(): pack.season=told
	return pack

## `pack` edited: its new name and order. Scenarios of the pack that its campaign never played are kept. With `taken`
## it is a copy with an identifier of its own.
static func edited(pack: Dictionary, name: String, entries: Array, taken: Array=[], season: Dictionary={}) -> Dictionary:
	var result: Dictionary=make(name,entries,taken,season)
	if taken.is_empty(): result.id=pack.id
	if pack.has("about"): result.about=pack.about.duplicate(true)
	if pack.has("notes") and taken.is_empty(): result.notes=pack.notes.duplicate(true) # a copy would show each note twice (#1678)
	for entry in pack.scenarios:
		if not entry.id in pack.campaign.stages: result.scenarios.append({"id":"other-%d" % (result.scenarios.size()+1),"name":entry.name,"scenario":entry.scenario})
	return result

## The scenario entries of a checked campaign pack, in playing order.
static func stages(pack: Dictionary) -> Array:
	return pack.campaign.stages.map(func(id): return pack.scenarios.filter(func(entry): return entry.id==id)[0])

## The installed campaign pack, or {"error"}.
static func find(pack_id: String, name: String) -> Dictionary:
	var installed: Dictionary=_packs().load_installed()
	if not installed.errors.is_empty(): return {"error":installed.errors[0]}
	for pack in load("res://game/sim/case_library.gd").available(): # the shared cases too (#1703)
		if pack.id==pack_id and pack.has("campaign"): return {"pack":pack}
	return {"error":"The campaign “%s” is no longer in the library. Import its pack again to go on." % name}

## What the running shift remembers about its campaign.
static func context_for(pack: Dictionary, index: int, history: Array, player: int=0) -> Dictionary:
	var entries: Array=stages(pack)
	var context: Dictionary={"pack":pack.id,"name":pack.name,"scenario":entries[index].name,"stage":index,
		"digests":entries.map(func(entry): return digest(entry.scenario)),"history":history.duplicate(true)}
	if player>0: context.player=player # #1719: which player of the season this is; 0 plays alone
	return context

## What follows the running scenario: {"error"}, or {"pack","entry","changed"}.
static func next_stage(context: Dictionary) -> Dictionary:
	var found: Dictionary=find(context.pack,context.name)
	return found if found.has("error") else next_in(found.pack,context)

## The same for a pack that may not be in the library yet. Progress goes on only while every scenario up to the one being
## played is still in its place, itself or edited under its name; otherwise the next could be one already played, or one skipped.
static func next_in(pack: Dictionary, context: Dictionary) -> Dictionary:
	var index: int=int(context.stage)+1
	var entries: Array=stages(pack)
	if index>=entries.size(): return {"error":"The campaign “%s” changed since you started it and has no scenario %d now." % [context.name,index+1]}
	var marks: Array=entries.map(func(entry): return digest(entry.scenario))
	var names: Array=context.history.map(func(row): return row.name)+[context.scenario]
	if range(index).any(func(at): return marks[at]!=context.digests[at] and (context.digests[at] in marks or entries[at].name!=names[at])):
		return {"error":"The order of the campaign “%s” changed and your place in it is gone. You can finish this shift, but to go on, start the campaign again from the library." % context.name}
	return {"pack":pack,"entry":entries[index],"changed":index<context.digests.size() and marks[index]!=context.digests[index]}

## Where the scenario that was played at `index` stands in the pack now, or -1: the same content, first at the same place and then
## anywhere, else an edited one under its name.
static func place(pack: Dictionary, context: Dictionary, index: int) -> int:
	var entries: Array=stages(pack)
	var order: Array=([index] if index<entries.size() else [])+range(entries.size())
	var name: String=context.scenario if index==int(context.stage) else context.history[index].name
	for same in [func(entry): return digest(entry.scenario)==context.digests[index],func(entry): return entry.name==name]:
		for at in order: if same.call(entries[at]): return at
	return -1

## #1719: a season comes out in parts. True for the last scenario, unless the pack in the library goes on after it by now.
static func at_end(context: Dictionary) -> bool:
	return int(context.stage)>=context.digests.size()-1 and next_stage(context).has("error")

static func result(model) -> Dictionary:
	return {"name":model.s[KEY].scenario,"orders":model.s.jobs.filter(func(job): return not job.has("component_for")).size(),
		"on_time":int(model.on_time()),"cash":floori(model.s.cash)}

static func valid(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var context=state[KEY]
	if not context is Dictionary or not _text(context.get("pack"),48) or not _text(context.get("name"),80) or not _text(context.get("scenario"),80): return false
	if not context.get("digests") is Array or context.digests.size()<MIN_STAGES or context.digests.size()>MAX_STAGES \
		or not context.digests.all(func(mark): return mark is String and mark.length()==64): return false
	if context.has("solved") and not (context.solved is bool and context.solved): return false # #1719: the question of this case is answered
	if context.has("player") and not Units.whole(context.player,1,4): return false
	if not Units.whole(context.get("stage"),0,context.digests.size()-1) or not context.get("history") is Array or context.history.size()!=int(context.stage): return false
	return state.get("workplace") is Dictionary and context.history.all(func(row): return row is Dictionary and _text(row.get("name"),80) \
		and Units.whole(row.get("orders"),0,MAX_AMOUNT) and Units.whole(row.get("on_time"),0,int(row.orders)) and Units.whole(row.get("cash"),-MAX_AMOUNT,MAX_AMOUNT))

static func _text(value, most: int) -> bool:
	return value is String and not value.is_empty() and value.length()<=most
