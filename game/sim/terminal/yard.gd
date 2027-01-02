extends RefCounted
## #2220, #2221, #2226: the rules of a small container terminal, without any screen. Nothing here knows the factory, and the
## factory does not know this (harness/tests/test_layout.py). `s` is plain data with whole numbers, and the same site, shift
## number and choices always give the same result. Only what happens costs work; there are no minutes to walk through.
##
## A container is always in exactly one place, a whole number: the number of a part of the site (gate, stack, track or the
## crane that holds it) or one of these three.
const ROAD=-1 # on its way here; nobody in the yard knows when it comes
const AWAY=0 # left on its train, or with the driver who came for it
const NO_TRAIN=-1 # for the road: a driver without a booking comes for it (#2229)
const BACK=-2 # the driver took it back

const Draws=preload("res://game/sim/draws.gd")
const Events=preload("res://game/sim/terminal/events.gd")
const Site=preload("res://game/sim/terminal/terminal_site.gd")

## Why a container changed its place, or missed its train. The screen has the words.
const REASONS=["truck_in","placed","moved","loaded","train_out","driver_left","called","handed","missed_road","missed_gate","missed_back","missed_crane","missed_buried","missed_free","missed_driver","missed_shift"]

var s: Dictionary={}
## What the site says about its parts, kept apart from the state: kind and points by part number.
var kinds: Dictionary={}
var lifts_at: Dictionary={}
var stack_index: Dictionary={} # part -> its place in s.stacks
var gate: int=0
var track: int=0

## An empty text, or why this site cannot be used; then nothing has changed.
func start(site: Dictionary, number: int) -> String:
	var refusal: String=Site.problem(site)
	if not refusal.is_empty(): return refusal
	s={"site":site.duplicate(true),"number":number,"time":0,"over":false,"events":[],"boxes":[],"stacks":[],"trucks":[],"trains":[],"cranes":[],"log":[],"orders":[]}
	know_site()
	for part in site.parts:
		if part.kind=="stack": s.stacks.append({"part":part.id,"boxes":[]})
		if part.kind=="crane": s.cranes.append({"part":part.id,"box":-1,"from":0,"to":0,"until":0})
	var standing: Array=[]
	for train in site.shift.trains:
		var index: int=s.trains.size()
		s.trains.append({"letter":train.letter,"state":"coming","boxes":[]})
		Events.add(s.events,train.arrives,"train_in",index)
		Events.add(s.events,train.cutoff,"cut_off",index)
		Events.add(s.events,train.leaves,"train_out",index)
		for i in train.boxes:
			var box: int=s.boxes.size()
			s.boxes.append({"name":"%s%d" % [train.letter,i+1],"train":index,"place":ROAD,"missed":""})
			if i<train.in_yard: standing.append(box)
			else: s.trucks.append({"box":box,"arrives":arrival(train,s.boxes[box].name),"came":-1,"left":-1,"collects":false})
	# What goes by road stands here from the start. Which driver comes when, nobody in the yard knows.
	for i in site.shift.road.boxes:
		var box: int=s.boxes.size()
		s.boxes.append({"name":"%s%d" % [site.shift.road.letter,i+1],"train":NO_TRAIN,"place":ROAD,"missed":""})
		standing.append(box)
		s.trucks.append({"box":box,"arrives":call_time(site.shift.road,s.boxes[box].name),"came":-1,"left":-1,"collects":true})
	# Who came first stands at the bottom. Which stack each took is luck too.
	standing.sort_custom(func(a,b): return luck("yard order",a)<luck("yard order",b) if luck("yard order",a)!=luck("yard order",b) else a<b)
	for box in standing:
		var open: Array=s.stacks.filter(func(stack): return stack.boxes.size()<high())
		var stack: Dictionary=open[int(luck("yard stack",box)*open.size())]
		stack.boxes.append(box)
		s.boxes[box].place=stack.part
	for i in s.trucks.size(): Events.add(s.events,s.trucks[i].arrives,"truck_in",i)
	Events.add(s.events,site.shift.lasts,"shift_ends",0)
	return ""

