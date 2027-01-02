extends "res://tests/test_case.gd"
## The rules of the container terminal (#1887, #1890, #1894, #1897, #1900), without a screen: ACC-6600 to ACC-6605, ACC-6611 and ACC-6613 to ACC-6616, ACC-6618 to ACC-6620, ACC-6622 to ACC-6624 (#1903).
const Yard=preload("res://game/sim/terminal/yard.gd")
const Events=preload("res://game/sim/terminal/events.gd")
const Causes=preload("res://game/sim/terminal/causes.gd")
const Ghost=preload("res://game/sim/terminal/ghost.gd")
const Site=preload("res://game/sim/terminal/terminal_site.gd")
const Save=preload("res://game/sim/terminal/terminal_save.gd")
const Plays=preload("res://tests/terminal_plays.gd")
const FIRST="res://Training/terminal/first-yard.json"

var first: Dictionary={} # the file as it is played; its first shift waits for the player
var site: Dictionary={} # the same without that, for the rules that hold on every site

func run() -> void:
	var read: Dictionary=Site.read(FIRST)
	check(not read.has("problem"),"the first site is sound: %s" % read.get("problem",""))
	first=read.get("site",{})
	if first.is_empty(): return quit(1)
	check(first.shift.one_problem_at_a_time==true,"the first site brings one problem at a time")
	site=first.duplicate(true)
	site.shift.erase("one_problem_at_a_time")
	Save.folder="user://terminal_tests_%d" % Time.get_ticks_usec()
	for part in [queue_in_order,same_start_same_result,nothing_is_lost,refused_changes_nothing,trains_leave_on_time,whole_shift,damaged_sites,buried_by_hand,against_the_best_answer,drivers_come_unannounced,drivers_are_served,one_record_for_each_move,planted_causes,each_second_counted_again,every_late_one_has_a_cause,the_ghost_meets_the_same,the_rule_of_the_ghost,what_a_choice_was_worth,a_save_goes_on,a_damaged_save,a_write_that_fails,one_problem_at_a_time,no_trick_always_wins]:
		part.call()
	if failures.is_empty(): print("PASS: terminal rules %d checks: ACC-6600 ACC-6601 ACC-6602 ACC-6603 ACC-6604 ACC-6605 ACC-6611 ACC-6613 ACC-6614 ACC-6615 ACC-6616 ACC-6618 ACC-6619 ACC-6620 ACC-6622 ACC-6623 ACC-6624" % checks)
	quit(0 if failures.is_empty() else 1)

func yard(from: Dictionary=site, number: int=1):
	var made=Yard.new()
	var refusal: String=made.start(from,number)
	check(refusal.is_empty(),"the yard starts: "+refusal)
	return made

## A small site: stacks, height, for each train [boxes, in the yard], and how many containers leave by road.
func small(stacks: int, high: int, trains: Array, road: int=0) -> Dictionary:
	var out: Dictionary=site.duplicate(true)
	out.shift.road.boxes=road
	out.work.lift_seconds=360
	out.parts=out.parts.filter(func(part): return part.kind!="stack" or part.id<2+stacks)
	out.kinds.stack.high=high
	out.shift.trains=out.shift.trains.slice(0,trains.size())
	for i in trains.size(): out.shift.trains[i].merge({"boxes":trains[i][0],"in_yard":trains[i][1]},true)
	return out

## Puts the containers of a yard on its stacks by name, from the bottom up; all others wait outside.
func stand(y, rows: Array) -> void:
	for stack in y.s.stacks: stack.boxes=[]
	for box in y.s.boxes: box.place=Yard.ROAD
	for i in rows.size():
		for name in rows[i]:
			var box: int=number_of(y,name)
			y.s.stacks[i].boxes.append(box)
			y.s.boxes[box].place=y.s.stacks[i].part

func number_of(y, name: String) -> int:
	for i in y.s.boxes.size(): if y.s.boxes[i].name==name: return i
	return -1

# ------------------------------------------------------------------ ACC-6600: the clock

func queue_in_order() -> void:
	var dice:=RandomNumberGenerator.new()
	dice.seed=7
	var wanted: Array=[]
	var queue: Array=[]
	for i in 500:
		var event: Dictionary={"time":dice.randi_range(0,40),"kind":Events.ORDER[dice.randi()%Events.ORDER.size()],"who":i}
		wanted.append(event)
		Events.add(queue,event.time,event.kind,event.who)
	wanted.sort_custom(func(a,b): return [a.time,Events.ORDER.find(a.kind),a.who]<[b.time,Events.ORDER.find(b.kind),b.who])
	check(Events.take(queue.duplicate(),-1).is_empty(),"nothing comes before its time")
	var got: Array=[]
	while true:
		var event: Dictionary=Events.take(queue,100)
		if event.is_empty(): break
		got.append(event)
	check(got==wanted and queue.is_empty(),"500 events come out once each, by time, then kind, then number")

func same_start_same_result() -> void:
	for way in ["ahead","random"]:
		var all: Array=[]
		for again in 2:
			var y=yard(site,5)
			Plays.play(y,way,9)
			all.append(var_to_str(y.s))
		check(all[0]==all[1],"the same start and the same choices give the same result: "+way)
	# The trucks of a shift do not depend on what the player does, nor on how the time is cut into pieces.
	var came: Array=[]
	for way in ["near","random","hold"]:
		var y=yard(site,3)
		Plays.play(y,way,1)
		came.append(y.s.trucks.map(func(truck): return truck.came))
	check(came[0]==came[1] and came[1]==came[2] and came[0].all(func(at): return at>=0),"every plan meets the same trucks")
	var steps=yard(site,3)
	var leap=yard(site,3)
	while not steps.s.over: steps.advance(37)
	leap.advance(1000000)
	check(var_to_str(steps.s)==var_to_str(leap.s),"small steps and one leap end in the same state")
	check(leap.s.time==site.shift.lasts and leap.advance(60).is_empty() and leap.s.time==site.shift.lasts,"and after the end nothing happens")
	check(yard(site,1).s.trucks!=yard(site,2).s.trucks,"another shift brings other times")
	check(only_whole(steps.s),"the state holds whole numbers and no fraction")

func only_whole(value) -> bool:
	if value is float: return false
	if value is Array: return value.all(only_whole)
	if value is Dictionary: return value.values().all(only_whole)
	return value is int or value is String or value is bool

# ------------------------------------------------------------------ ACC-6601: each container in exactly one place

func places_agree(y) -> bool:
	var held: Dictionary={}
	var add=func(box, place): held[box]=held.get(box,[])+[place]
	for stack in y.s.stacks:
		if stack.boxes.size()>y.high(): return false
		for box in stack.boxes: add.call(box,stack.part)
	for crane in y.s.cranes: if crane.box>=0: add.call(crane.box,crane.part)
	for train in y.s.trains: for box in train.boxes: add.call(box,Yard.AWAY if train.state=="gone" else y.track)
	for truck in y.s.trucks:
		if truck.came<0 and not truck.collects: add.call(truck.box,Yard.ROAD)
		elif truck.collects: pass
		elif truck.left<0: add.call(truck.box,y.gate)
		elif y.s.boxes[truck.box].place==Yard.BACK: add.call(truck.box,Yard.BACK)
	for truck in y.s.trucks: if truck.collects and y.s.boxes[truck.box].place==Yard.AWAY: add.call(truck.box,Yard.AWAY)
	return range(y.s.boxes.size()).all(func(box): return held.get(box,[])==[y.s.boxes[box].place])

