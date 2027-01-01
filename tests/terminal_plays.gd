extends RefCounted
## Simple ways to play a shift of the terminal, for tests and probes. Each uses only what a player can see.
const Ghost=preload("res://game/sim/terminal/ghost.gd")
const WAYS={
	"near":"the nearest place; loads, then hands out, digs when somebody waits, then empties the gate",
	"gate":"empties the gate first, nearest place",
	"careful":"like near, but puts down where it buries least",
	"ahead":"careful, and digs for the next train before it comes",
	"hold":"ahead, and lets a truck wait for its own train",
	"drivers":"careful, but every waiting driver goes before the train",
	"trains":"ahead, and serves a driver only when there is nothing to do for a train",
	"apart":"ahead, and keeps what goes by road on stacks of its own",
	"sorted":"ahead, and keeps each train and the road on stacks of their own",
	"patient":"apart, and lets a truck wait for its own train when its driver has the time",
	"planned":"loads what lies on others for the train first, digs for the next train, tidies the yard, lets a truck wait for its train, keeps away from stacks of the next train, and keeps what goes by road apart",
	"due":"ahead, and always the job whose time runs out first",
	"ghost":"the standing rule of the Ghost"}

## No simple rule but a planner who thinks: tries each choice in the head, with other times for what has not come yet, and
## goes on by the rule "apart" there. Slow; only the probe asks for it (way "think").
static func think(yard, luck: int) -> Variant:
	var all: Array=yard.choices()
	if all.is_empty(): return null
	var best=null
	var least: int=1000000000
	for choice in [null]+all:
		var sum: int=0
		for guess in 4:
			var dream=imagine(yard,luck*10+guess)
			if choice==null: dream.advance_to_next()
			else: dream.act(choice)
			play(dream,"apart")
			var result: Dictionary=dream.result()
			sum+=result.missed.size()*100000+result.extra*100+result.waited/60
		if sum<least:
			least=sum
			best=choice
	return best

## The same yard as it stands, but what the player cannot know is drawn anew: when the trucks still on the road will come.
static func imagine(yard, luck: int):
	var out=yard.get_script().new()
	out.s=yard.s.duplicate(true)
	out.know_site()
	out.s.number=900000+luck
	var shift: Dictionary=out.s.site.shift
	out.s.events=out.s.events.filter(func(event): return event.kind!="truck_in")
	for i in out.s.trucks.size():
		var truck: Dictionary=out.s.trucks[i]
		if truck.came>=0: continue
		var box: Dictionary=out.s.boxes[truck.box]
		for again in 50: # only times that are still to come are possible
			out.s.number+=7919
			truck.arrives=out.call_time(shift.road,box.name) if truck.collects else out.arrival(shift.trains[box.train],box.name)
			if truck.arrives>out.s.time: break
		truck.arrives=maxi(truck.arrives,out.s.time+1)
		out.Events.add(out.s.events,truck.arrives,"truck_in",i)
	return out

static func play(yard, way: String, luck: int=0) -> int:
	var dice:=RandomNumberGenerator.new()
	dice.seed=luck
	var orders: int=0
	while not yard.s.over:
		var choice=think(yard,orders) if way=="think" else pick(yard,way,dice)
		if choice==null: yard.advance_to_next()
		else:
			var refusal: String=yard.act(choice)
			assert(refusal.is_empty(),refusal)
			orders+=1
	return orders

