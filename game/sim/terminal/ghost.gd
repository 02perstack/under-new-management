extends RefCounted
## #2237: the Ghost of the terminal plays the same shift by one standing rule and sees only what the player sees. RULE is
## the sentence on the screen; change both together.
const RULE="The Ghost loads the train first, then serves the driver who has waited longest. It puts a container on the lowest free stack, and digs only for a train on the track or a driver at the gate."

## The next choice, or null when the rule has nothing to do now.
static func pick(yard):
	var all: Array=yard.choices()
	var s: Dictionary=yard.s
	var wanted: Array=[] # what the train on the track or a driver in a lane asks for
	var load: Array=[]
	for choice in all: if choice.to==yard.track: load.append(choice)
	if not load.is_empty(): return first(yard,load)
	var here: int=yard.train_here()
	if here>=0:
		for stack in s.stacks:
			for box in stack.boxes: if s.boxes[box].train==here and s.boxes[box].missed.is_empty(): wanted.append(box)
	var dig: Array=above(yard,all,wanted)
	if not dig.is_empty(): return first(yard,dig)
	for i in yard.waiting().slice(0,s.site.kinds.gate.lanes):
		var truck: Dictionary=s.trucks[i]
		var serve: Array=all.filter(func(choice): return choice.box==truck.box and (choice.to==yard.gate or not truck.collects))
		if truck.collects and serve.is_empty(): serve=above(yard,all,[truck.box])
		if not serve.is_empty(): return first(yard,serve)
	return null

## The choices that take a container off one of these and put it on another stack.
static func above(yard, all: Array, wanted: Array) -> Array:
	return all.filter(func(choice):
		if yard.kinds[choice.to]!="stack" or choice.box in wanted: return false
		return yard.stack_at(yard.s.boxes[choice.box].place).get("boxes",[]).any(func(box): return box in wanted))

## The lowest free stack, and of equal ones the first from the left. The track and the gate have no height.
static func first(yard, list: Array) -> Dictionary:
	var best: Dictionary=list[0]
	for choice in list: if height(yard,choice)<height(yard,best): best=choice
	return best

static func height(yard, choice: Dictionary) -> int: return yard.stack_at(choice.to).get("boxes",[]).size()

## The rest of this shift by the rule alone. The yard changes.
static func finish(yard) -> void:
	while not yard.s.over:
		var choice=pick(yard)
		if choice==null: yard.advance_to_next()
		else: yard.act(choice)

## #2236: the same shift from its first second, with the same trucks and trains and none of the player's choices.
static func again(yard):
	var out=yard.get_script().new()
	out.start(yard.s.site,yard.s.number)
	return out

## What the whole shift would come to if the Ghost took over now: [late containers, seconds that drivers waited].
static func outlook(yard) -> Array:
	var copy=yard.get_script().new()
	copy.s=yard.s.duplicate(true)
	copy.know_site()
	finish(copy)
	return counts(copy.result())

static func counts(result: Dictionary) -> Array: return [result.missed.size(),result.waited]

## #2238: {"result": of the Ghost, "turns": what made a difference, the largest first}. The player's shift is played again,
## and before and after each choice the Ghost finishes it: how the two ends differ is what that choice was worth.
## A turn is {time, until, box, from, to, late, waited}; box -1 means that time passed although the Ghost would have acted.
## Less than 0 helped.
static func compare(yard) -> Dictionary:
	var ghost=again(yard)
	finish(ghost)
	var path=again(yard)
	var now: Array=counts(ghost.result())
	var turns: Array=[]
	var add=func(turn: Dictionary, was: Array, next: Array):
		turn.merge({"late":next[0]-was[0],"waited":next[1]-was[1]})
		if next!=was: turns.append(turn)
	for order in yard.s.orders+[{}]:
		var since: int=path.s.time
		var target: int=order.get("time",yard.s.time)
		var idle: int=-1
		while path.s.time<target and not path.s.over:
			if idle<0 and pick(path)!=null: idle=path.s.time
			path.advance(mini(path.s.events.back().time,target)-path.s.time)
		if idle>=0: # only then can the end be another one
			var next: Array=outlook(path)
			add.call({"time":idle,"until":target,"box":-1,"from":0,"to":0},now,next)
			now=next
		if order.is_empty(): break
		var same: bool=pick(path)=={"box":order.box,"to":order.to}
		var from: int=path.s.boxes[order.box].place
		path.act({"box":order.box,"to":order.to})
		if same: continue
		var after: Array=outlook(path)
		add.call({"time":order.time,"until":order.time,"box":order.box,"from":from,"to":order.to},now,after)
		now=after
	var weight=func(turn): return absi(turn.late*1000000+turn.waited)
	turns.sort_custom(func(a,b): return weight.call(a)>weight.call(b) if weight.call(a)!=weight.call(b) else a.time<b.time)
	return {"result":ghost.result(),"turns":turns}