func nothing_is_lost() -> void:
	var wrong: int=0
	var seen: Dictionary={}
	var looks: int=0
	for n in range(1,61):
		var from: Dictionary=small(2+n%4,1+n%3,[[1+n%6,mini(n%3,1+n%6)],[1+n%4,n%2],[3,0]].slice(0,1+n%3),n%3)
		from.kinds.gate.lanes=1+n%2
		if not Site.problem(from).is_empty(): from=small(5,3,[[3,1]])
		var y=yard(from,n)
		var at: Dictionary={}
		for i in y.s.boxes.size(): at[i]=y.s.boxes[i].place
		var dice:=RandomNumberGenerator.new()
		dice.seed=n
		while not y.s.over:
			var choice=Plays.pick(y,"random",dice)
			if choice==null: y.advance(dice.randi_range(0,400))
			else: y.act(choice)
			looks+=1
			if not places_agree(y): wrong+=1
		# The records alone lead to the same places.
		var before: int=0
		for entry in y.s.log:
			if at[entry.box]!=entry.from or entry.time<before or entry.reason not in Yard.REASONS: wrong+=1
			at[entry.box]=entry.to
			before=entry.time
			seen[entry.reason]=true
		for i in y.s.boxes.size(): if at[i]!=y.s.boxes[i].place: wrong+=1
	check(wrong==0,"60 small yards, %d looks: each container is in exactly one place, and its records lead there (%d wrong)" % [looks,wrong])
	for reason in ["truck_in","placed","moved","loaded","train_out","driver_left","missed_gate","missed_back","missed_buried","missed_free","called","handed","missed_driver"]: check(seen.has(reason),"the yards showed "+reason)

func refused_changes_nothing() -> void:
	var y=yard(site,1)
	var refused: Dictionary={}
	var bad: int=0
	var dice:=RandomNumberGenerator.new()
	while not y.s.over:
		for box in [-1,99]+range(y.s.boxes.size()):
			for to in range(0,11):
				var choice: Dictionary={"box":box,"to":to}
				var why: String=y.problem(choice)
				if why.is_empty(): continue
				refused[why]=true
				if dice.randf()>0.05: continue
				var before: String=var_to_str(y.s)
				if y.act(choice)!=why or var_to_str(y.s)!=before: bad+=1
		if y.act(Plays.pick(y,"ahead",dice))!="": y.advance_to_next()
	check(bad==0,"a refused choice says why and changes nothing")
	for garbage in [null,{},{"box":"1","to":2},{"box":1},[1,2],{"box":1.0,"to":2},{"box":0,"to":8}]:
		var before: String=var_to_str(y.s)
		check(y.act(garbage)=="This choice does not exist." and var_to_str(y.s)==before,"%s is no choice" % [garbage])
	for why in ["This container is not in the yard.","This container is already on its train.","A crane is already lifting this container.","A crane is working at this stack.","Other containers stand on top of this one.","No train stands on the track.","The train on the track goes somewhere else.","This stack is full.","The container stands there already.","No crane is free.","No driver is here for this container.","This container leaves by road, with its driver."]: check(refused.has(why),"a shift showed: "+why)
	y=yard(site,1)
	y.advance(1000000)
	check(y.act({"box":y.s.stacks.filter(func(stack): return not stack.boxes.is_empty())[0].boxes.back(),"to":7})=="The shift is over.","after the shift nothing moves")

# ------------------------------------------------------------------ ACC-6602: trains

func trains_leave_on_time() -> void:
	var y=yard(small(3,3,[[3,3]]),1)
	var train: Dictionary=y.s.site.shift.trains[0]
	stand(y,[["A1","A2"],["A3"],[]])
	check(y.act({"box":number_of(y,"A2"),"to":y.track})=="No train stands on the track.","before the train comes nothing can be loaded")
	y.advance(train.arrives)
	check(y.train_here()==0,"the train comes on the second")
	check(y.act({"box":number_of(y,"A1"),"to":y.track})=="Other containers stand on top of this one.","the lower one is buried")
	check(y.act({"box":number_of(y,"A2"),"to":y.track}).is_empty() and y.s.boxes[number_of(y,"A2")].place in [8,9],"the top one hangs on a crane")
	# Stack 2 (y 11719) to the track (y 3500), straight across: 8219 mm at 500 mm/s, and 360 s for the lift.
	check(y.lift_seconds(2,7)==360+8219/500 and y.s.cranes[0].until==train.arrives+376,"a lift takes its time and the way")
	y.advance(375)
	check(y.s.trains[0].boxes.is_empty(),"one second too early")
	y.advance(1)
	check(y.s.trains[0].boxes==[number_of(y,"A2")],"and there it stands")
	y.advance(train.cutoff-376-y.s.time)
	var in_time=yard(small(3,3,[[3,3]]),1)
	in_time.s=y.s.duplicate(true)
	check(in_time.act({"box":number_of(y,"A1"),"to":y.track}).is_empty(),"a lift may end exactly at the cut-off")
	y.advance(1)
	check(y.act({"box":number_of(y,"A1"),"to":y.track})=="This lift would end after the cut-off of the train.","a second later it may not")
	y.advance(train.leaves-y.s.time-1)
	check(y.train_here()==0,"it waits for its time")
	y.advance(1)
	check(y.s.trains[0].state=="gone" and y.s.boxes[number_of(y,"A2")].place==Yard.AWAY,"and leaves on time, full or not")
	check(y.s.boxes[number_of(y,"A1")].missed=="missed_free" and y.s.boxes[number_of(y,"A2")].missed=="","who is left behind is recorded")
	in_time.advance_to_next()
	check(in_time.s.time==train.cutoff and in_time.s.trains[0].boxes.size()==2,"the last lift counts")
	# One case for each reason.
	for row in [["missed_buried",[["A1","A2"],[],[]],"A1"],["missed_road",[["A1"],[],[]],"A2"]]:
		y=yard(small(3,3,[[3,3]]),1)
		stand(y,row[1])
		y.advance(train.leaves)
		check(y.s.boxes[number_of(y,row[2])].missed==row[0],"recorded as "+row[0])
	y=yard(small(3,3,[[3,3]]),1)
	stand(y,[["A1"],[],[]])
	y.advance(train.cutoff-60)
	check(y.act({"box":number_of(y,"A1"),"to":3}).is_empty(),"moved in the last minute before the cut-off")
	y.advance(60)
	check(y.s.boxes[number_of(y,"A1")].missed=="missed_crane","recorded as missed_crane")
	# The reason belongs to the cut-off: what happens until the departure does not change it, and nothing is warned of any more.
	y=yard(small(3,3,[[3,3],[3,1]]),1)
	stand(y,[["A1","B1"],[],[]])
	y.advance(train.cutoff)
	check(y.s.boxes[number_of(y,"A1")].missed=="missed_buried" and y.s.log.filter(func(one): return one.reason=="missed_buried" and one.time==train.cutoff).size()==1,"buried at the cut-off is the reason")
	check(y.extra_lifts()==0 and y.buries(number_of(y,"B1"),2)=={"under":1,"first":0,"maybe":0,"extra":0},"between the cut-off and the departure nobody has to step aside for it")
	check(y.act({"box":number_of(y,"B1"),"to":3}).is_empty(),"B1 is taken off it")
	y.advance(train.leaves-train.cutoff)
	check(y.s.trains[0].state=="gone" and y.s.boxes[number_of(y,"A1")].missed=="missed_buried","and at the departure it is still the reason")
	for patience in [60,100000]:
		var from: Dictionary=small(3,3,[[1,0]])
		from.work.patience_seconds=patience
		y=yard(from,1)
		y.advance(train.leaves)
		check(y.s.boxes[0].missed==("missed_back" if patience==60 else "missed_gate"),"a container still on its truck, or taken back")

