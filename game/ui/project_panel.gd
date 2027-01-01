extends RefCounted
## ACC-301..305, ACC-910: the improvement-projects screen (reached from the shift report). Lists every project,
## and for one project shows what is recorded, takes the next step's data and links evidence. All rules stay in
## the method modules: this screen only turns typed text into the data ProjectRecord.step expects.

const R=preload("res://game/sim/project_record.gd")
const L=preload("res://game/ui/localization.gd")
const NAMES={"pdca":"PDCA","dmaic":"DMAIC","a3":"A3","8d":"8D","standard":"Standard work change"}

static func lines(model) -> Array[String]:
	var out: Array[String]=["Improvement projects: each keeps its starting point, steps, evidence and two scores. Process (your decisions) is scored apart from outcome (what happened)."]
	for p in model.s.get(R.KEY,[]): out.append(card(p))
	if out.size()==1: out.append("No projects yet. Start one below; the clock keeps running.")
	return out

static func card(p: Dictionary) -> String:
	var m=R.method(p.method)
	var text: String=R.summary(p)
	if not p.closed: text+=L.f("\nNext step: %s",[L.t(str(m.STEPS[p.steps.size()]))])
	else: text+=L.f("\nCriteria: %s",[" / ".join(m.CRITERIA.map(func(c): return L.t(str(c))))])
	if p.method=="standard" and p.closed: text+="\n"+L.dynamic(m.review_text(p))
	for e in p.evidence: text+=L.f("\nEvidence (%s): %s",[L.t(str(e.kind)),e.ref])
	return text

## The card plus every recorded step, so the starting point and the measured result stay readable.
static func detail(p: Dictionary) -> String:
	var text: String=card(p)
	for index in p.steps.size():
		var entry: Dictionary=p.steps[index]
		var asked: Dictionary={} # the step's own fields, as the form showed them
		for field in fields(p.merged({"steps":p.steps.slice(0,index)},true),int(entry.minute)): asked[field[0]]=field
		var parts: Array[String]=[]
		for key in entry.data:
			var field: Array=asked.get(key,["","",""])
			var value: String=R.method("standard").measured_text(R.txt(R.step_data(p,"baseline"),"kind"),entry.data[key]) if p.method=="standard" and key=="measured" else (L.t(choice_text(entry.data[key])) if field[2]=="choice" else shown(entry.data[key]))
			# without the label's hint on how to type the value
			parts.append("%s: %s" % [L.dynamic(field[1] if field[1]!="" else str(key).replace("_"," ")).get_slice(":",0).get_slice(" (",0),value])
		text+=L.f("\n\n%s (minute %d)\n%s",[L.t(str(entry.step)),int(entry.minute),"\n".join(parts)])
	return text

static func choice_text(value) -> String:
	return ("yes" if value else "no") if value is bool else str(value).replace("_"," ")

static func shown(value) -> String:
	if value is float and value==floorf(value): return str(int(value))
	if value is Array: return ", ".join(value.map(func(v): return "[%s]" % " ".join(v.map(shown)) if v is Array else shown(v)))
	return str(value)

static func start(model, method_name: String) -> String:
	return R.open(model,method_name,"%s project at minute %d" % [NAMES[method_name],int(model.s.minute)],"Process owner")

