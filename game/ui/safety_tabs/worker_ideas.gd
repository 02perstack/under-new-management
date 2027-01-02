extends RefCounted
## #539: a worker's own idea for the hazard they reported. The player asks them, pays for a trial, keeps the control
## if exposure falls, and once a later check holds the worker's name stays on it here and at the machine.

const Work=preload("res://game/sim/safety_work.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const L=preload("res://game/ui/localization.gd")

const TITLE="Worker ideas"
const MINUTES=120
const ANY_BUDGET=100000
const REASONS={"reporter_confirmation_required":"The person who reported it must be at work to say this is their idea.","approval_required":"The acting floor lead, general manager or business lead must be at work to approve the money.",
	"open_investigation_required":"This report needs an owner, and no other fix recorded on it yet.","unavailable_idea":"There is not enough cash for this, or the machine needs a designed safeguard first.",
	"insufficient_comparative_evidence":"The trial did not show less exposure for the same work, so nothing was bought. Thank them and ask what else they see.",
	"installation_unavailable":"The machine is busy. Try again when it stands idle.","comparison_unavailable":"The two runs could not be compared fairly. Try again when the machine has work and some idle time."}

var report: int=0
var pick: int=0
var asked: String=""

func build(ui, lines: Array) -> void:
	var model=ui.model()
	lines.append(L.t("Draft, not reviewed by a qualified person; sources not yet recorded"))
	lines.append(L.t("The person who works with a hazard often knows how to fix it. Ask them, pay for a trial, and keep their name on what works."))
	lines.append("")
	lines.append(L.t("IDEAS THAT WORKED"))
	var credits: Array=[]
	for station in model.s.stations.size():
		for row in Work.worker_credits(model,station): credits.append("  "+L.f("%s · %s at %s",[L.t(row.name),L.t(row.control),L.dynamic(model.station_name(model.s.stations[station]))]))
	lines.append_array(credits if not credits.is_empty() else ["  "+L.t("None checked yet. A name goes here, and at the machine, once a later check shows the fix held.")])
	for record in Safety.reports(model.s):
		if record.has("worker_improvement") and not record.has("verified"): lines.append("  "+L.f("Waiting: %s's idea is fitted. Finish report %d: evidence, restart, then the check next shift.",[ui.recorded_name(int(record.worker_improvement.worker)),int(record.id)]))
	ui.link(L.t("Safety reports"),func(): ui.main.operations_desk.show_reports())
	var open: Array=Safety.reports(model.s).filter(func(record): return not Work.worker_idea_options(model,int(record.id),ANY_BUDGET).is_empty())
	lines.append("")
	if open.is_empty():
		lines.append(L.t("No open report has an idea to try. It needs a report about a hazard that is recorded at that machine. Hear a concern in Safety reports first."))
		return
	var record: Dictionary=open[report%open.size()]
	var id: int=int(record.id)
	var worker: int=int(record.by)
	var who: String=ui.worker_name(worker)
	lines.append(L.f("REPORT %d · %s at %s, from %s: \"%s\"",[id,L.t(record.hazard),L.dynamic(model.station_name(model.s.stations[int(record.station)])),who,L.dynamic(record.note)]))
	if open.size()>1: ui.link(L.t("Choose another report"),func():
		report+=1
		ui.open())
	var approver: int=-1
	for index in model.s.workers.size():
		if approver<0 and Safety.has_authority(model,index): approver=index
	if approver<0: ui.authority_link("",approver,Callable(),func(): ui.open())
	if not record.has("investigation"):
		lines.append(L.t("Nobody owns this report yet. Give it an owner before you try a fix."))
		if approver>=0: ui.link(L.f("Give report %d to %s",[id,ui.worker_name(approver)]),func():
			var message: String=Safety.investigate(model,id,approver,L.t("Compare exposure before and after the idea"))
			ui.say(message,not record.has("investigation")))
		else: lines.append(L.t(REASONS.approval_required))
		return
	var ideas: Array=Work.worker_idea_options(model,id,ANY_BUDGET)
	var idea: Dictionary=ideas[pick%ideas.size()]
	var key: String="%d:%d:%s" % [id,int(idea.area),idea.control]
	lines.append(L.f("Possible idea: %s · %s · leaves %d%% of the exposure",[L.t(idea.title),L.money(int(idea.cost)),int(idea.remaining)]))
	if ideas.size()>1: ui.link(L.f("Idea: %s (change)",L.t(idea.title)),func():
		pick+=1
		ui.open())
	if asked!=key:
		ui.link(L.f("Ask %s: is this what you would do?",who),func():
			if not Safety.present(model,worker):
				ui.say(REASONS.reporter_confirmation_required,true)
				return
			asked=key
			ui.say("They said yes.",false))
		return
	lines.append(L.f("%s says yes: this is their idea.",who))
	ui.link(L.f("Pay %s and try %s's idea",[L.money(int(idea.cost)),who]),func():
		var result: Dictionary=Work.trial_worker_idea(model,id,worker,approver,int(idea.area),idea.control,int(idea.cost),MINUTES)
		if not result.ok:
			ui.say(REASONS.get(result.reason,REASONS.unavailable_idea),true)
			return
		asked=""
		ui.say("The idea worked in the trial and is now fitted.",false,[L.f("Exposure over %d minutes: %.1f with it, %.1f without it.",[MINUTES,result.trial.comparison.with.exposure,result.trial.comparison.without.exposure]),
			L.f("Finish report %d as usual. %s gets the credit once a later check shows it held.",[id,who])]))
