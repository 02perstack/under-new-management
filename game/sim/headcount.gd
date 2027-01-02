extends RefCounted
## #1724: the count after an evacuation, as a drill. The list is the one written this morning: it may miss a driver and still
## name a visitor of yesterday, and one of the crew is in the washroom. The leader chooses where to stand, asks, and names who
## is still inside; then the count is set against who really is, with the line of the morning that caused each gap. Three
## habits mend the list for the next drill. Moves no work, money or person. The texts are drafts in emergency_rehearsal.json.

const Minute=preload("res://game/sim/first_minute.gd")
const Units=preload("res://game/sim/units.gd")
const Authority=preload("res://game/sim/safety_authority.gd")

const ROLES=["crew","washroom","contractor","visitor","driver","ghost"]
const STANDS=["door","gate","point"]
const HABITS=["drivers","leaving","telling"]
const INVENTED={"visitor":["Tom Reyes","Aisha Khan","Peter Holm"],"driver":["Lena Voss","Marek Dudek","Rosa Bell"],"ghost":["Karl Brandt","Nina Falk","Omar Said"]} # played by people of the drill
# What is so this time: a driver or a visitor named here is still inside, "ghost" is a name left from yesterday. The next count takes the next one.
const CASES=[["driver","ghost"],["visitor","ghost"],["driver","visitor"],["ghost"]]
const OTHERS=-1 # the question about people who are not on the list
const CALL_SECONDS=2
const ASK_SECONDS=10
const MAX_PEOPLE=80

static func texts() -> Dictionary:
	return Minute.texts().count

static func habits(model) -> Array:
	return Minute.data(model).get("habits",[])

static func start(model) -> String:
	if not model.s.workers.any(func(worker): return Minute.on_site(model,worker)): return "Nobody from the crew is at work now. Hold the drill when people are here."
	var d: Dictionary=Minute.data(model)
	var people: Array=[]
	var away: Array=[]
	for worker in model.s.workers:
		if worker.has("departed"): continue
		if Minute.on_site(model,worker): people.append({"name":str(worker.name),"role":"crew"})
		else: away.append(str(worker.name))
	# Nobody plays the same part in two counts in a row, whatever drills were held in between.
	var last: Array=d.get("count",{}).get("people",[])
	var played=func(role): return last.filter(func(one): return one.role==role).map(func(one): return one.name)
	if people.size()>1:
		var lost: int=(int(model.s.minute)/5+int(d.made))%people.size()
		if people[lost].name in played.call("washroom"): lost=(lost+1)%people.size()
		people[lost].role="washroom"
	var guests: Array=model.s.get(Authority.KEY,{}).get("contractors",[]).filter(func(one): return one.on_site).map(func(one): return str(one.name))
	for name in guests if not guests.is_empty() else [Minute.CONTRACTOR]: people.append({"name":name,"role":"contractor"})
	var before: Array=d.rows.filter(func(row): return row.part=="count")
	var turn: int=0 if before.is_empty() else (int(before.back().get("case",0))+1)%CASES.size()
	var names: int=INVENTED.visitor.find(str((played.call("visitor")+[""])[0]))+1
	for role in INVENTED: if role!="ghost" or role in CASES[turn]: people.append({"name":INVENTED[role][names%INVENTED[role].size()],"role":role})
	d.made=int(d.made)+1
	d.count={"at":int(model.s.minute),"case":turn,"people":people,"away":away,"habits":habits(model).duplicate(),"stand":"","asked":[],"named":[],"closed":false}
	return "You have this morning's list. Where do you stand?"

static func open_run(model) -> Dictionary:
	var run: Dictionary=Minute.data(model).get("count",{})
	return {} if run.is_empty() or run.closed else run

static func stand(model, place: String) -> String:
	var run: Dictionary=open_run(model)
	if run.is_empty() or run.stand!="" or place not in STANDS: return "No drill is running."
	run.stand=place
	return "You call the names on the list."

# ---------------------------------------------------------------- what is true, what is written and what you know

static func listed(run: Dictionary, index: int) -> bool:
	match str(run.people[index].role):
		"driver": return "drivers" in run.habits
		"ghost": return "leaving" not in run.habits
	return true

