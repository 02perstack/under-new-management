extends RefCounted
## #2234: why a container was late. The shift is played again from its records, and every second between the moment the
## container could first have left and the moment it was too late belongs to one thing that held it. What held it longest
## is the cause; if two are equal, both are. Nothing here knows words: terminal_screen.gd has them, and they speak of a
## choice or a circumstance, never of a person.
const KINDS=["road","queue","full","buried","crane","busy","shut","free","short"]

## When each crane took and put down a container: [{time, lands, box, from, to}], in the order of the clock.
static func steps(yard) -> Array:
	var out: Array=[]
	var add=func(box, from, to, ends, done):
		out.append({"time":ends-yard.lift_seconds(from,to),"lands":false,"box":box,"from":from,"to":to})
		if done: out.append({"time":ends,"lands":true,"box":box,"from":from,"to":to})
	for entry in yard.s.log:
		if entry.reason in ["placed","moved","loaded"]: add.call(entry.box,entry.from,entry.to,entry.time,true)
		if entry.reason=="handed": add.call(entry.box,entry.from,yard.gate,entry.time,true)
	for crane in yard.s.cranes: if crane.box>=0: add.call(crane.box,crane.from,crane.to,crane.until,false)
	# A lift ends before the next one begins, as in the yard.
	out.sort_custom(func(a,b): return a.time<b.time if a.time!=b.time else a.lands and not b.lands if a.lands!=b.lands else a.box<b.box)
	return out

## The stacks as they stood when the shift began: what the cranes did, undone from the end.
static func first_stacks(yard, all: Array) -> Dictionary:
	var stacks: Dictionary={}
	for stack in yard.s.stacks: stacks[stack.part]=stack.boxes.duplicate()
	for i in range(all.size()-1,-1,-1):
		if all[i].lands and stacks.has(all[i].to): stacks[all[i].to].pop_back()
		if not all[i].lands and stacks.has(all[i].from): stacks[all[i].from].append(all[i].box)
	return stacks

static func truck_of(yard, box: int) -> Dictionary:
	for truck in yard.s.trucks: if truck.box==box: return truck
	return {}

## The seconds that count for a late container: [from, until, the second when it was too late].
static func window(yard, box: int) -> Array:
	var truck: Dictionary=truck_of(yard,box)
	var late: int=0
	for entry in yard.s.log: if entry.box==box and (entry.reason.begins_with("missed") or entry.reason=="driver_left"): late=entry.time; break
	if truck.get("collects",false):
		var ends: int=late
		if yard.s.boxes[box].missed=="missed_shift": ends-=yard.lift_seconds(yard.at_rest(box),yard.gate)
		return [truck.came,ends,late]
	if yard.s.boxes[box].missed=="missed_back": return [truck.came,late,late]
	var at: int=yard.at_rest(box) # the last moment at which a lift to the train would have been in time
	var lift: int=0 if at<=0 or at==yard.track else yard.lift_seconds(at,yard.track)
	return [yard.s.site.shift.trains[yard.s.boxes[box].train].arrives,late-lift,late]

## {"from", "until", "late", "parts": [{kind, seconds, by, since}], "most": those that took the most time}. `by` is the
## container on top, or -1, and `since` the second at which it was put there, or -1 when it stood there from the start.
static func find(yard, box: int) -> Dictionary:
	var span: Array=window(yard,box)
	var out: Dictionary={"from":span[0],"until":span[1],"late":span[2],"parts":[],"most":[]}
	var all: Array=steps(yard)
	var stacks: Dictionary=first_stacks(yard,all)
	var truck: Dictionary=truck_of(yard,box)
	var cuts: Array=[span[0],span[1]]
	for step in all: cuts.append(step.time)
	for one in yard.s.trucks:
		if one.came>=0: cuts.append(one.came)
		if one.left>=0: cuts.append(one.left)
	cuts.sort()
	var hanging: Array=[]
	var put: Dictionary={} # container -> when it was put where it stands
	var next: int=0
	var sums: Dictionary={}
	for i in cuts.size()-1:
		while next<all.size() and all[next].time<=cuts[i]:
			var step: Dictionary=all[next]
			if step.lands:
				hanging=hanging.filter(func(one): return one.box!=step.box)
				if stacks.has(step.to): stacks[step.to].append(step.box)
				put[step.box]=step.time
			else:
				hanging.append(step)
				if stacks.has(step.from): stacks[step.from].pop_back()
			next+=1
		if cuts[i]<span[0] or cuts[i+1]>span[1] or cuts[i+1]==cuts[i]: continue
		var held: Array=held_by(yard,box,truck,cuts[i],stacks,hanging)
		var since: int=put.get(held[1],-1) if held[1]>=0 else -1
		for one in hanging: if one.box==held[1] and box in stacks.get(one.to,[]): since=one.time+yard.lift_seconds(one.from,one.to) # on its way here: the same stay as after it has landed
		var key: Array=[held[0],held[1],since]
		sums[key]=sums.get(key,0)+cuts[i+1]-cuts[i]
	if sums.is_empty(): sums[["short",-1,-1]]=maxi(0,span[2]-span[0])
	for key in sums: out.parts.append({"kind":key[0],"by":key[1],"since":key[2],"seconds":sums[key]})
	out.parts.sort_custom(func(a,b): return a.seconds>b.seconds if a.seconds!=b.seconds else [KINDS.find(a.kind),a.by,a.since]<[KINDS.find(b.kind),b.by,b.since])
	out.most=out.parts.filter(func(part): return part.seconds==out.parts[0].seconds)
	return out