func know_site() -> void:
	kinds={}
	lifts_at={}
	stack_index={}
	for part in s.site.parts:
		kinds[part.id]=part.kind
		lifts_at[part.id]=Site.area(s.site,part) if part.kind=="crane" else Site.spots(s.site,part,Site.LIFT)
		if part.kind=="stack": stack_index[part.id]=stack_index.size()
		if part.kind=="gate": gate=part.id
		if part.kind=="track": track=part.id

## Luck belongs to the container and never to the order of play, so two plans meet the same trucks.
func luck(purpose: String, box: int) -> float: return Draws.unit(s.number,"terminal "+purpose,s.boxes[box].name,0)

func arrival(train: Dictionary, name: String) -> int:
	var first: int=s.site.shift.trucks_from
	return first+int(Draws.unit(s.number,"terminal truck",name,0)*(train.cutoff-s.site.shift.trucks_until_before_cutoff-first+1))

## When the driver for this container comes: each second of a busy hour weighs as often as the site says.
func call_time(road: Dictionary, name: String) -> int:
	var all: int=road.until-road.from+1
	for hour in road.busy: all+=(hour.until-hour.from)*(hour.times-1)
	var left: int=int(Draws.unit(s.number,"terminal driver",name,0)*all)
	var at: int=road.from
	for hour in road.busy: # in order, and none touches the next
		if left<hour.from-at: break
		left-=hour.from-at
		if left<(hour.until-hour.from)*hour.times: return hour.from+left/int(hour.times)
		left-=(hour.until-hour.from)*hour.times
		at=hour.until
	return at+left

func high() -> int: return s.site.kinds.stack.high

func stack_at(part: int) -> Dictionary:
	return s.stacks[stack_index[part]] if stack_index.has(part) else {}

# ------------------------------------------------------------------ the clock

## Lets time pass and returns the events that happened, the oldest first.
func advance(seconds: int) -> Array:
	var seen: Array=[]
	if s.over or seconds<0: return seen
	var until: int=s.time+seconds
	while not s.over:
		var event: Dictionary=Events.take(s.events,until)
		if event.is_empty(): break
		s.time=event.time
		if happen(event): seen.append(event)
	if not s.over: s.time=until
	return seen

## On to the next thing that happens. A driver who would have left but was served long ago is no such thing.
func advance_to_next() -> Array:
	var seen: Array=[]
	while seen.is_empty() and not s.over: seen=advance(s.events.back().time-s.time)
	return seen

func happen(event: Dictionary) -> bool:
	match event.kind:
		"lift_ends":
			var crane: Dictionary=s.cranes[event.who]
			event.merge({"box":crane.box,"to":crane.to}) # for who reads the news; the crane forgets it now
			if crane.to==gate:
				s.trucks[driver_for(crane.box)].left=s.time
				move(crane.box,crane.from,AWAY,"handed")
			else:
				if crane.to==track: s.trains[s.boxes[crane.box].train].boxes.append(crane.box)
				else: stack_at(crane.to).boxes.append(crane.box)
				move(crane.box,crane.from,crane.to,"loaded" if crane.to==track else "placed" if crane.from==gate else "moved")
			crane.box=-1
		"train_in": s.trains[event.who].state="here"
		"truck_in":
			var truck: Dictionary=s.trucks[event.who]
			if too_early(truck):
				Events.add(s.events,mini(s.time+60,latest(truck)),"truck_in",event.who) # asks again
				return false
			truck.came=s.time
			if truck.collects: note(truck.box,at_rest(truck.box),at_rest(truck.box),"called")
			else: move(truck.box,ROAD,gate,"truck_in")
			Events.add(s.events,s.time+s.site.work.patience_seconds,"driver_leaves",event.who)
		"driver_leaves":
			var truck: Dictionary=s.trucks[event.who]
			if truck.left>=0 or s.cranes.any(func(crane): return crane.box==truck.box and crane.to==gate): return false
			truck.left=s.time
			if truck.collects: miss(truck.box,"missed_driver")
			else: move(truck.box,gate,BACK,"driver_left")
		"cut_off": # what is not on the train now has missed it, for the reason of this second and not of the departure
			for box in s.boxes.size(): if s.boxes[box].train==event.who and s.boxes[box].place!=track: miss(box,why_missed(box))
		"train_out":
			s.trains[event.who].state="gone"
			for box in s.trains[event.who].boxes: move(box,track,AWAY,"train_out")
		"shift_ends":
			s.over=true
			for i in waiting(): if s.trucks[i].collects: miss(s.trucks[i].box,"missed_shift")
	return true

