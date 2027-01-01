extends RefCounted

const Model=preload("res://game/sim/simulation.gd")
const HarmLines=preload("res://game/ui/harm_lines.gd")
const L=preload("res://game/ui/localization.gd")
const MethodCasesUi=preload("res://game/ui/method_cases_ui.gd")
const ProgrammeUi=preload("res://game/ui/programme_ui.gd")
const Capital=preload("res://game/sim/capital_plan.gd")
const Farewell=preload("res://game/ui/farewell.gd")
const SpokeUpUi=preload("res://game/ui/spoke_up_ui.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const FUNDING_COST=preload("res://game/sim/simulation.gd").EXPANSION_COST
const FUNDING_TRUST=2

## G-067: a sector opened with this shift and its order has not been read yet.
static func new_order_unread(business: Dictionary) -> bool:
	var record: Dictionary=business.get("expansion_record",{})
	return business.shift>1 and record.get("accepted_shift",-1)==business.shift-1 and not record.get("read",false)

## Any way of opening that order counts as reading it.
static func mark_order_read(model, id: int) -> void:
	if available(model) and new_order_unread(model.s.business) and id==int(Model.Chapters.brief(model).get("primary_id",-1)): Model.Chapters.order_was_read(model)

## G-064: what the next sector needs before it opens, one line a check.
static func checklist(model, only_open: bool=false) -> String:
	return "\n".join(model.commissioning_readiness().filter(func(check): return not (only_open and check.ready)).map(func(check): return L.dynamic(("Ready · " if check.ready else "Open · ")+check.evidence)))

## The page that settles the first open check, as [button, action]; [] when every check is ready.
static func readiness_page(game) -> Array:
	var first: int=game.model.commissioning_readiness().find_custom(func(check): return not check.ready)
	if first<0: return []
	if game.model.commissioning_readiness()[first].has("crew"): return ["Review crew qualifications",game.open_people]
	if first==0: return ["Check materials and purchasing",game.open_inventory]
	return ["Review crew qualifications",game.open_people] if first%2==0 else ["Review machines",game.show_machine_overview]

## G-064, G-068: the evening says which checks are open, which project waits for the player and which trial ended.
static func report_projects(game, head: Array) -> void:
	var model=game.model
	var business: Dictionary=model.s.business
	if business.project>0:
		var page: Array=readiness_page(game)
		if not page.is_empty():
			head.append(L.f("BEFORE %s CAN OPEN",L.t(Model.SECTORS[business.sector+1]).to_upper())+"\n"+checklist(model,true))
			game.report_navigation_link(page[0],game.show_report,page[1])
	var lines: Array[String]=[]
	for row in Capital.waiting(model): lines.append("%s: %s." % [model.s.capital.projects[row[0]].id,L.t(row[1])])
	if not lines.is_empty(): game.report_navigation_link("Open the Capital plan",game.show_report,game.finance_surface.show_capital)
	for project in model.s.get(Capital.KEY,{}).get("projects",[]):
		if int(project.get("proven_shift",-1))==int(business.shift): lines.append(L.f("%s finished its trial: %s is proven in operation.",[project.id,L.dynamic(project.capability)]))
	if not lines.is_empty(): head.append(L.t("YOUR PROJECTS")+"\n"+"\n".join(lines))

static func available(model) -> bool:
	return model.is_campaign()

static func milestone(model) -> String:
	if not available(model): return ""
	var business: Dictionary=model.s.business
	if business.get("chapters",{}).get("finished",false): return L.t("District contract fulfilled")
	if new_order_unread(business):
		return L.f("%s commissioned · Read the new order",L.t(Model.SECTORS[business.sector]))
	if business.project>0:
		var sector: String=L.t(Model.SECTORS[business.sector+1])
		var blocker: String=model.commissioning_blocker()
		if business.project==1 and not blocker.is_empty(): return L.f("%s expansion · 1 qualifying shift to go, with checks still open",sector)
		return L.f("%s expansion · %d %s to go",[sector,business.project,L.t("qualifying shift" if business.project==1 else "qualifying shifts")])
	if business.sector==Model.SECTORS.size()-1:
		return L.t("District contract fulfilled" if model.business_goal_met() else "Industrial sector · Review the chapter promise")
	return L.f("Plan the %s expansion",L.t(Model.SECTORS[business.sector+1]))

## One line on what this shift does to customer trust, for the ticket while the shift runs and for the report after it.
static func trust_line(model) -> String:
	var outlook: Dictionary=Model.Chapters.trust_outlook(model)
	var why: String="; ".join(outlook.reasons.map(func(reason): return L.f(reason[0],reason[1].map(func(part): return L.job(part) if part is String else part))))
	if not model.shift_ended():
		match outlook.state:
			"open": return L.t("Do both: customer trust +1. Miss one: -1.")
			"kept": return L.t("Both done: customer trust rises by 1 when the shift ends.")
		return L.f("Customer trust will not rise this shift: %s.",why)
	if outlook.state=="kept":
		if outlook.to==outlook.from: return L.f("Customer trust stays at %d of 6, the most it can be.",outlook.to)
		return L.f("Customer trust rises from %d to %d of 6: the main order and the on-time target were both met.",[outlook.from,outlook.to])
	if outlook.to==outlook.from: return L.f("Customer trust stays at %d of 6: %s.",[outlook.to,why])
	return L.f("Customer trust falls from %d to %d of 6: %s.",[outlook.from,outlook.to,why])

## G-090: a run of bad shifts, said before it costs customers and while it does; "" without one.
static func crisis_line(model) -> String:
	if not model.is_campaign() or not model.s.has("business"): return ""
	var target: int=model.delivery_target()
	var credit: String=L.money(model.leaving_credit())
	if not model.shift_ended():
		if model.s.business.get("demand_level","")!="leaving": return ""
		return L.f("Customers are leaving. Each new order that is late costs you %s. %d orders on time end it.",[credit,target])
	if model.on_time()>=target: return ""
	var missed: int=model.missed_in_a_row()+1
	if missed<model.LEAVING_AFTER-1: return ""
	if missed==model.LEAVING_AFTER-1: return L.f("That is %d shifts in a row below %d orders on time. After one more, customers leave and claim %s for every late order.",[missed,target,credit])
	return L.f("Customers are leaving. The next shift brings %d orders, and each one that is late costs you %s. A shift with %d orders on time ends it.",[model.demand_orders("leaving"),credit,target])

## Why the closed shift did or did not count toward the expansion that is being built; "" without one.
static func qualifying_line(model) -> String:
	var left: int=int(model.s.business.project)
	if left<=0 or not model.shift_ended(): return ""
	var sector: String=L.t(Model.SECTORS[model.s.business.sector+1])
	if Model.Chapters.trust_outlook(model).state!="kept": return L.f("For the same reason this shift does not count toward the %s expansion. Shifts still needed: %d.",[sector,left])
	if left>1: return L.f("This shift counts toward the %s expansion. Shifts still needed: %d.",[sector,left-1])
	var blocker: String=model.commissioning_blocker()
	if blocker.is_empty(): return L.f("This shift counts, and every check is ready: %s opens next shift.",sector)
	return L.f("This shift met its promises, but %s cannot open yet: %s",[sector,L.dynamic(blocker)])

## The evening before the finale says that it is next; "" on every other evening.
static func finale_line(model) -> String:
	if not Model.Chapters.enabled(model) or not model.shift_ended() or model.s.business.chapters.finished: return ""
	var last: Dictionary=Model.Chapters.result(model)
	var ready: bool=model.s.business.chapters.finale_ready or (last.id=="industrial" and last.complete)
	return L.t("The next shift is the last chapter: the district recovery contract.") if ready and not Model.Chapters.goal_met(model) else ""

## The one thing that moves the campaign on from here.
static func next_step(model) -> String:
	var business: Dictionary=model.s.business
	var progress: Dictionary=business.get("chapters",{})
	if progress.get("finished",false): return L.t("The district contract is fulfilled. Keep running the shop, or open the next site.")
	if business.sector>=Model.SECTORS.size()-1:
		return L.t("Deliver the district contract this shift.") if progress.get("current",{}).get("kind","")==Model.Chapters.FINALE else L.t("Keep this chapter's promise once, and the district contract opens.")
	var target: String=L.t(Model.SECTORS[business.sector+1])
	if business.project>0:
		var blocker: String=model.commissioning_blocker()
		if business.project==1 and not blocker.is_empty(): return L.f("One more good shift opens %s. Settle this first: %s",[target,L.dynamic(blocker)])
		return L.f("Good shifts still needed to open %s: %d.",[target,business.project])
	var trust: int=FUNDING_TRUST-int(business.trust)
	var cash: int=ceili(FUNDING_COST-model.s.cash)
	if trust>0 and cash>0: return L.f("To open %s, earn %d more customer trust and %s more cash.",[target,trust,L.money(cash)])
	if trust>0: return L.f("To open %s, earn %d more customer trust.",[target,trust])
	if cash>0: return L.f("To open %s, earn %s more cash.",[target,L.money(cash)])
	return L.f("You can open %s now, for %s.",[target,L.money(FUNDING_COST)])

## G-060: what the campaign is about, on one page: the goal, the next step, this shift's promise and where to start. It opens
## with the campaign and with each chapter, and from Campaign on the top bar.
static func show_brief(game) -> void:
	var model=game.model
	if not available(model) or not Model.Chapters.enabled(model): return
	var business: Dictionary=model.s.business
	var brief: Dictionary=Model.Chapters.brief(model)
	game.clear_report_links()
	game.session_panels.set_report_style("CAMPAIGN")
	game.report_text.set_meta("story",true) # this text is the page, so a small window never folds it away
	var panels=game.session_panels
	panels.cell(panels.briefing,L.t(brief.title),"204d49","fff5dc").add_theme_font_override("font",preload("res://game/ui/ui_theme.gd").heading_font())
	var steps=GridContainer.new()
	steps.columns=4
	panels.briefing.add_child(steps)
	var names: Array=Model.SECTORS+["District contract"]
	var at: int=names.size()-1 if brief.id==Model.Chapters.FINALE or business.get("chapters",{}).get("finished",false) else int(business.sector)
	for index in names.size():
		panels.cell(steps,"%d  %s%s" % [index+1,L.t(names[index]),"\n"+L.t("You are here") if index==at else ("\n"+L.t("Done") if index<at else "")],
			"ffdb88" if index==at else ("c5e9d9" if index<at else "ece7df"),"203636")
	panels.briefing.show()
	var lines: Array[String]=[
		L.t("YOUR GOAL")+"\n"+L.t("Win the district contract. Open Electrical assembly, then Industrial equipment, and then deliver the contract."),
		(crisis_line(model)+"\n\n" if crisis_line(model)!="" else "")+L.t("NEXT STEP")+"\n"+next_step(model)+" "+L.f("Customer trust is %d of 6.",int(business.trust)),
		L.t("THIS SHIFT")+"\n"+game.chapter_commitment(brief)+" "+trust_line(model),
		L.t("WHERE TO START")+"\n"+L.t(brief.bridge)+" "+L.t(brief.plan)]
	var trouble: String=taken_over(model)
	if not trouble.is_empty(): lines.push_front(trouble)
	if brief.id==Model.Chapters.FINALE:
		lines[0]=L.t("THE LAST CHAPTER")+"\n"+L.t(brief.intro)
		lines[3]=L.t("BEFORE YOU PRESS RUN")+"\n"+L.t(brief.plan)+" "+L.dynamic(brief.extra)
	var bench: int=wiring_bench(model)
	if model.wired_chapter(int(business.sector)) and brief.id=="electrical":
		lines.insert(lines.size()-1,L.t("NEW IN THIS CHAPTER")+"\n"+L.t("Electrical orders are not cut here. They go through Assembly, Electrical and Inspection.")+" "+L.t("A cabinet is tested with the power on: only a person trained in both Electrical and Inspection may do it.")+" "+L.t("This rule is part of the game and no safety professional has reviewed it.")+(" "+L.t("The wiring bench now has a clean floor and a lamp of its own.") if bench>=0 else ""))
	var bay: bool=model.CraneBay.bay(model.s).has_area()
	if not model.CraneBay.record(model.s).is_empty() and brief.id=="industrial":
		lines.insert(lines.size()-1,L.t("NEW IN THIS CHAPTER")+"\n"+L.t("Industrial frames arrive cut. They go through Assembly and Inspection, and then the crane lifts them out, one order at a time.")+" "+L.f("A lift takes %d minutes for each frame, and the walk to the bay counts too: a short way from Inspection keeps the crane free.",[model.CraneBay.LIFT_MINUTES])+" "+L.t("This rule is part of the game and no safety professional has reviewed it.")+(" "+L.t("The hall has grown by a bay on its far side.") if bay else ""))
	game.report_text.text="\n\n".join(lines)
	var target_open: bool=business.project==0 and business.sector<Model.SECTORS.size()-1 and business.trust>=FUNDING_TRUST and model.s.cash>=FUNDING_COST
	if target_open:
		var target: String=Model.SECTORS[business.sector+1]
		game.report_link(L.f("Fund %s expansion · $%d…",[L.t(target),FUNDING_COST]),func(): confirm_funding(game,target))
	game.report_navigation_link("Review chapter order",func(): show_brief(game),func(): game.inspect_order(brief.primary_id))
	if bench>=0 and brief.id=="electrical": game.report_navigation_link("Show me the wiring bench",func(): show_brief(game),func(): game.focus_station(bench))
	if bay and brief.id=="industrial": game.report_navigation_link("Show me the crane bay",func(): show_brief(game),func(): show_bay(game))
	game.report_navigation_link("Review campaign progress",func(): show_brief(game),func(): show_board(game))
	next_site_link(game)
	game.open_detail_report()

static func show_bay(game) -> void:
	game.report_panel.hide()
	game.centre_floor(game.model.CraneBay.bay(game.model.s).get_center())
	game.set_status(L.t("The crane bay. Heavy frames leave here, one order at a time."))
	game.refresh()

## G-065: the wiring chapter's first Electrical bench; -1 without one, or in a campaign without that chapter.
static func wiring_bench(model) -> int:
	return model.s.stations.find_custom(func(station): return int(station.kind)==model.ELECTRICAL) if model.wired_chapter(1) else -1

## G-073: the Turnaround opens with the trouble that is really in the shop; "" anywhere else and after its first shift.
static func taken_over(model) -> String:
	var business: Dictionary=model.s.business
	var down: int=model.s.stations.find_custom(func(station): return station.get("broken",false))
	if int(business.origin)!=2 or int(business.shift)!=1 or down<0: return ""
	var brief: Dictionary=Model.Chapters.brief(model)
	return L.t("WHAT YOU TOOK OVER")+"\n"+L.f("The last owner is gone. %s has broken down, %d orders are waiting and there is %s in the bank. The customer behind %s has been let down before and is watching you.",
		[L.dynamic(model.station_name(model.s.stations[down])),model.open_orders(),L.money(int(model.s.cash)),L.job(str(model.s.jobs[brief.primary_id].name))])+" "+L.t("Repair the machine first. The spare part is on the shelf.")

## G-074: every shift opens with its day: the date, what is announced, one person and the promise.
static func show_morning(game) -> void:
	var model=game.model
	if not available(model) or not Model.Chapters.enabled(model): return
	game.clear_report_links()
	game.session_panels.set_report_style("CAMPAIGN")
	game.report_text.set_meta("story",true)
	var panels=game.session_panels
	var head: Label=panels.cell(panels.briefing,L.f("Shift %d · %s · %s",[int(model.s.business.shift),L.date_label(model.calendar_snapshot()),model.clock_at(int(model.s.minute))]),"204d49","fff5dc")
	head.name="Morning"
	head.add_theme_font_override("font",preload("res://game/ui/ui_theme.gd").heading_font())
	var news: String=preload("res://game/ui/shift_problem_card.gd").today(model)
	var lines: Array[String]=[L.t("TODAY")+"\n"+(news if not news.is_empty() else L.t("Nothing unusual is announced."))]
	var index: int=somebody(model)
	if index>=0:
		var portrait=preload("res://game/ui/floor_hud.gd").CrewPortrait.new()
		portrait.present(model.s.workers[index])
		panels.briefing.add_child(portrait)
		lines.append(L.t("ON THE FLOOR")+"\n"+about(game,index))
		game.report_navigation_link(L.f("Talk to %s",str(model.s.workers[index].name)),func(): show_morning(game),func(): game.talk_to_worker(index))
	var small: String=SpokeUpUi.morning(model)
	if not small.is_empty():
		lines.append(small)
		SpokeUpUi.offer(game,func(): show_morning(game))
	for offer in Model.Recognition.offers(model):
		lines.append(L.f("%s has a wish and wants to talk to you.",[str(model.s.workers[offer.who].name)]))
		game.report_navigation_link(L.f("Listen to %s",[str(model.s.workers[offer.who].name)]),func(): show_morning(game),func(): preload("res://game/ui/recognition_ui.gd").open(game,offer.who))
	panels.briefing.show()
	lines.append(L.t("THIS SHIFT")+"\n"+game.chapter_commitment(Model.Chapters.brief(model))+" "+trust_line(model))
	game.report_text.text="\n\n".join(lines)
	game.report_navigation_link("Before the shift",func(): show_morning(game),func(): game.preparation_page.open())
	game.report_navigation_link("Review campaign progress",func(): show_morning(game),func(): show_board(game))
	game.open_detail_report()

## The person the morning names: whoever is leaving, then whoever is exhausted, then everyone in turn. -1 with nobody there.
static func somebody(model) -> int:
	var crew: Array=range(model.s.workers.size()).filter(func(at): return not model.s.workers[at].has("departed") and not model.s.workers[at].has("temporary"))
	if crew.is_empty(): return -1
	for at in crew: if not Farewell.notice_line(model,model.s.workers[at]).is_empty(): return at
	var tired: Array=Model.Wellbeing.exhausted(model)
	for at in crew: if model.s.workers[at] in tired: return at
	return crew[int(model.s.business.shift)%crew.size()]

static func about(game, index: int) -> String:
	var model=game.model
	var worker: Dictionary=model.s.workers[index]
	var leaving: String=Farewell.notice_line(model,worker)
	if not leaving.is_empty(): return (leaving+"\n"+Farewell.only_line(model,worker)).strip_edges()
	if worker in Model.Wellbeing.exhausted(model): return L.f("%s starts this shift exhausted and works slower. A rest helps more than another order.",str(worker.name))
	var past: Array=worker.get("wellbeing",{}).get("career",[])
	if not past.is_empty(): return "%s: %s." % [worker.name,game.session_panels.milestone(model,past.back()).trim_suffix(".")]
	return L.f("%s can run %s.",[str(worker.name),", ".join(worker.skills.map(func(kind): return L.t(model.TYPES[int(kind)])))])

## G-072: after the ending there is something to aim for: the next open site, or a site again on another difficulty.
static func next_site_link(game) -> void:
	if not game.model.s.business.get("chapters",{}).get("finished",false) and not game.model.business_goal_met(): return
	var site: int=game.shell.next_site()
	game.report_link("Open the next site" if site>=0 else "Play a site again on another difficulty",func():
		game.shell.confirm_discard(L.t("Leave this shop?"),func():
			if site>=0: game.shell.campaign_selection=site
			game.shell.open_campaign()))

## G-085: once a chapter somebody wants something from the player that they should perhaps not give.
static func offer_dilemma(game, head: Array) -> void:
	var model=game.model
	if not available(model) or not Model.Chapters.enabled(model): return
	var progress: Dictionary=model.s.business.chapters
	var kind: String=progress.current.kind
	if kind in progress.get("heard",[]): return
	var id: String=Model.Chapters.DILEMMAS[kind]
	var dilemma: Dictionary=RoleDay.dilemmas()[id]
	head.append(L.t("SOMEBODY WANTS A WORD")+"\n"+RoleDay.text(dilemma.question,L.spanish())+" "+L.t("This story plays on a floor of its own. Nothing in your shop changes, and there is no score."))
	game.report_link(L.f("Listen: %s",RoleDay.text(dilemma.title,L.spanish())),func():
		Model.Chapters.dilemma_was_heard(model,kind)
		preload("res://game/ui/role_day_ui.gd").show_day(game,id,[],game.show_report,"Back to shift results"))

## G-070: the end of the campaign, before its last shift report: the district, the people, the choices, the shop then and now.
static func show_ending(game) -> void:
	var model=game.model
	var business: Dictionary=model.s.business
	var drive: Dictionary=model.s.jobs[business.chapters.current.first_order]
	game.clear_report_links()
	game.session_panels.set_report_style("CAMPAIGN")
	game.report_text.set_meta("story",true) # this text is the page, so a small window never folds it away
	var panels=game.session_panels
	var harm: Array=Model.HarmCheck.paid_at_the_end(model)
	if not harm.is_empty(): panels.note(panels.briefing,HarmLines.told(harm),preload("res://game/ui/ui_theme.gd").WARN_TINT).name="EndingHarm" # #1633
	var title: Label=panels.cell(panels.briefing,L.t("The district runs again"),"ffce78" if harm.is_empty() else "204d49","392912" if harm.is_empty() else "fff5dc")
	title.name="Ending"
	title.add_theme_font_override("font",preload("res://game/ui/ui_theme.gd").heading_font())
	title.add_theme_font_size_override("font_size",game.hud.figure_body+10)
	var crew:=HFlowContainer.new()
	crew.name="Crew"
	panels.briefing.add_child(crew)
	var people: Array[String]=[]
	for worker in model.s.workers:
		if worker.has("temporary"): continue
		if worker.has("departed"):
			people.append(L.f("%s left on shift %d.",[worker.name,int(worker.departed.shift)]))
			continue
		var portrait=preload("res://game/ui/floor_hud.gd").CrewPortrait.new()
		portrait.present(worker)
		crew.add_child(portrait)
		var past: Array=worker.get("wellbeing",{}).get("career",[])
		people.append(L.f("%s is still here.",str(worker.name)) if past.is_empty() else "%s: %s" % [worker.name,game.session_panels.milestone(model,past.back())])
	panels.briefing.show()
	# The opening is worked out again from the same start, so a save from before this page has it too.
	var opened=Model.new()
	opened.start_business(business.origin,business.get("difficulty",1),true)
	var figures:=func(at) -> Array: return [L.money(int(at.s.cash)),at.s.stations.size(),at.Wellbeing.active_count(at.s.workers)]
	game.report_text.text="\n\n".join([
		L.t("THE DISTRICT")+"\n"+L.f("%s arrived at %s. It was due at %s. Every machine that waited for it can start.",[L.job(drive.name),model.clock_at(drive.finished),model.clock_at(drive.due)]),
		L.t("YOUR PEOPLE")+"\n"+"\n".join(people),
		L.t("WHAT YOUR CHOICES DID")+"\n"+"\n".join(Model.Chapters.finale_conditions(model).map(func(condition): return L.dynamic(condition.effect))),
		L.t("THE SHOP")+"\n"+L.f("On the first morning: %s, %d machines, %d people.",figures.call(opened))+"\n"+L.f("Now, after %d shifts: %s, %d machines, %d people.",[int(business.shift)]+figures.call(model)),
		preload("res://game/ui/go_and_see.gd").trail(model)]).strip_edges()
	next_site_link(game)
	game.report_link("See the shift report",game.show_report)
	game.report_link("Return to title",game.shell.open_title)
	game.open_detail_report()

## G-061: the next step on top, the chapters as cards and the open checks. `full` adds everything else the campaign keeps.
static func show_board(game, full: bool=false) -> void:
	var model=game.model
	if not available(model): return
	game.clear_report_links()
	game.session_panels.set_report_style("CAMPAIGN PROGRESS")
	var business: Dictionary=model.s.business
	var brief: Dictionary=Model.Chapters.brief(model)
	var here: Callable=func(): show_board(game,full)
	var lines: Array[String]=[milestone(model),L.t("NEXT STEP")+"\n"+next_step(model),"%s · Shift %d · Customer trust %d/6" % [Model.SECTORS[business.sector],business.shift,business.trust]]
	if not brief.is_empty():
		lines.append(brief.commitment)
		game.report_navigation_link("Review chapter order",here,func(): game.inspect_order(brief.primary_id))
	var just_commissioned: bool=new_order_unread(business)
	var panels=game.session_panels
	var gold: bool=just_commissioned or (model.business_goal_met() and Model.HarmCheck.paid(model).is_empty())
	var ribbon=panels.cell(panels.briefing,milestone(model),"ffce78" if gold else "204d49","392912" if gold else "fff5dc")
	ribbon.add_theme_font_override("font",preload("res://game/ui/ui_theme.gd").heading_font())
	var stages=GridContainer.new()
	stages.columns=mini(3,Model.SECTORS.size())
	panels.briefing.add_child(stages)
	for idx in Model.SECTORS.size():
		var fill="ffdb88" if idx==business.sector else ("c5e9d9" if idx<business.sector else "ece7df")
		var marker="> " if idx==business.sector else ("+ " if idx<business.sector else "")
		var state: String=L.t("You are here") if idx==business.sector else L.t("Done")
		if idx>business.sector: state=L.f("Good shifts still needed: %d",business.project) if business.project>0 and idx==business.sector+1 else L.f("Opens with customer trust %d and %s",[FUNDING_TRUST,L.money(FUNDING_COST)]) if idx==business.sector+1 else L.f("After %s",L.t(Model.SECTORS[idx-1]))
		panels.cell(stages,marker+"%02d  "%(idx+1)+L.t(Model.SECTORS[idx])+"\n"+state,fill,"203636")
	panels.briefing.show()
	if business.project>0:
		var checks: Array[Dictionary]=model.commissioning_readiness()
		var ready: int=checks.filter(func(check): return check.ready).size()
		if not checks.is_empty():
			lines.append(L.f("Commissioning readiness · %d/%d checks ready",[ready,checks.size()])+"\n"+checklist(model))
			var page: Array=readiness_page(game)
			if not page.is_empty(): game.session_panels.pin_report_action(navigation_button(game,page[0],page[1]))
		var qualifier: String="A qualifying shift keeps the chapter promise and meets its delivery target." if not brief.is_empty() else "A qualifying shift meets its on-time delivery target."
		lines.append(qualifier+" The last qualifying shift also needs the commissioning checks.")
	elif just_commissioned and not brief.is_empty():
		game.session_panels.pin_report_action(navigation_button(game,"Read the new chapter order",func(): game.inspect_order(brief.primary_id)))
	elif business.sector<Model.SECTORS.size()-1:
		var target: String=Model.SECTORS[business.sector+1]
		lines.append("Open %s after funding, two qualifying shifts and commissioning." % target)
		lines.append("Funding requires $%d and customer trust %d/6. Cash available $%d." % [FUNDING_COST,FUNDING_TRUST,int(model.s.cash)])
		if business.trust>=FUNDING_TRUST and model.s.cash>=FUNDING_COST:
			game.session_panels.pin_report_action(game.report_link(L.f("Fund %s expansion · $%d…",[L.t(str(target)),FUNDING_COST]),func(): confirm_funding(game,target)))
	for project in Capital.waiting(model): lines.append("%s: %s." % [model.s.capital.projects[project[0]].id,L.t(project[1])])
	game.report_navigation_link(L.t("Company ambition"),here,func(): show_ambitions(game))
	game.report_navigation_link(L.t("Case files: problems to solve"),here,func(): MethodCasesUi.show_list(game))
	game.report_navigation_link(L.t("Company history"),here,func(): show_history(game))
	if not full: game.report_navigation_link(L.t("Everything about this campaign"),here,func(): show_board(game,true))
	var finale: String=Model.Chapters.finale_summary(model)
	if not finale.is_empty(): lines.append(finale)
	var ambition: Array[String]=ambition_lines(model)
	if not ambition.is_empty(): lines.append("\n".join(ambition))
	if full:
		var path: String=programme_text(game)
		if not path.is_empty(): lines.append(path)
		lines.append_array(chapter_lines(game))
	elif business.sector==Model.SECTORS.size()-1 and Model.Chapters.enabled(model): lines.append(finale_text(model))
	var customer_history: String=model.customer_delivery_summary()
	if not customer_history.is_empty():
		if full: lines.append("Repeat customer promises\n"+customer_history)
		game.report_navigation_link("Review available customer bids",here,game.open_customer_bids)
	var review: String=model.expansion_review_summary()
	if full and not review.is_empty() and business.project==0: lines.append(review)
	game.report_text.text=L.show("\n\n".join(lines))
	game.open_detail_report()
	# The ribbon above already shows the milestone.
	panels.report_lead=game.report_text.text.get_slice("\n",0)
	panels.skip_lead()

## #1306: the company ambition and the measures the period review reads for it.
static func ambition_lines(model) -> Array[String]:
	var lines: Array[String]=[]
	var id: String=Model.Hoshin.ambition(model)
	if id=="": return lines
	var spec: Dictionary=Model.Hoshin.AMBITIONS[id]
	lines.append(L.f("COMPANY AMBITION · %s · held %d shifts",[L.t(spec.title),Model.Hoshin.shifts_held(model)]))
	lines.append(L.f("Drawback: %s",L.t(spec.drawback)))
	for row in Model.Hoshin.ambition_review(model):
		var unit: String="%" if row.percent else ""
		lines.append(L.f("· %s: %s",[L.t(MEASURE_NAMES[row.measure]),("%d%s" % [row.value,unit]) if row.data else L.t("no data yet")]))
	return lines

const MEASURE_NAMES={"throughput":"Orders delivered","schedule_attainment":"On-time delivery","first_pass_yield":"First-pass yield","open_incidents":"Open safety incidents","culture:commitments":"Commitments kept","culture:absences":"Sick absences"}

const AMBITION_REWARDS={"volume":"Quick offers are listed first.","craft":"Offers that pay well are listed first.","people":"Offers with more time are listed first."}

## G-066: what each ambition brings and costs, side by side, before one is chosen.
static func show_ambitions(game) -> void:
	var model=game.model
	if not model.s.has("business"): return
	game.clear_report_links()
	game.session_panels.set_report_style("COMPANY AMBITION")
	var panels=game.session_panels
	var table=GridContainer.new()
	table.name="Ambitions"
	table.columns=4
	panels.briefing.add_child(table)
	for title in ["Ambition","What it brings","What it costs","What the review measures"]: panels.cell(table,L.t(title),"204d49","fff5dc")
	for id in Model.Hoshin.AMBITIONS:
		var spec: Dictionary=Model.Hoshin.AMBITIONS[id]
		var fill: String="ffdb88" if id==Model.Hoshin.ambition(model) else "ece7df"
		for text in [L.t(spec.title),L.t(AMBITION_REWARDS[id]),L.t(spec.drawback),", ".join(spec.measures.map(func(measure): return L.t(MEASURE_NAMES[measure])))]: panels.cell(table,text,fill,"203636")
	panels.briefing.show()
	var lines: Array[String]=[L.t("An ambition sorts the customer offers and adds its measures to the period review. No price changes, and every offer stays open to you.")]
	var held: Array[String]=ambition_lines(model)
	if not held.is_empty(): lines.append("\n".join(held))
	game.report_text.text="\n\n".join(lines)
	ambition_links(game)
	game.open_detail_report()

static func ambition_links(game) -> void:
	var model=game.model
	for id in Model.Hoshin.AMBITIONS:
		if id==Model.Hoshin.ambition(model): continue
		var chosen: String=id
		var cost: String=L.t("Changing restarts the count of shifts held.") if Model.Hoshin.ambition(model)!="" else ""
		game.report_link(L.f("Choose ambition: %s",L.t(Model.Hoshin.AMBITIONS[id].title))+(" · "+cost if not cost.is_empty() else ""),func():
			game.set_status(L.dynamic(Model.Hoshin.choose_ambition(model,chosen)))
			show_ambitions(game))

## #1304: the company story, setbacks beside achievements, each row linking to the page that holds its record.
static func history_lines(model) -> Array[String]:
	var lines: Array[String]=[]
	for row in Model.Chapters.history(model):
		var what: String
		match row.kind:
			"milestone": what=L.f("%s %s · %d on time · cash $%d",[L.t(row.name),L.t(row.state),row.on_time,row.cash])
			"project": what=L.f("Project %s · %s",[row.name,L.t(row.state)])
			"inherited": what=L.t(row.name)
			_: what=L.f("%s %s a commitment",[row.name,L.t("kept" if row.state=="kept" else "broke")])
		lines.append(L.f("Shift %d · %s · %s",[row.shift,L.t(row.tag),what]))
	return lines

static func show_history(game) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("COMPANY HISTORY")
	var lines: Array[String]=history_lines(game.model)
	if lines.is_empty(): lines.append(L.t("No history yet. Entries appear as chapters close, projects are planned and commitments are kept or broken."))
	game.report_text.text="\n".join(lines)
	var linked: Array[String]=[]
	for row in Model.Chapters.history(game.model):
		if row.link in linked: continue
		linked.append(row.link)
		match row.link:
			"capital": navigation_button(game,L.t("Open the Capital plan"),game.finance_surface.show_capital)
			"daily": navigation_button(game,L.t("Open Daily management"),game.finance_surface.show_daily)
			"inherited": navigation_button(game,L.t("Open the inherited opening"),game.operations_desk.show_inherited)
			_: navigation_button(game,L.t("Open campaign progress"),func(): show_board(game))
	game.open_detail_report()

## #441: the whole path, where the player stands on it, what this shift's record shows and the next step.
static func programme_text(game) -> String:
	var rows: Array=Model.Chapters.programme(game.model)
	if rows.is_empty(): return ""
	var lines: Array[String]=[L.t("PROGRAMME PATH · not a qualification. It locks nothing: every screen and free play stay open.")]
	for index in rows.size():
		var row: Dictionary=rows[index]
		var state: String=L.f("shown on shift %d",row.shown) if row.shown>0 else L.f("covered by its two questions on shift %d",row.skipped) if row.skipped>0 else L.t("closed" if row.closed else ("you are here" if row.current else "not shown yet"))
		lines.append(L.f("%d. %s · %s · Shows readiness: %s",[index+1,L.t(row.title),state,L.t(row.goal)]))
		if row.closed and row.skipped==0: lines.append("   "+L.dynamic(row.evidence))
		if not row.current: continue
		if row.id!="order":
			lines.append(L.f("   Decision: %s · %s",[L.t("on record" if row.decided else "missing"),L.dynamic(row.evidence)]))
		lines.append(L.t("   Chapter promise: kept. A stage is marked when the shift closes." if row.kept else ("   Chapter promise: missed this shift. A decision counts only on a shift that delivers; try again next shift." if game.model.shift_ended() else "   Chapter promise: not delivered yet this shift.")))
		lines.append(L.f("   Next step: %s",L.t(NEXT_STEPS[row.id][0])))
		next_link(game,row.id)
	ProgrammeUi.links(game,rows)
	if rows.all(func(row): return row.shown>0): lines.append(L.t("Every stage has been shown. Keep running the business as you like."))
	if Model.Chapters.final_open(game.model): lines.append(L.t("The final challenge is open: five decisions in a business you have not run."))
	return "\n".join(lines)

const NEXT_STEPS={
	"order":["Follow the chapter order to its customer before it is due.","Follow the chapter order"],
	"plan":["In the Capital plan, commit a project for the constraint, then deliver the chapter order.","Open the Capital plan"],
	"delegate":["At Daily management, set a delegation limit and hold the meeting, then deliver the chapter order.","Open Daily management"],
	"monitor":["Hold a daily meeting, review its actions against the floor, then deliver the chapter order.","Open Daily management"],
	"approve":["In the district recovery, hold the daily meeting and judge its GM decisions, then deliver the emergency order.","Open Daily management"],
}

static func next_link(game, id: String) -> void:
	var target: Callable=game.finance_surface.show_daily
	if id=="order": target=func(): game.inspect_order(Model.Chapters.brief(game.model).primary_id)
	elif id=="plan": target=game.finance_surface.show_capital
	navigation_button(game,L.t(NEXT_STEPS[id][1]),target)

## PX-052..PX-055: the chapter's responsibility and its evidence, the campaign map's milestones
## (kept in the save), replay of completed chapters with earned results kept, the finale conditions shaped by
## earlier choices, and what has become available and why. campaign_progress_ui.gd:chapter_lines
static func chapter_lines(game) -> Array[String]:
	var model=game.model
	var lines: Array[String]=[]
	if not Model.Chapters.enabled(model): return lines
	var brief: Dictionary=Model.Chapters.brief(model)
	var duty: Dictionary=Model.Chapters.responsibility(model)
	lines.append(L.f("CHAPTER RESPONSIBILITY · %s%s",[L.dynamic(str(brief.get("responsibility",""))),(" · "+L.t("replay")) if brief.get("replay",false) else ""])+"
"+
		(L.t("Exercised: ") if duty.met else L.t("Not yet: "))+L.dynamic(str(duty.evidence)))
	var milestones: Array=Model.Chapters.map_milestones(model)
	var map: Array[String]=[L.t("CAMPAIGN MAP · milestones")]
	for line in milestones: map.append("· "+L.dynamic(line))
	if milestones.is_empty(): map.append(L.t("No chapter completed yet."))
	lines.append("
".join(map))
	var methods: Array[String]=[L.t("PROBLEMS TO SOLVE · methods are named once shown")]
	for line in Model.NameAfter.map_lines(model): methods.append("· "+L.dynamic(line))
	lines.append("
".join(methods))
	var queued: String=str(model.s.business.chapters.get("replay_next",""))
	for kind in Model.Chapters.replayable(model):
		var title: String=Model.Chapters.chapter(model.s.business,kind)[0]
		if kind==queued:
			lines.append(L.f("%s opens for replay next shift. Earned results are kept.",L.t(title)))
			continue
		var chosen: String=kind
		game.report_link(L.f("Replay %s next shift",L.t(title)),func():
			game.set_status(L.dynamic(Model.Chapters.request_replay(model,chosen)))
			show_board(game,true))
	lines.append(finale_text(model))
	var unlocks: Array[String]=[L.t("AVAILABLE CAPABILITIES")]
	for row in Model.Chapters.unlocks(model):
		unlocks.append(L.f("· %s · %s · %s",[L.dynamic(row.label),L.t("available") if row.available else L.t("not yet needed"),L.dynamic(row.why)]))
	for entry in Model.Chapters.unlock_history(model):
		unlocks.append(L.f("· First needed at shift %d · %s · %s",[int(entry.shift),L.dynamic(entry.label),L.dynamic(entry.why)]))
	unlocks.append(L.t("Nothing here is locked: each can be used before the need appears."))
	for row in Model.Chapters.unlocks(model):
		if row.available: act_link(game,row.id)
	lines.append("
".join(unlocks))
	return lines

static func finale_text(model) -> String:
	return "\n".join([L.t("FINALE CONDITIONS · shaped by earlier choices")]+Model.Chapters.finale_conditions(model).map(func(row): return L.f("· %s: %s",[L.t(row.choice),L.dynamic(row.effect)])))

## ACC-1544 (PX-055): the way to act on a capability whose need is visible now.
static func act_link(game, id: String) -> void:
	match id:
		"fixture":
			game.report_link(L.t("Fit the Assembly fixture now"),func():
				var model=game.model
				var said: String="Select an Assembly station."
				for index in model.s.stations.size():
					if int(model.s.stations[index].kind)!=Model.ASSEMBLY or model.s.stations[index].get("fixture",false): continue
					said=model.install_fixture(index)
					if model.s.stations[index].get("fixture",false): break
				game.set_status(L.dynamic(said))
				show_board(game,true))
		"second_machine": navigation_button(game,L.t("Plan the extra machine in the Capital plan"),game.finance_surface.show_capital)
		"purchasing_authority": navigation_button(game,L.t("Open purchasing"),func():
			game.report_panel.hide()
			game.open_inventory())

static func navigation_button(game, caption: String, target: Callable) -> Button:
	return game.report_link(caption,func():
		game.inspector_history.push(game,func(): show_board(game),game.session_panels.primary_action)
		target.call()
	)

static func confirm_funding(game,target: String) -> void:
	var fund=func():
		game.business_action("fund_expansion")
		show_board(game)
	var details: String=L.f("Commit %s now. Cash after funding: %s. The new sector opens once the shift and commissioning requirements are met.",[L.money(FUNDING_COST),L.money(int(game.model.s.cash)-FUNDING_COST)])
	# G-064: the checks are named before the money is spent.
	var needs: String=checklist(game.model) # empty in a save from before these checks
	if not needs.is_empty(): needs="\n\n"+L.t("It opens after two good shifts, when all of these are ready. A project in the Capital plan is not one of them.")+"\n"+needs
	confirm(game,L.f("Fund %s",L.t(target)),L.t("Fund expansion"),details+needs,fund)

static func upgrade_equipment(game, index: int) -> void:
	var model=game.model
	if index<0 or index>=model.s.stations.size() or model.shift_ended(): return
	var station: Dictionary=model.s.stations[index]
	var level: int=model.station_level(station)
	if level>=3 or not model.station_available(station): return
	game.running=false
	var future: Dictionary=station.duplicate()
	future.equipment_level=level+1
	var example={"id":0,"stage":station.kind,"spec":0}
	var current_time: int=model.station_processing_time(station,example)
	var future_time: int=model.station_processing_time(future,example)
	var details: String=L.f("Representative cycle: %dm to %dm. Actual cycle time depends on the batch. The machine is offline until commissioning ends.",[current_time,future_time])
	confirm(game,L.dynamic(model.equipment_upgrade_quote(index)),L.t("Begin upgrade"),details,func():
		if game.model!=model: return
		game.set_status(model.upgrade_equipment(index))
		game.refresh()
	)

static func confirm(game, title: String, confirm_text: String, message: String, apply: Callable) -> void:
	var dialog=ConfirmationDialog.new()
	dialog.title=title
	dialog.ok_button_text=confirm_text
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var details=Label.new()
	details.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	details.text=message
	body.add_child(details)
	game.session_panels.format_work_dialog(dialog,body,details)
	var opener: Control=game.get_viewport().gui_get_focus_owner()
	var close=func(): game.close_work_dialog(dialog,opener)
	dialog.canceled.connect(close)
	dialog.close_requested.connect(close)
	dialog.confirmed.connect(func():
		close.call()
		apply.call()
	)
	game.add_child(dialog)
	dialog.popup_centered()
