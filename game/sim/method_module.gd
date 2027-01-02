extends RefCounted
## Case builder: the data format, loader, checker and instructor export for a method module (see docs/METHOD_MODULES.md).
## A module is one JSON file under Training/modules/. It holds learning outcomes, sources, scenarios of rising difficulty with
## imperfect data, the player's task for each (register, calculation, chart or decision), the rubric, misconceptions, scope,
## a draft-or-reviewed label and the instructor pack. This file reads and checks that data and turns a player's response into
## evidence for rubric_engine.gd. It never changes the simulation and uses no random numbers.
## Review label: a module is "draft, sources not yet recorded" (or, with its sources recorded, "research-based, not reviewed by a qualified person") until review.state is "reviewed" with a named reviewer and a date.
const Figures=preload("res://game/sim/figure_labels.gd")
const Text=preload("res://game/sim/module_text.gd")
const Reg=preload("res://game/sim/register_builder.gd")
const Reviews=preload("res://game/sim/review_register.gd")
const LegalBasis=preload("res://game/sim/safety_basis.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Stats=preload("res://game/sim/stats.gd")
const Consequence=preload("res://game/sim/module_consequence.gd")
const Diagram=preload("res://game/sim/diagram.gd")
const Lesson=preload("res://game/sim/hazard_lesson.gd")
const Plan=preload("res://game/sim/capacity_plan.gd")
const Conversation=preload("res://game/sim/conversation.gd")
const Toc=preload("res://game/sim/constraint_analysis.gd")
const CRITERIA=["within_hours","mandatory","loss_within","filled","total","group_total","balance","route","load","sequence","lots","refill","issue_lots","network","cash","line"]
const FREE_CRITERIA=["filled","total","group_total","balance","route","load","sequence","lots","refill","issue_lots","network","cash","line"] # judged from the register alone, with no consequence model
const DIR="res://Training/modules/"
const LINE_FACTS={"wait":"Minutes waiting in queues, for each order","through":"Minutes to pass the whole line","wip":"Orders in the line, on average"}
const KINDS=["method_module","framework_example"]
## What each part of a lesson file must be, where it is there. The checks after this one and the pages rely on it.
const PARTS={"review":TYPE_DICTIONARY,"outcomes":TYPE_ARRAY,"sources":TYPE_ARRAY,"scope":TYPE_DICTIONARY,"scenarios":TYPE_ARRAY,"follow_up_case":TYPE_DICTIONARY,
	"misconceptions":TYPE_ARRAY,"instructor":TYPE_DICTIONARY,"disagreements":TYPE_ARRAY,"registers":TYPE_DICTIONARY,"words":TYPE_ARRAY}
const TIERS={"A":3,"B":2,"C":1} # fewest scenarios (the follow-up case is extra)
const BLOOM=["apply","analyse","evaluate","create"]
const TASKS=["register","calculation","chart","decision","diagram","talk"]
const DRAFT_LABEL={"en":"Research-based, not reviewed by a qualified person","es":"Basado en investigación, no revisado por una persona cualificada"} # docs/REVIEW_POLICY.md tier 2, rule 3: exact wording
const UNSOURCED_LABEL={"en":"Draft, not reviewed by a qualified person; sources not yet recorded","es":"Borrador, no revisado por una persona cualificada; fuentes aún sin registrar"}
const MAX_SCENARIOS=6

static func parse(text: String) -> Dictionary:
	var json:=JSON.new()
	var data=json.data if json.parse(text)==OK else null
	if not data is Dictionary: return {"error":"The module is not a JSON object."}
	var issue: String=module_issue(data)
	return {"error":issue} if issue!="" else {"module":data}

static func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {"error":"No such module file: "+path}
	return parse(FileAccess.get_file_as_string(path))

## Ids of the module files in Training/modules/ (without .json), sorted.
static func list() -> Array:
	var ids: Array=[]
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".json"): ids.append(f.trim_suffix(".json"))
	ids.sort()
	return ids

static func scenario(module: Dictionary, id: String) -> Dictionary:
	for s in module.get("scenarios",[]):
		if str(s.id)==id: return s
	var f: Dictionary=module.get("follow_up_case",{})
	return f if str(f.get("id",""))==id else {}

static func register_spec(module: Dictionary, scenario_id: String) -> Dictionary:
	var task: Dictionary=scenario(module,scenario_id).get("task",{})
	return module.get("registers",{}).get(str(task.get("register","")),{})

## #1488: the approval in the review register, {} while there is none. A lesson on law is signed for a place.
static func _signed(module: Dictionary) -> Dictionary:
	var subject: String="module/"+str(module.get("id",""))
	return Reviews.signed(subject,module,Reviews.place_for(subject,module) if module.has("place") else "")

static func is_reviewed(module: Dictionary) -> bool:
	var r: Dictionary=module.get("review",{})
	if str(r.get("state",""))=="reviewed" and str(r.get("reviewer","")).strip_edges()!="" and str(r.get("date","")).strip_edges()!="": return true
	return not _signed(module).is_empty()

## docs/REVIEW_POLICY.md tier 2, rule 1: three different sources from a university or professional institute, each with a
## link, a jurisdiction and the date it was checked. Law and regulator sources do not count, nor a source still to be confirmed.
static func sourced(entry: Dictionary) -> bool:
	var sources=entry.get("sources",[])
	if not sources is Array: return false
	var found: Dictionary={}
	var date:=RegEx.create_from_string("^\\d{4}-\\d{2}-\\d{2}$")
	for source in sources:
		if not source is Dictionary or str(source.get("type","")) not in ["university","professional institute"]: continue
		if str(source.get("status","confirmed"))!="confirmed": continue
		var url: String=str(source.get("url",""))
		url=url.get_slice("#",0).trim_suffix("/")
		if not url.begins_with("https://") or url.length()<12: continue
		if str(source.get("jurisdiction") if source.get("jurisdiction") is String else "").strip_edges().to_lower() in ["","to be confirmed"]: continue
		if date.search(str(source.get("checked","")))==null: continue
		found[url]=true
	return found.size()>=3

static func label_for(entry: Dictionary) -> Dictionary:
	return DRAFT_LABEL if sourced(entry) else UNSOURCED_LABEL

## T-058: a lesson on law says when its rates were read, when to read them again and who does that. "" for any other lesson.
static func law_label(module: Dictionary, lang: String="en") -> String:
	var r: Dictionary=module.get("review",{})
	if not r.has("check_again"): return ""
	var owner: String=str(r.get("owner","")).strip_edges()
	return Text.pick({"en":"Law and rates read on %s. Read them again by %s. Who looks after them: %s.","es":"Leyes y tasas leídas el %s. Vuelve a leerlas antes del %s. Quién se ocupa: %s."},lang) % [r.law_checked,r.check_again,owner if owner!="" else Text.pick({"en":"nobody is named yet","es":"todavía nadie"},lang)]

## The label every screen and export shows. Never "reviewed" without a reviewer and a date.
## The title as a screen shows it: without its method number and without "draft, not reviewed", which the list or the page
## says once for every lesson alike (T-023).
static func plain_title(m: Dictionary, lang: String="en") -> String:
	var plain: String=RegEx.create_from_string("[;,]? ?(draft, not reviewed|borrador, sin revisar|not reviewed|sin revisar)").sub(Text.pick(m.title,lang),"",true)
	return RegEx.create_from_string(" \\(([A-Z]{2,3}\\d+)?\\)").sub(plain,"",true)

static func review_label(module: Dictionary, lang: String="en") -> String:
	var record: Dictionary=_signed(module)
	if record.is_empty(): record=module.get("review",{})
	if is_reviewed(module): return "%s: %s, %s" % [Text.pick({"en":"Reviewed by","es":"Revisado por"},lang),record.reviewer,record.date]
	return Text.pick(label_for(module),lang)

# ---- checking a player's work --------------------------------------------------------------------------------------------

## response: calculation/chart {"values": {item id: number}}, register {"state": register state}, decision {"choice": option id},
## talk {"said": [option ids]}.
## Returns {metrics, items: [{id, ok, explain}], register (the register check, for a register task)}. `metrics` is the evidence
## to hand to rubric_engine.record(): "ok.<id>", "items_pct", "complete", "misconception.<id>", and for a register the keys of
## register_builder.check (cells_pct, complete, rank_consistent, rank_ok, ok.<row>.<col>), and "done" for every task.
## `not_done` says in the learner's language why the case does not count as done, or "".
static func check_task(module: Dictionary, scenario_id: String, response: Dictionary, lang: String="en") -> Dictionary:
	var out: Dictionary=_mark(module,scenario_id,response,lang)
	var task: Dictionary=scenario(module,scenario_id).get("task",{})
	out["not_done"]=_not_done(task,register_spec(module,scenario_id) if str(task.get("type",""))=="register" else {},out,lang)
	out.metrics["done"]=out.not_done==""
	out.metrics["all_right"]=out.metrics.done and out.metrics.get("rank_ok",true) and not out.metrics.keys().any(func(k): return (k.begins_with("ok.") or k.begins_with("crit.")) and not out.metrics[k]) # the save keeps only some of the marks above
	return out

## A case is done when half of it is right, every column shows that the learner can tell its rows apart, and the plan meets
## its goals. A lesson is passed only with every case done (rubric_engine.gd), so no empty page and no single answer given
## to every row passes, whichever level the rubric reads it for.
static func _not_done(task: Dictionary, register: Dictionary, out: Dictionary, lang: String) -> String:
	var right: float=0.0
	for item in out.items: right+=1.0 if item.ok else 0.0
	if str(task.get("type",""))=="decision":
		right=float(out.metrics.get("decision_level",0))/maxf(1.0,task.options.map(func(o): return int(o.level)).max())
	if not out.items.is_empty() and right<out.items.size()/2.0: return Text.pick({"en":"Less than half of this case is right, so it does not count as done yet.","es":"Menos de la mitad de este caso está bien: todavía no cuenta como hecho."},lang)
	var answers: Dictionary=register.get("answer",{}).get("cells",{})
	for c in Reg.columns(register):
		if not str(c.kind) in ["choice","score"]: continue
		var asked: Array=Reg.rows(register).map(func(r): return Reg.key(str(r.id),str(c.id))).filter(func(k): return answers.has(k))
		if asked.size()<2: continue
		var hit: Array=asked.filter(func(k): return out.metrics["ok."+k])
		if hit.size()<asked.size()/2.0 if _one_answer(answers,asked) else _one_answer(answers,hit): return Text.pick({"en":"%s: one answer for every row would have got as much right. Look for the rows that differ.","es":"%s: la misma respuesta en todas las filas habría acertado lo mismo. Busca las filas que son distintas."},lang) % Text.pick(c.label,lang)
	if out.get("criteria",[]).any(func(c): return not c.ok): return Text.pick({"en":"A goal of the plan is not met.","es":"El plan no cumple uno de sus objetivos."},lang)
	if not out.get("empty",[]).is_empty(): return Text.pick({"en":"Still empty: %s.","es":"Todavía vacío: %s."},lang) % _row_names(out.empty,lang)
	return ""

## Whether one and the same answer would be right in all these cells.
static func _one_answer(answers: Dictionary, cells: Array) -> bool:
	return cells.is_empty() or answers[cells[0]].accept.any(func(a): return cells.all(func(k): return answers[k].accept.any(func(b): return Reg.accepts(b,a))))