## #2246: a site with "one_problem_at_a_time" brings placing, digging and a driver without a booking one after the other in
## its first shift. Until one container was placed, one truck comes at a time; until one was dug out, no driver comes to
## collect; until one was handed over, one such driver at a time. Nobody is kept beyond the last second that the site names.
## Shifts saved before this rule carry a site without the key, and go on as they began.
func too_early(truck: Dictionary) -> bool:
	if s.number!=1 or not s.site.shift.get("one_problem_at_a_time",false) or s.time>=latest(truck): return false
	var solved=func(reason): return s.log.any(func(record): return record.reason==reason)
	if truck.collects and not (solved.call("placed") and solved.call("moved")): return true
	if solved.call("handed" if truck.collects else "placed"): return false
	return s.trucks.any(func(one): return one.collects==truck.collects and one.came>=0 and (one.left<0 or kinds.get(s.boxes[one.box].place)=="crane"))

func latest(truck: Dictionary) -> int:
	var shift: Dictionary=s.site.shift
	return shift.road.until if truck.collects else shift.trains[s.boxes[truck.box].train].cutoff-shift.trucks_until_before_cutoff

func miss(box: int, why: String) -> void:
	s.boxes[box].missed=why
	note(box,at_rest(box),at_rest(box),why)

func move(box: int, from: int, to: int, reason: String) -> void:
	s.boxes[box].place=to
	note(box,from,to,reason)

func note(box: int, from: int, to: int, reason: String) -> void:
	s.log.append({"time":s.time,"box":box,"from":from,"to":to,"reason":reason})

## Where a container stands, or stood before the crane took it.
func at_rest(box: int) -> int:
	for crane in s.cranes: if crane.box==box: return crane.from
	return s.boxes[box].place

func why_missed(box: int) -> String:
	match s.boxes[box].place:
		ROAD: return "missed_road"
		BACK: return "missed_back"
		gate: return "missed_gate"
	if kinds[s.boxes[box].place]=="crane": return "missed_crane"
	return "missed_buried" if over(box)>0 else "missed_free"

# ------------------------------------------------------------------ the choices

## The trucks at the gate whose driver still waits, the longest wait first. The first ones stand in the lanes.
func waiting() -> Array:
	var here: Array=range(s.trucks.size()).filter(func(i): return s.trucks[i].came>=0 and s.trucks[i].left<0)
	here.sort_custom(func(a,b): return s.trucks[a].came<s.trucks[b].came if s.trucks[a].came!=s.trucks[b].came else a<b)
	return here

func in_lane(box: int) -> bool:
	return waiting().slice(0,s.site.kinds.gate.lanes).any(func(i): return s.trucks[i].box==box)

## The truck whose driver is here to collect this container, or -1.
func driver_for(box: int) -> int:
	for i in s.trucks.size(): if s.trucks[i].collects and s.trucks[i].box==box and s.trucks[i].came>=0 and s.trucks[i].left<0: return i
	return -1

func working_at(part: int) -> bool:
	return kinds.get(part)=="stack" and s.cranes.any(func(crane): return crane.box>=0 and part in [crane.from,crane.to])

func train_here() -> int:
	for i in s.trains.size(): if s.trains[i].state=="here": return i
	return -1

## The two nearest points to lift between, as [distance, from, to].
func way(from: int, to: int) -> Array:
	var best: Array=[]
	for a in lifts_at[from]:
		for b in lifts_at[to]:
			var far: int=absi(a.x-b.x)+absi(a.y-b.y)
			if best.is_empty() or far<best[0]: best=[far,a,b]
	return best

