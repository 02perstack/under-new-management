extends "res://game/ui/desk_page.gd"
## #124: the ORGANISATION CHART page: who reports to whom, who may decide alone, and the minutes each decision takes.

const Org=preload("res://game/sim/organisation.gd")

var back: Callable

func title(role: String) -> String:
	return L.t(model().Delegation.ROLES[role].title)

func tree(data: Dictionary, role: String, depth: int, lines: Array) -> void:
	var who: Dictionary=model().Delegation.acting(model(),role)
	lines.append("%s%s · %s · %s" % ["    ".repeat(depth),title(role),worker_name(int(who.index)) if not who.is_empty() else L.t("nobody"),
		L.f("%d direct report(s) · decides in %dm",[Org.reports(data,role),Org.decision_minutes(model(),role)])+(" · "+L.t("decides alone") if role in data.alone else "")])
	for other in data.manager:
		if data.manager[other]==role: tree(data,other,depth+1,lines)

func open() -> void:
	begin("ORGANISATION CHART","organisation")
	var data: Dictionary=Org.book(model())
	var lines: Array=[L.f("A floor interruption is answered after one review by its role and one at each level above. A review takes %dm, plus %dm for each direct report over %d.",[Org.REVIEW,Org.SPAN_MINUTES,Org.SPAN_FREE])]
	if not model().s.has(Org.KEY): lines.append(L.t("No chart is in force yet: decisions are instant. Changing a line puts the chart in force."))
	tree(data,Org.TOP,0,lines)
	for role in data.manager:
		var key: String=role
		var choices: Array=Org.ROLES.filter(func(other):
			var trial: Dictionary=data.manager.duplicate()
			trial[key]=other
			return other!=key and Org.sound(trial))
		var next: String=choices[(choices.find(data.manager[key])+1)%choices.size()]
		if next!=data.manager[key]: link(L.f("%s reports to %s",[title(key),title(next)]),func(): act(Org.set_manager(model(),key,next),open))
		var alone: bool=key in data.alone
		link(L.f("%s needs approval again" if alone else "Let the %s decide alone",[title(key)]),func(): act(Org.set_alone(model(),key,not alone),open))
	link(L.t("Back to delegation"),back)
	finish(lines)