static func _mark(module: Dictionary, scenario_id: String, response: Dictionary, lang: String="en") -> Dictionary:
	var task: Dictionary=scenario(module,scenario_id).get("task",{})
	match str(task.get("type","")):
		"register":
			var result: Dictionary=Reg.check(register_spec(module,scenario_id),response.get("state",{"cells":{},"order":[]}),lang)
			var items: Array=result.cells.map(func(c): return {"id":c.row+"."+c.col,"ok":c.ok,"explain":c.explain})
			var out: Dictionary={"metrics":result.metrics,"items":items,"register":result}
			_consequence(task,register_spec(module,scenario_id),response,out,lang)
			if task.has("path"): # a column of balances, drawn as the player worked it out
				var typed: Array=Reg.rows(register_spec(module,scenario_id)).map(func(r): return response.get("state",{}).get("cells",{}).get(Reg.key(str(r.id),str(task.path)),null))
				if not typed.has(null): out["path"]=typed
			return out
		"calculation","chart":
			return _check_numbers(task,response.get("values",{}),lang)
		"diagram":
			var links: Array=response.get("links",[])
			var found: Dictionary=Diagram.check(task,links)
			var explain: String=Text.pick(task.why,lang)
			for side in [["missing",{"en":"Missing","es":"Falta"}],["extra",{"en":"Should not be there","es":"Sobra"}]]:
				if not found[side[0]].is_empty(): explain+=" %s: %s." % [Text.pick(side[1],lang),_links(task,found[side[0]],lang)]
			var drawn: Dictionary={"metrics":{"ok.diagram":found.ok,"complete":not links.is_empty()},"items":[{"id":"diagram","ok":found.ok,"explain":explain}]}
			if task.has("times") and not links.is_empty(): # what follows from the player's own links, right or wrong
				var tasks: Dictionary={}
				for n in task.nodes: tasks[str(n.id)]={"time":task.times[str(n.id)],"after":links.filter(func(l): return str(l[1])==str(n.id)).map(func(l): return str(l[0]))}
				var net: Dictionary=Stats.critical_path(tasks)
				if not net.has("error"): drawn["network"]=network_bars(net,task.nodes,{},lang)
			return drawn
		"talk":
			return Conversation.check(task,response.get("said",[]),lang)
		"decision":
			var chosen: String=str(response.get("choice",""))
			for o in task.get("options",[]):
				if str(o.id)==chosen:
					var top: int=task.options.map(func(x): return int(x.level)).max()
					return {"metrics":{"choice":chosen,"decision_level":int(o.level),"ok.choice":int(o.level)==top,"complete":true},"items":[{"id":"choice","ok":int(o.level)==top,"explain":Text.pick(o.get("why",""),lang)}]}
			return {"metrics":{"complete":false,"ok.choice":false},"items":[{"id":"choice","ok":false,"explain":Text.pick({"en":"Not answered.","es":"Sin responder."},lang)}]}
	return {"metrics":{},"items":[]}

## The work meets the numbers: expected loss from the player's order and tasks, then any stated criteria.
static func _consequence(task: Dictionary, register: Dictionary, response: Dictionary, out: Dictionary, lang: String) -> void:
	var spec: Dictionary=task.get("consequence",{})
	var list: Array=task.get("criteria",[])
	if not response.has("state") or (spec.is_empty() and list.is_empty()): return
	var cells: Dictionary=response.state.get("cells",{})
	if not spec.is_empty():
		var choices: Dictionary={}
		for k in cells:
			if str(k).ends_with(".task"): choices[str(k).split(".")[0]]=cells[k]
		out["consequence"]=Consequence.run(spec,response.state.get("order",[]),choices)
		out.metrics["service_loss_ok"]=out.consequence.ok
		out.metrics["service_loss"]=out.consequence.mine
	if list.is_empty(): return
	if task.has("floor") and not cells.is_empty(): out["floor"]=_places_on_floor(task.floor,register,response.state,lang)
	var met: Array=Consequence.criteria(spec,list,cells,Reg.rows(register).map(func(r): return str(r.id)),out.get("consequence",{}))
	out["criteria"]=[]
	var totals: Array=list.filter(func(c): return str(c.kind)=="total") # an empty row that changes no total still leaves the plan unfinished
	out["empty"]=Reg.rows(register).filter(func(r): return totals.any(func(c): return Reg.value_of(register,response.state,str(r.id),str(c.column))==null)).map(func(r): return Text.pick(r.label,lang))
	var figure: Callable=_figure.bind(lang)
	for i in list.size():
		var ok: bool=met[i].ok
		var shown: String=""
		var value=null # one figure for the whole plan, to set beside the rivals'
		var parts: Array=[] # the figures it is the sum of
		match str(list[i].kind):
			"filled":
				var needed: int=int(list[i].get("min_length",1))
				var short: Array=Reg.rows(register).filter(func(r): return str(cells.get(Reg.key(str(r.id),str(list[i].column)),"")).strip_edges().length()<needed).map(func(r): return Text.pick(r.label,lang))
				if not short.is_empty(): shown=" "+Text.pick({"en":"Too short: %s. Write at least %d characters.","es":"Demasiado corto: %s. Escribe al menos %d caracteres."},lang) % [_row_names(short,lang),needed]
				else: shown=" "+Text.pick({"en":"The game only checks that it is written. Your trainer judges what it says.","es":"El juego solo comprueba que está escrito. Tu formador valora lo que dice."},lang)
			"total","group_total":
				ok=_totals_ok(list[i],register,response.state)
				var sums: Dictionary=_sums(list[i],register,response.state)
				if list[i].get("show",false) and sums.has("all"):
					value=sums.all
					shown=" %s %s." % [Text.pick({"en":"Yours:","es":"Tu total:"},lang),figure.call(sums.all)]
			"balance":
				var left: Array=_balance(list[i],register,response.state)
				ok=not left.is_empty() and left.min()>=float(list[i].get("min",0.0))-0.000001 and left.max()<=float(list[i].get("max",INF))+0.000001
				if not left.is_empty(): shown=" %s %s." % [Text.pick({"en":"Yours, row by row:","es":"Los tuyos, fila a fila:"},lang),", ".join(left.map(figure))]
			"route":
				var trips: Dictionary=_trips(list[i],register,response.state)
				var length: float=trips.values().reduce(func(a,b): return a+b,0.0)
				ok=not trips.is_empty() and length<=float(list[i].max)+0.000001
				if not trips.is_empty(): out["floor"]=_rounds_on_floor(list[i],register,response.state,trips,lang)
				if not trips.is_empty(): shown=" %s %s = %s." % [Text.pick({"en":"Yours:","es":"Tu total:"},lang)," + ".join(trips.values().map(figure)),figure.call(length)] if trips.size()>1 else " %s %s." % [Text.pick({"en":"Yours:","es":"Tu total:"},lang),figure.call(length)]
			"load":
				var hours: Array=_loads(list[i],register,response.state)
				var limits=list[i].max
				ok=not hours.is_empty() and range(hours.size()).all(func(n): return hours[n]<=float(limits[n] if limits is Array else limits)+0.000001)
				if not hours.is_empty(): shown=" %s %s." % [Text.pick({"en":"Yours, row by row:","es":"Los tuyos, fila a fila:"},lang),", ".join(hours.map(figure))]
			"sequence":
				var done: Dictionary=_sequence(list[i],register,response.state)
				if not done.is_empty():
					value=_measure(list[i],done)
					shown=" %s %s." % [Text.pick({"en":"Yours:","es":"Tu resultado:"},lang),figure.call(value)]
					if str(list[i].of)=="mean_flow": shown+=" %s %s." % [Text.pick({"en":"Done one after another at","es":"Terminados uno tras otro en"},lang),", ".join(done.values().map(figure))]
				ok=value!=null and value<=float(list[i].max)+0.000001
			"lots":
				var costs: Array=_lots(list[i],register,response.state)
				if not costs.is_empty():
					value=costs[0]+costs[1]
					parts=[{"name":Text.pick(list[i].parts[0],lang),"value":costs[0]},{"name":Text.pick(list[i].parts[1],lang),"value":costs[1]}]
					shown=" %s %s + %s = %s." % [Text.pick({"en":"Yours:","es":"Tu resultado:"},lang),figure.call(costs[0]),figure.call(costs[1]),figure.call(value)]
				ok=value!=null and value<=float(list[i].max)+0.000001
			"refill":
				var played: Array=refills(task.faces,register,response.state)
				var total: float=played.reduce(func(sum,p): return sum+(p.calls if str(list[i].measure)=="calls" else p.short.reduce(func(a,b): return a+b,0.0)),0.0)
				ok=not played.is_empty() and total<=float(list[i].max)+0.000001
				if not played.is_empty():
					value=total
					shown=" %s %s." % [Text.pick({"en":"Yours:","es":"Tu total:"},lang),figure.call(total)]
					out["refills"]=played.map(func(p): return p.merged({"name":Text.pick(p.name,lang).get_slice(":",0)},true))
			"issue_lots":
				var issued: Dictionary=issue_lots(task.stock,register,response.state)
				ok=float(issued[str(list[i].measure)])<=float(list[i].max)+0.000001
				if cells.is_empty(): ok=false
				else:
					shown=" %s %s." % [Text.pick({"en":"Yours:","es":"Tu total:"},lang),figure.call(issued[str(list[i].measure)])]
					out["issued"]=issued.rows.map(func(p): return p.merged({"name":Text.pick(p.name,lang).get_slice(":",0)},true))
					for slip in list[i].get("slips",{}):
						if not ok and issued[slip]: out.metrics["misconception."+str(list[i].slips[slip])]=true
			"network":
				var run: Dictionary=network(task.network,register,response.state)
				if not run.is_empty():
					value=run.ends[str(list[i].row)] if list[i].has("row") else run[str(list[i].measure)] # LE9: when one task is done
					shown=" %s %s." % [Text.pick({"en":"Yours:","es":"Tu resultado:"},lang),figure.call(value)]
					out["network"]=network_bars(run.net,Reg.rows(register),run.starts,lang)
					out["minutes"]=str(task.network.get("unit",""))=="minutes"
					for slip in list[i].get("slips",{}):
						if run[slip]: out.metrics["misconception."+str(list[i].slips[slip])]=true
				ok=value!=null and value<=float(list[i].max)+0.000001
			"line":
				var made: Dictionary=line_plan(task.line,register,response.state)
				if not made.is_empty():
					value=made[str(list[i].measure)]
					ok=value>=float(list[i].get("min",-INF)) and value<=float(list[i].get("max",INF))
					shown=" %s %s." % [Text.pick({"en":"Yours:","es":"Tu resultado:"},lang),figure.call(value)]
					out["line"]=made.bars.map(func(bar): return bar.merged({"name":Text.pick(bar.name,lang),"period":Text.pick(bar.period,lang)},true))
					for slip in list[i].get("slips",{}):
						if made[slip]: out.metrics["misconception."+str(list[i].slips[slip])]=true
				else: ok=false
			"cash":
				var weeks: Array=cash_path(list[i],register,response.state)
				ok=not weeks.is_empty() and weeks.min()>=float(list[i].min)-0.000001
				if not weeks.is_empty():
					shown=" %s %s." % [Text.pick({"en":"Yours, week by week:","es":"Los tuyos, semana a semana:"},lang),", ".join(weeks.map(figure))]
					if not out.has("path"): out["path"]=weeks
					# the first gap is closed and a later one is not
					var before: Array=Stats.project(float(list[i].opening),list[i].receipts,list[i].payments)
					if list[i].has("first_gap") and not ok and first_low(weeks,list[i].min)>first_low(before,list[i].min): out.metrics["misconception."+str(list[i].first_gap)]=true
		var empty: Array=[] if ok else _empty_rows(list[i],register,response.state,lang)
		if not empty.is_empty(): shown=" "+Text.pick({"en":"Still empty: %s.","es":"Todavía vacío: %s."},lang) % _row_names(empty,lang)
		out.metrics["crit."+str(list[i].id)]=ok
		out.criteria.append({"id":met[i].id,"ok":ok,"open":not empty.is_empty(),"text":sentence(Text.pick(list[i].text,lang))+shown,"explain":"" if ok or not empty.is_empty() else Text.pick(list[i].why,lang),"parts":parts+[{"name":Text.pick(list[i].text,lang),"value":value}]})

