extends RefCounted
## REG: the data model behind the register table a method module asks the player to build (criticality, FMECA, risk
## matrix, job safety analysis, hierarchy of controls). The module's data says what the rows, columns, scales and
## accepted answers are; this file only holds the player's entries and checks them. No random numbers. A register spec
## is plain data (see docs/METHOD_MODULES.md); `spec_issue` says what is wrong with one.
##
## State: {"cells": {"row.col": value}, "order": [row ids]}. `cells` holds only what the player entered. `order` is the
## player's ranking (starts as the row order in the spec). Computed columns are never stored.
## Column kinds: text (never scored), number, choice (ids from `choices`), score (a whole number on a named scale) and
## computed (product, sum, weighted_sum or max of other columns, shown as soon as all its inputs are entered).
const Text=preload("res://game/sim/module_text.gd")
const KINDS=["text","number","choice","score","computed"]
const OPS=["product","sum","weighted_sum","max"]
const MAX_ROWS=40
const MAX_COLUMNS=12
const MAX_TEXT=160

static func new_state(spec: Dictionary) -> Dictionary:
	return {"cells":{},"order":rows(spec).map(func(r): return str(r.id))}

static func rows(spec: Dictionary) -> Array:
	return spec.get("rows",[])

static func columns(spec: Dictionary) -> Array:
	return spec.get("columns",[])

static func column(spec: Dictionary, id: String) -> Dictionary:
	for c in columns(spec):
		if str(c.id)==id: return c
	return {}

static func key(row: String, col: String) -> String:
	return row+"."+col

## Whether a column is one the player types, picks or scores.
static func editable(col: Dictionary) -> bool:
	return str(col.get("kind","")) in ["text","number","choice","score"]

## Allowed whole numbers of a score column: {min, max, labels}.
static func scale_of(spec: Dictionary, col: Dictionary) -> Dictionary:
	return spec.get("scales",{}).get(str(col.get("scale","")),{})

# ---- editing ------------------------------------------------------------------------------------------------------

## Returns "" or why the entry was refused (an English sentence; the UI translates it). `value` null clears the cell.
static func set_cell(spec: Dictionary, state: Dictionary, row: String, col_id: String, value) -> String:
	if not rows(spec).any(func(r): return str(r.id)==row): return "Choose a row from the register."
	var col: Dictionary=column(spec,col_id)
	if col.is_empty() or not editable(col): return "That column is worked out for you."
	var cells: Dictionary=state.cells
	if value==null or (value is String and value.strip_edges()==""):
		cells.erase(key(row,col_id))
		return ""
	match str(col.kind):
		"text":
			if not value is String or value.length()>MAX_TEXT: return "That text is too long."
		"number":
			if not (value is int or value is float) or is_nan(float(value)) or is_inf(float(value)): return "Enter a number."
			if value<float(col.get("min",-1.0e9)) or value>float(col.get("max",1.0e9)): return "Enter a number within the allowed range."
		"choice":
			if not col.get("choices",[]).any(func(c): return str(c.id)==str(value)): return "Choose one of the listed options."
			value=str(value)
		"score":
			var scale: Dictionary=scale_of(spec,col)
			if not value is int or value<int(scale.get("min",1)) or value>int(scale.get("max",5)): return "Choose one of the listed scores."
	cells[key(row,col_id)]=value
	return ""

## T-060: an answer that fits one row only (`once` of its column) leaves every other row. Returns the rows that lost it.
static func only_here(spec: Dictionary, state: Dictionary, row: String, col_id: String) -> Array:
	var once: String=str(column(spec,col_id).get("once",""))
	if once=="" or str(state.cells.get(key(row,col_id),""))!=once: return []
	var others: Array=rows(spec).map(func(r): return str(r.id)).filter(func(id): return id!=row and str(state.cells.get(key(id,col_id),""))==once)
	for id in others: state.cells.erase(key(id,col_id))
	return others

## Moves a row up or down in the player's ranking. Returns false at the ends.
static func move_row(state: Dictionary, row: String, step: int) -> bool:
	var order: Array=state.order
	var at: int=order.find(row)
	var to: int=at+step
	if at<0 or to<0 or to>=order.size(): return false
	order.remove_at(at)
	order.insert(to,row)
	return true