## What held this container at one moment: [kind, the container on top or -1].
static func held_by(yard, box: int, truck: Dictionary, at: int, stacks: Dictionary, hanging: Array) -> Array:
	var brings: bool=not truck.is_empty() and not truck.collects
	if brings and at<truck.came: return ["road",-1]
	if hanging.any(func(one): return one.box==box): return ["crane",-1]
	for part in stacks:
		var place: int=stacks[part].find(box)
		if place<0: continue
		if place<stacks[part].size()-1: return ["buried",stacks[part][place+1]]
		for one in hanging: if part in [one.from,one.to]: return ["buried",one.box] # it is being put on top or taken off
	if not truck.is_empty() and (truck.left<0 or truck.left>at):
		var before: int=yard.s.trucks.filter(func(one): return one.came>=0 and one.came<=at and (one.left<0 or one.left>at) and [one.came,yard.s.trucks.find(one)]<[truck.came,yard.s.trucks.find(truck)]).size()
		if before>=yard.s.site.kinds.gate.lanes: return ["queue",-1]
		if brings and not train_there(yard,box,at):
			var room: Array=stacks.keys().filter(func(part): return stacks[part].size()<yard.high())
			if room.is_empty(): return ["full",-1]
			if hanging.size()<yard.s.cranes.size() and room.all(func(part): return hanging.any(func(one): return part in [one.from,one.to])): return ["shut",-1]
	return ["busy" if hanging.size()>=yard.s.cranes.size() else "free",-1]

## Can a container still go from the gate onto its train at this moment?
static func train_there(yard, box: int, at: int) -> bool:
	var row: Dictionary=yard.s.site.shift.trains[yard.s.boxes[box].train]
	return at>=row.arrives and at+yard.lift_seconds(yard.gate,yard.track)<=row.cutoff

## #2235: everything that happened to one container, the last first: its own records, and what was put on it or taken off.
## [{time, what, by, part}]; `what` is a reason of the yard, "start", "covered" or "uncovered".
static func journey(yard, box: int) -> Array:
	var out: Array=[]
	var all: Array=steps(yard)
	var stacks: Dictionary=first_stacks(yard,all)
	for part in stacks:
		var place: int=stacks[part].find(box)
		if place<0: continue
		out.append({"time":0,"what":"start","by":-1,"part":part})
		if place<stacks[part].size()-1: out.append({"time":0,"what":"covered","by":stacks[part][place+1],"part":part})
	for step in all:
		var part: int=step.to if step.lands else step.from
		if not stacks.has(part): continue
		if step.lands:
			if not stacks[part].is_empty() and stacks[part].back()==box: out.append({"time":step.time,"what":"covered","by":step.box,"part":part})
			stacks[part].append(step.box)
		else:
			stacks[part].pop_back()
			if not stacks[part].is_empty() and stacks[part].back()==box: out.append({"time":step.time,"what":"uncovered","by":step.box,"part":part})
	for entry in yard.s.log: if entry.box==box: out.append({"time":entry.time,"what":entry.reason,"by":-1,"part":entry.to})
	var order: Array=range(out.size())
	order.sort_custom(func(a,b): return out[a].time>out[b].time if out[a].time!=out[b].time else a>b)
	return order.map(func(i): return out[i])
