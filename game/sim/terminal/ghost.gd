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
