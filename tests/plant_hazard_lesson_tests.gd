extends "res://tests/test_case.gd"
## ACC-1974, ACC-2601: the plant hazard lesson screen (#497-#504). No lesson is reachable until it records three checked
## university or professional-institute sources (#1224). The screen itself is played with in-memory sourced copies.
const Ui=preload("res://game/ui/plant_hazard_ui.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const L=preload("res://game/ui/localization.gd")
const LegalBasis=preload("res://game/sim/safety_basis.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const Lesson=preload("res://game/sim/hazard_lesson.gd")
const Figures=preload("res://game/sim/figure_labels.gd")

## Modules with three university or institute sources recorded. Pinned by name, so losing a source shows up here.
# One name a line, in order, so that two branches that each add a lesson merge cleanly.
const SOURCED=[
	"cm5-service-level",
	"ev12-check-a-green-claim",
	"ev13-win-support-cleaner-method",
	"crm1-crew-resource-management",
	"da1-pareto-analysis",
	"da2-run-chart",
	"da3-control-limits-run-rules",
	"fi12-special-order",
	"fi4-break-even",
	"fi5-capital-budgeting",
	"fi7-weekly-cash-forecast",
	"hop27-human-performance",
	"hp11-safety-quality-cost-tradeoff",
	"hp12-target-gaming",
	"hp27-problem-analysis",
	"hp27-safety-ii-resilience",
	"hp3-precursor-severity",
	"hp4-critical-control-verification",
	"hp5-demand-driven-buffers",
	"hp8-bad-news-up",
	"hp9-operator-early-fault-finding",
	"le12-bottleneck",
	"le1-value-stream-mapping",
	"le10-kanban-loops",
	"le13-takt-line-balancing",
	"le16-oee",
	"le19-go-and-see",
	"le2-eight-wastes",
	"le4-standard-work",
	"le9-faster-changeovers",
	"lr35-union-organizing-decision",
	"ma1-asset-criticality",
	"ma10-run-to-failure",
	"ma11-reliability-block-diagrams",
	"ma12-mtbf-mttr",
	"ma2-rcm",
	"ma3-fmeca",
	"ma4-risk-based-inspection",
	"ma5-tpm-six-losses",
	"ma6-autonomous-maintenance",
	"ma7-condition-based",
	"ma8-monitoring-technique",
	"ma9-pm-optimisation",
	"op1-daily-meetings",
	"op2-daily-board",
	"op3-shift-handover",
	"op4-andon-escalation",
	"op5-job-status-boards",
	"op6-agendas-and-actions",
	"op7-problem-huddles",
	"ma15-root-cause-analysis",
	"pe6-skills-matrix",
	"qu13-nonconformance-and-capa","fi2-standard-costing-and-variances","ma18-work-planning-and-scheduling","pe10-rosters-and-overtime","le6-a3-problem-solving","le8-dmaic","da14-kpi-design","sa13-just-culture","qu4-process-fmea","le25-littles-law","da16-is-is-not","sa11-near-miss-reporting","qu8-cost-of-poor-quality","tr2-job-instruction","sa15-leading-lagging-indicators","ma13-weibull-analysis","ma16-critical-spares-min-max",
	"pj1-critical-path",
	"pe2-grow-coaching",
	"pe3-feedback-on-a-mistake",
	"pr11-wip-limits",
	"pr12-yield-and-scrap",
	"pr15-load-and-queues",
	"pr2-master-schedule",
	"pr3-bill-of-materials",
	"pr4-rough-cut-capacity",
	"pr6-dispatch-rules",
	"pr7-lot-sizes",
	"qu1-control-charts",
	"qu2-process-capability",
	"qu3-gauge-study",
	"qu9-pareto-fishbone-scatter",
	"sa1-hierarchy-of-controls",
	"sa2-risk-matrix",
	"sa10-incident-timeline",
	"sa24-machine-guarding",
	"sa25-electrical-safety",
	"sa26-work-at-height",
	"sa27-confined-space",
	"sa28-lifting-operations",
	"sa3-job-safety-analysis",
	"sa4-human-performance-learning",
	"sa7-energy-isolation",
	"sa8-permit-to-work",
	"su1-reorder-eoq",
	"su14-invoice-matching",
	"su16-lead-time-variation",
	"su17-cycle-counting",
	"su2-abc-xyz",
	"su3-demand-forecasting",
	"su4-forecast-accuracy",
	"su7-supplier-scorecard",
	"su9-total-cost",
	"us10-tariff-cost",
	"us11-workers-comp-two-states",
	"us9-overtime-pay",
	"wa1-slotting",
	"wa11-mobile-plant-and-people",
	"wa2-picking-methods",
	"wa4-putaway-replenishment",
	"wa5-stock-rotation",
]

## The draft label every shipped lesson earns now that all 32 record their sources (#497-#531).
func label(lang: String="en") -> String:
	return "Research-based, not reviewed by a qualified person" if lang=="en" else "Basado en investigación, no revisado por una persona cualificada"

func link(game, text: String) -> Button:
	for button in game.report_links.get_children():
		if button.text==text: return button
	return null

## The words below the page: the follow-up question, what the lesson rests on and its sources (T-085, T-086).
func foot(game) -> String:
	return "\n".join(game.session_panels.story.get_children().filter(func(part): return (part is Label or part is Button) and part.visible and not part.is_queued_for_deletion()).map(func(part): return part.text))

## #439: a lesson's legal basis never changes silently.
func basis_versions(game, cases: Array) -> void:
	for entry in cases:
		check(LegalBasis.unchanged(entry),"%s: its sources changed. Check the lesson still holds, then raise basis.version and set basis.digest to %s" % [entry.id,LegalBasis.digest(entry)])
		check(entry.responses.all(func(r): return r.get("es",{}).has_all(["benefit","cost","label","debrief"])),str(entry.id)+" gives each response in Spanish")
	var entry: Dictionary=cases[0].duplicate(true)
	entry.id="basis-fixture"
	Ui.show_case(game,entry.id,0,[entry])
	check(Ui.answered(game,entry)==1,"answering records the version of the sources")
	Ui.show_case(game,entry.id,-1,[entry])
	check(not game.report_text.text.contains("read it again"),"nothing is said while the sources are the same")
	entry.sources[0].version="2027 edition"
	Ui.show_case(game,entry.id,-1,[entry])
	check(foot(game).contains("This lesson needs a review."),"an edited source asks for a review")
	entry.basis={"version":2,"digest":LegalBasis.digest(entry)}
	Ui.show_case(game,entry.id,-1,[entry])
	check(game.report_text.text.contains("You answered this on version 1 of its sources. They are now version 2, so read it again."),"a player who answered the old version is told")
	check(foot(game).contains("Sources, version 2") and not LegalBasis.unchanged({}),"the lesson names its version, and a lesson without one is never current")

## ACC-4604 to ACC-4619, ACC-4740 to ACC-4747: the player sees what was counted for the chosen response.
func measured_result(entry: Dictionary, chosen: Dictionary, shown: String) -> void:
	var out: Dictionary=Ui.played[entry.hash()][entry.responses.find(chosen)]
	var fact: String=Lesson.shown(entry)[0]
	check(shown.contains("An illustration from the simulation") and shown.contains("- %s: %d (" % [Lesson.FACTS[fact],out[fact]]),str(entry.id)+" shows the measured result of the chosen response")

## The chart holds the same figures as the text, one row per fact, with each response's own marker; no chart before choosing.
func charts(game, cases: Array) -> void:
	var drawn:=func() -> Array: return game.session_panels.briefing.get_children().filter(func(part): return part.get_script()==PageChart and not part.is_queued_for_deletion())
	for entry in cases.filter(func(e): return e.id in ["machine-guarding","fatigue-in-roster"]):
		Ui.show_case(game,entry.id,-1,cases)
		check(drawn.call().is_empty() and not game.report_text.get_meta("links_first",false),entry.id+" draws nothing before an answer, and puts the case above its responses")
		Ui.show_case(game,entry.id,1,cases)
		check(drawn.call().size()==1,entry.id+" draws one chart after an answer")
		if drawn.call().is_empty(): continue
		var chart=drawn.call()[0]
		var expected: Array=Ui.played[entry.hash()]
		check(chart.data.rows.size()==Lesson.shown(entry).size() and range(3).all(func(i): return chart.data.rows[0].values[i]==expected[i][Lesson.shown(entry)[0]]),entry.id+" charts what was measured")
		check(chart.data.answers==entry.responses.map(func(r): return str(r.label)) and chart.legend.map(func(mark): return mark[1])==[0,1,2],entry.id+" names each response with its own marker")
		check(chart.legend[1][2].begins_with("Your choice: ") and not chart.legend[0][2].begins_with("Your choice"),entry.id+" marks the player's own answer")
		var top: Array=game.session_panels.briefing.get_children().filter(func(part): return not part.is_queued_for_deletion())
		check(top.find(chart)>0 and top[top.find(chart)-1] is Label and top[top.find(chart)-1].text.begins_with(L.t(Ui.Results.judgement(entry.responses[1]))),entry.id+" gives the verdict above the chart")
		check(game.report_text.get_meta("links_first",false),entry.id+" keeps the next steps above the long text in a small window")
		check(game.report_text.get_meta("story",false),entry.id+" keeps its text open in a small window")
		var page: String=game.report_text.text
		check(page.contains(str(Figures.marked(entry).situation)) and page.find(str(Figures.marked(entry).responses[1].debrief))<page.find(str(Figures.marked(entry).situation)),entry.id+" gives the answer before the case the player has already read")
	var written: Dictionary=cases.filter(func(e): return e.id=="near-miss-learning")[0].duplicate(true)
	written.erase("sim")
	for response in written.responses: response.erase("sim")
	Ui.show_case(game,written.id,0,[written])
	check(drawn.call().is_empty() and not game.report_text.text.contains("An illustration from the simulation"),"a lesson without steps claims no measured result and draws no chart")

## ACC-4748: between the choice and its figures the player may guess, once, which response measures the most risk.
func guessing(game, entry: Dictionary, bad: int, cases: Array) -> void:
	var id: String=str(entry.id)
	var good: int=0 if bad!=0 else 1
	var note:=func() -> String: return "\n".join(game.session_panels.briefing.get_children().filter(func(part): return part is Label and not part.is_queued_for_deletion()).map(func(part): return part.text))
	for lang in ["en","es"]:
		L.select_locale(lang)
		for guess in [bad,good]:
			Ui.guesses.erase(id)
			Ui.ask_guess(game,id,good,cases)
			check(root.gui_get_focus_owner()==link(game,L.f("My guess: %s",[Ui.short_name(entry.responses[0])])),"%s %s: one key press can answer" % [lang,id])
			var page: String=game.report_text.text
			check(page.contains(L.t(Lesson.FACTS[Lesson.shown(entry)[0]])) and not page.contains(L.t("An illustration from the simulation")) and not page.contains(str(Ui.text(entry.responses[bad],"debrief"))),"%s %s asks before it shows anything" % [lang,id])
			link(game,L.f("My guess: %s",[Ui.short_name(entry.responses[guess])])).pressed.emit()
			var told: String=note.call()
			check(told.contains(L.f("Just as you guessed. The highest figure came with: %s",[Ui.short_name(entry.responses[bad])]))==(guess==bad),"%s %s: says so only when the guess matched the figures" % [lang,id])
			check(game.report_text.text.contains(L.t("An illustration from the simulation")) and game.report_text.text.contains(str(Ui.text(entry.responses[good],"debrief"))),"%s %s: one click shows the result of the response chosen, not of the guess" % [lang,id])
			var chart=game.session_panels.briefing.get_children().filter(func(part): return part.get_script()==PageChart and not part.is_queued_for_deletion())[0]
			check(chart.data.guessed==guess and chart.legend.back()[2]==L.t("Your guess for the highest figure"),"%s %s: the chart frames the guess beside the figures" % [lang,id])
			if guess==good: check(told.contains(Ui.short_name(entry.responses[bad])) and told.contains(Ui.short_name(entry.responses[good])),"%s %s names the guess and the measured answer" % [lang,id])
		for other in cases:
			var names: Array=other.responses.map(Ui.short_name)
			check(names[0]!=names[1] and names[1]!=names[2] and names[0]!=names[2],"%s %s: the short names still tell the responses apart: %s" % [lang,other.id,names])
	L.select_locale("en")
	for guess in 3:
		Ui.guesses[id]=guess
		check(Ui.guess_line(entry,[{"values":[5,5,2]}]).begins_with("Just as you guessed")==(guess<2),"when two responses share the highest figure, a guess of either one matched it (%d)" % guess)
	Ui.guesses[id]=bad
	check(not game.shell.campaign_progress.encode_to_text().contains("guess"),id+" keeps no guess with the player's progress")
	Ui.ask_guess(game,id,bad,cases)
	check(game.report_text.text.contains("An illustration from the simulation"),id+" asks only once: after the figures are known there is nothing to guess")
	Ui.guesses.erase(id)
	Ui.ask_guess(game,id,bad,cases)
	link(game,"Skip this and show the result").pressed.emit()
	check(game.report_text.text.contains("An illustration from the simulation") and not note.call().to_lower().contains("guess"),id+" says nothing about a guess that was skipped")

## T-086, T-083: five topics count what the player has done; a stop-gap is told apart from a wrong answer; T-080: every
## response that is not defensible says in words what can follow.
func topics(game, cases: Array) -> void:
	Ui.show_list(game,cases)
	var shown: Array=game.report_links.get_children().filter(func(part): return not part.is_queued_for_deletion())
	check(shown.size()==Ui.TOPICS.size()+1,"the list has one entry a topic (%d)" % shown.size())
	var before: String=shown[0].text
	var first: Dictionary=Ui.in_topic(0,cases)[0]
	check(before.contains(" done of %d" % Ui.in_topic(0,cases).size()),"a topic counts its lessons: "+before)
	if Ui.answered(game,first)==0:
		Ui.show_case(game,str(first.id),0,cases)
		Ui.show_list(game,cases)
		check(game.report_links.get_children().filter(func(part): return not part.is_queued_for_deletion())[0].text!=before,"an answered lesson counts as done")
	Ui.show_topic(game,0,cases)
	check(link(game,str(first.title)+"\nDone")!=null,"an answered lesson says Done")
	for entry in cases:
		for response in entry.responses:
			check(response.has("outcome")!=response.defensible and (response.defensible or ["en","es"].all(func(lang): return not str(response.outcome[lang]).is_empty())),"%s %s says what can follow only when it is not defensible" % [entry.id,response.id])
	var stopgaps: Array=cases.filter(func(entry): return entry.responses.any(func(r): return r.get("today",false))).map(func(entry): return str(entry.id))
	stopgaps.sort()
	check(stopgaps==["airborne-contaminant","noise-exposure"],"protection worn today is not called simply wrong %s" % [stopgaps])

## The nine runs behind a lesson's figures are played a little each frame, so no page freezes while they are made.
func played_in_pieces(game, entry: Dictionary, cases: Array) -> void:
	var expected: Array=Ui.measured(entry)
	var pieces: Dictionary=Lesson.job(entry)
	var turns: int=1
	while not Lesson.work(pieces,0): turns+=1
	check(turns>=9*45 and Lesson.means(pieces)==Lesson.results(entry),"the shortest turn plays one simulated minute at most, and the figures stay the same (%d turns)" % turns)
	var drawn:=func() -> bool: return game.session_panels.briefing.get_children().any(func(part): return part.get_script()==PageChart and not part.is_queued_for_deletion())
	Ui.played.erase(entry.hash())
	Ui.guesses[str(entry.id)]=-1
	Ui.show_case(game,str(entry.id),-1,cases)
	for frame in 3: await process_frame
	check(not Ui.job.is_empty() and not Ui.played.has(entry.hash()),"the runs start while the player reads the case")
	Ui.show_list(game,cases)
	await process_frame
	var left_at: Array=[Ui.job.now,Ui.job.runs[Ui.job.now].get("out",{}).get("step")]
	for frame in 5: await process_frame
	check(left_at==[Ui.job.now,Ui.job.runs[Ui.job.now].get("out",{}).get("step")],"leaving the page stops the work")
	Ui.show_case(game,str(entry.id),0,cases)
	check(not drawn.call() and game.report_text.text.contains(str(entry.responses[0].debrief)),"a quick player reads the answer before the figures are ready")
	game.report_panel.hide()
	for frame in 2: await process_frame
	var hidden_at: Array=[Ui.job.now,Ui.job.runs[Ui.job.now].get("out",{}).get("step")]
	for frame in 5: await process_frame
	check(hidden_at==[Ui.job.now,Ui.job.runs[Ui.job.now].get("out",{}).get("step")],"a page behind a menu plays nothing")
	game.report_panel.show() # the page was not opened again, so the runs must go on by themselves
	link(game,L.t("Try another response")).grab_focus()
	for frame in 2000:
		if drawn.call(): break
		await process_frame
	check(drawn.call() and Ui.measured(entry)==expected and Ui.job.is_empty(),"the figures appear on the open page as soon as they are ready, and are the same")
	check(root.gui_get_focus_owner()==link(game,L.t("Try another response")),"the player's place on the page is kept when they appear")

func run() -> void:
	L.install()
	L.select_locale("en")
	var cases: Array=Ui.cases()
	for entry in cases: Ui.played[entry.hash()]=Lesson.results(entry) # the pages below are read at once, without waiting for frames
	check(cases.size()==32 and Ui.player_cases().size()==32,"a player can open all 32 lessons (%d of %d)" % [Ui.player_cases().size(),cases.size()])
	for entry in cases:
		check(Ui.sourced(entry),"%s records three university or institute sources" % entry.id)
		check(entry.sources.all(func(s): return str(s.url).begins_with("https://") and str(s.checked).length()==10),str(entry.id)+" cites only real, dated links")
		check(["New South Wales","federal OSHA"].all(func(place): return entry.sources.any(func(s): return str(s.jurisdiction).contains(place))),str(entry.id)+" cites New South Wales and federal OSHA")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	CasesUi.show_list(game)
	check((link(game,L.t("Plant hazard lessons"))!=null)==(not Ui.player_cases().is_empty()),"the case files link to the hazard lessons only when a lesson is sourced")
	for entry in cases:
		for topic in Ui.TOPICS.size():
			if not str(entry.id) in Ui.TOPICS[topic][1]: continue
			Ui.show_topic(game,topic)
		check((link(game,str(entry.title))!=null)==Ui.sourced(entry),"a player is offered %s only when it is sourced" % entry.id)
		Ui.show_case(game,str(entry.id),-1,Ui.player_cases(),true) # past the warning that a few have (#1641)
		check(game.report_text.text.contains(str(Figures.marked(entry).evidence_trail[0]))==Ui.sourced(entry),"a player can open %s only when it is sourced" % entry.id)
	var source:=func(n: int, kind: String="university"): return {"jurisdiction":"Test","type":kind,"title":"Fixture","version":"1","url":"https://example.test/%d" % n,"checked":"2026-12-17"}
	var three: Array=[source.call(1),source.call(2,"professional institute"),source.call(3)]
	check(Ui.sourced({"sources":three}),"three checked university or institute sources are enough")
	check(not Ui.sourced({"sources":three.slice(0,2)}),"two sources are not enough")
	check(not Ui.sourced({"sources":[three[0],three[0],three[0]]}),"one source recorded three times is not enough")
	check(not Ui.sourced({"sources":three.slice(0,2)+[source.call(3,"regulator guidance")]}),"regulator guidance does not count towards the three")
	for bad in [["checked",""],["checked","to be confirmed"],["url","to be confirmed"],["jurisdiction","to be confirmed"],["jurisdiction"," To be confirmed"],["jurisdiction",null],["url","https://"],["url","https://example.test/1/"],["url","https://example.test/1#part"]]:
		var broken: Dictionary=source.call(3)
		broken[bad[0]]=bad[1]
		check(not Ui.sourced({"sources":three.slice(0,2)+[broken]}),"a source with %s '%s' does not count" % bad)
	check(not Ui.sourced({}) and not Ui.sourced({"sources":"to be confirmed"}),"missing or malformed sources hide the lesson")
	var bare: Dictionary=cases[0].duplicate(true)
	bare.sources=bare.sources.filter(func(s): return str(s.type) not in ["university","professional institute"])
	Ui.show_case(game,str(bare.id),-1,[bare].filter(Ui.sourced))
	check(not game.report_text.text.contains(str(bare.evidence_trail[0])),"a player cannot open a lesson that has only regulator sources")
	check(Ui.basis_line(bare).contains("Draft, not reviewed by a qualified person; sources not yet recorded"),"a lesson short of sources says so")
	Ui.show_list(game,cases)
	check(game.report_text.text.contains("Not reviewed: no qualified person has checked") and game.report_text.text.contains("not a task procedure"),"the list carries the draft label")
	for entry in cases:
		var homes: Array=range(Ui.TOPICS.size()).filter(func(topic): return str(entry.id) in Ui.TOPICS[topic][1])
		check(homes.size()==1,"%s belongs to one topic" % entry.id)
		Ui.show_topic(game,homes[0],cases)
		check(link(game,str(entry.title))!=null or link(game,str(entry.title)+"\nDone")!=null,"the list offers "+str(entry.id))
	await topics(game,cases)
	for entry in cases:
		var read: Dictionary=Figures.marked(entry) # the page shows each figure with its label (#1527)
		Ui.show_case(game,str(entry.id),-1,cases,true)
		check(game.report_text.text.contains(str(read.evidence_trail[0])) and game.report_text.text.contains(label()),str(entry.id)+" shows its evidence and review status")
		var basis: String=Ui.basis_line(entry)
		check(basis.contains("New South Wales") and basis.contains("federal OSHA") and basis.contains(label()) and foot(game).contains(basis),str(entry.id)+" names the jurisdictions it rests on, unreviewed")
		check(read.responses.all(func(r): return link(game,str(r.label))!=null),str(entry.id)+" offers every response")
		var bad: Dictionary=entry.responses.filter(func(r): return not r.defensible)[0]
		var said: Dictionary=read.responses[entry.responses.find(bad)]
		link(game,str(said.label)).pressed.emit()
		check(game.report_text.text.contains("What does yours cost?") and not game.report_text.text.contains(str(said.debrief)) and read.responses.all(func(r): return link(game,str(r.cost))!=null),str(entry.id)+" asks what the choice costs before it says anything")
		link(game,str(said.cost)).pressed.emit()
		if entry!=cases[0]: link(game,L.t("Skip this and show the result")).pressed.emit()
		else: guessing(game,entry,entry.responses.find(bad),cases)
		var shown: String=game.report_text.text
		check(shown.contains(L.t(Ui.Results.judgement(bad))) and shown.contains(str(said.outcome.en)) and shown.contains(str(said.debrief)) and shown.contains(str(said.cost)),str(entry.id)+" debriefs the response with its cost")
		check(foot(game).contains(str(read.follow_up.situation)) and not foot(game).contains(str(read.follow_up.principle)),str(entry.id)+" asks its follow-up question without the answer")
		game.session_panels.story.get_node("FollowUpAnswer").pressed.emit()
		var below: String=foot(game)
		check(below.contains(str(read.follow_up.principle)) and below.contains("federal OSHA") and below.contains("New South Wales") and below.contains("not legal advice"),str(entry.id)+" shows the follow-up and labelled sources")
		check(entry.sources.all(func(s): return below.contains(str(s.url)) and below.contains(str(s.type))),str(entry.id)+" shows each source's link and type")
		check(link(game,L.t("Try another response"))!=null,str(entry.id)+" lets the learner weigh another response")
		measured_result(entry,bad,shown)
	for place in 3: check(cases.filter(func(e): return not e.responses[place].defensible).size()>=9,"the response that is not defensible has no usual place, so its place gives nothing away (%d)" % place)
	for entry in cases:
		var risk: Array=Ui.measured(entry)[0].values
		check(risk.count(risk.max())==1 and not entry.responses[risk.find(risk.max())].defensible,str(entry.id)+" has one highest figure to guess, and it belongs to the response that is not defensible")
	check(cases.filter(func(e): return Lesson.playable(e)).size()==32,"all 32 lessons show a measured result")
	charts(game,cases)
	await played_in_pieces(game,cases[1],cases)
	basis_versions(game,cases)
	L.select_locale("es")
	for fact in Lesson.FACTS: check(L.has_spanish(Lesson.FACTS[fact]),"the fact '%s' has Spanish" % fact)
	for hazard in Safety.REPORT_HAZARDS: check(L.has_spanish(hazard),"the hazard '%s' has Spanish" % hazard)
	var heat: Dictionary=cases.filter(func(e): return e.id=="heat-and-deadline")[0]
	var floor_before: String=JSON.stringify(game.model.s)
	Ui.show_case(game,"heat-and-deadline",2,cases)
	check(not foot(game).contains("no date shown"),"a source without a date says so in Spanish")
	check(game.report_text.text.contains("Una ilustración de la simulación") and game.report_text.text.contains(str(Figures.marked(heat).sim.es.note)) and not game.report_text.text.contains("Minutes"),"the measured result reads in Spanish")
	check(JSON.stringify(game.model.s)==floor_before,"playing a lesson leaves the player's own business as it was")
	Ui.show_case(game,str(cases[0].id),0,cases)
	check(game.report_text.text.contains(str(cases[0].responses[0].es.benefit)) and foot(game).contains("Nueva Gales del Sur"),"the benefit, cost and places read in Spanish")
	Ui.show_case(game,str(cases[0].id),-1,cases)
	check(game.report_text.text.contains(str(cases[0].es.situation)) and link(game,str(cases[0].responses[0].es.label))!=null,"the lesson shows Spanish when Spanish is chosen")
	check(foot(game).contains("Se basa en") and game.report_text.text.contains(label("es")),"the basis line shows Spanish when Spanish is chosen")
	for entry in cases:
		check(Ui.basis_line(entry).contains(label("es")),str(entry.id)+" shows its draft label in Spanish")
	L.select_locale("en")
	for entry in cases:
		check(Ui.basis_line(entry).contains(label()),str(entry.id)+" shows its draft label in English")
	var recorded: Dictionary={"sources":[]}
	for n in 3: recorded.sources.append({"type":"university","url":"https://example.edu/%d" % n,"jurisdiction":"England","checked":"2026-12-17"})
	check(Ui.basis_line(recorded).contains("Research-based, not reviewed by a qualified person"),"#1245 ACC-2605 a lesson with three recorded sources shows the tier 2 policy label")
	var Module=load("res://game/sim/method_module.gd")
	var labelled: int=0
	for id in Module.list():
		var loaded: Dictionary=Module.load_file(Module.DIR+id+".json")
		if loaded.has("error") or Module.is_reviewed(loaded.module): continue
		labelled+=1
		var sourced: bool=id in SOURCED
		var en: String="Research-based, not reviewed by a qualified person" if sourced else "Draft, not reviewed by a qualified person; sources not yet recorded"
		var es: String="Basado en investigación, no revisado por una persona cualificada" if sourced else "Borrador, no revisado por una persona cualificada; fuentes aún sin registrar"
		check(Module.review_label(loaded.module,"en")==en and Module.review_label(loaded.module,"es")==es,id+" shows the draft label its sources earn, in both languages")
	check(labelled>=40,"the label was checked on the shipped modules (%d)" % labelled)
	if failures.is_empty():
		print("PASS: plant hazard lesson %d checks: ACC-1974" % checks)
		quit(0)
	else:
		for failure in failures: printerr(failure)
		print("FAIL: %d plant hazard lesson checks failed." % failures.size())
		quit(1)
