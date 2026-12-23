extends RefCounted
## GRAPH: the data model behind the network diagram a method module asks the player to build (#989). Nodes come from the
## module; the player adds and removes directed links. A check compares meaning, never drawing: the order of links and
## where boxes sit do not matter. With `"meaning": "order"` (precedence networks) a link already implied by others changes
## nothing, so both drawings are accepted. `accept` may list several different diagrams. No random numbers.
const Text=preload("res://game/sim/module_text.gd")

## "" or why the link was refused (an English sentence; the UI translates it).
static func add_link(task: Dictionary, links: Array, from: String, to: String) -> String:
	var ids: Array=task.nodes.map(func(n): return str(n.id))
	if not from in ids or not to in ids: return "Choose two boxes."
	if from==to: return "A box cannot link to itself."
	if [from,to] in links: return "That link is already there."
	if task.get("acyclic",true) and from in reach(links,to): return "That link would make a loop."
	links.append([from,to])
	return ""

## Every box reachable from `start` by following links.
static func reach(links: Array, start: String) -> Array:
	var seen: Array=[]
	var todo: Array=[start]
	while not todo.is_empty():
		var at: String=todo.pop_back()
		for l in links:
			if str(l[0])==at and not str(l[1]) in seen:
				seen.append(str(l[1]))
				todo.append(str(l[1]))
	return seen

## The links once a box is taken out: what came before it now comes before what followed it.
static func without(links: Array, id: String) -> Array:
	var kept: Array=links.filter(func(l): return id not in l)
	for before in links.filter(func(l): return l[1]==id):
		for after in links.filter(func(l): return l[0]==id):
			if [before[0],after[1]] not in kept: kept.append([before[0],after[1]])
	return kept

## The same order with every link the others already imply left out.
static func reduced(links: Array) -> Array:
	return links.filter(func(l): return str(l[1]) not in reach(links.filter(func(other): return other!=l),str(l[0])))

## The links as a sorted set of "from>to"; for an order network, every "before" pair they imply.
static func meaning_of(task: Dictionary, links: Array) -> Array:
	var pairs: Dictionary={}
	if str(task.get("meaning","links"))=="order":
		for n in task.nodes:
			for to in reach(links,str(n.id)): pairs["%s>%s" % [n.id,to]]=true
	else:
		for l in links: pairs["%s>%s" % [l[0],l[1]]]=true
	var out: Array=pairs.keys()
	out.sort()
	return out

## {ok, missing: [[from,to]], extra: [[from,to]]} against the closest accepted diagram.
static func check(task: Dictionary, links: Array) -> Dictionary:
	var mine: Array=meaning_of(task,links)
	var best: Dictionary={}
	for accepted in task.accept:
		var want: Array=meaning_of(task,accepted)
		var result: Dictionary={"ok":mine==want,
			"missing":want.filter(func(p): return not p in mine).map(func(p): return Array(p.split(">"))),
			"extra":mine.filter(func(p): return not p in want).map(func(p): return Array(p.split(">")))}
		if best.is_empty() or result.missing.size()+result.extra.size()<best.missing.size()+best.extra.size(): best=result
	return best

## "" when the task data is usable, else what is wrong with it.
static func task_issue(task: Dictionary) -> String:
	var ids: Array=[]
	for n in task.get("nodes",[]):
		if str(n.get("id",""))=="" or str(n.id) in ids or str(n.id).contains(">") or not Text.has_english(n.get("label","")): return "each box needs a unique id and a label"
		ids.append(str(n.id))
	if ids.size()<2 or task.get("accept",[]).is_empty() or not Text.has_english(task.get("why","")): return "a diagram needs 2 or more boxes, an accepted diagram and why"
	for accepted in task.accept:
		var built: Array=[]
		for l in accepted:
			if not l is Array or l.size()!=2 or add_link(task,built,str(l[0]),str(l[1]))!="": return "an accepted diagram has a bad, repeated or looping link"
	return ""