## A text that ends as a sentence, so that the next one does not run into it.
static func sentence(text: String) -> String:
	return text if text.is_empty() or text.right(1) in [".","!","?",":"] else text+"."

## The rows a goal still needs before it can be judged. A total leaves out the rows that cannot change it. A written reason
## names its short rows itself, and stock issues count an empty row as nothing issued.
static func _empty_rows(c: Dictionary, register: Dictionary, state: Dictionary, lang: String) -> Array:
	var kind: String=str(c.kind)
	if kind in ["filled","issue_lots"]: return []
	var columns: Array=c.get("uses",{}).keys()+c.get("items",[]).map(func(x): return x.column)
	if c.has("column"): columns.append(c.column)
	if kind in ["within_hours","mandatory","loss_within"]: columns=["task"]
	if columns.is_empty(): columns=Reg.columns(register).filter(func(x): return str(x.kind) in ["choice","score","number"]).map(func(x): return x.id)
	return Reg.rows(register).filter(func(r):
		if kind=="mandatory" and not c.rows.any(func(id): return str(id)==str(r.id)): return false
		return columns.any(func(x): return Reg.value_of(register,state,str(r.id),str(x))==null) and _settled(c,register,str(r.id))==null).map(func(r): return Text.pick(r.label,lang))

static func _row_names(labels: Array, lang: String) -> String:
	return ", ".join(labels) if labels.size()<4 else Text.pick({"en":"%d rows","es":"%d filas"},lang) % labels.size()

## What a row adds to a total when every choice adds the same, so the total does not have to wait for it; null when it matters.
static func _settled(c: Dictionary, register: Dictionary, row: String):
	if str(c.kind)!="total" or c.get("amounts",{}).is_empty(): return null
	var adds: Array=Reg.column(register,str(c.column)).get("choices",[]).map(func(x): return float(c.amounts[row].get(str(x.id),INF)))
	return adds[0] if not adds.is_empty() and adds.min()==adds.max() else null

## The player's plan beside the task's `rivals` (what a plain rule would do), each measured by the same criteria:
## {answers: [names], rows: [{name, values, shown}]}, or {} when the task has no rivals or the plan is not complete.
static func compared(module: Dictionary, scenario_id: String, response: Dictionary, lang: String="en") -> Dictionary:
	var rivals: Array=scenario(module,scenario_id).task.get("rivals",[])
	if rivals.is_empty(): return {}
	var results: Array=[check_task(module,scenario_id,response,lang)]
	for plan in rivals: results.append(check_task(module,scenario_id,{"state":{"cells":plan.cells,"order":[]}},lang))
	var rows: Array=[]
	var figure: Callable=_figure.bind(lang)
	for i in results[0].criteria.size():
		if results.any(func(result): return result.criteria[i].parts.size()!=results[0].criteria[i].parts.size()): continue
		for k in results[0].criteria[i].parts.size():
			var values: Array=results.map(func(result): return result.criteria[i].parts[k].value)
			if not values.has(null): rows.append({"name":results[0].criteria[i].parts[k].name,"values":values,"shown":values.map(figure)})
	return {} if rows.is_empty() else {"answers":[Text.pick({"en":"Your plan","es":"Tu plan"},lang)]+rivals.map(func(plan): return Text.pick(plan.label,lang)),"rows":rows}

## total: the sum over every row of `column` (a number or computed column, or `amounts` {row: {choice: n}} for a choice
## column, or `each` {row: price} for a number) lies between `min` and `max`. group_total: rows given the same choice in `column` add up to no more than `max`
## (`amounts` {row: n}: a station's work, a person's hours), and each `before` pair [a, b] puts a no later than b in the
## column's own order of choices. A plan with an empty row never passes. `show` prints the player's own total beside a total.
static func _totals_ok(c: Dictionary, register: Dictionary, state: Dictionary) -> bool:
	var col: String=str(c.column)
	var sums: Dictionary=_sums(c,register,state)
	if sums.is_empty(): return false
	for total in sums.values():
		if total>float(c.get("max",INF))+0.000001 or total<float(c.get("min",-INF))-0.000001: return false
	if not c.has("before"): return true
	var steps: Array=Reg.column(register,col).choices.map(func(x): return str(x.id))
	return c.before.all(func(p): return steps.find(str(Reg.value_of(register,state,str(p[0]),col)))<=steps.find(str(Reg.value_of(register,state,str(p[1]),col))))

## What a total ("all") or group_total (one sum per choice) adds up to; {} while a row that can change it is empty.
static func _sums(c: Dictionary, register: Dictionary, state: Dictionary) -> Dictionary:
	var col: String=str(c.column)
	var amounts: Dictionary=c.get("amounts",{})
	var sums: Dictionary={}
	for r in Reg.rows(register):
		var given=Reg.value_of(register,state,str(r.id),col)
		if given==null:
			var settled=_settled(c,register,str(r.id))
			if settled==null: return {}
			sums["all"]=float(sums.get("all",0.0))+settled
			continue
		if str(c.kind)=="group_total": sums[str(given)]=float(sums.get(str(given),0.0))+float(amounts[str(r.id)])
		else: sums["all"]=float(sums.get("all",0.0))+float(amounts[str(r.id)].get(str(given),INF) if not amounts.is_empty() else float(given)*float(c.get("each",{}).get(str(r.id),1.0)))
	return sums

## balance: the rows are periods in order. Each entry in `column` arrives `lead` rows later, on top of `opening` and
## `receipts`; `demand` (one number a row) and `uses` {column: units used per unit entered there} go out. Returns what is
## left after each row, which must stay between `min` (0) and `max`; [] while a cell is empty.
static func _balance(c: Dictionary, register: Dictionary, state: Dictionary) -> Array:
	var ids: Array=Reg.rows(register).map(func(r): return str(r.id))
	var inflow: Array=c.get("receipts",[]).duplicate()
	inflow.resize(ids.size())
	var out: Array=c.get("demand",[]).duplicate()
	out.resize(ids.size())
	for i in ids.size():
		inflow[i]=float(inflow[i]) if inflow[i]!=null else 0.0
		out[i]=float(out[i]) if out[i]!=null else 0.0
	for i in ids.size():
		var made=Reg.value_of(register,state,ids[i],str(c.column))
		if made==null: return []
		if i+int(c.get("lead",0))<ids.size(): inflow[i+int(c.get("lead",0))]+=float(made)
		for used in c.get("uses",{}):
			var starts=Reg.value_of(register,state,ids[i],str(used))
			if starts==null: return []
			out[i]+=float(starts)*float(c.uses[used])
	return Stats.project(float(c.get("opening",0.0)),inflow,out)

static func _balance_issue(c: Dictionary, register: Dictionary) -> String:
	var n: int=Reg.rows(register).size()
	if not ([str(c.get("column",""))]+c.get("uses",{}).keys()).all(func(x): return str(Reg.column(register,str(x)).get("kind",""))=="number"): return "needs number columns"
	if c.get("demand",[]).is_empty() and c.get("uses",{}).is_empty(): return "needs demand or uses"
	return "" if ["demand","receipts"].all(func(k): return not c.has(k) or c[k].size()==n) and int(c.get("lead",0))>=0 else "needs one demand and one receipt for every row"

## load: each row is a period and must fit its own hours, because hours left over cannot be used later. `uses` {column: hours
## per unit entered there}, `max` one number or one per row. Returns the hours of each row; [] while a cell is empty.
static func _loads(c: Dictionary, register: Dictionary, state: Dictionary) -> Array:
	var out: Array=[]
	for r in Reg.rows(register):
		var hours: float=0.0
		for used in c.uses:
			var given=Reg.value_of(register,state,str(r.id),str(used))
			if given==null: return []
			hours+=float(given)*float(c.uses[used])
			if float(given)>0.0: hours+=float(c.get("setup",{}).get(used,0.0))
		out.append(hours)
	return out

static func _loads_issue(c: Dictionary, register: Dictionary) -> String:
	if c.get("uses",{}).is_empty() or not c.uses.keys().all(func(x): return str(Reg.column(register,str(x)).get("kind","")) in ["number","computed"]): return "needs hours per unit for number columns"
	if not c.get("setup",{}).keys().all(func(x): return c.uses.has(x)): return "has set-up hours for a column without hours per unit"
	return "" if c.has("max") and (not c.max is Array or c.max.size()==Reg.rows(register).size()) else "needs a max, or one for every row"

## lots: rows are periods. For each of `items` ({column, demand, opening (0), setup, hold}) a quantity above 0 costs one
## `setup`, and every piece left at the end of a period costs `hold`. Returns [set-up cost, stock cost], [] while a row is empty.
static func _lots(c: Dictionary, register: Dictionary, state: Dictionary) -> Array:
	var out: Array=[0.0,0.0]
	var periods: Array=Reg.rows(register)
	for x in c.items:
		var stock: float=float(x.get("opening",0))
		for i in periods.size():
			var given=Reg.value_of(register,state,str(periods[i].id),str(x.column))
			if given==null: return []
			if float(given)>0.0: out[0]+=float(x.setup)
			stock+=float(given)-float(x.demand[i])
			out[1]+=maxf(0.0,stock)*float(x.hold)
	return out

static func _lots_issue(c: Dictionary, register: Dictionary) -> String:
	if not c.has("max") or c.get("items",[]).is_empty() or c.get("parts",[]).size()!=2: return "needs items, a max and two named parts"
	return "" if c.items.all(func(x): return str(Reg.column(register,str(x.get("column",""))).get("kind","")) in ["number","computed"] and x.get("demand",[]).size()==Reg.rows(register).size() and x.has("setup") and x.has("hold")) else "needs a number column, demand for every row, setup and hold"

## sequence: one machine runs the rows in the order of the numbers in `column`, each number used once. `jobs` {row: {work, due,
## ready (0)}} on one clock that starts at `start` (0); the machine waits for a job that is not ready. Returns {row: finish} in
## running order; {} while a row is empty or two rows share a turn.
static func _sequence(c: Dictionary, register: Dictionary, state: Dictionary) -> Dictionary:
	var turns: Dictionary={}
	for r in Reg.rows(register):
		var given=Reg.value_of(register,state,str(r.id),str(c.column))
		if given==null or turns.has(float(given)): return {}
		turns[float(given)]=str(r.id)
	var order: Array=turns.keys()
	order.sort()
	var clock: float=float(c.get("start",0))
	var out: Dictionary={}
	for turn in order:
		var job: Dictionary=c.jobs[turns[turn]]
		clock=maxf(clock,float(job.get("ready",0)))+float(job.work)
		out[turns[turn]]=clock
	return out

## `of`: mean_flow (average time from ready to finished), worst_late (longest delay after a due time, 0 when all are on time)
## or finish (when `row` is done).
static func _measure(c: Dictionary, done: Dictionary) -> float:
	match str(c.of):
		"mean_flow": return Stats.mean(done.keys().map(func(id): return done[id]-float(c.jobs[id].get("ready",0))))
		"worst_late": return maxf(0.0,done.keys().map(func(id): return done[id]-float(c.jobs[id].due)).max())
	return done[str(c.row)]