static func pick(yard, way: String, dice: RandomNumberGenerator):
	if way=="ghost": return Ghost.pick(yard)
	var all: Array=yard.choices()
	if all.is_empty(): return null
	if way=="random": return null if dice.randf()<0.3 else all[dice.randi()%all.size()]
	var s: Dictionary=yard.s
	var load: Array=[]
	var hand: Array=[]
	var off: Array=[]
	var dig: Array=[] # for a train
	var free: Array=[] # for a driver
	var tidy: Array=[] # whatever else stands over something that leaves before it
	var soon: int=-1
	for i in s.trains.size(): # the next train that can still take something, and for some ways only when it is here
		if s.time<=s.site.shift.trains[i].cutoff:
			if s.trains[i].state=="here" or not way in ["near","gate","careful","drivers"]: soon=i
			break
	for c in all:
		if c.to==yard.track: load.append(c)
		elif c.to==yard.gate: hand.append(c)
		elif s.boxes[c.box].place==yard.gate:
			if way=="hold" and s.boxes[c.box].train==soon: continue
			if way in ["patient","planned"] and s.boxes[c.box].train==soon and due(yard,c,-1)>s.site.shift.trains[soon].arrives+600: continue
			off.append(c)
		else:
			var under: Array=yard.stack_at(s.boxes[c.box].place).boxes.filter(func(b): return b!=c.box)
			if under.any(func(b): return yard.driver_for(b)>=0): free.append(c)
			if s.boxes[c.box].train!=soon and under.any(func(b): return s.boxes[b].train==soon and soon>=0): dig.append(c)
			elif way=="planned" and yard.buries(c.box,c.to).extra==0 and under.any(func(b): return yard.goes_first(b,c.box)): tidy.append(c)
	var wise: bool=not way in ["near","gate"]
	var order=func(a,b): return cost(yard,a,wise,way)<cost(yard,b,wise,way)
	if way=="due":
		var jobs: Array=load+hand+off+dig+free
		if jobs.is_empty(): return null
		jobs.sort_custom(func(a,b): return [due(yard,a,soon),cost(yard,a,true,way)]<[due(yard,b,soon),cost(yard,b,true,way)])
		return jobs[0]
	if way=="planned":
		var on_others=func(c): return yard.stack_at(s.boxes[c.box].place).get("boxes",[]).filter(func(b): return s.boxes[b].train==soon).size()
		load.sort_custom(func(a,b): return [-on_others.call(a),cost(yard,a,true)]<[-on_others.call(b),cost(yard,b,true)])
		if not load.is_empty(): return load[0]
	for list in {"planned":[hand,dig+free,tidy,off],"gate":[off,hand,load,dig,free],"drivers":[hand,free,off,load,dig],"trains":[load,dig,hand,off,free]}.get(way,[load,hand,dig,free,off]):
		if list.is_empty(): continue
		list.sort_custom(order)
		return list[0]
	return null

static func cost(yard, c: Dictionary, wise: bool, way: String="") -> int:
	var out: int=yard.lift_seconds(yard.s.boxes[c.box].place,c.to)*10+c.to
	if not wise or yard.kinds[c.to]!="stack": return out
	var road: bool=yard.s.boxes[c.box].train==yard.NO_TRAIN
	if way in ["apart","patient","planned"] and yard.stack_at(c.to).boxes.any(func(b): return (yard.s.boxes[b].train==yard.NO_TRAIN)!=road): out+=200000
	if way=="sorted" and yard.stack_at(c.to).boxes.any(func(b): return yard.s.boxes[b].train!=yard.s.boxes[c.box].train): out+=200000
	if way=="planned" and yard.stack_at(c.to).boxes.any(func(b): return yard.goes_first(b,c.box) and not yard.s.trains.slice(0,yard.s.boxes[b].train).any(func(one): return one.state!="gone")): out+=50000
	var buried: Dictionary=yard.buries(c.box,c.to)
	return out+100000*buried.extra+30000*buried.maybe

## The second at which the job behind this choice is too late.
static func due(yard, c: Dictionary, soon: int) -> int:
	var s: Dictionary=yard.s
	var best: int=1000000
	var for_boxes: Array=[c.box] if yard.kinds[c.to]!="stack" or s.boxes[c.box].place==yard.gate else yard.stack_at(s.boxes[c.box].place).boxes.filter(func(b): return b!=c.box)
	for b in for_boxes:
		if c.to==yard.track or (s.boxes[b].train==soon and soon>=0 and s.boxes[b].place!=yard.gate): best=mini(best,s.site.shift.trains[soon].cutoff)
		for truck in s.trucks: if truck.box==b and truck.came>=0 and truck.left<0: best=mini(best,truck.came+s.site.work.patience_seconds)
	return best