func lift_seconds(from: int, to: int) -> int: return s.site.work.lift_seconds+way(from,to)[0]/int(s.site.work.mm_per_second)

func free_crane(from: int, to: int) -> int:
	var path: Array=way(from,to)
	for i in s.cranes.size():
		var reach: Rect2i=lifts_at[s.cranes[i].part].grow(1)
		if s.cranes[i].box<0 and reach.has_point(path[1]) and reach.has_point(path[2]): return i
	return -1

func crane_free() -> bool: return s.cranes.any(func(crane): return crane.box<0)

## Why a container cannot be picked up now, or an empty text.
func pick_problem(box: int) -> String:
	if s.over: return "The shift is over."
	var place: int=s.boxes[box].place
	if place in [ROAD,AWAY,BACK]: return "This container is not in the yard."
	if place==track: return "This container is already on its train."
	if kinds[place]=="crane": return "A crane is already lifting this container."
	if place==gate and not in_lane(box): return "This truck still waits behind the gate."
	if working_at(place): return "A crane is working at this stack."
	if over(box)>0: return "Other containers stand on top of this one."
	return ""

## Why this choice is refused, or an empty text. A choice is {box, to}: a container and the number of a stack, the track or the gate.
func problem(choice) -> String:
	if not choice is Dictionary or not choice.get("box") is int or not choice.get("to") is int or choice.box<0 or choice.box>=s.boxes.size() or not kinds.get(choice.to) in ["stack","track","gate"]: return "This choice does not exist."
	var refusal: String=pick_problem(choice.box)
	return refusal if not refusal.is_empty() else goal_problem(choice.box,choice.to)

## Why a container that can be picked up cannot go to this stack, the track or its driver at the gate, or an empty text.
func goal_problem(index: int, to: int) -> String:
	var box: Dictionary=s.boxes[index]
	if box.place==to: return "The container stands there already."
	var ends: int=s.time+lift_seconds(box.place,to)
	if to==gate:
		if driver_for(index)<0: return "No driver is here for this container."
		if not in_lane(index): return "The driver for this container still waits behind the gate."
	elif to==track:
		if box.train==NO_TRAIN: return "This container leaves by road, with its driver."
		var here: int=train_here()
		if here<0: return "No train stands on the track."
		if here!=box.train: return "The train on the track goes somewhere else."
		if ends>s.site.shift.trains[here].cutoff: return "This lift would end after the cut-off of the train."
	else:
		if working_at(to): return "A crane is working at this stack."
		if stack_at(to).boxes.size()>=high(): return "This stack is full."
	if ends>s.site.shift.lasts: return "This lift would end after the shift."
	if not crane_free(): return "No crane is free."
	if free_crane(box.place,to)<0: return "No free crane reaches both places."
	return ""

func choices() -> Array:
	var out: Array=[]
	var tops: Array=waiting().slice(0,s.site.kinds.gate.lanes).map(func(i): return s.trucks[i].box)
	for stack in s.stacks: if not stack.boxes.is_empty(): tops.append(stack.boxes.back())
	for box in tops:
		if not pick_problem(box).is_empty(): continue
		for to in s.stacks.map(func(stack): return stack.part)+[track,gate]:
			if goal_problem(box,to).is_empty(): out.append({"box":box,"to":to})
	return out

## Starts one lift. An empty text, or why not; then nothing has changed.
func act(choice) -> String:
	var refusal: String=problem(choice)
	if not refusal.is_empty(): return refusal
	var box: Dictionary=s.boxes[choice.box]
	var index: int=free_crane(box.place,choice.to)
	var crane: Dictionary=s.cranes[index]
	crane.merge({"box":choice.box,"from":box.place,"to":choice.to,"until":s.time+lift_seconds(box.place,choice.to)},true)
	if box.place==gate:
		for truck in s.trucks: if truck.box==choice.box: truck.left=s.time
	else: stack_at(box.place).boxes.pop_back()
	box.place=crane.part
	Events.add(s.events,crane.until,"lift_ends",index)
	s.orders.append({"time":s.time,"box":choice.box,"to":choice.to})
	return ""