static func _sequence_issue(c: Dictionary, register: Dictionary) -> String:
	if str(Reg.column(register,str(c.get("column",""))).get("kind",""))!="number" or not c.has("max"): return "needs a number column and a max"
	var jobs: Dictionary=c.get("jobs",{})
	if not Reg.rows(register).all(func(r): return jobs.get(str(r.id)) is Dictionary and float(jobs[str(r.id)].get("work",0))>0.0 and jobs[str(r.id)].has("due")): return "needs work and a due time for every row"
	return "" if str(c.get("of","")) in ["mean_flow","worst_late"] or (str(c.get("of",""))=="finish" and jobs.has(str(c.get("row","")))) else "needs a known measure"

## route: rows given the same choice in `column` share one trip. `stops` {row: [places]} and `places` {place: [along the
## front, into the aisle]}. A trip goes along the front to its furthest aisle, into each aisle as far as its furthest stop,
## and back the same way (the return method). Length per trip in the column's order of choices; {} while a row is empty.
static func _trips(c: Dictionary, register: Dictionary, state: Dictionary) -> Dictionary:
	var aisles: Dictionary={}
	for step in Reg.column(register,str(c.column)).choices: aisles[str(step.id)]={}
	for r in Reg.rows(register):
		var given=Reg.value_of(register,state,str(r.id),str(c.column))
		if given==null: return {}
		for stop in c.stops[str(r.id)]:
			var at: Array=c.places[stop]
			var trip: Dictionary=aisles[str(given)]
			trip[float(at[0])]=maxf(trip.get(float(at[0]),0.0),float(at[1]))
	var out: Dictionary={}
	for step in aisles:
		if not aisles[step].is_empty(): out[step]=2.0*(aisles[step].keys().max()+aisles[step].values().reduce(func(a,b): return a+b,0.0))
	return out

## What the page draws of a plan on the map: {places {name: [along the front, into the aisle]}, trips [{name, stops, metres, times}]}.
## A route criterion gives one trip per round. A task with `floor` {column, places {choice: [along, into]}, times {row: trips}}
## gives one per row: the trips a day from the start to the place chosen for it, and back.
static func _rounds_on_floor(c: Dictionary, register: Dictionary, state: Dictionary, trips: Dictionary, lang: String) -> Dictionary:
	var out: Dictionary={"places":c.places,"trips":[]}
	for step in Reg.column(register,str(c.column)).choices:
		if not trips.has(str(step.id)): continue
		var stops: Array=[]
		for r in Reg.rows(register):
			if str(Reg.value_of(register,state,str(r.id),str(c.column)))==str(step.id):
				for stop in c.stops[str(r.id)]:
					if not stop in stops: stops.append(stop)
		stops.sort()
		out.trips.append({"name":Text.pick(step.label,lang).get_slice(" (",0),"stops":stops,"metres":trips[str(step.id)],"times":1})
	return out

static func _places_on_floor(floor_map: Dictionary, register: Dictionary, state: Dictionary, lang: String) -> Dictionary:
	var out: Dictionary={"places":{},"trips":[]}
	var names: Dictionary={}
	for step in Reg.column(register,str(floor_map.column)).choices:
		names[str(step.id)]=Text.pick(step.label,lang).get_slice(":",0)
		out.places[names[str(step.id)]]=floor_map.places[str(step.id)]
	for r in Reg.rows(register):
		var chosen=Reg.value_of(register,state,str(r.id),str(floor_map.column))
		if chosen==null: continue
		var at: Array=floor_map.places[str(chosen)]
		out.trips.append({"name":Text.pick(r.label,lang).get_slice(":",0),"stops":[names[str(chosen)]],"metres":2.0*(float(at[0])+float(at[1])),"times":int(floor_map.times[str(r.id)])})
	return out

static func _floor_issue(floor_map: Dictionary, register: Dictionary) -> String:
	var column: Dictionary=Reg.column(register,str(floor_map.get("column","")))
	return "" if not column.get("choices",[]).is_empty() and column.choices.all(func(x): return floor_map.get("places",{}).get(str(x.id),[]).size()==2) and Reg.rows(register).all(func(r): return floor_map.get("times",{}).has(str(r.id))) else "floor needs a choice column, a place for every choice and times for every row"

static func _route_issue(c: Dictionary, register: Dictionary) -> String:
	if str(Reg.column(register,str(c.get("column",""))).get("kind",""))!="choice" or not c.has("max"): return "needs a choice column and a max"
	return "" if Reg.rows(register).all(func(r): return not c.get("stops",{}).get(str(r.id),[]).is_empty() and c.stops[str(r.id)].all(func(x): return c.get("places",{}).get(x,[]).size()==2)) else "needs known stops for every row"

## A value stream map of the player's own figures: `stream` {days, work: {column, amounts (as in total)}, unit: the time unit of
## `work`, day: how many of it a working day has}. Rows are the steps in order. Returns {steps: [{name, days, work}], unit, day};
## a figure not given yet is null.
static func stream_map(stream: Dictionary, register: Dictionary, cells: Dictionary, lang: String) -> Dictionary:
	var out: Dictionary={"steps":[],"unit":Text.pick(stream.unit,lang),"day":float(stream.day)}
	for r in Reg.rows(register):
		var step: Dictionary={"name":Text.pick(r.label,lang).get_slice(":",0)}
		for part in ["days","work"]:
			var given=Reg.value_of(register,{"cells":cells},str(r.id),str(stream[part].column))
			if given!=null and stream[part].has("amounts"): given=stream[part].amounts[str(r.id)].get(str(given))
			step[part]=null if given==null else float(given)
		out.steps.append(step)
	return out

static func _stream_issue(stream: Dictionary, register: Dictionary) -> String:
	if not Text.has_english(stream.get("unit","")) or float(stream.get("day",0))<=0.0: return "stream needs a unit and a working day"
	for part in ["days","work"]:
		var bad: String=_totals_issue({"kind":"total","max":0}.merged(stream.get(part,{})),register)
		if bad!="": return "stream %s %s" % [part,bad]
	return ""

## refill: the player's own rule for each row, played on `faces` {lead, items {row: {pack, demand: [per wave], opening}}}. A place
## starts at its opening stock (else full to `max`). After each wave a refill is called when the stock there plus what is on
## its way is below the `min` column, as inventory_policy.reorder_due does; it brings as many whole packs as fit under the
## `max` column, and it arrives after `lead` more waves. `measure` is "short" (units missing) or "calls" (refills), at most
## `max` in all. Returns [{name, min, max, left: [per wave], short: [per wave], calls}]; [] while a cell is empty.
## A register with a `cards` column plays card loops instead: a bin of `size` (that column, else the item's `pack`) has one card,
## and the card of an emptied bin brings a full one. So the most is cards x size, and any emptied bin calls. An item's `late`
## {period: periods more} holds back what is called after that period. A loop's row has no `min`.
static func refills(faces: Dictionary, register: Dictionary, state: Dictionary) -> Array:
	var out: Array=[]
	var loops: bool=not Reg.column(register,"cards").is_empty()
	for r in Reg.rows(register):
		var id: String=str(r.id)
		var item: Dictionary=faces.items[id]
		var pack=Reg.value_of(register,state,id,"size") if loops and not Reg.column(register,"size").is_empty() else item.pack
		var low=Reg.value_of(register,state,id,"cards" if loops else "min")
		if low==null or pack==null or float(pack)<=0.0: return []
		if loops: low=float(low)*float(pack)
		var high=low if loops else Reg.value_of(register,state,id,"max")
		if high==null: return []
		var here: float=float(item.get("opening",high))
		var coming: Array=[]
		var late: Dictionary=item.get("late",{})
		coming.resize(item.demand.size()+int(faces.lead)+1+int(late.values().max() if not late.is_empty() else 0))
		coming.fill(0.0)
		var row: Dictionary={"name":r.label,"min":float(low),"max":float(high),"left":[],"short":[],"calls":0}
		if loops: row.erase("min")
		for wave in item.demand.size():
			here+=coming[wave]
			coming[wave]=0.0
			row.short.append(maxf(0.0,float(item.demand[wave])-here))
			here=maxf(0.0,here-float(item.demand[wave]))
			row.left.append(here)
			var position: float=here+coming.reduce(func(a,b): return a+b,0.0)
			var bring: float=floorf((float(high)-position)/float(pack))*float(pack)
			if position<float(low) and bring>0.0:
				row.calls+=1
				coming[wave+1+int(faces.lead)+int(late.get(str(wave+1),0))]+=bring
		out.append(row)
	return out

static func _refill_issue(c: Dictionary, register: Dictionary, faces: Dictionary) -> String:
	var columns: Array=["cards"] if not Reg.column(register,"cards").is_empty() else ["min","max"]
	if not columns.all(func(x): return str(Reg.column(register,x).get("kind",""))=="number") or not c.has("max") or not str(c.get("measure","")) in ["short","calls"]: return "needs number columns min and max, or cards, a measure (short or calls) and a max"
	return "" if int(faces.get("lead",-1))>=0 and Reg.rows(register).all(func(r): return float(faces.get("items",{}).get(str(r.id),{}).get("pack",0))>0.0 and not faces.items[str(r.id)].get("demand",[]).is_empty()) else "needs task.faces with a lead, and a pack and a demand for every row"

## issue_lots: the player's own shipping plan, played day by day on `stock` {end, lots {column: {units, from, until}}, orders {row:
## {day, units, life, back}}}. A lot can leave from day `from` up to and including its last good day `until`; the next morning
## what is left has expired (inventory_policy.pick_order skips it then too). An order takes only units with `life` days left; what
## it gets returns `back` days later if that is set. Rows are in order of day. Measures, in units: short (ordered, not sent),
## over (not there, or not ordered), late (too few days left, so refused) and expired. The slips say how a plan went wrong:
## past (too few days left), sticker (the lot's own `shown` date, a new sticker, hid the true one), arrival (took a lot while one
## that came later and ends sooner stayed behind until its date) and lent (sent an older lot to an order
## that comes back, with a younger one there). `rows` is what each lot holds after each day, and what expired.
static func issue_lots(stock: Dictionary, register: Dictionary, state: Dictionary) -> Dictionary:
	var out: Dictionary={"short":0.0,"over":0.0,"late":0.0,"expired":0.0,"past":false,"sticker":false,"arrival":false,"lent":false,"rows":[]}
	var lots: Dictionary=stock.lots
	var here: Dictionary={}
	var rows: Dictionary={}
	var back: Array=[]
	var behind: Array=[] # [lot that should have gone first, slip that would explain it]
	for k in lots:
		here[k]=0.0
		rows[k]={"name":Reg.column(register,k).label,"max":float(lots[k].units),"left":[],"short":[]}
	for day in range(1,int(stock.end)+1):
		for k in lots:
			if int(lots[k].from)==day: here[k]+=float(lots[k].units)
			for b in back:
				if b[0]==day and b[1]==k: here[k]+=b[2]
			var gone: float=here[k] if day>int(lots[k].until) else 0.0
			out.expired+=gone
			here[k]-=gone
			rows[k].short.append(gone)
		for id in stock.orders:
			var order: Dictionary=stock.orders[id]
			if int(order.day)!=day: continue
			var sent: Dictionary={}
			for k in lots:
				var want=Reg.value_of(register,state,id,k)
				if want==null or float(want)<=0.0: continue
				if day>=int(lots[k].from) and int(lots[k].until)-day<int(order.life):
					out.late+=float(want)
					var slip: String="sticker" if int(lots[k].get("shown",0))-day>=int(order.life) else "past"
					out[slip]=true
					continue
				var take: float=minf(float(want),here[k])
				out.over+=float(want)-take
				if take>0.0: sent[k]=take
				here[k]-=take
			var got: float=sent.values().reduce(func(a,b): return a+b,0.0)
			out.short+=maxf(0.0,float(order.units)-got)
			out.over+=maxf(0.0,got-float(order.units))
			for k in sent:
				if order.has("back"): back.append([day+int(order.back),k,sent[k]])
				for other in lots:
					if here[other]<=0.0: continue
					if order.has("back"): out.lent=out.lent or int(lots[other].until)>int(lots[k].until)
					elif int(lots[other].until)-day>=int(order.life) and int(lots[other].until)<int(lots[k].until) and int(lots[other].from)>int(lots[k].from): behind.append([other,"sticker" if int(lots[other].get("shown",0))>int(lots[k].until) else "arrival"])
		for k in lots: rows[k].left.append(here[k])
	for b in behind: out[b[1]]=out[b[1]] or rows[b[0]].short.max()>0.0 # no harm done if that lot still went in time
	out.rows=rows.values()
	return out

