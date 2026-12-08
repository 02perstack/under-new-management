extends RefCounted
## ACC-301..305: the improvement-projects screen (reached from the shift report). Lists every project's method,
## owner, next step, evidence links and, once closed, the process score kept apart from the outcome score.
## Starting a project is offered here; entering step data is not built yet (see requirement next_action).

const R=preload("res://game/sim/project_record.gd")
const NAMES={"pdca":"PDCA","dmaic":"DMAIC","a3":"A3","8d":"8D"}

static func lines(model) -> Array[String]:
	var out: Array[String]=["Improvement projects: each keeps its starting point, steps, evidence and two scores. Process (your decisions) is scored apart from outcome (what happened)."]
	for p in model.s.get(R.KEY,[]):
		var m=R.method(p.method)
		var text: String=R.summary(p)
		if not p.closed: text+="\nNext step: %s" % m.STEPS[p.steps.size()]
		else: text+="\nCriteria: "+" / ".join(m.CRITERIA)
		for e in p.evidence: text+="\nEvidence (%s): %s" % [e.kind,e.ref]
		out.append(text)
	if out.size()==1: out.append("No projects yet. Start one below; the clock keeps running.")
	return out

static func start(model, method_name: String) -> String:
	return R.open(model,method_name,"%s project at minute %d" % [NAMES[method_name],int(model.s.minute)],"Process owner")

## The screen: `dialogs` is report_dialogs.gd's instance (it owns the report text, links and open call).
static func show(dialogs, main) -> void:
	main.running=false
	dialogs.clear_report_links()
	for key in NAMES:
		dialogs.report_link("Start %s project" % NAMES[key],func():
			start(main.model,key)
			show(dialogs,main))
	main.report_text.text="\n\n".join(lines(main.model))
	dialogs.open_detail_report()
