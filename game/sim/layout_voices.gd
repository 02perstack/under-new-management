extends RefCounted
## #1749: what the crew of a plan would say about it, worked out from the shift each of them had in the test: one thing they
## like and one they fear, each about a place. These are the game's people; real people have to be asked.
const Strain=preload("res://game/sim/layout_strain.gd")
const LayoutTest=preload("res://game/sim/layout_trial.gd")
const L=preload("res://game/ui/localization.gd")
const FEWER={"alone":"I am out of sight %d minutes less than in the other plan.","blind":"I pass %d fewer blind corners than in the other plan.",
	"reach":"I reach across a machine %d minutes less than in the other plan.","walk":"I walk %d steps less than in the other plan."}

## {"like":{"text","cell"},"fear":{"text","cell"}}; a cell of (-1, -1) is about the whole plan. `other` is the same person in the other plan, or {}.
static func remark(study: Dictionary, person: Dictionary, other: Dictionary={}) -> Dictionary:
	return {"like":like(study,person,other),"fear":fear(study,person)}

static func fear(study: Dictionary, person: Dictionary) -> Dictionary:
	# Walking is part of the job, so it is only feared where nothing else is wrong.
	var harder: Array=person.places.keys().filter(func(cell): return ["alone","blind","reach"].any(func(kind): return person.places[cell][kind]>0))
	var places: Dictionary={}
	for cell in (harder if not harder.is_empty() else person.places.keys()): places[cell]=person.places[cell]
	var worst: Array=Strain.worst(places,1)
	if worst.is_empty(): return {"text":L.t("I have found nothing to fear yet."),"cell":Vector2i(-1,-1)}
	var place: Dictionary=places[worst[0]]
	var kind: String=["alone","blind","reach"].reduce(func(best,next): return next if place[next]>place[best] else best) if not harder.is_empty() else "walk"
	var text: String=""
	match kind:
		"alone": text=L.f("Nobody can see me here for %d minutes.",[place.alone])
		"blind": text=L.f("Somebody can come round this corner unseen: %d steps.",[place.blind])
		"reach": text=L.f("I have to reach across %s for %d minutes.",[LayoutTest.shown_name(study.machines[worst[0]].name),place.reach])
		"walk": text=L.f("I keep walking through here: %d steps.",[place.walk])
	return {"text":text,"cell":worst[0]}

static func like(study: Dictionary, person: Dictionary, other: Dictionary) -> Dictionary:
	if not other.is_empty():
		var best: String=Strain.KINDS.reduce(func(found,kind): return kind if other.totals[kind]-person.totals[kind]>other.totals[found]-person.totals[found] else found)
		var gain: int=other.totals[best]-person.totals[best]
		if gain>0: return {"text":L.f(FEWER[best],[gain]),"cell":Vector2i(-1,-1)}
	var workplaces: Array=person.places.keys().filter(func(cell): return person.places[cell].work>0)
	if workplaces.is_empty(): return {"text":L.t("I had no machine to work at."),"cell":Vector2i(-1,-1)}
	var at: Vector2i=workplaces.reduce(func(best,cell): return cell if person.places[cell].work>person.places[best].work else best)
	if person.places[at].alone==0: return {"text":L.t("Somebody can always see me at my machine."),"cell":at}
	if person.places[at].reach==0: return {"text":L.t("Everything at my machine is within reach."),"cell":at}
	return {"text":L.t("I have found nothing to like yet."),"cell":Vector2i(-1,-1)}

## How many of the crew have the easier shift in the first plan, in the second, and in neither. People are matched by name.
static func votes(first: Dictionary, second: Dictionary) -> Dictionary:
	var count: Dictionary={"first":0,"second":0,"same":0}
	for person in first.people:
		var there: Dictionary=named(second,person.name)
		if there.is_empty(): continue
		var change: int=strain(there)-strain(person)
		count["first" if change>0 else "second" if change<0 else "same"]+=1
	return count

static func strain(person: Dictionary) -> int: return Strain.score(person.totals)

static func named(study: Dictionary, name: String) -> Dictionary:
	var at: int=study.people.find_custom(func(person): return person.name==name)
	return study.people[at] if at>=0 else {}