## network: the player's plan for the rows as tasks {row: {time, after, who, cut, price}} of `task.network`. With a `cut` column the player buys
## hours at `price` each, and no more than `cut` of them save time; with a `start` column the player sets the hour each task
## starts. Measures: finish, cost, early (hours of work begun before what must come first is done) and clash (hours in which one
## `who` is needed in two places); finish with a `row` is when that one task of a timetable is done. The slips: off (an hour bought on a task that had spare time before anything was bought),
## moved (an hour bought that saves nothing, because another chain is the longest by now), early and clash. {} while a cell is empty.
static func network(plan: Dictionary, register: Dictionary, state: Dictionary) -> Dictionary:
	var out: Dictionary={"finish":0.0,"cost":0.0,"early":0.0,"clash":0.0,"off":false,"moved":false,"starts":{}}
	var ids: Array=Reg.rows(register).map(func(r): return str(r.id))
	var tasks: Dictionary=plan.tasks.duplicate(true)
	var typed: Dictionary={}
	for id in ids:
		typed[id]=Reg.value_of(register,state,id,str(plan.column))
		if typed[id]==null: return {}
	if str(plan.sets)=="cut":
		for id in ids:
			out.cost+=float(typed[id])*float(tasks[id].get("price",0))
			tasks[id].time-=minf(float(typed[id]),float(tasks[id].get("cut",0)))
		out.net=Stats.critical_path(tasks)
		out.finish=out.net.finish
		var spare: Dictionary=Stats.critical_path(plan.tasks).tasks
		for id in ids:
			if float(typed[id])<=0.0 or float(typed[id])>float(tasks[id].get("cut",0)): continue
			var less: Dictionary=tasks.duplicate(true)
			less[id].time+=minf(1.0,float(typed[id]))
			if Stats.critical_path(less).finish<=out.finish+0.000001: out["off" if spare[id].float>0.000001 else "moved"]=true
		return out
	out.net=Stats.critical_path(tasks)
	var end: Dictionary={}
	out.ends=end
	for id in ids:
		out.starts[id]=float(typed[id])
		end[id]=float(typed[id])+float(tasks[id].time)
		out.finish=maxf(out.finish,end[id])
	# Spare time in a timetable: one crane does its lifts one after another, in the player's order.
	var shared: Dictionary=tasks.duplicate(true)
	for id in ids:
		for other in ids:
			if str(tasks[id].get("who",""))!="" and tasks[id].who==tasks[other].get("who","") and out.starts[other]<out.starts[id]: shared[id].after.append(other)
	var queued: Dictionary=Stats.critical_path(shared)
	if not queued.has("error"): out.net=queued
	for i in ids.size():
		var id: String=ids[i]
		for before in tasks[id].get("after",[]): out.early+=maxf(0.0,end[before]-out.starts[id])
		for other in ids.slice(i+1):
			if str(tasks[id].get("who",""))!="" and tasks[id].who==tasks[other].get("who",""): out.clash+=maxf(0.0,minf(end[id],end[other])-maxf(out.starts[id],out.starts[other]))
	return out

## A network as bars for the page: [{name, from, to, open}], `open` where the task has spare time, in order of start. `starts`
## are the player's own; without them each task starts as early as it can. Also the bars of finance_surface.gd:schedule_chart.
static func network_bars(net: Dictionary, rows: Array, starts: Dictionary, lang: String) -> Array:
	var bars: Array=rows.map(func(r):
		var t: Dictionary=net.tasks[str(r.id)]
		var from: float=starts.get(str(r.id),t.early)
		return {"name":Text.pick(r.label,lang).get_slice(":",0),"from":from,"to":from+t.end-t.early,"open":t.float>0.000001})
	bars.sort_custom(func(a,b): return a.from<b.from)
	return bars

static func _network_issue(c: Dictionary, register: Dictionary, plan: Dictionary) -> String:
	if not str(plan.get("sets","")) in ["cut","start"] or str(Reg.column(register,str(plan.get("column",""))).get("kind",""))!="number": return "needs task.network that sets cut or start in a number column"
	if not Reg.rows(register).all(func(r): return plan.get("tasks",{}).get(str(r.id),{}).has("time")) or plan.tasks.size()!=Reg.rows(register).size() or Stats.critical_path(plan.tasks).has("error"): return "needs a time for every row and an order without a loop"
	if c.has("row") and not (str(c.get("measure",""))=="finish" and str(plan.sets)=="start" and plan.tasks.has(str(c.row))): return "can only ask when a known row of a timetable is done"
	return "" if str(c.get("measure","")) in ["finish","cost","early","clash"] and c.has("max") and c.get("slips",{}).keys().all(func(x): return x in ["off","moved","early","clash"]) else "needs a measure (finish, cost, early or clash), a max and known slips"

## line (LE12): what the player's changes do to a line whose slowest station sets the pace (constraint_analysis.gd). `plan`:
## `stations` {id: {name, cycle, minutes, machines}}, `periods` [names] and `changes` {row: {cost, buy, free, at: {station: change}}}.
## The choice in `column` is the number of the period a change starts in and "0" for never; it then stays. Measures: output (a day
## in the last period, never above `demand`), total (every period added up, times `days`), cost, and peak (the most spent in one period).
## Slips: idle (money for a change that adds nothing), early (money for one that adds nothing yet in its first period) and dear
## (a `buy` while a `free` change is left undone). `bars` says what each station can do in each period. {} while a row is empty.
static func line_plan(plan: Dictionary, register: Dictionary, state: Dictionary) -> Dictionary:
	var from: Dictionary={}
	for r in Reg.rows(register):
		var given=Reg.value_of(register,state,str(r.id),str(plan.column))
		if given==null: return {}
		from[str(r.id)]=int(given)
	var out: Dictionary={"output":0,"total":0,"cost":0,"peak":0,"idle":false,"early":false,"dear":false,"bars":[]}
	for p in range(1,plan.periods.size()+1):
		var now: Dictionary=_line_in(plan,from,p)
		out.output=mini(now.bound,int(plan.demand))
		out.total+=out.output*int(plan.get("days",1))
		var spent: int=0
		for id in from: if from[id]==p: spent+=int(plan.changes[id].get("cost",0))
		out.cost+=spent
		out.peak=maxi(out.peak,spent)
		for id in plan.stations: out.bars.append({"period":plan.periods[p-1],"name":plan.stations[id].name,"can":now.can[id],"limit":now.can[id]==now.bound})
	var total:=func(starts: Dictionary) -> int: return range(1,plan.periods.size()+1).reduce(func(sum,p): return sum+mini(_line_in(plan,starts,p).bound,int(plan.demand))*int(plan.get("days",1)),0)
	for id in from:
		if from[id]>0 and int(plan.changes[id].get("cost",0))>0:
			if total.call(from.merged({id:0},true))==out.total: out.idle=true
			elif total.call(from.merged({id:from[id]+1},true))==out.total: out.early=true
		if from[id]==0 and plan.changes[id].get("free",false) and from.keys().any(func(other): return from[other]>0 and plan.changes[other].get("buy",false)): out.dear=true
	return out

static func _line_in(plan: Dictionary, from: Dictionary, period: int) -> Dictionary:
	return Toc.changed(plan.stations,from.keys().filter(func(id): return from[id]>0 and from[id]<=period).map(func(id): return plan.changes[id].at))

static func _line_issue(c: Dictionary, register: Dictionary, plan: Dictionary) -> String:
	if not str(c.get("measure","")) in ["output","total","cost","peak"] or not (c.has("min") or c.has("max")) or not c.get("slips",{}).keys().all(func(x): return x in ["idle","early","dear"]): return "needs a measure (output, total, cost or peak), a min or a max, and known slips"
	var starts: Array=range(plan.get("periods",[]).size()+1).map(func(p): return str(p))
	var given: Array=Reg.column(register,str(plan.get("column",""))).get("choices",[]).map(func(x): return str(x.id))
	given.sort()
	if starts.size()<2 or given!=starts: return "needs task.line with periods, and a choice for never (0) and each period"
	if plan.get("stations",{}).is_empty() or not plan.has("demand") or not plan.stations.values().all(func(x): return x.has("name") and int(x.get("cycle",0))>0 and int(x.get("minutes",0))>0): return "needs a demand, and a name, cycle and minutes for every station"
	return "" if Reg.rows(register).all(func(r): return plan.get("changes",{}).get(str(r.id),{}).get("at",{"":0}).keys().all(func(x): return plan.stations.has(x))) else "needs a change at known stations for every row"

## cash: what is in the bank at the end of each week. `opening`, `receipts` and `payments` (one a week) are what happens anyway;
## `moves` {row: {choice: [change in each week]}} is what the player's choice in `column` adds or takes. It must stay at `min` or
## more in every week. `first_gap` names the mistake of closing the first gap and not a later one. [] while a row is empty.
static func cash_path(c: Dictionary, register: Dictionary, state: Dictionary) -> Array:
	var into: Array=c.receipts.duplicate()
	for r in Reg.rows(register):
		var given=Reg.value_of(register,state,str(r.id),str(c.column))
		if given==null: return []
		var moved: Array=c.moves[str(r.id)][str(given)]
		for i in moved.size(): into[i]+=moved[i]
	return Stats.project(float(c.opening),into,c.payments)

## The first week that ends under `least`, counted from 0; the number of weeks when none does.
static func first_low(weeks: Array, least: float) -> int:
	for i in weeks.size(): if weeks[i]<least-0.000001: return i
	return weeks.size()

static func _cash_issue(c: Dictionary, register: Dictionary) -> String:
	var weeks: int=c.get("receipts",[]).size()
	if weeks<1 or c.get("payments",[]).size()!=weeks or not c.has("opening") or not c.has("min"): return "needs an opening, a min, and receipts and payments for every week"
	var choices: Array=Reg.column(register,str(c.get("column",""))).get("choices",[])
	return "" if not choices.is_empty() and Reg.rows(register).all(func(r): return choices.all(func(x): return c.get("moves",{}).get(str(r.id),{}).get(str(x.id),[]).size() in [0,weeks] and c.moves[str(r.id)].has(str(x.id)))) else "needs moves for every row and choice, one a week or none"

