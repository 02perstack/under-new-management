extends RefCounted

## #229: material routes, layout against layout. The plan's layout and the unchanged Ghost layout run the same orders
## forward on copies; each automated link says where material waits longer or shorter in the plan than in the Ghost.
const Traffic=preload("res://game/sim/planner_traffic.gd")
const Compare=preload("res://game/ui/ghost_plan_compare.gd")
const L=preload("res://game/ui/localization.gd")

var main
var result: Dictionary={}

func _init(host) -> void:
	main=host

func horizon() -> int:
	return clampi(Compare.remaining_minutes(main.model),1,120)

static func change_text(change: int) -> String:
	if change>0: return L.f("%d min longer here",change)
	if change<0: return L.f("%d min shorter here",-change)
	return L.t("the same")

func open() -> void:
	main.report_dialogs.clear_report_links()
	show_routes()
	main.report_dialogs.open_detail_report()

## ghost_evidence_ui-style page: one line and one jump link per link, largest difference first.
func show_routes() -> void:
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style("MATERIAL ROUTES")
	if main.ghost==null:
		main.report_text.text=L.t("Fork a Ghost baseline first. Material routes compare your layout with the unchanged Ghost layout over the same orders.")
		return
	result=Traffic.compare_links(main.model,main.ghost,horizon())
	var lines: Array[String]=[L.f("MATERIAL ROUTES · your layout against the Ghost layout · next %d min",result.minutes)]
	if result.links.is_empty(): lines.append(L.t("Neither layout has a belt or automated link, so material does not wait on a route."))
	for row in result.links:
		var mine: int=int(row.first.get("wait_minutes",0))
		var theirs: int=int(row.second.get("wait_minutes",0))
		# `first` is the plan, `second` the Ghost, so a positive change means the Ghost waits longer; report from the plan's side.
		lines.append(L.f("Link %d (%d, %d) to (%d, %d): your layout %d min waiting, Ghost %d min · %s",[int(row.link)+1,int(row.from[0]),int(row.from[1]),int(row.to[0]),int(row.to[1]),mine,theirs,change_text(mine-theirs)]))
		var cell: Array=row.from
		main.report_dialogs.report_link(L.f("Show link %d on the floor",int(row.link)+1),func(): main.jump_to_event({"cell":cell}))
	main.report_text.text="\n".join(lines)
