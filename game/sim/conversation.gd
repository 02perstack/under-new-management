extends RefCounted
## A talk inside a lesson (#803, #802), turn by turn: the learner picks what to say, the other person answers, and the
## answer depends on what was said before and on how they stood towards you when it began. A pure replay of the picks: no
## random numbers, and the learner's own crew is not touched. How a sentence with an `approach` lands comes from
## difficult_conversation.gd, the model the crew on the floor uses, so there is one rule for trust and voice, not two.
## task: {who, start {trust, voice, clarity or growth}, recent, topic, open, turns [{id, ask, if, times, options [{id, say, if, sets,
## approach, change, replies [{if, text, sets, change, why, who (when somebody else answers)}], why}]}], after [[{if, text}]], goals [{id, text, if, why}],
## slips [{id, if}], best [option ids], department (optional, for the clothes in the portrait)}. A condition: {has: all, any: one of, not: none of these flags, at_least {figure: n}}.
## `times` (default 1): the turn comes up to that many times, its `if` is asked again each time, and a line can be said once.
const Text=preload("res://game/sim/module_text.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const FIGURES={"trust":"Trust in you","voice":"Tells you about problems","clarity":"Knows what to change","growth":"Can do it without you"}

static func holds(when: Dictionary, flags: Array, now: Dictionary) -> bool:
	return when.get("has",[]).all(func(f): return f in flags) and not when.get("not",[]).any(func(f): return f in flags) \
		and (not when.has("any") or when.any.any(func(f): return f in flags)) \
		and when.get("at_least",{}).keys().all(func(k): return int(now[k])>=int(when.at_least[k]))

static func _shift(now: Dictionary, change: Dictionary) -> void:
	for k in change: if now.has(k): now[k]=clampi(int(now[k])+int(change[k]),0,100)

## Plays the picks (option ids, in order). `next` is the turn that waits for the learner, {} when the talk is over or a pick
## was not on offer (`lost`). `steps` holds one entry a pick: {turn, option, reply, why, trust}.
static func play(task: Dictionary, said: Array) -> Dictionary:
	var now: Dictionary=task.start.duplicate()
	var flags: Array=[]
	var out: Dictionary={"steps":[],"next":{},"time":1,"options":[],"done":false,"lost":false,"flags":flags,"now":now}
	var rounds: Array=[] # every turn as often as it can come: [turn, which time]
	for turn in task.turns: for time in int(turn.get("times",1)): rounds.append([turn,time+1])
	for entry in rounds:
		var turn: Dictionary=entry[0]
		if not holds(turn.get("if",{}),flags,now): continue
		var gone: Array=said.slice(0,out.steps.size())
		var open: Array=turn.options.filter(func(o): return not str(o.id) in gone and holds(o.get("if",{}),flags,now))
		if open.is_empty(): continue
		if out.steps.size()==said.size():
			out.next=turn
			out.time=entry[1]
			out.options=open
			return out
		var picked: Array=open.filter(func(o): return str(o.id)==str(said[out.steps.size()]))
		if picked.is_empty():
			out.lost=true
			return out
		var option: Dictionary=picked[0]
		if option.has("approach"):
			var felt: Array=Talk.outcome(str(option.approach),int(now.trust),int(task.get("recent",0)),str(task.get("topic","performance")),bool(task.get("doubted",false)))
			_shift(now,{"trust":felt[0],"voice":felt[1],"clarity":felt[2]})
		_shift(now,option.get("change",{}))
		flags.append_array(option.get("sets",[]))
		var reply: Dictionary={}
		for r in option.replies:
			if holds(r.get("if",{}),flags,now):
				reply=r
				break
		_shift(now,reply.get("change",{}))
		flags.append_array(reply.get("sets",[]))
		out.steps.append({"turn":turn.id,"option":option,"reply":reply,"why":reply.get("why",option.get("why","")),"trust":int(now.trust)})
	out.done=true
	return out

## What the talk was worth: {metrics, items, talk {after, figures, steps}} for method_module.check_task.
static func check(task: Dictionary, said: Array, lang: String) -> Dictionary:
	var played: Dictionary=play(task,said)
	var out: Dictionary={"metrics":{"complete":played.done},"items":[]}
	for goal in task.goals:
		var ok: bool=played.done and holds(goal["if"],played.flags,played.now)
		out.metrics["ok."+str(goal.id)]=ok
		out.items.append({"id":str(goal.id),"ok":ok,"explain":"" if ok else Text.pick(goal.why,lang)})
	out.metrics["ok.talk"]=out.items.all(func(i): return i.ok)
	if not played.done: return out
	for slip in task.get("slips",[]):
		if holds(slip["if"],played.flags,played.now): out.metrics["misconception."+str(slip.id)]=true
	var after: Array=[]
	for group in task.after:
		for line in group:
			if holds(line.get("if",{}),played.flags,played.now):
				after.append(Text.pick(line.text,lang))
				break
	out["talk"]={"after":after,"figures":task.start.keys().map(func(k): return {"name":FIGURES[k],"from":int(task.start[k]),"to":int(played.now[k])}),
		"steps":played.steps.map(func(s): return {"say":Text.pick(s.option.say,lang),"why":Text.pick(s.why,lang)})}
	return out

## "" when the talk is well formed: texts in both languages, an answer to everything, no flag that nothing sets, and a
## `best` talk that meets every goal.
static func issue(task: Dictionary) -> String:
	if not task.has_all(["who","start","open","turns","after","goals","best"]) or not task.start.has_all(["trust","voice"]) or not task.start.keys().all(func(k): return FIGURES.has(k)): return "a talk needs who, start (trust, voice), open, turns, after, goals and best"
	if not Text.has_both(task.open): return "a talk needs an opening in both languages"
	var set_flags: Array=[]
	var used: Array=[]
	var conditions: Array=task.goals+task.get("slips",[])+task.turns
	for group in task.after:
		conditions.append_array(group)
		if group.is_empty() or group.back().has("if") or not group.all(func(l): return Text.has_both(l.text)): return "each part of what happened next ends with a line that always fits"
	for turn in task.turns:
		if not Text.has_both(turn.get("ask","")) or turn.options.size()<2: return "turn %s needs a question and two options" % turn.id
		conditions.append_array(turn.options)
		for o in turn.options:
			if not Text.has_both(o.get("say","")) or o.get("replies",[]).is_empty() or o.replies.back().has("if"): return "option %s needs words, and an answer that always fits" % o.id
			if o.has("approach") and not o.approach in Talk.APPROACHES: return "option %s has an unknown approach" % o.id
			if not o.replies.all(func(r): return Text.has_both(r.text) and Text.has_both(r.get("why",o.get("why","")))): return "option %s needs its answers and reasons in both languages" % o.id
			if o.replies.any(func(r): return r.has("who") and not Text.has_both(r.who)): return "option %s needs the name of who answers in both languages" % o.id
			set_flags.append_array(o.get("sets",[]))
			for r in o.replies: set_flags.append_array(r.get("sets",[]))
			conditions.append_array(o.replies)
	for c in conditions: for side in ["has","any","not"]: used.append_array(c.get("if",{}).get(side,[]))
	for f in used: if not f in set_flags: return "nothing in the talk sets '%s'" % f
	if not task.goals.all(func(g): return str(g.id).is_valid_identifier() and g.has("if") and Text.has_both(g.text) and Text.has_both(g.why)): return "each goal needs an id, a condition, a text and a reason"
	return "" if check(task,task.best,"en").metrics["ok.talk"] else "the model talk does not meet every goal"