static func _issue_lots_issue(c: Dictionary, register: Dictionary, stock: Dictionary) -> String:
	if not str(c.get("measure","")) in ["short","over","late","expired"] or not c.has("max") or c.get("slips",{}).keys().any(func(x): return not x in ["past","sticker","arrival","lent"]): return "needs a measure (short, over, late or expired), a max and known slips"
	if stock.get("lots",{}).is_empty() or not stock.lots.keys().all(func(k): return str(Reg.column(register,k).get("kind",""))=="number" and stock.lots[k].has_all(["units","from","until"])): return "needs task.stock with units, from and until for a number column of each lot"
	return "" if stock.has("end") and Reg.rows(register).all(func(r): return stock.get("orders",{}).get(str(r.id),{}).has_all(["day","units","life"])) else "needs an end, and a day, units and life for every row"

## "" when a total or group_total criterion names a real column and an amount for every row (and choice).
static func _totals_issue(c: Dictionary, register: Dictionary) -> String:
	var col: Dictionary=Reg.column(register,str(c.get("column","")))
	var kind: String=str(col.get("kind",""))
	var rows: Array=Reg.rows(register).map(func(r): return str(r.id))
	var amounts: Dictionary=c.get("amounts",{})
	if not c.has("max") and not c.has("min"): return "needs a min or a max"
	if str(c.kind)=="group_total":
		if kind!="choice" or not c.has("max") or not rows.all(func(id): return amounts.has(id)): return "needs a choice column, a max and an amount for every row"
		return "" if c.get("before",[]).all(func(p): return p.size()==2 and str(p[0]) in rows and str(p[1]) in rows) else "before must name pairs of rows"
	if kind=="choice": return "" if rows.all(func(id): return amounts.get(id) is Dictionary and col.choices.all(func(x): return amounts[id].has(str(x.id)))) else "needs an amount for every row and choice"
	if c.has("each") and not rows.all(func(id): return c.each.has(id)): return "each needs a price for every row"
	return "" if kind in ["number","score","computed"] and amounts.is_empty() else "needs a number, score, computed or choice column"

## The charts of a task, drawn from what the player entered so far: `charts` [{kind, title, x, y, value, line, lines}], x and y
## name the axes. `bars` takes one bar a row in the player's own order; `line` joins readings in time order and `dots` does not.
## `value` is a number column, or {row: n} or [n, ...] (with `labels`) when the figures are given; `along` is the column for the x axis of
## dots; `line` is a column of running percentages. `lines` [{name, at, side}] lie across: `at` is a number or the id of an
## item the player works out, and a reading beyond a line with `side` "upper" or "lower" gets another shape.
## `value` can also be {item, times: [n, ...]} (what the player worked out times each amount), {across: [columns], across_row} (one
## row from left to right) or {stock, plus, minus} (what is left after each row).
## Returns [{kind, title, x, y, marks: [{label, value (null: a gap), along, share, out}], lines: [{name, at}]}]. A `fish` is a cause-and-effect
## diagram: each row is a cause, `value` the choice column that hangs it on a bone, `status` the choice column that says what is known.
static func charts(module: Dictionary, scenario_id: String, response: Dictionary, lang: String="en") -> Array:
	var task: Dictionary=scenario(module,scenario_id).get("task",{})
	var spec: Dictionary=register_spec(module,scenario_id)
	var state: Dictionary=response.get("state",{"cells":{},"order":[]})
	var typed: Dictionary=response.get("values",{})
	return task.get("charts",[]).map(func(c):
		if str(c.kind)=="fish": return _fish(c,spec,state,lang)
		var out: Dictionary={"kind":str(c.kind),"title":Text.pick(c.title,lang),"x":Text.pick(c.x,lang),"y":Text.pick(c.y,lang),"marks":[],"lines":[]}
		for l in c.get("lines",[]):
			var at=typed.get(l.at) if l.at is String else l.at
			if at!=null: out.lines.append({"name":Text.pick(l.name,lang),"at":float(at),"side":str(l.get("side",""))})
		if c.value is Array:
			for i in c.value.size(): out.marks.append({"label":Text.pick(c.labels[i],lang) if c.has("labels") else str(i+1),"value":c.value[i]})
		elif c.value is Dictionary and c.value.has("times"): # a figure the player works out, times each of these amounts
			for n in c.value.times: out.marks.append({"label":_figure(n,lang),"value":null if typed.get(c.value.item)==null else float(typed[c.value.item])*n})
		elif c.value is Dictionary and c.value.has("across"): # one row of the table, from left to right
			for id in c.value.across: out.marks.append({"label":Text.pick(Reg.column(spec,str(id)).label,lang).get_slice(":",0),"value":Reg.value_of(spec,state,str(c.value.across_row),str(id))})
		elif c.value is Dictionary and c.value.has("stock"): # what is left after each row: the stock before it, plus one column, minus another
			var left=float(c.value.stock)
			for r in Reg.rows(spec):
				var plus=Reg.value_of(spec,state,str(r.id),str(c.value.plus))
				var minus=Reg.value_of(spec,state,str(r.id),str(c.value.minus))
				left=null if left==null or plus==null or minus==null else left+plus-minus
				out.marks.append({"label":Text.pick(r.label,lang).get_slice(":",0),"value":left})
		else:
			var names: Dictionary={}
			for r in Reg.rows(spec): names[str(r.id)]=Text.pick(r.label,lang).get_slice(":",0)
			for id in state.order:
				var read: Callable=func(column): return Reg.value_of(spec,state,str(id),str(column))
				var one: Dictionary={"label":names[str(id)],"value":c.value.get(str(id)) if c.value is Dictionary else read.call(c.value)}
				if c.has("along"): one["along"]=read.call(c.along)
				if c.has("line"): one["share"]=read.call(c.line)
				out.marks.append(one)
		for one in out.marks: one["out"]=one.value!=null and out.lines.any(func(l): return (l.side=="upper" and one.value>l.at) or (l.side=="lower" and one.value<l.at))
		return out)

## {kind, title, effect, states: [names], bones: [{name, causes: [{label, text, state (-1: not said yet)}]}]}.
static func _fish(c: Dictionary, spec: Dictionary, state: Dictionary, lang: String) -> Dictionary:
	var bones: Array=Reg.column(spec,str(c.value)).choices
	var states: Array=Reg.column(spec,str(c.status)).choices
	var place: Callable=func(choices, picked) -> int: return choices.map(func(x): return str(x.id)).find(str(picked))
	var out: Dictionary={"kind":"fish","title":Text.pick(c.title,lang),"effect":Text.pick(c.effect,lang),"states":states.map(func(x): return Text.pick(x.label,lang)),
		"bones":bones.map(func(x): return {"name":Text.pick(x.label,lang),"causes":[]})}
	for r in Reg.rows(spec):
		var bone: int=place.call(bones,state.cells.get(Reg.key(str(r.id),str(c.value))))
		var text: String=Text.pick(r.label,lang)
		if bone>=0: out.bones[bone].causes.append({"label":text.get_slice(":",0),"text":text,"state":place.call(states,state.cells.get(Reg.key(str(r.id),str(c.status))))})
	return out

static func _charts_issue(task: Dictionary, register: Dictionary) -> String:
	var number: Callable=func(id): return str(Reg.column(register,str(id)).get("kind","")) in ["number","computed"]
	for c in task.get("charts",[]):
		if str(c.get("kind",""))=="fish":
			var picks: Callable=func(id) -> int: return Reg.column(register,str(id)).get("choices",[]).size()
			if not ["title","effect"].all(func(k): return Text.has_english(c.get(k,""))) or picks.call(c.get("value",""))<2 or picks.call(c.get("value",""))>6 or not picks.call(c.get("status","")) in [2,3]: return "a fish needs a title, an effect, a choice column with 2 to 6 bones and a choice column with 2 or 3 states"
			continue
		if not str(c.get("kind","")) in ["bars","line","dots"] or not ["title","x","y"].all(func(k): return Text.has_english(c.get(k,""))): return "each chart needs a kind (bars, line, dots or fish), a title and the names of both axes"
		if c.get("value") is Dictionary and c.value.has("times"):
			if not task.get("items",[]).any(func(i): return str(i.id)==str(c.value.get("item",""))): return "a chart of a figure times amounts names an item"
		elif c.get("value") is Dictionary and c.value.has("across"):
			if not c.value.across.all(number) or not Reg.rows(register).any(func(r): return str(r.id)==str(c.value.get("across_row",""))): return "a chart across a row names the row and its number columns"
		elif c.get("value") is Dictionary and c.value.has("stock"):
			if not number.call(c.value.get("plus","")) or not number.call(c.value.get("minus","")): return "a chart of a stock needs a number column that adds and one that takes"
		elif c.get("value") is Dictionary:
			if not Reg.rows(register).all(func(r): return c.value.has(str(r.id))): return "a chart with given figures needs one for every row"
		elif c.get("value") is Array:
			if c.has("labels") and c.labels.size()!=c.value.size(): return "a chart needs one label for each figure"
		elif not number.call(c.get("value","")): return "a chart draws a number column, or figures that are given"
		if (str(c.kind)=="dots")!=c.has("along") or not ["along","line"].all(func(k): return not c.has(k) or number.call(c[k])): return "dots need a number column along the x axis, and a running line a number column"
		for l in c.get("lines",[]):
			if not Text.has_english(l.get("name","")) or not (l.get("at") is float or l.get("at") is int or task.get("items",[]).any(func(i): return str(i.id)==str(l.get("at","")))): return "each line across a chart needs a name, and a figure or the id of an item"
	return ""

static func _links(task: Dictionary, links: Array, lang: String) -> String:
	var names: Dictionary={}
	for n in task.nodes: names[str(n.id)]=Text.pick(n.label,lang)
	return ", ".join(links.map(func(l): return "%s → %s" % [names[str(l[0])],names[str(l[1])]]))

static func expected_value(item: Dictionary):
	var expect: Dictionary=item.get("expect",{})
	if expect.has("stat"):
		var r: Dictionary=Stats.call_named(str(expect.stat),expect.get("args",[]))
		return r.get("value",null)
	return expect.get("value",null)

static func _check_numbers(task: Dictionary, values: Dictionary, lang: String) -> Dictionary:
	var items: Array=[]
	var metrics: Dictionary={}
	var right: int=0
	var answered: int=0
	for item in task.get("items",[]):
		var id: String=str(item.id)
		var want=expected_value(item)
		var given=values.get(id,null)
		var ok: bool=false
		var explain: String=""
		if given==null or not (given is int or given is float) or is_nan(float(given)):
			explain=Text.pick({"en":"Not answered.","es":"Sin responder."},lang)
		else:
			answered+=1
			var tol: float=float(item.get("tolerance",0.0))
			if item.has("tolerance_pct") and want!=null: tol=maxf(tol,absf(float(want))*float(item.tolerance_pct)/100.0)
			ok=want!=null and absf(float(given)-float(want))<=tol
			if ok:
				right+=1
				explain=Text.pick(item.get("why",""),lang) # somebody may be right by luck (T-054)
			else:
				explain=Text.pick(item.get("why",""),lang)
				for e in item.get("errors",[]):
					if absf(float(given)-float(e.near))<=float(e.get("tolerance",0.0)):
						explain=Text.pick(e.get("why",""),lang)
						if e.has("misconception"): metrics["misconception."+str(e.misconception)]=true
		metrics["ok."+id]=ok
		items.append({"id":id,"ok":ok,"explain":explain})
	var total: int=items.size()
	metrics["items_pct"]=100.0*right/total if total>0 else 100.0
	metrics["complete"]=answered==total
	return {"metrics":metrics,"items":items}