func whole_shift() -> void:
	var y=yard(first,1)
	var orders: int=Plays.play(y,"ahead")
	var result: Dictionary=y.result()
	var left: int=result.trains.reduce(func(sum,train): return sum+train.left,0)
	check(result.trains.size()==3 and result.trains.all(func(train): return train.all==6) and left+result.road.left+result.missed.size()==22 and result.road.all==4,"22 containers either left or were late: %s" % [result])
	check(result.in_yard+left+result.road.left+result.back==22 and result.trucks==13 and result.longest*13>=result.waited and result.longest<=site.work.patience_seconds+500,"what waited is counted once")
	check(result.extra==y.s.log.filter(func(entry): return entry.reason=="moved").size() and orders>=22-result.missed.size(),"extra lifts are the moves inside the yard")

# ------------------------------------------------------------------ ACC-6603: the site file

func damaged_sites() -> void:
	check(Site.read("res://Training/no-such-site.json").problem=="The site file could not be read.","a missing file")
	for text in ["","{","[]","7","null","{\"format\":1}"]: check(Site.parse(text).has("problem"),"'%s' is no site" % text)
	# Every single value of the good file, taken away or replaced: a sentence or a sound site, never a broken start.
	var accepted: int=0
	var tried: int=0
	for path in paths(first):
		for value in [null,"x",-1,0,1.5,1000000000000,[],{},true]:
			if path.size()>4 and value in [0,true] : continue
			var bad: Dictionary=first.duplicate(true)
			var holder=bad
			for key in path.slice(0,-1): holder=holder[key]
			if value==null and holder is Dictionary: holder.erase(path.back())
			else: holder[path.back()]=value
			tried+=1
			var refusal: String=Site.problem(bad)
			if not refusal.is_empty():
				if not refusal.ends_with(".") and not refusal.contains(": "): check(false,"no sentence: "+refusal)
				continue
			accepted+=1
			var y=Yard.new()
			check(y.start(bad,1).is_empty() and y.advance(20000).size()>0,"%s = %s is accepted, so it runs" % [path,value])
	print("sites: %d changes tried, %d still sound" % [tried,accepted])
	var old=yard()
	var before: String=var_to_str(old.s)
	check(old.start({},1)!="" and var_to_str(old.s)==before,"a refused site leaves the yard that stands there")
	var cases: Dictionary={
		"Part 3 stands on another part.":func(s): s.parts[2].at_mm=[18000,11000],
		"Part 6 lies outside the site.":func(s): s.parts[5].at_mm=[80000,10500],
		"Each part needs a number of its own.":func(s): s.parts[2].id=2,
		"No crane reaches part 6.":func(s): s.kinds.crane.size_mm=[70000,20000],
		"The road or the rail of part 1 does not reach the edge of the site.":func(s): s.kinds.gate.points[0].at_mm=[10,10],
		"The site needs one gate and one track.":func(s): s.parts.remove_at(0),
		"Train B needs an arrival, then a cut-off, then a departure, and the track to itself.":func(s): s.shift.trains[1].arrives=4200,
		"The containers that leave by road need a letter of their own and a number.":func(s): s.shift.road.letter="A",
		"The times of the drivers who collect are missing or wrong.":func(s): s.shift.road.until=s.shift.lasts+1,
		"The busy hours need an order, and a number that says how many times busier they are.":func(s): s.shift.road.busy.append({"from":3000,"until":3600,"times":2}),
		"Train A has more containers than places.":func(s): s.shift.trains[0].boxes=7,
		"More containers stand in the yard than it has places.":func(s): s.kinds.stack.high=1,
		"This site file was made for another version of the game.":func(s): s.format=2}
	for sentence in cases:
		var bad: Dictionary=first.duplicate(true)
		cases[sentence].call(bad)
		check(Site.problem(bad)==sentence,"%s · got: %s" % [sentence,Site.problem(bad)])

func paths(value, at: Array=[]) -> Array:
	var out: Array=[] if at.is_empty() else [at]
	if value is Dictionary: for key in value: out.append_array(paths(value[key],at+[key]))
	if value is Array: for i in mini(value.size(),3): out.append_array(paths(value[i],at+[i]))
	return out

# ------------------------------------------------------------------ ACC-6604: what is buried

func buried_by_hand() -> void:
	var y=yard(small(3,3,[[6,3],[4,2]]),1)
	stand(y,[["A1","B1","A2"],["B2","A3"],[]])
	check(y.over(number_of(y,"A1"))==2 and y.lifts(number_of(y,"A1"))==3,"two stand on A1, so it takes three lifts")
	check(y.over(number_of(y,"B1"))==1 and y.lifts(number_of(y,"A2"))==1 and y.lifts(number_of(y,"B2"))==2,"and the others")
	check(y.extra_lifts()==1,"only B1 stands over one that leaves before it")
	check(y.buries(number_of(y,"B3"),y.s.stacks[1].part)=={"under":2,"first":1,"maybe":0,"extra":1},"B3 on B2 and A3 buries two, and one of them leaves first")
	check(y.buries(number_of(y,"A4"),y.s.stacks[1].part)=={"under":2,"first":0,"maybe":0,"extra":0},"A4 there may leave before they do")
	check(y.buries(number_of(y,"B3"),y.s.stacks[2].part)=={"under":0,"first":0,"maybe":0,"extra":0},"an empty stack buries nothing")
	check(y.buries(number_of(y,"A3"),y.s.stacks[1].part).under==1,"a container does not bury itself")
	stand(y,[["A1","B1","A2"],["B2","A3","B3"],["A4","A5","B4"]])
	check(y.lifts(number_of(y,"A1"))==-1 and y.lifts(number_of(y,"A2"))==1,"in a full yard what is buried cannot be reached")
	check(y.buries(number_of(y,"B1"),y.s.stacks[0].part).first==2,"A1 and A2 both leave before B1")
	y.s.boxes[number_of(y,"A1")].missed="missed_buried"
	check(y.buries(number_of(y,"B1"),y.s.stacks[0].part).first==1,"what has missed its train waits for nothing")
	var hidden=yard(site,1)
	var other=yard(site,1)
	for truck in other.s.trucks: truck.arrives+=777
	check(range(22).all(func(box): return hidden.s.stacks.all(func(stack): return hidden.buries(box,stack.part)==other.buries(box,stack.part))),"the hint does not use the hidden arrival times")

# ------------------------------------------------------------------ ACC-6605: against the best answer

## Every order of moves is tried, the fewest lifts first. Columns are lists of trains (0 leaves first); `aim` is a column and
## a height to be reached, or null for the whole yard in the order of the trains. Returns the lifts inside the yard, or -1.
func fewest(columns: Array, height: int, aim) -> int:
	var now: Array=[columns]
	var known: Dictionary={columns:true}
	var moves: int=0
	while not now.is_empty():
		var later: Array=[]
		for state in now:
			if aim!=null:
				if state[aim[0]].size()==aim[1]+1: return moves
			else:
				state=emptied(state)
				if state.all(func(column): return column.is_empty()): return moves
			for a in state.size():
				if state[a].is_empty(): continue
				for b in state.size():
					if a==b or state[b].size()>=height: continue
					var next: Array=state.duplicate(true)
					next[b].append(next[a].pop_back())
					if known.has(next): continue
					known[next]=true
					later.append(next)
		now=later
		moves+=1
	return -1

