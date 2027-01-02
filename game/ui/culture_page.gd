extends "res://game/ui/desk_page.gd"
## #125: the CULTURE page: each measure with its counts, opening to the crew events that moved it.

const Culture=preload("res://game/sim/culture.gd")
const ChancesUi=preload("res://game/ui/chances_ui.gd")
const TITLES={"commitments":"Promises kept","requests":"Time-off requests granted","absences":"Absences","resignations":"Notices and departures","concerns":"Safety concerns followed through"}
const KIND_TEXT={"kept":"promise kept","broken":"promise broken","approved":"request approved","declined":"request declined","ignored":"request ignored",
	"sick":"off ill","notice":"handed in notice","left":"left the company"}

var back: Callable

func summary(measure: String) -> String:
	var v: Dictionary=Culture.concerns(model()) if measure=="concerns" else Culture.value(model(),measure)
	var name: String=L.t(TITLES[measure])
	if measure in ["absences","resignations"]: return L.f("%s: %d",[name,int(v.count)])
	if int(v.percent)<0: return L.f("%s: no data yet",[name])
	return L.f("%s: %d of %d (%d%%)",[name,int(v.success),int(v.count),int(v.percent)])

func open() -> void:
	begin("CULTURE","culture")
	var lines: Array=[L.t("Counts of what happened to the crew, not a culture score. A measure with nothing to count says so. More safety concerns raised is not worse.")]
	var recorded: Array=model().s.get(Culture.KEY,{}).get("events",[])
	if not recorded.is_empty(): lines.append(L.f("Window: shift %d to shift %d, %d recorded events.",[int(recorded[0].shift),int(recorded.back().shift),recorded.size()]))
	for measure in TITLES:
		var key: String=measure
		lines.append(summary(key))
		link(summary(key),func(): show_measure(key))
	var waiting: Array=Culture.open_commitments(model())
	if not waiting.is_empty(): lines.append(L.f("Promises still open: %s",[", ".join(waiting)]))
	link(L.t(ChancesUi.LINK),func(): ChancesUi.show(main,func(): open())) # a lambda keeps this page alive, a method does not
	link(L.t("Practise: agree what may be watched"),func(): # #1730
		var watch=load("res://game/ui/watch_agreement_ui.gd").new(main)
		watch.back=func(): open()
		watch.open())
	link(L.t("People desk"),back)
	finish(lines)

func show_measure(measure: String) -> void:
	begin("CULTURE","culture_measure")
	var lines: Array=[summary(measure)]
	if measure=="concerns":
		for report in Culture.concerns(model()).reports.slice(-20):
			lines.append(L.f("  minute %d · %s · %s · %s",[int(report.minute),recorded_name(int(report.by)),L.dynamic(str(report.hazard)),L.dynamic(model().SafetyIncidents.report_status(report))]))
	else:
		for event in Culture.events(model(),measure).slice(-20):
			lines.append(L.f("  shift %d · minute %d · %s · %s",[int(event.shift),int(event.minute),str(event.who),L.t(KIND_TEXT[event.kind])])+("" if event.note=="" else " · "+L.dynamic(event.note)))
	if lines.size()==1: lines.append(L.t("No events are behind this measure yet."))
	link(L.t("All measures"),func(): open()) # the lambda holds this page; a bare method does not
	link(L.t("People desk"),back)
	finish(lines)