## Value of a computed column for one row, or null until every input is entered.
static func computed(spec: Dictionary, state: Dictionary, row: String, col_id: String):
	var col: Dictionary=column(spec,col_id)
	if str(col.get("kind",""))!="computed": return null
	var values: Array=[]
	for input in col.get("of",[]):
		var v=state.cells.get(key(row,str(input)),null)
		if v==null: v=computed(spec,state,row,str(input)) if str(column(spec,str(input)).get("kind",""))=="computed" else null
		if v==null: return null
		values.append(float(v))
	if values.is_empty(): return null
	match str(col.op):
		"product": return values.reduce(func(a,b): return a*b)
		"sum": return values.reduce(func(a,b): return a+b)
		"max": return values.max()
		"weighted_sum":
			var w: Array=col.get("weights",[])
			var total: float=0.0
			for i in values.size(): total+=values[i]*float(w[i])
			return total
	return null

## Rows ordered by the spec's rank column (highest first for "desc"); equal scores keep the spec's row order; rows
## without a score go last. This is what the "sort" button does; the player may then adjust ties by hand.
static func sorted_order(spec: Dictionary, state: Dictionary) -> Array:
	var rank: Dictionary=spec.get("rank",{})
	var by: String=str(rank.get("by",""))
	var desc: bool=str(rank.get("order","desc"))=="desc"
	var items: Array=[]
	for i in rows(spec).size():
		var id: String=str(rows(spec)[i].id)
		items.append({"id":id,"i":i,"v":value_of(spec,state,id,by)})
	items.sort_custom(func(a,b):
		if a.v==null or b.v==null:
			if a.v==null and b.v==null: return a.i<b.i
			return b.v==null
		if a.v!=b.v: return a.v>b.v if desc else a.v<b.v
		return a.i<b.i)
	return items.map(func(x): return x.id)

## The player's value for a cell, computed or entered (null when absent).
static func value_of(spec: Dictionary, state: Dictionary, row: String, col_id: String):
	var col: Dictionary=column(spec,col_id)
	if str(col.get("kind",""))=="computed": return computed(spec,state,row,col_id)
	return state.cells.get(key(row,col_id),null)

# ---- checking -------------------------------------------------------------------------------------------------------

static func accepts(item, value) -> bool:
	if item is Dictionary: return value!=null and (value is int or value is float) and float(value)>=float(item.get("min",-INF)) and float(value)<=float(item.get("max",INF))
	if (item is int or item is float) and (value is int or value is float): return is_equal_approx(float(item),float(value))
	return str(item)==str(value)

## Checks the register against the data's answers. `lang` is "en" or "es" for the explanations.
## Returns {cells: [{row, col, given, ok (true/false), explain}], correct, total, missing, pct (0..100), complete,
## rank: {checked, consistent, matches, explain}, metrics: {...flat evidence for the rubric engine}}.
## A checked cell with nothing entered is wrong and marked missing. The ranking has two separate tests: consistent
## (the order follows the player's OWN scores, so the method was applied) and matches (the order is one the module
## accepts). A wrong score that was ranked correctly from itself is still consistent.
static func check(spec: Dictionary, state: Dictionary, lang: String="en") -> Dictionary:
	var answers: Dictionary=spec.get("answer",{}).get("cells",{})
	var out: Array=[]
	var correct: int=0
	var missing: int=0
	var metrics: Dictionary={}
	for r in rows(spec):
		for c in columns(spec):
			var k: String=key(str(r.id),str(c.id))
			if str(c.kind) in ["choice","score"] and state.cells.get(k,null)!=null: metrics["pick."+k]=state.cells[k]
			if not answers.has(k): continue
			var rule: Dictionary=answers[k]
			var given=state.cells.get(k,null)
			var ok: bool=false
			var explain: String=""
			if given==null:
				missing+=1
				explain=Text.pick(rule.get("missing",{"en":"Not filled in.","es":"Sin rellenar."}),lang)
			else:
				for item in rule.get("accept",[]):
					if accepts(item,given): ok=true
				if not ok:
					var slip=rule.get("errors",{}).get(str(int(given)) if given is float and is_equal_approx(given,roundf(given)) else str(given),rule.get("why",""))
					explain=Text.pick(slip,lang)
					if slip is Dictionary and slip.has("misconception"): metrics["misconception."+str(slip.misconception)]=true
			if ok:
				correct+=1
				explain=Text.pick(rule.get("why",""),lang) # somebody may be right by luck (T-054)
			metrics["ok."+k]=ok
			out.append({"row":str(r.id),"col":str(c.id),"given":given,"ok":ok,"explain":explain})
	var total: int=out.size()
	var rank: Dictionary=check_rank(spec,state,lang)
	var complete: bool=missing==0 and _all_filled(spec,state)
	metrics["cells_pct"]=100.0*correct/total if total>0 else 100.0
	metrics["complete"]=complete
	metrics["rank_consistent"]=rank.consistent
	metrics["rank_ok"]=rank.matches
	return {"cells":out,"correct":correct,"total":total,"missing":missing,"pct":metrics.cells_pct,"complete":complete,"rank":rank,"metrics":metrics}