## Takes out what can leave now: the top ones of the earliest train that is still here. That never costs a lift.
func emptied(columns: Array) -> Array:
	var out: Array=columns.duplicate(true)
	while true:
		var first: int=99
		for column in out: for one in column: first=mini(first,one)
		var took: bool=false
		for column in out:
			while not column.is_empty() and column.back()==first:
				column.pop_back()
				took=true
		if not took: return out
	return out

func against_the_best_answer() -> void:
	var dice:=RandomNumberGenerator.new()
	dice.seed=1890
	var reached: int=0
	var closed: int=0
	var equal: int=0
	var clearable: int=0
	for n in 120:
		var height: int=2+n%2
		var y=yard(small(3,height,[[6,0],[6,0],[6,0]]),1)
		var columns: Array=[[],[],[]]
		var names: Array=[[],[],[]]
		var next: Array=[1,1,1]
		for i in dice.randi_range(3,3*height if n%5==0 else 3*height-2):
			var open: Array=range(3).filter(func(c): return columns[c].size()<height)
			var c: int=open[dice.randi()%open.size()]
			var train: int=dice.randi()%3
			if next[train]>6: continue
			columns[c].append(train)
			names[c].append("ABC"[train]+str(next[train]))
			next[train]+=1
		stand(y,names)
		for c in 3:
			for at in columns[c].size():
				var best: int=fewest(columns,height,[c,at])
				var said: int=y.lifts(number_of(y,names[c][at]))
				if best<0: closed+=1
				else: reached+=1
				check(said==(-1 if best<0 else best+1),"%s, %s: %d lifts, the full search says %d" % [names,names[c][at],said,best+1])
		var all: int=fewest(columns,height,null)
		if all<0: continue
		clearable+=1
		equal+=int(all==y.extra_lifts())
		check(y.extra_lifts()<=all and (y.extra_lifts()>0)==(all>0),"%s: at least %d extra lifts, the best answer needs %d" % [names,y.extra_lifts(),all])
	print("best answer: %d containers reached as said, %d closed in; the whole yard: %d of %d equal to the best" % [reached,closed,equal,clearable])
	check(reached>200 and closed>5 and clearable>60,"the yards were worth the search")

# ------------------------------------------------------------------ ACC-6611: drivers without a booking

func drivers_come_unannounced() -> void:
	var road: Dictionary=site.shift.road
	var busy: Dictionary=road.busy[0]
	var inside: int=0
	var all: int=0
	for n in range(1,501):
		var y=yard(site,n)
		for truck in y.s.trucks:
			if not truck.collects: continue
			all+=1
			inside+=int(truck.arrives>=busy.from and truck.arrives<busy.until)
			if truck.arrives<road.from or truck.arrives>road.until: check(false,"shift %d: a driver comes at %d" % [n,truck.arrives])
	var length: int=busy.until-busy.from
	var share: float=length*busy.times/float(road.until-road.from+1+length*(busy.times-1))
	check(all==2000 and absf(inside/float(all)-share)<0.03,"more drivers come in the busy hour: %.3f, expected %.3f" % [inside/float(all),share])
	# Nothing that a player can ask shows who comes next.
	var y=yard(site,1)
	var other=yard(site,1)
	other.s.trucks.map(func(truck): truck.arrives+=777)
	check(y.choices()==other.choices() and y.extra_lifts()==other.extra_lifts() and range(18,22).all(func(box): return y.driver_for(box)==-1),"the times to come are in no answer of the yard")
	var without: Dictionary=site.duplicate(true)
	without.shift.road.boxes=0
	check(Site.problem(without).is_empty() and yard(without,1).s.trucks.map(func(truck): return truck.arrives)==y.s.trucks.slice(0,9).map(func(truck): return truck.arrives),"a site may have none, and the other trucks come as before")

## A small yard in which the drivers come exactly when the test says: [name, second] pairs.
func called(stacks: int, rows: Array, calls: Array, change: Callable=Callable()):
	var from: Dictionary=small(stacks,3,[[6,3],[4,2]],3)
	from.shift.road.merge({"from":0,"until":from.shift.lasts,"busy":[]},true)
	if change.is_valid(): change.call(from)
	var y=yard(from,1)
	stand(y,rows)
	y.s.events=y.s.events.filter(func(event): return event.kind!="truck_in")
	for call in calls:
		for i in y.s.trucks.size():
			if y.s.boxes[y.s.trucks[i].box].name!=call[0]: continue
			y.s.trucks[i].arrives=call[1]
			Events.add(y.s.events,call[1],"truck_in",i)
	return y

func drivers_are_served() -> void:
	# R1 lies under B1, R2 under R3, which is wanted itself; both drivers come in the same second.
	var y=called(3,[["R1","B1"],["R2","R3"],[]],[["R1",100],["R3",100],["R2",130]])
	var box=func(name): return number_of(y,name)
	check(y.act({"box":box.call("R3"),"to":y.gate})=="No driver is here for this container.","before the driver is here nothing can be handed over")
	check(y.buries(box.call("B1"),3)=={"under":2,"first":0,"maybe":2,"extra":0},"what a driver may ask for is counted, and no lift is promised")
	check(y.extra_lifts()==0,"and nothing is known to be in the way")
	y.advance(100)
	check(y.waiting().map(func(i): return y.s.boxes[y.s.trucks[i].box].name)==["R1","R3"],"two trucks in the same second keep one order: %s" % [y.waiting()])
	check(y.extra_lifts()==1 and y.buries(box.call("B1"),3).first==1,"now B1 is in the way of a driver, and R3 is wanted")
	y.advance(30)
	check(y.act({"box":box.call("R1"),"to":y.gate})=="Other containers stand on top of this one.","the buried one cannot be handed over")
	check(not y.goes_first(box.call("R2"),box.call("R3")),"R3 leaves with its own driver, so it need not step aside for R2")
	check(y.act({"box":box.call("R3"),"to":y.gate}).is_empty(),"R3 goes to its driver")
	check(y.act({"box":box.call("R3"),"to":y.gate})=="A crane is already lifting this container.","once")
	check(y.waiting().size()==3,"the truck stands in its lane until the lift ends")
	check(y.act({"box":box.call("B1"),"to":4}).is_empty(),"the other crane digs")
	y.advance(600)
	check(y.s.boxes[box.call("R3")].place==Yard.AWAY and y.waiting().size()==2 and y.in_lane(box.call("R2")),"R3 has left, and the truck for R2 drives into the free lane")
	check(y.act({"box":box.call("R1"),"to":y.gate}).is_empty() and y.act({"box":box.call("R2"),"to":y.gate}).is_empty(),"then the other two")
	y.advance(600)
	var result: Dictionary=y.result()
	check(result.road=={"all":3,"left":3} and result.empty==0 and y.waiting().is_empty(),"all three left by road: %s" % [result])
	# The lane: a third truck waits behind the gate, and its container waits with it.
	y=called(3,[["R1"],["R2"],["R3"]],[["R1",10],["R2",10],["R3",20]])
	y.advance(20)
	check(y.act({"box":box.call("R3"),"to":y.gate})=="The driver for this container still waits behind the gate.","behind the gate nobody is served")
	# A driver who leaves with empty hands, and one who is being served in that second.
	var patience: int=site.work.patience_seconds
	y=called(3,[["R1"],["R2"],[]],[["R1",10],["R2",10]])
	y.advance(10+patience-1)
	check(y.act({"box":box.call("R1"),"to":y.gate}).is_empty(),"the crane takes R1 in the last second")
	y.advance(1)
	check(y.s.boxes[box.call("R2")].missed=="missed_driver" and y.s.boxes[box.call("R1")].missed=="","the other driver leaves with empty hands")
	check(y.act({"box":box.call("R2"),"to":y.gate})=="No driver is here for this container.","and is not here any more")
	y.advance(600)
	check(y.s.boxes[box.call("R1")].place==Yard.AWAY and y.result().empty==1 and y.result().missed.filter(func(one): return one.box==box.call("R2")).size()==1,"R1 left, R2 stays")
	# A container that a crane puts on another stack is not with its driver.
	y=called(3,[["R1"],[],[]],[["R1",10]])
	y.advance(10+patience-1)
	check(y.act({"box":box.call("R1"),"to":3}).is_empty(),"moved at the wrong moment")
	y.advance(1)
	check(y.s.boxes[box.call("R1")].missed=="missed_driver","the driver does not wait for that")
	# The shift ends while a driver waits.
	y=called(3,[["R1"],[],[]],[["R1",10800-60]])
	y.advance(10800-60)
	check(y.act({"box":box.call("R1"),"to":y.gate})=="This lift would end after the shift.","too late to begin")
	y.advance(60)
	check(y.s.over and y.s.boxes[box.call("R1")].missed=="missed_shift" and y.s.log.back().reason=="missed_shift" and y.result().longest==60,"the driver still waits when the shift ends, and that is recorded")
	# A full yard: nothing can step aside, so what is buried stays there until the top one leaves.
	y=called(3,[["R1","A1","A2"],["A3","A4","A5"],["B1","B2","B3"]],[["R1",10]])
	y.advance(10)
	check(y.lifts(box.call("R1"))==-1 and y.choices().is_empty(),"in a full yard there is no choice before the train comes")
	y.advance(site.shift.trains[0].arrives)
	check(y.choices().any(func(one): return one=={"box":box.call("A2"),"to":y.track}),"then the train makes room")