## A count from an older save has no case: it is the first one.
static func this_case(run: Dictionary) -> Array:
	return CASES[int(run.get("case",0))]

static func inside(run: Dictionary, index: int) -> bool:
	return run.people[index].role=="washroom" or run.people[index].role in ["visitor","driver"] and run.people[index].role in this_case(run)

static func answers(run: Dictionary, index: int) -> bool:
	return run.people[index].role in ["crew","contractor"] or run.people[index].role=="driver" and not inside(run,index)

static func role_at(run: Dictionary, role: String) -> int:
	for index in run.people.size(): if run.people[index].role==role: return index
	return -1

## Whether you have heard of this person: from the list, from where you stand or from a question.
static func known(run: Dictionary, index: int) -> bool:
	return listed(run,index) or run.people[index].role=="driver" and (run.stand=="gate" and inside(run,index) or OTHERS in run.asked.map(func(at): return int(at)))

## From the gate you saw a lorry without its driver, and the driver is on no list.
static func empty_cab(run: Dictionary, index: int) -> bool:
	return run.people[index].role=="driver" and run.stand=="gate" and not listed(run,index) and not inside(run,index) and not known(run,index)

static func was_asked(run: Dictionary, index: int) -> bool:
	return run.asked.any(func(at): return int(at)==index)

static func is_named(run: Dictionary, index: int) -> bool:
	return run.named.any(func(at): return int(at)==index)

## What you know about somebody who did not answer: [key of the text, name], or [] while it is only silence.
static func knowledge(run: Dictionary, index: int) -> Array:
	var role: String=run.people[index].role
	var name: String=run.people[index].name
	if role=="washroom" and "telling" in run.habits: return ["told",name]
	if role=="visitor" and inside(run,index): return ["visitor_in",name] if was_asked(run,index) else []
	if role=="visitor" and run.stand=="point": return ["visitor",name]
	if role=="driver" and not listed(run,index): return ["others" if inside(run,index) else "driver_here",name] if known(run,index) else []
	if role=="driver" and inside(run,index) and run.stand=="gate": return ["driver",name]
	return [role,name] if was_asked(run,index) else []

static func ask(model, index: int) -> String:
	var run: Dictionary=open_run(model)
	if run.is_empty() or run.stand=="": return "No drill is running."
	if index!=OTHERS and (index<0 or index>=run.people.size() or not listed(run,index) or answers(run,index)): return "Choose somebody who did not answer."
	if was_asked(run,index): return "You have asked that already."
	run.asked.append(index)
	return "You asked. It took 10 seconds."

## Put somebody on the message to the fire service, or take them off again.
static func name_inside(model, index: int) -> String:
	var run: Dictionary=open_run(model)
	if run.is_empty() or run.stand=="": return "No drill is running."
	if index<0 or index>=run.people.size() or not known(run,index) or answers(run,index): return "Choose somebody who did not answer."
	if is_named(run,index):
		run.named=run.named.filter(func(at): return int(at)!=index)
		return "Taken off the message."
	run.named.append(index)
	return "Named as not accounted for."

static func seconds(run: Dictionary) -> int:
	return CALL_SECONDS*range(run.people.size()).filter(func(index): return listed(run,index)).size()+ASK_SECONDS*run.asked.size()

## A silent name on the message that turns out to be safe is no mistake. One that is left out is, unless you know where that
## person is; only somebody inside counts as missed.
static func finish(model) -> String:
	var run: Dictionary=open_run(model)
	if run.is_empty() or run.stand=="": return "No drill is running."
	run.closed=true
	var found: Dictionary=result(run)
	var d: Dictionary=Minute.data(model)
	Minute.keep(d,{"part":"count","at":int(run.at),"people":found.on_site,"missed":found.missed,"extra":found.wrong,"case":int(run.get("case",0)),"words":0,"seconds":found.seconds,"next":found.next})
	return "You handed over the count."