# ------------------------------------------------------------------ what is buried

## How many containers stand on top of this one.
func over(box: int) -> int:
	var stack: Dictionary=stack_at(s.boxes[box].place)
	return 0 if stack.is_empty() else stack.boxes.size()-1-stack.boxes.find(box)

## How many lifts it takes to pick this one up: one for each container on top and its own. -1 when the other stacks have too
## little room for what stands on top, so that something must leave the yard first.
func lifts(box: int) -> int:
	var on_top: int=over(box)
	var room: int=0
	for stack in s.stacks: if stack.part!=s.boxes[box].place: room+=high()-stack.boxes.size()
	return on_top+1 if on_top<=room else -1

## Does the train of `below` leave before that of `above`, as far as the timetable says? What has missed its train waits for nothing.
## A container for the road is wanted from the moment its driver is here; before that nobody can say.
func goes_first(below: int, above: int) -> bool:
	if not s.boxes[below].missed.is_empty(): return false
	if s.boxes[below].train==NO_TRAIN and driver_for(below)<0: return false
	if not s.boxes[above].missed.is_empty(): return true
	if s.boxes[above].train==NO_TRAIN: return false
	if s.boxes[below].train==NO_TRAIN: return s.trains[s.boxes[above].train].state!="here"
	return s.site.shift.trains[s.boxes[below].train].leaves<s.site.shift.trains[s.boxes[above].train].leaves

## What this container would bury on this stack, from the timetable alone: {"under": how many containers, "first": how many of
## them leave before it, "maybe": how many a driver
## may ask for at any time, "extra": the lifts it costs at least, because it must step aside for them}.
func buries(box: int, part: int) -> Dictionary:
	var under: Array=stack_at(part).boxes.filter(func(one): return one!=box)
	var first: int=under.filter(func(one): return goes_first(one,box)).size()
	var maybe: int=under.filter(func(one): return s.boxes[one].train==NO_TRAIN and s.boxes[one].missed.is_empty() and driver_for(one)<0).size()
	return {"under":under.size(),"first":first,"maybe":maybe,"extra":mini(first,1)}

## The least number of extra lifts the whole yard still costs: one for each container that stands over one that leaves before it.
func extra_lifts() -> int:
	var count: int=0
	for stack in s.stacks:
		for i in stack.boxes.size():
			if range(i).any(func(below): return goes_first(stack.boxes[below],stack.boxes[i])): count+=1
	return count

# ------------------------------------------------------------------ the result

## What left, what waited and what missed its train or its driver. Only whole numbers and the numbers of containers.
func result() -> Dictionary:
	var out: Dictionary={"trains":[],"missed":[],"in_yard":0,"trucks":0,"back":0,"waited":0,"longest":0,"extra":0,"road":{"all":s.site.shift.road.boxes,"left":0},"empty":0}
	for train in s.trains: out.trains.append({"letter":train.letter,"left":train.boxes.size() if train.state=="gone" else 0,"all":0})
	for i in s.boxes.size():
		var box: Dictionary=s.boxes[i]
		if box.train!=NO_TRAIN: out.trains[box.train].all+=1
		if not box.missed.is_empty(): out.missed.append({"box":i,"reason":box.missed})
		if kinds.get(box.place,"") in ["stack","gate","crane"]: out.in_yard+=1
	for truck in s.trucks:
		if truck.came<0: continue
		var wait: int=(truck.left if truck.left>=0 else s.time)-truck.came
		out.trucks+=1
		out.waited+=wait
		out.longest=maxi(out.longest,wait)
	for entry in s.log:
		if entry.reason=="moved": out.extra+=1
		if entry.reason=="driver_left": out.back+=1
		if entry.reason=="handed": out.road.left+=1
		if entry.reason=="missed_driver": out.empty+=1
	return out