## The next step's inputs as [key, label, kind, choices]. Kind "fixed" is filled from the record, not typed.
static func fields(p: Dictionary, minute: int) -> Array:
	var name: String=R.method(p.method).STEPS[p.steps.size()]
	match [p.method,name]:
		["standard","baseline"]: return [["kind","Kind of change","choice",R.method("standard").KINDS.keys()],["department","Department","choice",R.method("standard").DEPARTMENTS],["standard","The new standard work","text"],["change_owner","Change owner","text"],["effort","Effort in crew minutes","int"]]
		["standard","approve"]: return [["approver","Approved by","text"]]
		["standard","trial"]: return [["note","What the trial changes (make the change on the floor)","text"]]
		["standard","adopt"]: return [["note","How the standard is kept up","text"]]
		["standard","review"]: return [["decision","Decision after a later shift","choice",["keep","revise","revert"]]]
		["pdca","plan"]: return [["change","Change to try","text"],["base_d","Baseline defects","int"],["base_n","Baseline units","int"],["scope_n","Units in the trial","int"],["predicted_rate","Predicted defect rate (0 to 1)","number"]]
		["pdca","do"]: return [["cost","Cost of the change","number"]]
		["pdca","check"]: return [["d","Defects in the trial","int"],["n","Units measured","int"],["claim","Was the locked prediction met?","choice",["met","not_met"]]]
		["pdca","act"]: return [["decision","Decision","choice",["adopt","revise","abandon"]]]
		["dmaic","define"]: return [["definition","What counts as a defect","text"],["unit","Unit counted","text"],["target_rate","Target defect rate (0 to 1)","number"]]
		["dmaic","measure"]: return [["gauge_agree","Gauge checks that agreed","int"],["gauge_trials","Gauge checks run","int"],["gauge_ok","Is the measurement good enough?","choice",[true,false]],["base","Baseline by group: name defects units; next group","strata"]]
		["dmaic","analyse"]: return [["cause","Suspected cause","text"],["stratum","Group it concentrates in","choice",R.step_data(p,"measure").get("base",[]).map(func(r): return r[0])]]
		["dmaic","improve"]: return [["after","Same groups after the change: name defects units; next group","strata"],["cost","Cost of the change","number"],["claim","Is the improvement demonstrated?","choice",["improved","no_change"]]]
		["dmaic","control"]: return [["d","Defects in the later window","int"],["n","Units in the later window","int"],["owner","Control owner","text"],["reaction_limit","Reaction limit (0 to 1)","number"],["decision","Decision","choice",["adopt","revise"]]]
		["a3","current"]: return [["metric","Metric","text"],["value","Value today","number"],["evidence","Evidence seen: id what you saw; next item","evidence"]]
		["a3","target"]:
			var metric: String=R.txt(R.step_data(p,"current"),"metric")
			return [["metric","","fixed",metric],["value","Target for %s" % metric,"number"]]
		["a3","cause"]: return [["hypothesis","Cause hypothesis","text"],["supports","Supporting evidence ids, comma separated (%s)" % ", ".join(R.method("a3").evidence_ids(p)),"list"]]
		["a3","countermeasure"]: return [["addresses","","fixed","h0"],["action","Action against: %s" % R.txt(R.step_data(p,"cause"),"hypothesis"),"text"],["command","Game command that makes it","text"],["owner","Owner","text"],["due","Due minute (now %d)" % minute,"int"]]
		["a3","followup"]:
			var metric: String=R.txt(R.step_data(p,"current"),"metric")
			return [["metric","","fixed",metric],["value","Measured %s now" % metric,"number"],["decision","Decision","choice",["standardise","revise"]],["revised","Revised hypothesis (only if revising)","optional"]]
		["8d","d1_team"]: return [["team","Team members, comma separated","list"],["leader","Leader","text"]]
		["8d","d2_problem"]: return [["ncr","Nonconformance report","text"],["problem","Problem","text"],["affected","Affected units","int"]]
		["8d","d3_containment"]: return [["hold","Hold placed","text"],["contained","Units contained","int"]]
		["8d","d4_cause"]: return [["occurrence","Why it happened","text"],["escape","Why it escaped","text"]]
		["8d","d5_correction"]: return [["action","Permanent action","text"],["command","Game command that makes it","text"]]
		["8d","d6_verify"]: return [["review_from","Review from minute (correction at %d, now %d)" % [R.step_minute(p,"d5_correction"),minute],"int"],["window_start","Window start minute","int"],["n","Tests in the window","int"],["fails","Failures","int"],["truncated","Was test history truncated?","choice",[true,false]]]
		["8d","d7_prevent"]: return [["prevent","How recurrence is prevented","text"],["spread","Where else it could spread, comma separated","list"]]
		["8d","d8_close"]: return [["decision","Decision","choice",["close","keep_open"]]]
	return []

## Typed text to a value. null means unreadable: a blank or mistyped number must never be recorded as 0.
static func parse(kind: String, text: String):
	text=text.strip_edges()
	if kind=="optional": return text
	if text.is_empty(): return null
	if kind=="int": return L.typed_whole(text)
	if kind=="number": return L.typed_number(text)
	if kind=="list": return Array(text.split(",",false)).map(func(s): return s.strip_edges())
	if kind=="evidence" or kind=="strata":
		var rows: Array=[]
		for item in text.split(";",false):
			var words: PackedStringArray=item.strip_edges().split(" ",false)
			if words.size()<(3 if kind=="strata" else 2): return null
			if kind=="evidence": rows.append([words[0]," ".join(words.slice(1))])
			else:
				var counts: Array=[L.typed_whole(words[-2]),L.typed_whole(words[-1])]
				if null in counts: return null
				rows.append([" ".join(words.slice(0,-2)),counts[0],counts[1]])
		return rows
	return text

## What is deleted is gone, so the button asks once more; moving on puts the question away. True on the second press.
static func confirmed(remove: Button) -> bool:
	if not remove.has_meta("asked"):
		var before: Array=[remove.text,remove.accessibility_name]
		remove.set_meta("asked",true)
		remove.text=L.t("Press again to delete for good")
		remove.accessibility_name=remove.text
		remove.focus_exited.connect(func():
			remove.remove_meta("asked")
			remove.text=before[0]
			remove.accessibility_name=before[1],CONNECT_ONE_SHOT)
		return false
	return true

