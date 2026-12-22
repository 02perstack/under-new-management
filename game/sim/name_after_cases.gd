extends RefCounted
## Name-after-assessment cases (#244 #246 #242 #247 #240 #241): the learner meets a problem in a scenario, shows the
## behaviour, and only then is the method named. Authored data is Training/cases/name-after-cases.json; every expected
## answer below is computed by the real mechanism (p_chart, ReleasePolicy.simulate, StandardWork, FiveS/PokaYoke
## assessment), never stored. Optional state s.name_after_cases={"active":[ids],"done":{id:{"minute","score"}}}.
const PATH="res://Training/cases/name-after-cases.json"
const KEY="name_after_cases"
const Curriculum=preload("res://game/sim/curriculum_catalogue.gd")
const Gates=preload("res://game/sim/quality_gates.gd")
const Work=preload("res://game/sim/standard_work.gd")
const FiveS=preload("res://game/sim/five_s.gd")
const PokaYoke=preload("res://game/sim/poka_yoke.gd")
const Kaizen=preload("res://game/sim/kaizen_event.gd")
const Gemba=preload("res://game/sim/gemba_walk.gd")

static func cases() -> Array:
	var data=JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return data.cases.values() if data is Dictionary else []

static func case_of(id: String) -> Dictionary:
	for c in cases():
		if c.id==id: return c
	return {}

## Called by scenario_io after the scenario's own blocks are configured.
static func activate(model, data: Dictionary) -> void:
	var active: Array=[]
	for c in cases():
		if data.has(c.key): active.append(c.id)
	if not active.is_empty(): model.s[KEY]={"active":active,"done":{}}

static func active(model) -> Array:
	return model.s.get(KEY,{}).get("active",[])

static func done(model, id: String) -> bool:
	return model.s.get(KEY,{}).get("done",{}).has(id)

## The label the learner sees: the problem until the behaviour has been shown, then the method's name.
static func shown_name(model, id: String) -> String:
	var c: Dictionary=case_of(id)
	return c.name if done(model,id) else c.title

## Pure verdict of one chosen option (calculation cases) or of the live state (5S, poka-yoke): {passed, lines}.
static func evaluate(model, id: String, option: int=-1) -> Dictionary:
	var c: Dictionary=case_of(id)
	if c.is_empty(): return {"passed":false,"lines":["Unknown case."]}
	match id:
		"five_s":
			var a: Dictionary=FiveS.assessment(model.s)
			if a.is_empty(): return {"passed":false,"lines":["This floor has no workplace to organise."]}
			return {"passed":a.passed,"lines":["Practices shown: %d of 5. Search per task: %d min now, %d before. Net crew time so far: %d min." % [a.process,a.search_now,a.search_before,a.net]]}
		"poka_yoke":
			var a: Dictionary=PokaYoke.assessment(model.s)
			if a.is_empty(): return {"passed":false,"lines":["This floor has no assembly steps to protect."]}
			return {"passed":a.passed,"lines":["Controls shown: %d of 3 (right step targeted, challenged with good and wrong inputs, kept in use). Mistakes %d, escaped %d, prevented %d." % [a.process,a.errors,a.escaped,a.prevented]]}
		"kaizen","gemba":
			var a: Dictionary=Kaizen.assessment(model) if id=="kaizen" else Gemba.assessment(model)
			if a.is_empty(): return {"passed":false,"lines":["This floor has no such practice."]}
			return {"passed":a.passed,"lines":["Plan %d, Evidence %d, Trade-off %d, Follow-up %d of 2 (total %d of 8; a pass needs no zero and 6 or more). Scored from what you did, not from a lucky outcome." % [a.scores[0],a.scores[1],a.scores[2],a.scores[3],a.total]]}
	if option<0 or option>=c.options.size(): return {"passed":false,"lines":["Choose one of the options."]}
	var answer: Dictionary=c.options[option].answer
	match id:
		"spc":
			var p: float=float(c.baseline.fails)/c.baseline.n
			var out: Array=[]
			var ok: bool=true
			for name in ["A","B"]:
				var sub: Dictionary=c.subgroups[name]
				var chart: Dictionary=Gates.p_chart(int(sub.n),int(sub.fails),p)
				out.append("Gate %s: %d of %d = %.1f%%, limits %.2f%% to %.2f%% → %s." % [name,sub.fails,sub.n,100.0*sub.fails/sub.n,100.0*chart.lower,100.0*chart.upper,"outside the limits" if chart.signal!="none" else "inside the limits"])
				ok=ok and answer[name]==chart.signal
			var wanted: String="investigate" if c.subgroups.B.fails>0 and Gates.p_chart(int(c.subgroups.B.n),int(c.subgroups.B.fails),p).signal!="none" else "ignore"
			out.append("A signal calls for a cause to be found; a reading inside the limits is chance, and adjusting for it adds variation (tampering).")
			return {"passed":ok and answer.response==wanted,"lines":out}
		"kanban":
			var late: Dictionary=kanban_run(int(answer.cards),int(c.lead),c.demand)
			var need: int=1
			while kanban_run(need,int(c.lead),c.demand).late>0: need+=1
			var lines: Array=["%d container(s), refill %d min: withdrawals served at %s; %d request(s) late, %d minutes of delay." % [answer.cards,c.lead,late.served,late.late,late.delay]]
			lines.append("Fewest containers with no late request: %d. Each extra container is stock the loop must carry." % need)
			return {"passed":int(answer.cards)==need,"lines":lines}
		"heijunka":
			var run: Dictionary=sequence_run(str(answer.sequence),int(c.work),int(c.setup))
			var ok: bool=int(run.first_b)<=int(c.first_b_by) and int(run.end)<=int(c.window)
			return {"passed":ok,"lines":["%s: first B finished at minute %d (needed by %d), all done at minute %d (window %d), %d changeovers of %d min." % [answer.sequence,run.first_b,c.first_b_by,run.end,c.window,run.changes,c.setup]]}
		"standard_work":
			var takt: float=Work.takt(int(c.available),int(c.demand)).takt
			var chart: Dictionary=Work.check_sequence(c[answer.sequence])
			var meets: bool=chart.feasible and float(chart.cycle)<=takt
			var lines: Array=["Takt is %.1f min (%d min over %d units). This sequence: cycle %d min%s, standard stock %d unit(s)." % [takt,c.available,c.demand,chart.cycle,"" if chart.feasible else " but "+" ".join(chart.issues),chart.standard_stock]]
			lines.append("It %s takt." % ("meets" if meets else "misses"))
			return {"passed":meets and absf(float(answer.takt)-takt)<0.001 and int(answer.stock)==int(chart.standard_stock),"lines":lines}
	return {"passed":false,"lines":[]}