# ------------------------------------------------------------------ ACC-6615: the history of each container

func one_record_for_each_move() -> void:
	for n in range(1,21):
		var y=yard(site,n)
		var orders: int=Plays.play(y,"ahead")
		var moved: int=y.s.log.filter(func(one): return one.reason in ["placed","moved","loaded","handed"]).size()
		# Besides the lifts a container has at most: came or called, driver left or too late, left with the train.
		if moved!=orders or y.s.log.size()>orders+3*y.s.boxes.size(): check(false,"shift %d: %d records for %d lifts" % [n,y.s.log.size(),orders])
		for entry in y.s.log: if entry.keys()!=["time","box","from","to","reason"]: check(false,"a record holds only time, container, two places and the reason")
		# The records alone give back the yard of the morning.
		var start=yard(site,n)
		var first: Dictionary=Causes.first_stacks(y,Causes.steps(y))
		check(start.s.stacks.all(func(stack): return first[stack.part]==stack.boxes),"shift %d: the records lead back to the first minute" % n)

# ------------------------------------------------------------------ ACC-6616: the cause

func cause_of(y, name: String) -> Array: return Causes.find(y,number_of(y,name)).most.map(func(one): return [one.kind,y.s.boxes[one.by].name if one.by>=0 else "",one.since,one.seconds])

func planted_causes() -> void:
	var train: Dictionary=site.shift.trains[0]
	# From the train's arrival until the last second in which a lift of 376 s (stack 2, 360 s and the way) is in time.
	var whole: int=train.cutoff-376-train.arrives
	var y=called(3,[["A1","B1"],["A2"],[]],[])
	y.advance(train.leaves)
	check(cause_of(y,"A1")==[["buried","B1",-1,whole]],"B1 stood on it from the start: %s" % [cause_of(y,"A1")])
	check(cause_of(y,"A2")==[["free","",-1,whole]],"A2 stood free: %s" % [cause_of(y,"A2")])
	y=called(3,[["A1"],["B1"],[]],[])
	check(y.act({"box":number_of(y,"B1"),"to":2}).is_empty(),"B1 is put on A1")
	var landed: int=y.lift_seconds(3,2)
	y.advance(train.leaves)
	check(cause_of(y,"A1")==[["buried","B1",landed,whole]],"a choice at a known second: %s" % [cause_of(y,"A1")])
	check(Causes.journey(y,number_of(y,"A1")).map(func(one): return [one.time,one.what])==[[train.cutoff,"missed_buried"],[landed,"covered"],[0,"start"]],"its journey backwards: %s" % [Causes.journey(y,number_of(y,"A1"))])
	# Two causes that took the same time: B1 is lifted off exactly in the middle, and A1 stands free for the other half.
	y=called(3,[["A1","B1"],[],[]],[])
	var off: int=y.lift_seconds(2,3)
	y.advance(train.arrives+whole/2-off)
	check(y.act({"box":number_of(y,"B1"),"to":3}).is_empty(),"B1 is taken off")
	y.advance(train.leaves-y.s.time)
	check(whole%2==0 and cause_of(y,"A1")==[["buried","B1",-1,whole/2],["free","",-1,whole/2]],"two equal causes are both named: %s" % [cause_of(y,"A1")])
	# Both cranes at other work all the time.
	y=called(5,[["A1"],["B1"],["B2"],[],[]],[])
	y.advance(train.arrives)
	while y.s.time<train.cutoff-376:
		for name in ["B1","B2"]:
			for to in [3,4,5,6]: if y.crane_free() and y.s.boxes[number_of(y,name)].place>0 and y.kinds[y.s.boxes[number_of(y,name)].place]=="stack" and y.stack_at(to).boxes.is_empty(): y.act({"box":number_of(y,name),"to":to})
		y.advance_to_next()
	y.advance(train.leaves-y.s.time)
	check(cause_of(y,"A1")[0][0]=="busy","both cranes did other work: %s" % [Causes.find(y,number_of(y,"A1")).parts])
	# On the road, behind the gate, and a full yard.
	y=called(3,[[],[],[]],[["A4",train.arrives+1000]])
	y.advance(train.leaves)
	check(cause_of(y,"A4")[0][0]=="road","its truck came late: %s" % [cause_of(y,"A4")])
	y=called(3,[["R1"],["R2"],["R3"]],[["R1",10],["R2",10],["R3",20]])
	y.advance(5000)
	check(cause_of(y,"R3")[0][0]=="queue" and cause_of(y,"R1")==[["free","",-1,site.work.patience_seconds]],"R3 waited behind the gate: %s" % [cause_of(y,"R3")])
	y=called(3,[["B1","A1","A2"],["B2","A3","R1"],["R2","R3","B3"]],[["A4",0]])
	y.advance(site.work.patience_seconds)
	check(y.s.boxes[number_of(y,"A4")].place==Yard.BACK,"its driver took A4 back")
	y.advance(train.leaves-y.s.time)
	check(cause_of(y,"A4")==[["full","",-1,site.work.patience_seconds]],"no stack had room: %s" % [cause_of(y,"A4")])
	# One place is left and a crane works there: the other crane is free, and still nothing can be chosen.
	y=called(3,[["B1","A1","A2"],["B2","A3","R1"],["R2"]],[["A4",0],["A5",100]])
	y.advance(0)
	check(y.act({"box":number_of(y,"A4"),"to":4}).is_empty(),"A4 goes to the last stack with room")
	var ends: int=y.s.cranes[0].until
	y.advance(100)
	check(y.crane_free() and y.choices().filter(func(one): return one.box==number_of(y,"A5")).is_empty(),"a crane is free, but no place can be chosen for A5")
	y.advance(train.leaves-y.s.time)
	var parts: Dictionary={}
	for part in Causes.find(y,number_of(y,"A5")).parts: parts[part.kind]=part.seconds
	check(parts.get("shut",0)==ends-100 and parts.values().max()<=site.work.patience_seconds,"that time is no choice of the player: %s" % [parts])
	# A driver who comes in the last minutes: nobody could have been quick enough.
	y=called(3,[["R1"],[],[]],[["R1",10800-60]])
	y.advance(10800)
	check(cause_of(y,"R1")==[["short","",-1,60]],"too late to begin: %s" % [cause_of(y,"R1")])
	var before: String=var_to_str(y.s)
	Causes.find(y,0)
	check(var_to_str(y.s)==before,"asking changes nothing")