## The count against who is really inside, one line per person where the two matter: {"index","why","right"}.
static func result(run: Dictionary) -> Dictionary:
	var lines: Array=[]
	var missed: int=0
	var wrong: int=0
	var gaps: Array=[] # what the list of this morning did not know: [habit, name]
	for index in run.people.size():
		var role: String=run.people[index].role
		var really: bool=inside(run,index)
		var said: bool=is_named(run,index)
		if role=="driver" and not listed(run,index): gaps.append(["drivers",run.people[index].name])
		if role=="ghost" and listed(run,index): gaps.append(["leaving",run.people[index].name])
		if role=="washroom" and "telling" not in run.habits: gaps.append(["telling",run.people[index].name])
		var left: String="" if really or said else "cab" if empty_cab(run,index) else "silent" if listed(run,index) and not answers(run,index) and knowledge(run,index).is_empty() else ""
		if left!="": lines.append({"index":index,"why":left,"right":false})
		if not really and not said: continue
		var why: String="right" if really and said else ("ghost_named" if role=="ghost" else "here_named") if said \
			else "washroom_missed" if role!="driver" else "driver_listed" if listed(run,index) else "driver_known" if known(run,index) else "driver_missed"
		if really and not said: missed+=1
		if said and not really: wrong+=1
		lines.append({"index":index,"why":why,"right":really and said})
	var next: String="good" if gaps.is_empty() else "list"
	for line in lines: if line.why in ["ghost_named","here_named"]: next="named"
	for why in ["cab","silent"]: if lines.any(func(line): return line.why==why): next=why
	for line in lines: if line.why in ["driver_missed","driver_known"]: next="driver" if line.why=="driver_missed" else "known"
	for line in lines: if line.why in ["washroom_missed","driver_listed"]: next="washroom"
	return {"lines":lines,"missed":missed,"wrong":wrong,"gaps":gaps,"next":next,"seconds":seconds(run),
		"on_list":range(run.people.size()).filter(func(index): return listed(run,index)).size(),
		"on_site":run.people.filter(func(one): return one.role!="ghost").size(),
		"inside":range(run.people.size()).filter(func(index): return inside(run,index)).size()}

static func set_habit(model, habit: String, on: bool) -> String:
	if habit not in HABITS: return "Choose a habit of the morning."
	var kept: Array=habits(model).filter(func(one): return one!=habit)
	if on: kept.append(habit)
	Minute.data(model).habits=kept
	return "The next list is written that way." if on else "The next list is written as before."

static func valid_habits(list) -> bool:
	return list is Array and list.all(func(habit): return habit in HABITS and list.count(habit)==1)

static func valid(run, minute: int) -> bool:
	if not run is Dictionary or not Units.whole(run.get("at"),0,minute) or not valid_habits(run.get("habits")) or not run.get("closed") is bool: return false
	if run.get("stand") not in ["",STANDS[0],STANDS[1],STANDS[2]] or run.closed and run.stand=="": return false
	if not run.get("away") is Array or run.away.size()>MAX_PEOPLE or not run.away.all(Minute.name_ok): return false
	if not run.get("people") is Array or run.people.size()>MAX_PEOPLE: return false
	for one in run.people: if not one is Dictionary or not Minute.name_ok(one.get("name")) or one.get("role") not in ROLES: return false
	if not Units.whole(run.get("case",0),0,CASES.size()-1): return false
	for role in ["visitor","driver","ghost","washroom"]:
		var many: int=run.people.filter(func(one): return one.role==role).size()
		if many!=(0 if role=="ghost" and role not in this_case(run) else 1) and (role!="washroom" or many!=0): return false
	for list in ["asked","named"]:
		if not run.get(list) is Array or run[list].size()>run.people.size()+1: return false
		for at in run[list]:
			if not Units.whole(at,OTHERS if list=="asked" else 0,run.people.size()-1) or run[list].count(at)!=1: return false
	return run.named.all(func(at): return known(run,int(at)) and not answers(run,int(at))) and run.asked.all(func(at): return int(at)==OTHERS or listed(run,int(at)) and not answers(run,int(at)))

static func valid_state(state: Dictionary) -> bool:
	var d=state.get(Minute.KEY)
	if not d is Dictionary: return d==null
	if not d.get("rows") is Array or not d.rows.all(func(row): return row is Dictionary and Units.whole(row.get("case",0),0,CASES.size()-1)): return false
	return (not d.has("habits") or valid_habits(d.habits)) and (not d.has("count") or valid(d.count,int(state.minute)))