static func add_label(links: Node, text: String) -> void:
	var label:=Label.new()
	label.text=L.dynamic(text) # some labels name what the player typed
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	links.add_child(label)

static func add_input(links: Node, key: String, label: String) -> LineEdit:
	add_label(links,label)
	var edit:=LineEdit.new()
	edit.name=key
	edit.max_length=160
	edit.accessibility_name=label
	links.add_child(edit)
	return edit

## What was typed into `edit` is kept when its page is left, by whatever way.
static func keep_typed(edit: LineEdit, keep: Callable) -> void:
	var saved: Array=[edit.text]
	var leave:=func():
		if edit.text==saved[0]: return
		saved[0]=edit.text
		keep.call(edit.text)
	edit.hidden.connect(leave)
	edit.tree_exiting.connect(leave)

static func add_choice(links: Node, key: String, label: String, choices: Array) -> OptionButton:
	add_label(links,label)
	var pick:=OptionButton.new()
	pick.name=key
	pick.accessibility_name=label
	pick.add_item("Choose…")
	for value in choices:
		pick.add_item(choice_text(value))
		pick.set_item_metadata(pick.item_count-1,value)
	links.add_child(pick)
	return pick

## The screen: `dialogs` is report_dialogs.gd's instance (it owns the report's text, links and open call, which pauses), `current` gives the
## model of the moment, because a load replaces it (#80).
static func show(dialogs, current: Callable) -> void:
	dialogs.clear_report_links()
	for key in NAMES:
		dialogs.report_link(L.f("Start %s project",[L.t(NAMES[key])]),func():
			start(current.call(),key)
			show(dialogs,current))
	var list: Array=current.call().s.get(R.KEY,[])
	for id in list.size():
		dialogs.report_navigation_link(L.f("Open %d · %s",[id+1,L.dynamic(str(list[id].title))]),func(): show(dialogs,current),func(): show_project(dialogs,current,id))
	dialogs.say_report("\n\n".join(lines(current.call())))
	dialogs.open_detail_report()

## One project. A refused entry keeps the typed text and puts the reason above the record.
static func show_project(dialogs, current: Callable, id: int) -> void:
	dialogs.clear_report_links()
	var p: Dictionary=current.call().s[R.KEY][id]
	if not p.closed:
		var step_name: String=R.method(p.method).STEPS[p.steps.size()]
		var specs: Array=fields(p,int(current.call().s.minute))
		var inputs: Dictionary={}
		for f in specs:
			if f[2]=="choice": inputs[f[0]]=add_choice(dialogs.links(),f[0],f[1],f[3])
			elif f[2]!="fixed": inputs[f[0]]=add_input(dialogs.links(),f[0],f[1])
		var events: Array=p.evidence.filter(func(e): return e.kind=="event").map(func(e): return str(e.ref).replace(";",","))
		if inputs.has("evidence"): inputs.evidence.text="; ".join(events)
		dialogs.report_link(L.f("Record %s",[L.t(step_name)]),func():
			var data: Dictionary={}
			var error:=""
			for f in specs:
				var value=f[3] if f[2]=="fixed" else (inputs[f[0]].get_selected_metadata() if f[2]=="choice" else parse(f[2],inputs[f[0]].text))
				if value==null:
					error="Fill in: %s" % f[1]
					if f[2]=="number" and inputs[f[0]].text.strip_edges()!="": error+="\n"+L.number_help(inputs[f[0]].text)
					break
				data[f[0]]=value
			if error.is_empty(): error=R.step(current.call(),id,step_name,data)
			if error.is_empty(): show_project(dialogs,current,id)
			else: dialogs.say_report(error+"\n\n"+detail(p)))
	var kind:=add_choice(dialogs.links(),"evidence_kind","Evidence kind",R.EVIDENCE_KINDS)
	var ref:=add_input(dialogs.links(),"evidence_ref","Evidence reference (what and where)")
	dialogs.report_link("Link evidence",func():
		var error: String=R.link(current.call(),id,str(kind.get_selected_metadata()),ref.text)
		if error.is_empty(): show_project(dialogs,current,id)
		else: dialogs.say_report(error+"\n\n"+detail(p)))
	if p.evidence.any(func(e): return e.kind=="event"): dialogs.report_navigation_link("Open the pinned events",func(): show_project(dialogs,current,id),dialogs.show_rca_evidence)
	dialogs.say_report(detail(p))
	dialogs.open_detail_report()