## The same shift again, second by second, with a sum of its own: who stood on each late container, hung over it, and since when.
func each_second_counted_again() -> void:
	# B1 is put on A1 while the train stands there: the way and the standing are one stay.
	var y=yard()
	stand(y,[["A1"],["B1"]])
	y.s.events=y.s.events.filter(func(event): return event.kind!="truck_in")
	y.advance(2850)
	check(y.act({"box":number_of(y,"B1"),"to":y.s.stacks[0].part}).is_empty(),"B1 goes onto A1")
	var lands: int=y.s.cranes[0].until
	y.advance(5000)
	var until: int=site.shift.trains[0].cutoff-y.lift_seconds(y.s.stacks[0].part,y.track)
	check(cause_of(y,"A1")==[["buried","B1",lands,until-2850]],"one container is one cause: %s" % [Causes.find(y,number_of(y,"A1"))])
	var late: int=0
	var on_the_way: int=0
	for n in range(1,7):
		y=yard(site,n)
		Plays.play(y,["near","gate","random"][n%3],n)
		var causes: Dictionary={}
		var own: Dictionary={}
		for one in y.result().missed:
			causes[one.box]=Causes.find(y,one.box)
			own[one.box]={}
		var twin=yard(site,n)
		var next: int=0
		for second in int(site.shift.lasts):
			twin.advance(second-twin.s.time)
			while next<y.s.orders.size() and y.s.orders[next].time==second:
				twin.act(y.s.orders[next])
				next+=1
			for box in causes:
				if second<causes[box].from or second>=causes[box].until: continue
				var key: Array=held_now(twin,box)
				own[box][key]=own[box].get(key,0)+1
				on_the_way+=int(key[2]>second)
		check(next==y.s.orders.size(),"shift %d is played to its end" % n)
		for box in causes:
			late+=1
			if causes[box].most[0].kind=="short": continue
			var said: Dictionary={}
			var whole: int=0
			for part in causes[box].parts:
				var key: Array=[part.kind if part.kind in ["road","crane","buried","free"] else "no choice",part.by,part.since]
				said[key]=said.get(key,0)+part.seconds
				whole+=part.seconds
			if said!=own[box] or whole!=causes[box].until-causes[box].from: check(false,"shift %d, %s: the page counts %s, the clock %s" % [n,y.s.boxes[box].name,said,own[box]])
	check(late>=20 and on_the_way>0,"%d late containers counted again, %d seconds under one on its way" % [late,on_the_way])

## [kind, the container on top or -1, the second at which that one lands or landed here or -1], read from the yard as it stands.
func held_now(y, box: int) -> Array:
	var place: int=y.s.boxes[box].place
	if place==Yard.ROAD: return ["road",-1,-1]
	if y.kinds.get(place)=="crane": return ["crane",-1,-1]
	if y.kinds.get(place)=="stack":
		var above: Array=y.stack_at(place).boxes.slice(y.stack_at(place).boxes.find(box)+1)
		for crane in y.s.cranes:
			if crane.box<0 or not above.is_empty(): continue
			if crane.to==place: return ["buried",crane.box,crane.until]
			if crane.from==place: above=[crane.box]
		if not above.is_empty():
			var came_here: Array=y.s.log.filter(func(record): return record.box==above[0] and record.to==place and record.reason in ["placed","moved"])
			return ["buried",above[0],-1 if came_here.is_empty() else came_here.back().time]
	return ["free" if y.choices().any(func(choice): return choice.box==box and (place==y.gate or y.kinds[choice.to]!="stack")) else "no choice",-1,-1] # what the yard itself would have accepted

func every_late_one_has_a_cause() -> void:
	var late: int=0
	var seen: Dictionary={}
	for n in range(1,61):
		for way in ["near","random","gate"]:
			var y=yard(site,n)
			Plays.play(y,way,n)
			for one in y.result().missed:
				var cause: Dictionary=Causes.find(y,one.box)
				late+=1
				for part in cause.most: seen[part.kind]=true
				var sum: int=cause.parts.reduce(func(all,part): return all+part.seconds,0)
				if cause.most.is_empty() or sum!=maxi(cause.until-cause.from,0) and cause.most[0].kind!="short" or cause.parts.any(func(part): return part.kind not in Causes.KINDS): check(false,"shift %d, %s: %s" % [n,y.s.boxes[one.box].name,cause])
				var way_back: Array=Causes.journey(y,one.box)
				if way_back.is_empty() or not range(way_back.size()-1).all(func(i): return way_back[i].time>=way_back[i+1].time): check(false,"a journey runs backwards")
				if one.reason=="missed_buried" and not cause.parts.any(func(part): return part.kind=="buried"): check(false,"shift %d: %s was buried, and the cause does not know" % [n,y.s.boxes[one.box].name])
	check(late>300 and seen.size()>=5,"%d late containers, every second has one owner; causes: %s" % [late,seen.keys()])

# ------------------------------------------------------------------ ACC-6618 to ACC-6620: the Ghost

func the_ghost_meets_the_same() -> void:
	for n in range(1,11):
		var y=yard(site,n)
		Plays.play(y,"random",n)
		var before: String=var_to_str(y.s)
		var ghost=Ghost.again(y)
		Ghost.finish(ghost)
		check(ghost.s.trucks.map(func(truck): return [truck.box,truck.came])==y.s.trucks.map(func(truck): return [truck.box,truck.came]),"shift %d: both yards meet the same trucks in the same second" % n)
		check(ghost.s.site==y.s.site and ghost.s.boxes.map(func(box): return [box.name,box.train])==y.s.boxes.map(func(box): return [box.name,box.train]),"and the same trains and containers")
		# The player's own choices, given again in the same seconds, lead to the same yard.
		var twin=Ghost.again(y)
		for order in y.s.orders:
			twin.advance(order.time-twin.s.time)
			twin.act({"box":order.box,"to":order.to})
		twin.advance(y.s.time-twin.s.time)
		check(var_to_str(twin.s)==before and var_to_str(y.s)==before,"equal choices give equal results")