## Authored sequence oracle (not a scheduler): one machine, the first order needs no changeover, each family change costs `setup`.
static func sequence_run(sequence: String, work: int, setup: int) -> Dictionary:
	var t: int=0
	var changes: int=0
	var first_b: int=-1
	for i in sequence.length():
		if i>0 and sequence[i]!=sequence[i-1]:
			t+=setup
			changes+=1
		t+=work
		if sequence[i]=="B" and first_b<0: first_b=t
	return {"end":t,"first_b":first_b,"changes":changes}

## Authored kanban loop: a withdrawal starts its refill, arrivals are taken before a same-minute request, requests wait FIFO.
static func kanban_run(cards: int, lead: int, demand: Array) -> Dictionary:
	var full: int=cards
	var arrivals: Array=[]
	var served: Array=[]
	var late: int=0
	var delay: int=0
	for t in demand:
		arrivals.sort()
		while not arrivals.is_empty() and arrivals[0]<=t:
			arrivals.pop_front()
			full+=1
		var at: int=int(t)
		if full>0: full-=1
		else:
			at=int(arrivals.pop_front())
			late+=1
			delay+=at-int(t)
		arrivals.append(at+lead)
		served.append(at)
	return {"served":served,"late":late,"delay":delay}

## Records a verdict. The name is revealed only when the behaviour passed.
static func submit(model, id: String, option: int=-1) -> String:
	if id not in active(model): return "This case is not part of this floor."
	var result: Dictionary=evaluate(model,id,option)
	var text: String=" ".join(result.lines)
	var c: Dictionary=case_of(id)
	if not result.passed: return text+" Not yet: the evidence does not show it."
	model.s[KEY].done[id]={"minute":int(model.s.minute),"score":1}
	return text+" What you did has a name: %s. %s" % [c.name,c.source]

static func map_lines(model) -> Array[String]:
	var lines: Array[String]=[]
	for c in cases():
		var mark: String="shown" if done(model,c.id) else "open"
		lines.append("%s (%s) · practise in %s" % [c.name if done(model,c.id) else c.title,mark,Curriculum.case_name(c.scenario)])
	return lines

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var book=state[KEY]
	var ids: Array=cases().map(func(c): return c.id)
	if not book is Dictionary or book.size()!=2 or not book.get("active") is Array or not book.get("done") is Dictionary: return false
	if not book.active.all(func(id): return id in ids): return false
	for id in book.done:
		if id not in book.active or not book.done[id] is Dictionary or book.done[id].size()!=2 or not Units.whole(book.done[id].get("minute"),0,10000000) or not Units.whole(book.done[id].get("score"),0,2): return false
	return true
const Units=preload("res://game/sim/units.gd")