## Every editable non-text column has a value in every row (text is optional).
static func _all_filled(spec: Dictionary, state: Dictionary) -> bool:
	for r in rows(spec):
		for c in columns(spec):
			if editable(c) and str(c.kind)!="text" and not state.cells.has(key(str(r.id),str(c.id))): return false
	return true

static func check_rank(spec: Dictionary, state: Dictionary, lang: String="en") -> Dictionary:
	var rank: Dictionary=spec.get("rank",{})
	if rank.is_empty(): return {"checked":false,"consistent":true,"matches":true,"explain":""}
	var by: String=str(rank.get("by",""))
	var desc: bool=str(rank.get("order","desc"))=="desc"
	var consistent: bool=true
	var last=null
	for id in state.order:
		var v=value_of(spec,state,str(id),by)
		if v==null: return {"checked":true,"consistent":false,"matches":false,"explain":Text.pick(rank.get("why_unscored",{"en":"Score every row before ranking them.","es":"Puntúa todas las filas antes de ordenarlas."}),lang)}
		if last!=null and ((v>last) if desc else (v<last)): consistent=false
		last=v
	var spec_rank: Dictionary=spec.get("answer",{}).get("rank",{})
	var matches: bool=consistent
	if not spec_rank.is_empty():
		matches=false
		var top: int=int(spec_rank.get("top",state.order.size()))
		var as_set: bool=str(spec_rank.get("match","order"))=="set"
		var mine: Array=state.order.slice(0,top)
		for accepted in spec_rank.get("accept",[]):
			var theirs: Array=accepted.slice(0,top)
			if as_set:
				var a: Array=mine.duplicate()
				var b: Array=theirs.duplicate()
				a.sort()
				b.sort()
				if a==b: matches=true
			elif mine==theirs: matches=true
	var explain: String=""
	if not consistent: explain=Text.pick(rank.get("why_inconsistent",{"en":"The order does not follow your own scores.","es":"El orden no sigue tus propias puntuaciones."}),lang)
	elif not matches: explain=Text.pick(spec_rank.get("why",""),lang)
	return {"checked":true,"consistent":consistent,"matches":matches,"explain":explain}

# ---- data checking for authors -----------------------------------------------------------------------------------------