func the_rule_of_the_ghost() -> void:
	# The train before the driver, the longest wait first, the lowest free stack, and digging only for who is here.
	var name=func(y, choice): return null if choice==null else [y.s.boxes[choice.box].name,choice.to]
	var y=called(3,[["A1"],["R1"],["R2","A2"]],[["R1",site.shift.trains[0].arrives-30],["R2",site.shift.trains[0].arrives-20]])
	check(Ghost.pick(y)==null,"before anybody comes the Ghost does nothing")
	y.advance(site.shift.trains[0].arrives)
	for wanted in [["A1",y.track],["A2",y.track]]:
		check(name.call(y,Ghost.pick(y))==wanted,"the train comes first: %s, got %s" % [wanted,name.call(y,Ghost.pick(y))])
		y.act(Ghost.pick(y))
	y.advance(400)
	check(name.call(y,Ghost.pick(y))==["R1",y.gate],"then the driver who has waited longest")
	y=called(3,[["B1"],["A1","B3"],[]],[["R1",10]])
	check(Ghost.pick(y)==null,"it does not dig for a train that is not here")
	y.advance(site.shift.trains[0].arrives)
	check(name.call(y,Ghost.pick(y))==["B3",4],"it digs now, and puts B3 on the lowest stack: %s" % [name.call(y,Ghost.pick(y))])
	# It cannot know who comes next: with other times for what is still on the road it chooses the same.
	var wrong: int=0
	for n in range(1,11):
		y=yard(first,n)
		while not y.s.over:
			var other=Yard.new()
			other.s=y.s.duplicate(true)
			other.know_site()
			for truck in other.s.trucks: if truck.came<0: truck.arrives+=999
			for event in other.s.events: if event.kind=="truck_in": event.time+=999
			var choice=Ghost.pick(y)
			if choice!=Ghost.pick(other): wrong+=1
			if choice==null: y.advance_to_next()
			else: y.act(choice)
	check(wrong==0,"the Ghost uses nothing that a player cannot see")

func what_a_choice_was_worth() -> void:
	var better: int=0
	var worse: int=0
	var began: int=Time.get_ticks_msec()
	for n in range(1,21):
		var y=yard(first,n)
		Plays.play(y,["planned","near","random","drivers"][n%4],n)
		var found: Dictionary=Ghost.compare(y)
		var mine: Array=Ghost.counts(y.result())
		var its: Array=Ghost.counts(found.result)
		# What the choices were worth adds up to the whole difference, so none is forgotten or counted twice.
		var sum: Array=[0,0]
		for turn in found.turns:
			sum[0]+=turn.late
			sum[1]+=turn.waited
		check([its[0]+sum[0],its[1]+sum[1]]==mine,"shift %d: %s and the turns %s make %s" % [n,its,sum,mine])
		check(range(found.turns.size()-1).all(func(i): return absi(found.turns[i].late)>=absi(found.turns[i+1].late) or absi(found.turns[i].late)==absi(found.turns[i+1].late)),"the largest difference comes first")
		better+=int(mine[0]<its[0])
		worse+=int(mine[0]>its[0])
	print("the Ghost beside 20 shifts: %d ms each" % [(Time.get_ticks_msec()-began)/20])
	check(better>=2 and worse>=3,"some ways do better than the Ghost and some worse: %d, %d" % [better,worse])
	var same=yard(first,4)
	Ghost.finish(same)
	check(Ghost.compare(same)=={"result":same.result(),"turns":[]},"who plays like the Ghost differs in nothing")
	var idle=yard(first,4)
	idle.advance(100000)
	var turns: Array=Ghost.compare(idle).turns
	check(turns.size()==1 and turns[0].box==-1 and turns[0].late==22-same.result().missed.size(),"who does nothing has one turn: time passed: %s" % [turns])

# ------------------------------------------------------------------ ACC-6632, ACC-6633: the first shift waits for the player

func came(y, collects: bool) -> Array: return y.s.trucks.filter(func(truck): return truck.collects==collects and truck.came>=0)

func one_problem_at_a_time() -> void:
	# Who does nothing meets one truck at a time, and still everybody comes while the site says that they come.
	var y=yard(first,1)
	var alone: bool=true
	while not y.s.over:
		y.advance_to_next()
		if y.s.time<y.latest(y.s.trucks[0]): alone=alone and y.waiting().size()<=1 and came(y,true).is_empty()
	check(alone,"with nothing placed one truck stands there, and no driver comes to collect")
	check(y.s.trucks.all(func(truck): return truck.came>=truck.arrives and truck.came<=maxi(truck.arrives,y.latest(truck))),"nobody is kept for ever: %s" % [y.s.trucks.map(func(truck): return [truck.arrives,truck.came])])
	# Who solves each problem late brings the next one with it.
	y=yard(first,1)
	while came(y,false).is_empty(): y.advance_to_next()
	y.advance(900)
	check(came(y,false).size()==1 and y.s.trucks.filter(func(truck): return not truck.collects and truck.arrives<=y.s.time).size()>1,"the second truck is due and waits")
	check(y.act(y.choices().filter(func(choice): return y.s.boxes[choice.box].place==y.gate)[0])=="","the first is placed")
	y.advance(y.s.cranes[0].until-y.s.time-1)
	check(came(y,false).size()==1,"while it hangs on the crane it is not placed")
	y.advance(61)
	check(came(y,false).size()==y.s.trucks.filter(func(truck): return not truck.collects and truck.arrives<=y.s.time-60).size() and came(y,false).size()>1,"a minute later those who waited are here")
	while y.s.trucks.filter(func(truck): return truck.collects and truck.arrives<=y.s.time).size()<2: y.advance(60)
	check(came(y,true).is_empty() and y.s.time<y.latest(y.s.trucks.back()),"two drivers are due, and nothing was dug out yet")
	var kept: String=Save.text_of(y)
	var dig: Dictionary=y.choices().filter(func(choice): return y.kinds[y.s.boxes[choice.box].place]=="stack" and y.kinds[choice.to]=="stack")[0]
	check(y.act(dig)=="","one is dug out")
	y.advance(y.s.cranes.map(func(crane): return crane.until if crane.box>=0 else 0).max()-y.s.time+60)
	check(came(y,true).size()==1,"then one driver comes, and not both: %d" % came(y,true).size())
	var driver: Dictionary=came(y,true)[0]
	while driver.left<0:
		var choice=Plays.pick(y,"drivers",RandomNumberGenerator.new())
		if choice==null: y.advance_to_next()
		else: y.act(choice)
		if driver.left<0 and y.s.time<y.latest(driver): check(came(y,true).size()==1,"the next one waits until this one is served")
	check(y.s.log.back().reason=="handed","the driver has the container")
	y.advance(60)
	check(came(y,true).size()>=2,"and then the next one comes")
	# Saved while a driver is kept: the same wait goes on.
	var back=Save.parse(kept).get("yard")
	check(back!=null and came(back,true).is_empty(),"a shift saved in the middle is read")
	back.act(dig)
	back.advance(back.s.cranes.map(func(crane): return crane.until if crane.box>=0 else 0).max()-back.s.time+60)
	check(came(back,true).size()==1,"and its driver comes after the dig")
	# Without the setting, and in every other shift, all come by the clock. That is also how a shift of an older save goes on.
	for pair in [[site,1],[first,2]]:
		var other=yard(pair[0],pair[1])
		other.advance(4000)
		var old=Save.parse(Save.text_of(other)).get("yard")
		check(old!=null and not old.s.site.shift.has("one_problem_at_a_time")==(pair[1]==1),"it is saved and read as it is")
		for one in [other,old]:
			one.advance(100000)
			check(one.s.trucks.all(func(truck): return truck.came==truck.arrives),"shift %d: nobody waits for the player" % pair[1])
	var plain: Dictionary=site.duplicate(true)
	plain.shift.one_problem_at_a_time="yes"
	check(Site.problem(plain)=="“One problem at a time” is either true or false.","a wrong setting is refused")

# ------------------------------------------------------------------ ACC-6613: no trick always wins

