extends RefCounted
## Simple ways to play a shift of the terminal, for tests and probes. Each uses only what a player can see.

static func play(yard, way: String, luck: int=0) -> int:
	var dice:=RandomNumberGenerator.new()
	dice.seed=luck
	var orders: int=0
	while not yard.s.over:
		var choice=pick(yard,way,dice)
		if choice==null: yard.advance_to_next()
		else:
			var refusal: String=yard.act(choice)
			assert(refusal.is_empty(),refusal)
			orders+=1
	return orders

static func pick(yard, way: String, dice: RandomNumberGenerator):
	var all: Array=yard.choices()
	if all.is_empty(): return null
	if way=="random": return null if dice.randf()<0.3 else all[dice.randi()%all.size()]
	var s: Dictionary=yard.s
	var load: Array=all.filter(func(c): return c.to==yard.track)
	var off: Array=all.filter(func(c): return s.boxes[c.box].place==yard.gate and c.to!=yard.track)
	var dig: Array=[]
	var soon: int=yard.train_here()
	if way in ["ahead","hold"] and soon<0: # also between two trains
		for i in s.trains.size(): if s.trains[i].state=="coming": soon=i; break
	for c in all:
		if s.boxes[c.box].place in [yard.gate,yard.track] or c.to==yard.track or s.boxes[c.box].train==soon: continue
		if yard.stack_at(s.boxes[c.box].place).boxes.any(func(b): return s.boxes[b].train==soon): dig.append(c)
	var near=func(a,b): return cost(yard,a,false)<cost(yard,b,false)
	var wise=func(a,b): return cost(yard,a,true)<cost(yard,b,true)
	var order: Callable=near if way in ["near","gate"] else wise
	if way=="hold": # a truck may wait for its own train
		off=off.filter(func(c): return s.boxes[c.box].train!=soon)
	for list in ([off,load,dig] if way=="gate" else [load,dig,off]):
		if list.is_empty(): continue
		list.sort_custom(order)
		return list[0]
	return null

static func cost(yard, c: Dictionary, wise: bool) -> int:
	return yard.lift_seconds(yard.s.boxes[c.box].place,c.to)*10+c.to+(100000*yard.buries(c.box,c.to).extra if wise and c.to!=yard.track else 0)
