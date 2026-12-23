extends RefCounted
const L=preload("res://game/ui/localization.gd")

static func changed_promises(plan, baseline) -> Array[Dictionary]:
	var changes: Array[Dictionary]=[]
	if baseline==null or baseline.s.minute!=plan.s.minute or baseline.shift_start()!=plan.shift_start(): return changes
	for order in plan.s.jobs:
		var id: int=order.id
		if id<0 or id>=baseline.s.jobs.size() or order.has("component_for") or order.status=="Scheduled": continue
		var other: Dictionary=baseline.s.jobs[id]
		if other.has("component_for") or other.status=="Scheduled" or order.name!=other.name: continue
		if order.finished>=0 and order.finished<plan.shift_start() and other.finished>=0 and other.finished<plan.shift_start(): continue
		var actual: bool=kept(order)
		var reference_entry: bool=kept(other)
		if actual==reference_entry: continue
		changes.append({"id":id,"name":order.name,"due":order.due,"kept":actual,"plan":order,"baseline":other})
	changes.sort_custom(func(a,b):
		if a.kept!=b.kept: return not a.kept
		return a.due<b.due if a.due!=b.due else a.id<b.id
	)
	return changes

static func kept(order: Dictionary) -> bool:
	return order.finished>=0 and order.finished<=order.due

static func outcome(order: Dictionary) -> String:
	if order.finished<0: return "%s · due minute %d" % [order.status,order.due]
	return "%s at minute %d · due minute %d" % ["On time" if kept(order) else "Late",order.finished,order.due]

static func show_review(game) -> void:
	var changes: Array[Dictionary]=changed_promises(game.model,game.ghost)
	if changes.is_empty(): return
	game.clear_report_links()
	game.session_panels.set_report_style("PROMISE COMPARISON")
	var improved: int=changes.filter(func(change): return change.kept).size()
	var lines: Array[String]=["%d kept by your plan only · %d kept by Ghost only" % [improved,changes.size()-improved]]
	for change in changes:
		var id: int=change.id
		lines.append("#%02d %s\nYour plan · %s\nGhost · %s" % [id+1,change.name,outcome(change.plan),outcome(change.baseline)])
		var plan_trace: Array=change.plan.get("trace",[])
		var ghost_trace: Array=change.baseline.get("trace",[])
		if not plan_trace.is_empty(): lines.append("Your latest recorded event · "+str(plan_trace[-1]))
		if not ghost_trace.is_empty(): lines.append("Ghost's latest recorded event · "+str(ghost_trace[-1]))
		if change.plan.finished<0: lines.append("At close · "+game.model.reason(change.plan))
		game.report_navigation_link(L.f("Trace order %02d · %s",[id+1,L.job(str(change.name))]),func(): show_review(game),func(): game.inspect_order(id))
	lines.append("Open a changed order and choose one action to test on the next run.")
	game.report_text.text="\n\n".join(lines)
	game.open_detail_report()
