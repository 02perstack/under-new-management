extends RefCounted
## #535 #536 #538: choose a control within a budget, say what you expect if you like, and run the same orders with
## and without it. The page keeps each trial so designs can be compared by what they leave exposed, and shows what
## the controls already fitted are preventing. Trials run on copies: nothing here buys or fits anything.

const Work=preload("res://game/sim/safety_work.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const L=preload("res://game/ui/localization.gd")

const TITLE="Try a control"
const MINUTES=120
const BUDGETS=[600,1000,1500,2000,2500,0]
const PREDICTIONS={"":"no prediction","lower":"lower exposure","same":"about the same","higher":"higher exposure"}
const REASONS={"budget":"That is over your budget or your cash.","required_protection":"This machine needs a designed safeguard first. A work rule cannot stand in for it.",
	"comparison_unavailable":"The two runs could not be compared fairly. Try again when the machine has work and some idle time."}

var place: int=0
var budget: int=1
var pick: int=0
var prediction: int=0
var tried_at: Array=[]
var tried: Dictionary={}

func build(ui, lines: Array) -> void:
	var model=ui.model()
	lines.append(L.t("Draft, not reviewed by a qualified person; sources not yet recorded"))
	var areas: Array=model.s.get(Hazards.KEY,{}).get("areas",[])
	if areas.is_empty():
		lines.append(L.t("No hazard is recorded on this floor yet. Record one on the hazards page first."))
		ui.link(L.t("Hazards and egress"),func(): ui.main.operations_desk.show_hazards())
		return
	var area: Dictionary=areas[place%areas.size()]
	var id: int=int(area.id)
	# Trials compare fairly only from the same minute of the same floor, so anything else starts afresh.
	var key: Array=[model.get_instance_id(),int(model.s.minute),id,area.controls.duplicate()]
	if key!=tried_at:
		tried_at=key
		tried={}
	var at: String=L.dynamic(model.station_name(model.s.stations[int(area.station)]))
	var money: int=BUDGETS[budget%BUDGETS.size()]
	var rows: Array=Work.control_challenge_options(model,id,money)
	lines.append(L.t("Pick a control you can afford, then run the same orders on two copies of this floor, with it and without it. Nothing is bought here."))
	lines.append("")
	lines.append(L.f("%s at %s · budget %s",[L.t(Hazards.KINDS[area.kind].title),at,L.money(money)]))
	for row in rows:
		var state: String=L.t("already fitted") if row.fitted else (L.t("needs a designed safeguard first") if row.protection_blocked else (L.t("within budget") if row.affordable else L.t("over budget or cash")))
		lines.append("  "+L.f("%s · %s · leaves %d%% of the exposure · %s",[L.t(row.title),L.money(int(row.cost)),int(row.remaining),state]))
	if areas.size()>1: ui.link(L.f("Hazard: %s at %s (change)",[L.t(Hazards.KINDS[area.kind].title),at]),func():
		place+=1
		ui.open())
	ui.link(L.f("Budget: %s (change)",L.money(money)),func():
		budget+=1
		ui.open())
	var open: Array=rows.filter(func(row): return not row.fitted)
	if open.is_empty(): lines.append("  "+L.t("Every control for this hazard is fitted."))
	else:
		var chosen: Dictionary=open[pick%open.size()]
		var expected: String=PREDICTIONS.keys()[prediction%PREDICTIONS.size()]
		ui.link(L.f("Control: %s (change)",L.t(chosen.title)),func():
			pick+=1
			ui.open())
		ui.link(L.f("I expect: %s (change)",L.t(PREDICTIONS[expected])),func():
			prediction+=1
			ui.open())
		ui.link(L.f("Run %d minutes with and without it",MINUTES),func(): run(ui,id,chosen,money,expected))
	if not tried.is_empty():
		lines.append("")
		lines.append(L.t("DESIGNS YOU HAVE TRIED HERE"))
		for control in tried:
			var trial: Dictionary=tried[control]
			lines.append("  "+L.f("%s · %s · exposure %.1f, against %.1f without it · %d delivered, against %d",[L.t(trial.title),L.money(int(trial.cost)),trial.with.exposure,trial.without.exposure,trial.with.completed,trial.without.completed]))
			lines.append("    "+(L.t("Leaves nothing measured at this hazard in this run.") if is_zero_approx(trial.with.exposure) else L.f("Still exposed: %.1f at this hazard.",trial.with.exposure)))
		lines.append("  "+L.t("No design here is the only right answer. Weigh the money, the lost output and what stays exposed."))
	var fitted: Array=[]
	for other in areas:
		for control in other.controls: fitted.append({"area":other,"control":control})
	if not fitted.is_empty():
		lines.append("")
		lines.append(L.t("PREVENTION ALREADY IN PLACE · work that goes well is easy to miss."))
	for entry in fitted:
		var title: String=L.t(Hazards.KINDS[entry.area.kind].controls[entry.control].title)
		var where: String=L.dynamic(model.station_name(model.s.stations[int(entry.area.station)]))
		lines.append("  "+L.f("%s at %s",[title,where]))
		ui.link(L.f("See what this prevents: %s at %s",[title,where]),func(): prevented(ui,int(entry.area.id),entry.control,title,where))
	ui.link(L.t("Hazards and egress: fit a control"),func(): ui.main.operations_desk.show_hazards())

func run(ui, id: int, chosen: Dictionary, money: int, expected: String) -> void:
	var result: Dictionary=Work.run_control_challenge(ui.model(),id,chosen.control,money,MINUTES,expected)
	if not result.ok:
		ui.say(REASONS.get(result.reason,REASONS.comparison_unavailable),true,[L.dynamic(result.detail)] if result.has("detail") else [])
		return
	var a: Dictionary=result.comparison.without
	var b: Dictionary=result.comparison.with
	tried[chosen.control]={"title":chosen.title,"cost":chosen.cost,"with":b,"without":a}
	var extra: Array=[L.f("%s: exposure %.1f with it, %.1f without it.",[L.t(chosen.title),b.exposure,a.exposure])]
	if result.observed=="unknown": extra.append(L.t("The machine did too little work in one of the runs to say which way it goes."))
	elif expected!="":
		extra.append(L.f("You expected %s. The run showed %s.",[L.t(PREDICTIONS[expected]),L.t(PREDICTIONS[result.observed])]))
		extra.append(L.t("Your guess matched. Could you explain why to someone else?") if result.prediction_matches else L.t("It went another way, which is worth knowing before you spend. Guesses are never marked."))
	ui.say("Trial finished.",false,extra+limits())

func prevented(ui, id: int, control: String, title: String, where: String) -> void:
	var effect: Dictionary=Work.kept_control_effect(ui.model(),id,control,MINUTES)
	var extra: Array=[]
	if effect.recognised:
		extra=[L.f("ACHIEVEMENT · Quiet work at %s",where),
			L.f("Over the next %d minutes, %s keeps the exposure index at %.1f. Without it, the same floor reaches %.1f.",[MINUTES,title,effect.with.exposure,effect.without.exposure]),
			L.t("Nothing happens, and that is the result. Tell the crew it is working.")]
	else: extra=[L.t("These two runs do not show a difference. That can mean there was little work at this machine, not that the control is useless.")]
	ui.say("Comparison finished.",false,extra+limits())

func limits() -> Array:
	return [L.t("What this cannot tell you: it compares a simulated exposure index over two hours. It does not count or predict injuries, and the run without the control is not permission to work that way.")]
