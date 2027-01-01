extends "res://tests/test_case.gd"
## The rules of the container terminal (#1887, #1890), without a screen: ACC-6600 to ACC-6605.
const Yard=preload("res://game/sim/terminal/yard.gd")
const Events=preload("res://game/sim/terminal/events.gd")
const Site=preload("res://game/sim/terminal/terminal_site.gd")
const Plays=preload("res://tests/terminal_plays.gd")
const FIRST="res://Training/terminal-first-yard.json"

var site: Dictionary={}

func run() -> void:
	var read: Dictionary=Site.read(FIRST)
	check(not read.has("problem"),"the first site is sound: %s" % read.get("problem",""))
	site=read.get("site",{})
	if site.is_empty(): return quit(1)
	for part in [queue_in_order,same_start_same_result,nothing_is_lost,refused_changes_nothing,trains_leave_on_time,whole_shift,damaged_sites,buried_by_hand,against_the_best_answer]:
		part.call()
	if failures.is_empty(): print("PASS: terminal rules %d checks: ACC-6600 ACC-6601 ACC-6602 ACC-6603 ACC-6604 ACC-6605" % checks)
	quit(0 if failures.is_empty() else 1)

func yard(from: Dictionary=site, number: int=1):
	var made=Yard.new()
	var refusal: String=made.start(from,number)
	check(refusal.is_empty(),"the yard starts: "+refusal)
	return made

## A small site: stacks, height, and for each train [boxes, in the yard].
func small(stacks: int, high: int, trains: Array) -> Dictionary:
	var out: Dictionary=site.duplicate(true)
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
		if truck.came<0: add.call(truck.box,Yard.ROAD)
		elif truck.left<0: add.call(truck.box,y.gate)
		elif y.s.boxes[truck.box].place==Yard.BACK: add.call(truck.box,Yard.BACK)
	return range(y.s.boxes.size()).all(func(box): return held.get(box,[])==[y.s.boxes[box].place])

func nothing_is_lost() -> void:
	var wrong: int=0
	var seen: Dictionary={}
	var looks: int=0
	for n in range(1,61):
		var from: Dictionary=small(2+n%4,1+n%3,[[1+n%6,mini(n%3,1+n%6)],[1+n%4,n%2],[3,0]].slice(0,1+n%3))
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
	for reason in ["truck_in","placed","moved","loaded","train_out","driver_left","missed_gate","missed_back","missed_buried","missed_free"]: check(seen.has(reason),"the yards showed "+reason)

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
	for garbage in [null,{},{"box":"1","to":2},{"box":1},[1,2],{"box":1.0,"to":2},{"box":0,"to":1},{"box":0,"to":8}]:
		var before: String=var_to_str(y.s)
		check(y.act(garbage)=="This choice does not exist." and var_to_str(y.s)==before,"%s is no choice" % [garbage])
	for why in ["This container is not in the yard.","This container is already on its train.","A crane is already lifting this container.","A crane is working at this stack.","Other containers stand on top of this one.","No train stands on the track.","The train on the track goes somewhere else.","This stack is full.","The container stands there already.","No crane is free."]: check(refused.has(why),"a shift showed: "+why)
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
	y.advance(train.leaves-60)
	check(y.act({"box":number_of(y,"A1"),"to":3}).is_empty(),"moved in the last minute")
	y.advance(60)
	check(y.s.boxes[number_of(y,"A1")].missed=="missed_crane","recorded as missed_crane")
	for patience in [60,100000]:
		var from: Dictionary=small(3,3,[[1,0]])
		from.work.patience_seconds=patience
		y=yard(from,1)
		y.advance(train.leaves)
		check(y.s.boxes[0].missed==("missed_back" if patience==60 else "missed_gate"),"a container still on its truck, or taken back")

func whole_shift() -> void:
	var y=yard(site,1)
	var orders: int=Plays.play(y,"ahead")
	var result: Dictionary=y.result()
	var left: int=result.trains.reduce(func(sum,train): return sum+train.left,0)
	check(result.trains.size()==3 and result.trains.all(func(train): return train.all==6) and left+result.missed.size()==18,"18 containers either left or missed their train: %s" % [result])
	check(result.in_yard+left+result.back==18 and result.trucks==9 and result.longest*9>=result.waited and result.longest<=site.work.patience_seconds,"what waited is counted once")
	check(result.extra==y.s.log.filter(func(entry): return entry.reason=="moved").size() and orders>=18-result.missed.size(),"extra lifts are the moves inside the yard")
	# No simple way of playing is the best one in every shift, so a shift asks for a choice.
	var missed: Dictionary={}
	for way in ["near","careful","ahead","hold"]:
		missed[way]=range(1,31).map(func(n):
			var one=yard(site,n)
			Plays.play(one,way,n)
			return one.result().missed.size())
	for way in missed: check(range(30).any(func(n): return missed.keys().any(func(other): return missed[other][n]<missed[way][n])),"%s is not always best" % way)
	check(missed.near.reduce(func(a,b): return a+b)>missed.ahead.reduce(func(a,b): return a+b),"the nearest stack costs more than looking ahead")

# ------------------------------------------------------------------ ACC-6603: the site file

func damaged_sites() -> void:
	check(Site.read("res://Training/no-such-site.json").problem=="The site file could not be read.","a missing file")
	for text in ["","{","[]","7","null","{\"format\":1}"]: check(Site.parse(text).has("problem"),"'%s' is no site" % text)
	# Every single value of the good file, taken away or replaced: a sentence or a sound site, never a broken start.
	var accepted: int=0
	var tried: int=0
	for path in paths(site):
		for value in [null,"x",-1,0,1.5,1000000000000,[],{},true]:
			if path.size()>4 and value in [0,true] : continue
			var bad: Dictionary=site.duplicate(true)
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
		"Train A has more containers than places.":func(s): s.shift.trains[0].boxes=7,
		"More containers stand in the yard than it has places.":func(s): s.kinds.stack.high=1,
		"This site file was made for another version of the game.":func(s): s.format=2}
	for sentence in cases:
		var bad: Dictionary=site.duplicate(true)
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
	check(y.buries(number_of(y,"B3"),y.s.stacks[1].part)=={"under":2,"first":1,"extra":1},"B3 on B2 and A3 buries two, and one of them leaves first")
	check(y.buries(number_of(y,"A4"),y.s.stacks[1].part)=={"under":2,"first":0,"extra":0},"A4 there may leave before they do")
	check(y.buries(number_of(y,"B3"),y.s.stacks[2].part)=={"under":0,"first":0,"extra":0},"an empty stack buries nothing")
	check(y.buries(number_of(y,"A3"),y.s.stacks[1].part).under==1,"a container does not bury itself")
	stand(y,[["A1","B1","A2"],["B2","A3","B3"],["A4","A5","B4"]])
	check(y.lifts(number_of(y,"A1"))==-1 and y.lifts(number_of(y,"A2"))==1,"in a full yard what is buried cannot be reached")
	check(y.buries(number_of(y,"B1"),y.s.stacks[0].part).first==2,"A1 and A2 both leave before B1")
	y.s.boxes[number_of(y,"A1")].missed="missed_buried"
	check(y.buries(number_of(y,"B1"),y.s.stacks[0].part).first==1,"what has missed its train waits for nothing")
	var hidden=yard(site,1)
	var other=yard(site,1)
	for truck in other.s.trucks: truck.arrives+=777
	check(range(18).all(func(box): return hidden.s.stacks.all(func(stack): return hidden.buries(box,stack.part)==other.buries(box,stack.part))),"the hint does not use the hidden arrival times")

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