## harness/probes/terminal_strategies.gd measures this over many more shifts; docs/TECHNICAL.md has its table.
func no_trick_always_wins() -> void:
	var late: Dictionary={}
	var shifts: int=40
	var visits: Dictionary={}
	for way in Plays.WAYS:
		late[way]=range(1,shifts+1).map(func(n):
			var one=yard(first,n)
			Plays.play(one,way,n)
			if way in ["near","planned"]: visits[way]=visits.get(way,0)+one.result().waited
			return one.result().missed.size())
	# ACC-6614: docs/TECHNICAL.md sets 16 to 21 minutes for a visit beside published figures (200 shifts; 40 here).
	for way in visits: check(visits[way]/(60*13*shifts) in range(14,24),"a mean visit takes as long as the document says: %s, %d min" % [way,visits[way]/(60*13*shifts)])
	var sum=func(way): return late[way].reduce(func(a,b): return a+b)
	for way in late:
		var beaten: int=range(shifts).filter(func(n): return late.keys().any(func(other): return late[other][n]<late[way][n])).size()
		check(beaten*3>=shifts,"another way was better than “%s” in at least a third of the shifts: %d of %d" % [way,beaten,shifts])
	check(sum.call("near")>sum.call("planned") and sum.call("drivers")>sum.call("planned") and sum.call("ghost")>sum.call("planned"),"and yet it pays to look ahead: %s" % [late.keys().map(func(way): return [way,sum.call(way)])])

# ------------------------------------------------------------------ ACC-6622 to ACC-6624: the saved shift

## One step of a plan: a choice, or on to the next event.
func step(y, way: String) -> void:
	var choice=Plays.pick(y,way,RandomNumberGenerator.new())
	if choice==null: y.advance_to_next()
	else: y.act(choice)

func a_save_goes_on() -> void:
	check(Save.read()=={},"nothing is saved yet")
	var slowest: int=0
	var lifting: int=0
	for number in [1,2,3]:
		for way in ["ahead","ghost"]:
			for minute in [0,7,26,45,71,118,163]:
				var y=yard(first,number)
				while y.s.time<minute*60 and y.s.events.back().time<minute*60: step(y,way)
				if y.s.time<minute*60: y.advance(minute*60-y.s.time) # also in the middle of a lift
				lifting+=int(not y.s.cranes.all(func(crane): return crane.box<0))
				var at: String="shift %d, %s, minute %d" % [number,way,minute]
				var began: int=Time.get_ticks_usec()
				check(Save.write(y),at+" is saved")
				slowest=maxi(slowest,Time.get_ticks_usec()-began)
				var back: Dictionary=Save.read()
				if not back.has("yard"):
					check(false,"%s is read: %s" % [at,back])
					continue
				check(var_to_str(back.yard.s)==var_to_str(y.s),at+": the same yard to the last key")
				while not y.s.over:
					step(y,way)
					step(back.yard,way)
				check(var_to_str(back.yard.s)==var_to_str(y.s) and back.yard.result()==y.result(),at+": and the same end")
	check(lifting>5,"some were saved in the middle of a lift: %d" % lifting)
	print("saves: the slowest took %.1f ms" % (slowest/1000.0))
	Save.clear()
	check(Save.read()=={} and DirAccess.get_files_at(Save.folder).is_empty(),"a shift that is over leaves no file")

## A shift in its second hour and its file.
func played():
	var y=yard(first,2)
	while y.s.time<4800: step(y,"ahead")
	return y

func put(text: String) -> void:
	DirAccess.make_dir_recursive_absolute(Save.folder)
	var file:=FileAccess.open(Save.path(),FileAccess.WRITE)
	file.store_string(text)
	file.close()

func a_damaged_save() -> void:
	var y=played()
	var good: String=Save.text_of(y)
	var same: String=var_to_str(y.s)
	var data=Site.whole(JSON.parse_string(good))
	check(data.format==1 and data.build==ProjectSettings.get_setting("application/config/version") and data.orders.size()>5,"the file names its format and the version of the game")
	var tried: int=0
	var sound: int=0
	var texts: Array=["","{","[]","7","null","{}","{\"format\":1}"]
	for length in range(1,good.length(),97): texts.append(good.left(length))
	for i in range(0,good.length(),41): texts.append(good.left(i)+("8" if good[i]!="8" else "3")+good.substr(i+1))
	for where in paths(data):
		for value in [null,"x",-1,0,1.5,1000000000000,[],{}]:
			var bad: Dictionary=data.duplicate(true)
			var holder=bad
			for key in where.slice(0,-1): holder=holder[key]
			if value==null and holder is Dictionary: holder.erase(where.back())
			else: holder[where.back()]=value
			texts.append(JSON.stringify(bad,"",false))
	for text in texts:
		tried+=1
		var back: Dictionary=Save.parse(text)
		if back.has("yard"):
			sound+=1
			if var_to_str(Site.whole(back.yard.s))!=same and back.yard.s!=y.s: check(false,"a changed yard was accepted")
		elif not back.problem.ends_with("."): check(false,"no sentence: %s" % back)
	check(tried>500 and sound<tried/10,"%d changes tried, %d changed nothing" % [tried,sound])
	# Older and newer files: what need not be there may be missing, and what nobody knows is no fault.
	var older: Dictionary=data.duplicate(true)
	older.erase("build")
	older["later"]={"a":1}
	check(Save.parse(JSON.stringify(older)).get("yard")!=null,"a file without the version, with a key of a later build, is read")
	older.site.shift.erase("road")
	check(Save.parse(JSON.stringify(older)).has("problem"),"a site from before the drivers is refused, not guessed")
	older=data.duplicate(true)
	older.format=2
	check(Save.parse(JSON.stringify(older)).problem=="The saved shift was made by another version of the game.","a format of a later build is named")
	older=data.duplicate(true)
	older.build="0.0.1"
	older.check="0"
	check(Save.parse(JSON.stringify(older)).problem.contains("the rules have changed"),"changed rules are named as a possible reason")
	# The bad file stays as it is, and beside a new one later.
	var broken: String=good.left(good.length()/2)
	put(broken)
	check(Save.read().problem==Save.DAMAGED,"half a file is refused")
	Save.clear()
	check(FileAccess.get_file_as_string(Save.path())==broken,"and stays where it is")
	check(Save.write(y) and Save.read().has("yard"),"a new shift is saved")
	var aside: Array=Array(DirAccess.get_files_at(Save.folder)).filter(func(name): return name.contains(".corrupt-"))
	check(aside.size()==1 and FileAccess.get_file_as_string(Save.folder.path_join(aside[0]))==broken,"and the bad file stands beside it, unchanged")

func a_write_that_fails() -> void:
	var y=played()
	check(Save.write(y),"the shift is saved")
	var before: String=FileAccess.get_file_as_string(Save.path())
	step(y,"ahead")
	var pending: String=Save.path()+".tmp"
	DirAccess.make_dir_recursive_absolute(pending.path_join("x")) # nothing can be written there
	check(not Save.write(y) and FileAccess.get_file_as_string(Save.path())==before,"a file that cannot be opened: the old shift stays")
	DirAccess.remove_absolute(pending.path_join("x"))
	DirAccess.remove_absolute(pending)
	var torn=yard(site,2)
	torn.s=y.s.duplicate(true)
	torn.s.orders.pop_front()
	check(not Save.write(torn) and FileAccess.get_file_as_string(Save.path())==before,"what cannot be read back never replaces the old shift")
	check(not FileAccess.file_exists(pending),"and leaves nothing behind")
	check(Save.write(y) and var_to_str(Save.read().yard.s)==var_to_str(y.s),"and the next write succeeds")