## "" when the spec is usable, else the first problem found, naming where.
static func spec_issue(spec) -> String:
	if not spec is Dictionary: return "register: not a dictionary"
	var ids: Array=[]
	if str(spec.get("id",""))=="": return "register: id missing"
	if not Text.has_english(spec.get("title","")): return "register %s: title missing" % spec.id
	if rows(spec).is_empty() or rows(spec).size()>MAX_ROWS: return "register %s: use 1 to %d rows" % [spec.id,MAX_ROWS]
	if columns(spec).is_empty() or columns(spec).size()>MAX_COLUMNS: return "register %s: use 1 to %d columns" % [spec.id,MAX_COLUMNS]
	for r in rows(spec):
		if not r is Dictionary or str(r.get("id",""))=="" or str(r.id) in ids or not Text.has_english(r.get("label","")): return "register %s: a row has no unique id and label" % spec.id
		ids.append(str(r.id))
	var col_ids: Array=[]
	for c in columns(spec):
		var cid: String=str(c.get("id","")) if c is Dictionary else ""
		if cid=="" or cid in col_ids: return "register %s: a column has no unique id" % spec.id
		if not str(c.get("kind","")) in KINDS or not Text.has_english(c.get("label","")): return "register %s: column %s needs a kind and label" % [spec.id,cid]
		match str(c.kind):
			"score":
				var s: Dictionary=scale_of(spec,c)
				if s.is_empty() or int(s.get("min",1))>=int(s.get("max",5)): return "register %s: column %s names a missing or empty scale" % [spec.id,cid]
			"choice":
				if c.get("choices",[]).is_empty() or c.choices.any(func(x): return str(x.get("id",""))=="" or not Text.has_english(x.get("label",""))): return "register %s: column %s needs choices with id and label" % [spec.id,cid]
				if c.has("once") and not c.choices.any(func(x): return str(x.id)==str(c.once)): return "register %s: column %s allows an answer once that it does not have" % [spec.id,cid]
			"computed":
				if not str(c.get("op","")) in OPS or c.get("of",[]).is_empty(): return "register %s: column %s needs op and of" % [spec.id,cid]
				if str(c.op)=="weighted_sum" and c.get("weights",[]).size()!=c.of.size(): return "register %s: column %s needs one weight for each input" % [spec.id,cid]
				for input in c.of:
					if not str(input) in col_ids: return "register %s: column %s uses %s, which must come earlier" % [spec.id,cid,input]
		col_ids.append(cid)
	var rank: Dictionary=spec.get("rank",{})
	if not rank.is_empty() and not str(rank.get("by","")) in col_ids: return "register %s: rank.by is not a column" % spec.id
	for k in spec.get("answer",{}).get("cells",{}):
		var parts: PackedStringArray=str(k).split(".")
		if parts.size()!=2 or not parts[0] in ids or not editable(column(spec,parts[1])): return "register %s: answer %s is not an editable cell" % [spec.id,k]
		var rule=spec.answer.cells[k]
		if not rule is Dictionary or rule.get("accept",[]).is_empty(): return "register %s: answer %s needs accept values" % [spec.id,k]
		if not Text.has_english(rule.get("why","")) and rule.get("errors",{}).is_empty(): return "register %s: answer %s needs an explanation (why)" % [spec.id,k]
	var ar: Dictionary=spec.get("answer",{}).get("rank",{})
	if not ar.is_empty():
		if rank.is_empty() or ar.get("accept",[]).is_empty(): return "register %s: answer.rank needs a rank and accepted orders" % spec.id
		for order in ar.accept:
			var sorted_ids: Array=order.duplicate()
			sorted_ids.sort()
			var all_ids: Array=ids.duplicate()
			all_ids.sort()
			if sorted_ids!=all_ids: return "register %s: an accepted order must list every row once" % spec.id
	return ""

## Names every text that lacks a Spanish version, for the module author's checklist (not an error: English falls back).
static func spanish_gaps(spec: Dictionary) -> Array:
	var gaps: Array=[]
	var texts: Array=[["title",spec.get("title","")]]
	for r in rows(spec): texts.append(["row "+str(r.id),r.get("label","")])
	for c in columns(spec):
		texts.append(["column "+str(c.id),c.get("label","")])
		for ch in c.get("choices",[]): texts.append(["choice "+str(ch.id),ch.get("label","")])
	for k in spec.get("answer",{}).get("cells",{}):
		var rule: Dictionary=spec.answer.cells[k]
		texts.append(["why "+k,rule.get("why","")])
		for e in rule.get("errors",{}): texts.append(["error %s=%s" % [k,e],rule.errors[e]])
	for t in texts:
		if Text.has_english(t[1]) and not Text.has_both(t[1]): gaps.append(t[0])
	return gaps