# ---- checking the data ------------------------------------------------------------------------------------------------------

## PR11: a scenario may let the player try settings before answering. A trial is written like a played hazard lesson
## (`run`, `sim`, `responses`; hazard_lesson.gd) and played on a fresh workshop. With `line` {stations, minutes} in place
## of `sim` it is worked out with the game's own waiting-time formula, and each response has a `load` in percent.
static func _trial_issue(trial: Dictionary) -> String:
	if trial.is_empty(): return ""
	var responses: Array=trial.get("responses",[])
	if trial.has("line")==trial.has("sim"): return "a trial has either a line or a sim"
	if responses.size() not in [2,3,4] or not responses.all(func(r): return r.has("label") and r.has("load" if trial.has("line") else "sim")): return "a trial needs two to four settings, each with a label and a load or sim"
	if trial.has("sim") and not trial.sim.get("facts",[]).all(func(fact): return Lesson.FACTS.has(fact)): return "a trial shows a fact the game does not measure"
	return "" if trial.has("leaves_out") else "a trial says what it leaves out"

## {shown name: figure} for one setting. No random numbers; the player's own workshop is not touched.
static func try_setting(trial: Dictionary, index: int) -> Dictionary:
	var response: Dictionary=trial.responses[index]
	var line: Dictionary=trial.get("line",{})
	var names: Dictionary=Lesson.FACTS if line.is_empty() else LINE_FACTS
	var got: Dictionary=Lesson.play(trial,response,0) if line.is_empty() else Plan.line_load(response.load/100.0,int(line.stations),float(line.minutes))
	var out: Dictionary={}
	for fact in (Lesson.shown(trial) if line.is_empty() else LINE_FACTS.keys()): out[names[fact]]=float(got[fact])
	return out

## "" when the module is usable, else the first problem found, naming where.
static func module_issue(m: Dictionary) -> String:
	var id: String=str(m.get("id",""))
	if id=="" or not m.get("id") is String: return "module: id missing"
	for part in PARTS:
		if m.has(part) and typeof(m[part])!=PARTS[part]: return "%s: %s holds the wrong kind of data" % [id,part]
	var kind: String=str(m.get("kind",""))
	if not kind in KINDS: return "%s: kind must be method_module or framework_example" % id
	if not Text.has_english(m.get("title","")): return "%s: title missing" % id
	if not str(m.get("tier","")) in TIERS: return "%s: tier must be A, B or C" % id
	if kind=="method_module" and (not m.get("method_id") is String or not m.method_id.is_valid_identifier()): return "%s: method_id (for example MA12) missing" % id
	var review: Dictionary=m.get("review",{})
	if not str(review.get("state","")) in ["draft","reviewed"]: return "%s: review.state must be draft or reviewed" % id
	if m.has("place") and not LegalBasis.place_problem(m).is_empty(): return "%s: %s" % [id,LegalBasis.place_problem(m)]
	if not m.has("place") and m.get("sources",[]) is Array and m.get("sources",[]).any(func(source): return source is Dictionary and str(source.get("type",""))=="law"): return "%s: a lesson that rests on law names its place, or generic" % id
	if str(review.state)=="reviewed" and not is_reviewed(m): return "%s: a module is labelled reviewed only with a named reviewer and a date" % id
	if str(review.state)=="draft" and (str(review.get("reviewer","")).strip_edges()!="" or str(review.get("date","")).strip_edges()!=""): return "%s: a draft names no reviewer or date" % id
	if not Figures.problem(m).is_empty(): return "%s: %s" % [id,Figures.problem(m)]
	if m.get("outcomes",[]).is_empty(): return "%s: needs learning outcomes" % id
	var outcome_ids: Array=[]
	for o in m.outcomes:
		if str(o.get("id",""))=="" or str(o.id) in outcome_ids or not Text.has_english(o.get("text","")): return "%s: each outcome needs a unique id and text" % id
		if not str(o.get("bloom","")) in BLOOM: return "%s: outcome %s must be at apply, analyse, evaluate or create level (not recall)" % [id,o.id]
		outcome_ids.append(str(o.id))
	if m.has("floor_task") and not Text.has_both(m.floor_task): return "%s: floor_task (what to try on the player's own floor) needs both languages" % id
	if not Text.has_english(m.get("prior_knowledge","")): return "%s: prior_knowledge missing" % id
	if m.get("sources",[]).is_empty() or m.sources.any(func(s): return str(s.get("cite",""))=="" or not str(s.get("status","")) in ["confirmed","to be confirmed"]): return "%s: sources need cite and status (confirmed or to be confirmed)" % id
	var scope: Dictionary=m.get("scope",{})
	if scope.get("covers",[]).is_empty() or scope.get("not_covered",[]).is_empty(): return "%s: scope must say what is covered and what is not" % id
	var scenarios: Array=m.get("scenarios",[])
	if scenarios.size()<int(TIERS[str(m.tier)]) or scenarios.size()>MAX_SCENARIOS: return "%s: tier %s needs at least %d scenarios" % [id,m.tier,TIERS[str(m.tier)]]
	var seen: Array=[]
	var last_difficulty: int=0
	var every: Array=scenarios.duplicate()
	every.append(m.get("follow_up_case",{}))
	for index in every.size():
		var s: Dictionary=every[index]
		var is_follow: bool=index==scenarios.size()
		var sid: String=str(s.get("id",""))
		if sid=="" or sid in seen or sid.contains(":") or sid.contains("."): return "%s: every scenario needs a unique id without : or ." % id
		seen.append(sid)
		if not Text.has_english(s.get("title","")) or not Text.has_english(s.get("brief","")): return "%s/%s: title and brief needed" % [id,sid]
		if not Text.has_english(s.get("imperfect","")): return "%s/%s: say what is imperfect about the data (the standard asks for imperfect data)" % [id,sid]
		if not is_follow:
			var d: int=int(s.get("difficulty",0))
			if d<1 or d<last_difficulty: return "%s/%s: difficulty must rise from 1" % [id,sid]
			if s.get("follow_up",false): return "%s/%s: the follow-up case goes in follow_up_case" % [id,sid]
			last_difficulty=d
		elif not s.get("follow_up",false): return "%s: follow_up_case must set follow_up true" % id
		for one in s.get("tables",[]):
			if not Text.has_both(one.get("title","")) or one.get("rows",[]).is_empty() or one.rows.any(func(r): return r.size()!=one.columns.size()): return "%s/%s: a table needs a title and as many cells in each row as it has columns" % [id,sid]
		if s.get("walk",[]).any(func(stop): return not Text.has_both(stop.get("place","")) or not Text.has_both(stop.get("seen",""))): return "%s/%s: each stop of a walk needs a place and what is seen there" % [id,sid]
		var trial_issue: String=_trial_issue(s.get("trial",{}))
		if trial_issue!="": return "%s/%s: %s" % [id,sid,trial_issue]
		var task_issue: String=_task_issue(m,s,id+"/"+sid)
		if task_issue!="": return task_issue
	if scenarios.size()>1 and int(scenarios[scenarios.size()-1].difficulty)<=int(scenarios[0].difficulty): return "%s: scenarios must rise in difficulty" % id
	for key in m.get("registers",{}):
		var reg: String=Reg.spec_issue(m.registers[key])
		if reg!="": return "%s: %s" % [id,reg]
	var rub: String=Rubric.rubric_issue(m)
	if rub!="": return "%s: %s" % [id,rub]
	var inst: Dictionary=m.get("instructor",{})
	var minutes: int=0
	for step in inst.get("plan",[]): minutes+=int(step.get("minutes",0))
	if minutes!=int(inst.get("session_minutes",-1)) or minutes<(90 if str(m.tier)=="A" else 30) or minutes>180: return "%s: session plan minutes must add up to session_minutes (90 to 180; a tier B or C session may be shorter, not under 30)" % id
	if inst.get("discussion",[]).size()<(2 if str(m.tier)=="A" else 1) or inst.get("reading",[]).is_empty() or inst.get("course_topics",[]).is_empty(): return "%s: instructor pack needs discussion questions, reading and course topics" % id
	return ""

static func _task_issue(m: Dictionary, s: Dictionary, where: String) -> String:
	var task=s.get("task",{})
	var type: String=str(task.get("type","")) if task is Dictionary else ""
	if not type in TASKS: return "%s: task type must be register, calculation, chart, decision, diagram or talk" % where
	var bad_chart: String=_charts_issue(task,m.get("registers",{}).get(str(task.get("register","")),{}))
	if bad_chart!="": return "%s: %s" % [where,bad_chart]
	match type:
		"register":
			if not m.get("registers",{}).has(str(task.get("register",""))): return "%s: task names a register the module does not define" % where
			for c in task.get("criteria",[]):
				if not str(c.get("kind","")) in CRITERIA or not str(c.get("id","")).is_valid_identifier() or not Text.has_english(c.get("text","")) or not Text.has_english(c.get("why","")): return "%s: each criterion needs an id, a known kind, text and why" % where
				if task.get("consequence",{}).is_empty() and not str(c.kind) in FREE_CRITERIA: return "%s: a %s criterion needs a consequence to check against" % [where,c.kind]
				if str(c.kind) in ["total","group_total","balance","route","load","sequence","lots","refill","issue_lots","network","cash","line"]:
					var checker: Callable={"balance":_balance_issue,"route":_route_issue,"load":_loads_issue,"sequence":_sequence_issue,"lots":_lots_issue,"refill":_refill_issue.bind(task.get("faces",{})),"issue_lots":_issue_lots_issue.bind(task.get("stock",{})),"network":_network_issue.bind(task.get("network",{})),"line":_line_issue.bind(task.get("line",{})),"cash":_cash_issue}.get(str(c.kind),_totals_issue)
					var bad_total: String=checker.call(c,m.registers[task.register])
					if bad_total!="": return "%s: criterion %s %s" % [where,c.id,bad_total]
			var columns: Array=Reg.columns(m.registers[task.register]).map(func(c): return str(c.id))
			if not task.get("same_answer",{}) is Dictionary or task.get("same_answer",{}).keys().any(func(k): return not str(k) in columns or not Text.has_english(task.same_answer[k])): return "%s: same_answer gives a reason for a column of the register" % where
			if not task.get("rivals",[]).all(func(plan): return plan is Dictionary and Text.has_english(plan.get("label","")) and plan.get("cells") is Dictionary): return "%s: each rival plan needs a label and cells" % where
			if task.has("stream"):
				var bad_stream: String=_stream_issue(task.stream,m.registers[task.register])
				if bad_stream!="": return "%s: %s" % [where,bad_stream]
			if task.has("floor"):
				var bad_floor: String=_floor_issue(task.floor,m.registers[task.register])
				if bad_floor!="": return "%s: %s" % [where,bad_floor]
		"calculation","chart":
			if task.get("items",[]).is_empty(): return "%s: a %s task needs items" % [where,type]
			for item in task.items:
				if str(item.get("id",""))=="" or not Text.has_english(item.get("label","")) or not Text.has_english(item.get("why","")): return "%s: each item needs id, label and why" % where
				if expected_value(item)==null: return "%s: item %s has no usable expected value" % [where,item.get("id","")]
		"diagram":
			var bad: String=Diagram.task_issue(task)
			if bad=="" and task.has("times") and not task.nodes.all(func(n): return task.times.has(str(n.id))): bad="needs a time for every box"
			if bad!="": return "%s: %s" % [where,bad]
		"talk":
			var bad_talk: String=Conversation.issue(task)
			if bad_talk!="": return "%s: %s" % [where,bad_talk]
		"decision":
			var options: Array=task.get("options",[])
			if options.size()<2 or options.any(func(o): return str(o.get("id",""))=="" or not Text.has_english(o.get("label","")) or not Text.has_english(o.get("why",""))): return "%s: a decision needs 2 or more options, each with id, label and why" % where
	return ""

## Every text that has English but no Spanish, as "path" strings, for the author's checklist.
static func spanish_gaps(node, path: String="") -> Array:
	var gaps: Array=[]
	if node is Dictionary:
		if node.has("en") and node.size()<=2 and node.en is String and not node.has("es"): return [path]
		for k in node:
			if str(k)=="label" and node[k] is String: gaps.append(path+"/label") # a bare label is English on a Spanish page
			else: gaps.append_array(spanish_gaps(node[k],path+"/"+str(k)))
	elif node is Array:
		for i in node.size(): gaps.append_array(spanish_gaps(node[i],path+"/"+str(i)))
	return gaps

## #1686: the words of the lesson (`words`) that this case uses, each as [word, what it means]. A word of five letters or more is
## found by its first five, so that "isolate" also stands for "isolated"; a shorter one only as itself or with an s.
static func words(m: Dictionary, scenario_id: String, lang: String="en") -> Array:
	var shown: String=" "+RegEx.create_from_string("[\\s.,:;()'\"/?!¿¡%-]+").sub(_all_text([scenario(m,scenario_id),register_spec(m,scenario_id)],lang)," ",true).to_lower()+" "
	return m.get("words",[]).filter(func(w):
		var word: String=Text.pick(w.word,lang).to_lower()
		if word.contains(" "): return shown.contains(word)
		return shown.contains(" "+word.left(5)) if word.length()>4 else shown.contains(" "+word+" ") or shown.contains(" "+word+"s ")
	).map(func(w): return [Text.pick(w.word,lang),Text.pick(w.means,lang)])

static func _all_text(node, lang: String) -> String:
	if node is Dictionary: return Text.pick(node,lang) if node.has("en") else " ".join(node.values().map(func(v): return _all_text(v,lang)))
	return " ".join(node.map(func(v): return _all_text(v,lang))) if node is Array else ""

## The scenarios that would show their data as bare names and numbers, with no units: they hold `data` but no `sheet` or `tables`.
static func without_sheet(m: Dictionary) -> Array:
	return (m.scenarios+[m.follow_up_case]).filter(func(s): return not s.get("data",{}).is_empty() and s.get("sheet",s.get("tables",[])).is_empty()).map(func(s): return str(s.id))

# ---- instructor export ---------------------------------------------------------------------------------------------------------

static func _num(v) -> String:
	return "—" if v==null else (str(int(v)) if is_equal_approx(float(v),roundf(float(v))) else String.num(float(v),3))

## A figure of the player's own plan: two decimals at most, with a comma in Spanish, where 18.571 reads as thousands.
static func _figure(v: float, lang: String) -> String:
	var text: String=_num(snappedf(v,0.01))
	return text.replace(".",",") if lang=="es" else text

static func _row_name(spec: Dictionary, id: String, lang: String) -> String:
	return Text.pick(Reg.rows(spec).filter(func(r): return str(r.id)==id)[0].label,lang)

static func _cell_name(spec: Dictionary, key: String, lang: String) -> String:
	return "%s, %s" % [_row_name(spec,key.get_slice(".",0),lang),Text.pick(Reg.column(spec,key.get_slice(".",1)).label,lang)]

## An accepted answer in words: the choice as the player reads it, a number, or a span of numbers.
static func _accepted(column: Dictionary, answer, lang: String) -> String:
	for choice in column.get("choices",[]):
		if str(choice.id)==str(answer): return Text.pick(choice.label,lang)
	if answer is Dictionary: return Text.pick({"en":"%s to %s","es":"de %s a %s"},lang) % [_num(answer.min) if answer.has("min") else "…",_num(answer.max) if answer.has("max") else "…"]
	return _num(answer) if answer is float or answer is int else str(answer)

## The instructor pack as markdown: label, outcomes, prior knowledge, sources, scope, session plan, scenarios with answer keys,
## rubric, misconceptions and discussion questions.
static func export_markdown(m: Dictionary, lang: String="en") -> String:
	var t=func(v): return Text.pick(v,lang)
	var out: Array=[]
	out.append("# %s" % t.call(m.title))
	out.append("**%s**" % review_label(m,lang))
	if law_label(m,lang)!="": out.append(law_label(m,lang))
	if str(m.kind)=="framework_example": out.append("_%s_" % t.call({"en":"Framework example: it shows how the case builder works. It teaches no method.","es":"Ejemplo del marco: muestra cómo funciona el constructor de casos. No enseña ningún método."}))
	else: out.append("%s %s · %s %s" % [t.call({"en":"Method","es":"Método"}),m.method_id,t.call({"en":"size","es":"tamaño"}),m.tier])
	out.append("\n## %s\n%s" % [t.call({"en":"Prior knowledge","es":"Conocimientos previos"}),t.call(m.prior_knowledge)])
	out.append("\n## %s" % t.call({"en":"Learning outcomes","es":"Resultados de aprendizaje"}))
	for o in m.outcomes: out.append("- **%s** (%s): %s" % [o.id,o.bloom,t.call(o.text)])
	out.append("\n## %s" % t.call({"en":"Sources","es":"Fuentes"}))
	for s in m.sources: out.append("- %s (%s)%s" % [s.cite,s.status,(" "+str(s.url)) if s.has("url") else ""])
	if m.has("disagreements"):
		out.append("\n## %s" % t.call({"en":"Where sources disagree","es":"Dónde discrepan las fuentes"}))
		for line in m.disagreements: out.append("- %s" % t.call(line))
	out.append("\n## %s" % t.call({"en":"Scope","es":"Alcance"}))
	for key in ["covers","not_covered","simplifications"]:
		for line in m.scope.get(key,[]): out.append("- %s: %s" % [key.replace("_"," "),t.call(line)])
	if m.has("words"): out.append("\n## %s" % t.call({"en":"Words","es":"Palabras"}))
	for w in m.get("words",[]): out.append("- %s: %s" % [t.call(w.word),t.call(w.means)])
	var inst: Dictionary=m.instructor
	out.append("\n## %s (%d min)" % [t.call({"en":"Session plan","es":"Plan de sesión"}),int(inst.session_minutes)])
	for step in inst.plan: out.append("- %d min: %s" % [int(step.minutes),t.call(step.activity)])
	out.append("\n## %s" % t.call({"en":"Scenarios and answer key","es":"Escenarios y clave de respuestas"}))
	for s in m.scenarios+[m.follow_up_case]:
		out.append("\n### %s %s%s" % [s.id,t.call(s.title),(" — "+t.call({"en":"unfamiliar follow-up case","es":"caso nuevo de seguimiento"})) if s.get("follow_up",false) else " (%s %d)" % [t.call({"en":"difficulty","es":"dificultad"}),int(s.difficulty)]])
		out.append(t.call(s.brief))
		for one in s.get("tables",[]):
			out.append("%s:" % t.call(one.title))
			for r in one.rows: out.append("- "+"; ".join(range(r.size()).map(func(n): return "%s: %s" % [t.call(one.columns[n]),t.call(r[n])]).filter(func(cell): return not cell.ends_with(": "))))
		for line in s.get("sheet",[]): out.append("- %s" % t.call(line))
		out.append("_%s: %s_" % [t.call({"en":"Imperfect data","es":"Datos imperfectos"}),t.call(s.imperfect)])
		out.append("%s: %s" % [t.call({"en":"Task","es":"Tarea"}),s.task.type])
		match str(s.task.type):
			"calculation","chart":
				for item in s.task.items: out.append("- %s = %s (±%s). %s" % [t.call(item.label),_num(expected_value(item)),_num(item.get("tolerance",0)),t.call(item.why)])
			"diagram":
				for accepted in s.task.accept: out.append("- %s: %s" % [t.call({"en":"accepted diagram","es":"diagrama aceptado"}),_links(s.task,accepted,lang)])
				out.append(t.call(s.task.why))
			"talk":
				for turn in s.task.turns:
					out.append("- %s" % t.call(turn.ask))
					for o in turn.options:
						out.append("  - %s%s" % ["**%s** " % t.call({"en":"[model talk]","es":"[charla modelo]"}) if o.id in s.task.best else "",t.call(o.say)])
						for r in o.replies: out.append("    - %s: %s _%s_" % [t.call(s.task.who),t.call(r.text),t.call(r.get("why",o.get("why","")))])
				for goal in s.task.goals: out.append("- %s: %s %s" % [t.call({"en":"Goal","es":"Objetivo"}),t.call(goal.text),t.call(goal.why)])
			"decision":
				for o in s.task.options: out.append("- %s [level %d]: %s" % [t.call(o.label),int(o.level),t.call(o.why)])
			"register":
				var spec: Dictionary=register_spec(m,str(s.id))
				for k in spec.get("answer",{}).get("cells",{}):
					var rule: Dictionary=spec.answer.cells[k]
					out.append("- %s: %s. %s" % [_cell_name(spec,k,lang),", ".join(rule.accept.map(func(a): return _accepted(Reg.column(spec,str(k).get_slice(".",1)),a,lang))),t.call(rule.get("why",""))])
				if s.task.has("criteria"):
					out.append(t.call({"en":"How the plan is scored:","es":"Cómo se puntúa el plan:"}))
					for c in s.task.criteria: out.append("- %s %s" % [t.call(c.text),t.call(c.why)])
				for k in s.task.get("same_answer",{}): out.append("- %s: %s" % [t.call(Reg.columns(spec).filter(func(c): return str(c.id)==k)[0].label),t.call(s.task.same_answer[k])])
				for order in spec.get("answer",{}).get("rank",{}).get("accept",[]): out.append("- %s: %s" % [t.call({"en":"accepted ranking","es":"orden aceptado"})," > ".join(order.map(func(id): return _row_name(spec,str(id),lang)))])
	out.append("\n## %s" % t.call({"en":"Rubric","es":"Rúbrica"}))
	for o in m.rubric.outcomes:
		out.append("- **%s** (%s %s)" % [o.id,t.call({"en":"weight","es":"peso"}),_num(o.get("weight",1))])
		for l in o.levels: out.append("  - %d %s: %s" % [int(l.level),t.call(l.name),t.call(l.descriptor)])
	out.append("%s: %s%% / %s" % [t.call({"en":"Pass","es":"Aprobado"}),_num(m.rubric.pass.min_pct),t.call({"en":"every outcome at level 1 or more, every case done (half of it right, the rows told apart, the goals of the plan met) and the unfamiliar case shown","es":"cada resultado en nivel 1 o más, todos los casos hechos (la mitad bien, las filas distinguidas, los objetivos del plan cumplidos) y el caso nuevo superado"})])
	out.append("\n## %s" % t.call({"en":"Misconceptions","es":"Ideas erróneas"}))
	for x in m.misconceptions: out.append("- **%s** (%s): %s" % [t.call(x.title),", ".join(x.exposed_by),t.call(x.explain)])
	out.append("\n## %s" % t.call({"en":"Discussion questions","es":"Preguntas para el debate"}))
	for q in inst.discussion: out.append("- %s" % t.call(q))
	out.append("\n## %s" % t.call({"en":"Reading and course topics","es":"Lecturas y temas del curso"}))
	for r in inst.reading: out.append("- %s (%s)" % [r.cite,r.status])
	for c in inst.course_topics: out.append("- %s" % t.call(c))
	return "\n".join(out)+"\n"
