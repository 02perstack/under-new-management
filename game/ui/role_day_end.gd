extends RefCounted
## Epic #1490: what follows the last choice of a role day or a dilemma. First, for a day with versions, how sure the player is; then the
## result without its explanation, and the question what made the difference; then the game's explanation beside the player's own.
## `ctx` is one finished visit: game, id, picks, back, home, job, version, day, role, dilemma, and later `sure` and `said`.

const L=preload("res://game/ui/localization.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const Days=preload("res://game/ui/role_day_ui.gd")
const Challenge=preload("res://game/ui/answer_challenge.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const Own=preload("res://game/ui/role_day_own.gd")
const HardScene=preload("res://game/ui/hard_scene.gd")
const Clock=preload("res://game/ui/role_day_clock.gd")
const HarmLines=preload("res://game/ui/harm_lines.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")
const SURE=["It is a guess","I think so","I am fairly sure","I am certain"]
const LATER="role_days_later" # the last try of a day with a result that arrives on another day (#1558), kept with the player's settings
const PRIVATE="Your answer goes into your private practice journal on this device. You can leave the question out."

static func open(ctx: Dictionary) -> void:
	if RoleDay.written.has(ctx.id): load("res://game/ui/work_case_ui.gd").result(ctx)
	elif ctx.job.is_empty() and not ctx.dilemma and RoleDay.versions(ctx.role)>0: ask_sure(ctx)
	else: result(ctx)

static func begin(ctx: Dictionary, lines: Array) -> void:
	var game=ctx.game
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILE" if ctx.dilemma else "ROLE DAYS")
	game.session_panels.other_floor=true
	game.session_panels.directory=true
	game.session_panels.report_header.text=Days.heading(ctx.role,ctx.version,ctx.id)
	game.report_text.text="\n\n".join(lines.filter(func(part): return not part.is_empty()))
	game.inspector_history.guard("")

## `again` shows this page once more, for the way back from the page with real help.
## `answered` is false while the result is still to come: the notes of a company stand beside the choices they are about.
static func finish(ctx: Dictionary, again: Callable, answered: bool=true) -> void:
	var game=ctx.game
	if ctx.role.has("warning"): HardScene.ways_out(game,Days.leave(game,ctx.get("back",Callable())),again)
	var under: Control=game.session_panels.story # the foot of the page; the next page hides it
	game.session_panels.empty_panel(under)
	for at in ctx.picks.size() if answered else 0: Days.show_company(under,game,Days.company_notes(ctx.id,ctx.role,ctx.picks,at))
	if not ctx.dilemma: game.session_panels.note(under,Days.foot(ctx.id))
	under.show()
	game.report_text.set_meta("story",true)
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()

## A note for the private journal. A journal that cannot be written is told and stops nothing.
static func note(ctx: Dictionary, about: String, text: String) -> bool:
	if text.strip_edges().is_empty(): return false
	var problem: String=Journal.add(about+"/"+ctx.id,text)
	if not problem.is_empty(): ctx.game.set_status(L.t(problem))
	return problem.is_empty()

## #1811: before the result, never after it.
static func ask_sure(ctx: Dictionary) -> void:
	begin(ctx,[L.t("Before you see the result: how sure are you that your choices meet every goal of the day?"),L.t(PRIVATE)])
	for step in SURE.size():
		ctx.game.report_link(L.t(SURE[step]),func():
			ctx.sure=step
			note(ctx,"role_day",L.f("How sure I was before the result: %s (version %d of the day)",[L.t(SURE[step]),ctx.version]))
			result(ctx))
	ctx.game.report_link(L.t("Skip this question"),func(): result(ctx))
	finish(ctx,func(): ask_sure(ctx),false)

## The goals whose result this player does not know yet; in a career the next job needs them all at once.
static func withheld(ctx: Dictionary) -> Array:
	return [] if ctx.dilemma or not ctx.job.is_empty() or RoleDay.assessed.has(ctx.id) else ctx.day.goals.filter(func(goal): return not goal.later.is_empty())

static func known(ctx: Dictionary) -> int:
	var waiting: Array=withheld(ctx)
	return ctx.day.goals.filter(func(goal): return goal.met and goal not in waiting).size()

static func score(ctx: Dictionary) -> String:
	if ctx.dilemma: return ""
	var total: int=ctx.day.goals.size()
	# Where the goals are agreed anew each time, two results cannot be compared, so no best is kept (#1570).
	if not ctx.job.is_empty() or RoleDay.assessed.has(ctx.id) or RoleDay.open_cases().get(ctx.id,{}).has("play_goals_open"): return L.f("Goals met: %d of %d.",[known(ctx),total])
	return L.f("Goals met: %d of %d. Your best: %d.",[known(ctx),total,best(ctx.game,ctx.id,known(Clock.calm(ctx)))])

static func best(game, id: String, met: int) -> int:
	var most: int=maxi(met,int(game.shell.settings.get_value(Days.SECTION,id,0)))
	game.shell.settings.set_value(Days.SECTION,id,most)
	game.shell.store_settings()
	return most

static func goal_lines(ctx: Dictionary) -> String:
	var waiting: Array=withheld(ctx)
	return "\n".join(ctx.day.get("goals",[]).map(func(goal): return L.f("Not known yet: %s",[goal.text])+"\n   "+goal.later if goal in waiting else L.f("Met: %s" if goal.met else "Not met: %s",[goal.text])))

## #1633: who paid for the day stands above its score; where nobody did, a line under the goals says so.
static func harm(ctx: Dictionary) -> String: return HarmLines.told(ctx.day.harm,not ctx.dilemma)
static func nobody(ctx: Dictionary) -> String: return L.t(HarmLines.NOBODY) if ctx.day.harm.is_empty() else ""

## Each choice with what followed it: cause beside effect.
static func course(ctx: Dictionary) -> String:
	var day: Dictionary=ctx.day
	var told: Array=["" if day.marks[0]==0 else "\n".join(day.log.slice(0,day.marks[0]).map(func(line): return "• "+L.dynamic(line,true)))]
	for index in ctx.picks.size():
		var news: Array=day.log.slice(day.marks[index],day.marks[index+1] if index+1<ctx.picks.size() else day.log.size())
		var own: String=str(ctx.get("own",{}).get(index,""))
		told.append("\n".join([str(index+1)+". "+RoleDay.text(ctx.role.moments[index].options[ctx.picks[index]].text,L.spanish())]+([] if own.is_empty() else ["   "+L.f("In your own words: %s",[own])])+news.map(func(line): return "   → "+L.dynamic(line,true))))
	return "\n".join([L.t("Your choices, and what followed")]+told.filter(func(part): return not part.is_empty()))

## #1561: what happened, without why.
static func result(ctx: Dictionary) -> void:
	if not ctx.job.is_empty(): ctx.job.done.call(ctx.picks,ctx.day)
	elif not withheld(ctx).is_empty():
		ctx.game.shell.settings.set_value(LATER,ctx.id,{"picks":ctx.picks,"version":ctx.version,"day":Journal.today(),"expects":false,"shown":false})
		ctx.game.shell.store_settings()
	begin(ctx,[L.t("This dilemma is a draft made by an AI tool. Nobody has reviewed it.") if ctx.dilemma else "",harm(ctx),score(ctx),"" if ctx.dilemma else goal_lines(ctx),Clock.cost(ctx),nobody(ctx),course(ctx),L.t(PRIVATE)])
	var field: LineEdit=ProjectPanel.add_input(ctx.game.report_links,"Explanation",L.t("What made the difference? Explain it before the game does."))
	field.max_length=Journal.LIMIT
	var go=func():
		ctx.said=field.text.strip_edges()
		note(ctx,"dilemma" if ctx.dilemma else "role_day",ctx.said)
		explain(ctx)
	field.text_submitted.connect(func(_text): go.call())
	ctx.game.report_link(L.t("Compare with the game's explanation"),go)
	ctx.game.report_link(L.t("Skip this question"),func(): explain(ctx))
	finish(ctx,func(): result(ctx))

## #1823: the reasoning and the result, side by side and never added together.
static func reasoning(ctx: Dictionary) -> String:
	var reasons: Array=ctx.day.get("reasons",[])
	if ctx.dilemma or reasons.is_empty(): return ""
	var shown: int=reasons.filter(func(reason): return reason.met).size()
	var sound: bool=shown==reasons.size()
	var won: bool=known(ctx)==ctx.day.goals.size() and ctx.day.harm.is_empty()
	var verdict: String="Sound reasoning and a good result. The reasoning is what you can repeat." if sound and won else \
		"Sound reasoning and a poor result. Some of this day was luck; keep the reasoning." if sound else \
		"A lucky result: it ended well although the reasoning had gaps. Do not count on it next time." if won else \
		"The reasoning had gaps, and the result shows it."
	return "\n".join([L.f("Your reasoning: %d of %d checks. It counts your choices, not what came of them.",[shown,reasons.size()]),
		L.f("Your result: %d of %d goals.",[known(ctx),ctx.day.goals.size()]),L.t(verdict)]+reasons.map(func(reason): return "• "+L.f("Shown: %s" if reason.met else "Missing: %s",[reason.text])))

## #1595: what asking upwards cost, and whether the answer was the player's own to give. Raising a danger is never listed here.
static func asking(ctx: Dictionary) -> String:
	var asked: Array=ctx.day.get("asked",[])
	if ctx.dilemma or asked.is_empty(): return ""
	var lines: Array=[L.t("Asking somebody above")]
	for row in asked:
		var cost: String=L.f("the work waited %d minutes",[row.waited]) if row.waited>0 else L.f("about %d minutes for two people",[row.minutes])
		lines.append("• "+L.f("Decision %d: %s. This was yours to decide, so that time bought nothing." if row.own else "Decision %d: %s. It was not yours to decide alone, so asking was right.",[row.decision,cost]))
	lines.append(L.t("Reporting a danger is never counted here. Raise it at once, every time."))
	return "\n".join(lines)

## #1585 and #1835: what the choices cost and saved against doing nothing special, on this day and, where there is one, on an ordinary day.
static func comparison(ctx: Dictionary) -> String:
	var days: Array=RoleDay.compared(ctx.id,ctx.picks)
	if days.is_empty(): return ""
	var speed: bool=days.size()==2
	var lines: Array=[L.t("What each saved hour cost") if speed else L.t("Against a day on which every step stays")]
	for index in days.size():
		var saved: int=days[index].saved
		var cost: int=days[index].cost
		var said: String
		if not speed: said=L.f("The first four orders left %d minutes earlier.",[saved]) if saved>0 else L.t("The first four orders left no earlier.")
		elif cost<=0: said=L.t("nothing extra paid, and nothing saved")
		elif saved<=0: said=L.f("%s more, and not one minute saved",[L.money(cost)])
		else: said=L.f("%s more for %d minutes: %s for an hour",[L.money(cost),saved,L.money(roundi(cost*60.0/saved))])
		lines.append("• "+(L.f("On this day: %s" if index==0 else "The same spending on an ordinary day, with metal on the shelf and dry roads: %s",[said]) if speed else said))
	if speed: lines.append(L.t("An hour is worth its price only when what waits at the end of it is worth more than the money."))
	return "\n".join(lines)

## #1593: where a report of this day could be doubted, and what the second source had said all along.
static func doubt(ctx: Dictionary) -> String:
	var failed: Dictionary=ctx.day.doubt
	if failed.is_empty(): return ""
	var how: String={"late":"One report of this day arrived late: \"%s\" stood still from decision %d on.","empty":"One report of this day stayed empty: \"%s\" showed nothing from decision %d on.","wrong":"One report of this day was wrong: \"%s\" was not to be trusted from decision %d on."}[failed.how]
	var lines: Array=[L.f(how,[failed.label,int(failed.from)+1])]
	for at in failed.rows.size():
		var row: Dictionary=failed.rows[at]
		if row.shown==row.truth: continue
		lines.append("• "+L.f("Decision %d: the page said %s, and it was %s.",[at+1,Days.seen(row.shown),Days.seen(row.truth)])+(" "+L.t("You checked it there.") if Days.checks.get(at,{}).get("fact","")==failed.fact else ""))
	lines.append(L.t("The figure had not changed since, so nobody could have noticed this time.") if lines.size()==1 else L.f("This source had the true figure all day: %s.",[failed.source]))
	return L.t("When a report could be doubted")+"\n"+"\n".join(lines)

## #1612: a quick fix that came back, drawn as a ring of four boxes. The arrows are text, so the ring is read aloud in order as well.
static func draw_loop(game, loop: Dictionary) -> void:
	var panels=game.session_panels
	panels.note(panels.briefing,L.t("The loop")+": "+loop.title)
	if not loop.closed:
		panels.note(panels.briefing,loop.cut)
		return
	var ring:=GridContainer.new()
	ring.name="Loop"
	ring.columns=3
	ring.tooltip_text=" → ".join(loop.steps+[loop.steps[0]])
	panels.briefing.add_child(ring)
	for part in ["1. "+loop.steps[0],"→","2. "+loop.steps[1],"↑","","↓","4. "+loop.steps[3],"←","3. "+loop.steps[2]]:
		if part.length()>1:
			panels.cell(ring,part,"d9ede6","143831")
			continue
		var arrow:=Label.new()
		arrow.text=part
		arrow.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		arrow.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		ring.add_child(arrow)
	panels.briefing.show()

static func explain(ctx: Dictionary) -> void:
	var game=ctx.game
	var day: Dictionary=ctx.day
	var waiting: Array=withheld(ctx)
	var debrief: String=day.debrief if waiting.is_empty() else day.debrief_now
	var said: String=ctx.get("said","")
	var lines: Array=[L.t("This dilemma is a draft made by an AI tool. Nobody has reviewed it.") if ctx.dilemma else "",harm(ctx),score(ctx)]
	if said.is_empty(): lines.append(debrief) # the explanation is the lesson, so it comes before the list of what was picked (T-074)
	else: lines.append_array([L.t("Your explanation")+"\n"+said,L.t("The game's explanation")+"\n"+debrief])
	if not ctx.dilemma: lines.append(goal_lines(ctx))
	lines.append(nobody(ctx))
	lines.append_array([Own.questions(ctx.role,ctx.get("asked",[])),Own.unnoticed(ctx.role,ctx.picks),reasoning(ctx),asking(ctx),comparison(ctx),doubt(ctx),course(ctx)])
	# T-037: the figures can reward a lie, so the page asks before anybody closes it.
	if ctx.dilemma: lines.append("\n".join([L.t("Talk about it"),"1. "+L.t("Who pays for this choice, and do they know it yet?"),"2. "+L.t("The figures may look good. Would you choose the same if everybody could read how you got them?")]))
	lines.append(L.t("Trade-offs")+"\n"+"\n".join(day.tradeoffs.map(func(row): return "%s\n  + %s\n  − %s" % [row.choice,row.gain,row.cost])))
	lines.append(Challenge.decision(ctx.role))
	begin(ctx,lines)
	for loop in day.loops: draw_loop(game,loop)
	if not waiting.is_empty(): ask_expectation(ctx)
	var count: int=RoleDay.versions(ctx.role) if ctx.job.is_empty() and not ctx.dilemma else 0
	if count>0:
		var range_link: Button=game.report_link(L.f("Play the same choices on %d versions of this day",[count]),func(): pass)
		range_link.pressed.connect(func(): play_range(ctx,range_link),CONNECT_ONE_SHOT)
		var next: int=int(ctx.version)%count+1
		game.report_link(L.f("Play version %d: some facts are different",[next]),func(): Days.show_day(game,ctx.id,[],Callable(),"",{},next))
	if ctx.job.is_empty() and not ctx.dilemma:
		for example in ctx.role.get("play_examples",[]): game.report_link(RoleDay.text(example.title,L.spanish()),func(): show_example(ctx,example))
	if ctx.job.is_empty() and not RoleDay.assessed.has(ctx.id): game.report_link(L.t("Play the day again"),func(): Days.show_day(game,ctx.id,[],ctx.back,ctx.home,{},ctx.version))
	if game.shell.settings.get_value("gameplay","trainer_controls",false): game.report_navigation_link(L.t("Question the learner aloud"),func(): explain(ctx),func(): preload("res://game/ui/oral_exam_ui.gd").of_case(game,ctx.id,RoleDay.text(ctx.role.title,L.spanish()),ctx.picks,ctx.dilemma))
	if not ctx.dilemma and not RoleDay.assessed.has(ctx.id): game.report_link(L.t(Challenge.LINK),func(): Challenge.open(game,challenge(ctx),func(): explain(ctx),Days.leave(game,ctx.get("back",Callable())) if ctx.role.has("warning") else Callable()))
	game.report_link(L.t("Agree an action or check a measure"),func(): preload("res://game/ui/follow_up_ui.gd").open(game,("dilemma/" if ctx.dilemma else "role_day/")+ctx.id))
	if not ctx.job.is_empty(): game.report_link(L.t("Your career"),func(): game.inspector_history.up(game,"CAREER",ctx.job.back))
	elif ctx.dilemma:
		if not ctx.role.has("warning"): game.report_link(L.t(ctx.home),ctx.back)
	else: game.report_link(L.t("All role days"),func(): game.inspector_history.up(game,"ROLE DAYS",func(): Days.show_list(game)))
	finish(ctx,func(): explain(ctx))

## #1773: which day, which text of it and which answers; never what the player wrote.
static func challenge(ctx: Dictionary) -> Dictionary:
	return Challenge.fields("role_day/"+ctx.id,ctx.role,Days.heading(ctx.role,ctx.version,ctx.id),
		range(ctx.picks.size()).map(func(at): return "%d. %s" % [at+1,RoleDay.text(ctx.role.moments[at].options[ctx.picks[at]].text,L.spanish())]))

## #1814: one version a step with a drawn frame between them, so the page answers while they are played. Leaving the page stops it.
static func play_range(ctx: Dictionary, link: Button) -> void:
	var game=ctx.game
	var total: int=RoleDay.versions(ctx.role)
	var met: Array=ctx.day.goals.map(func(_goal): return 0)
	var won: int=0
	var clean: int=0 # of those, the ones that nobody paid for (#1633)
	link.disabled=true
	for version in range(1,total+1):
		link.text=L.f("Playing version %d of %d…",[version,total])
		for frame in 2: await game.get_tree().process_frame
		if not is_instance_valid(link) or link.is_queued_for_deletion(): return
		var day: Dictionary=RoleDay.play(ctx.id,ctx.picks,false,{},version)
		var goals: Array=day.goals
		for index in goals.size(): met[index]+=int(goals[index].met)
		won+=int(goals.all(func(goal): return goal.met))
		clean+=int(goals.all(func(goal): return goal.met) and day.harm.is_empty())
	link.hide()
	var rows: Array=range(met.size()).map(func(index): return {"name":ctx.day.goals[index].text,"count":met[index]})
	rows.append({"name":L.t("Every goal at once"),"count":won})
	if clean<won: rows.append({"name":L.t("Every goal at once, and nobody paid for it"),"count":clean})
	var words: String=range_sentence(won,total,int(ctx.get("sure",-1)))
	game.report_text.text=words+"\n"+"\n".join(rows.map(func(row): return "• %s: %s" % [row.name,L.f("%d of %d",[row.count,total])]))+"\n\n"+game.report_text.text
	game.session_panels.add_chart(PageChart.chances(L.f("The same choices on %d versions of the day",[total]),rows,total))
	game.report_scroll.scroll_vertical=0

## #1817: the confidence beside the range. The steps stand for less than a third, less than two thirds, less than all, and all.
static func range_sentence(won: int, total: int, sure: int=-1) -> String:
	if sure<0: return L.f("The same choices met every goal in %d of %d versions of this day.",[won,total])
	var fit: int=3 if won==total else 2 if won*3>=total*2 else 1 if won*3>=total else 0
	var words: String="You said \"%s\", and the same choices met every goal in %d of %d versions: that fits." if sure==fit else \
		"You said \"%s\", but the same choices met every goal in only %d of %d versions: you were surer than this day allows." if sure>fit else \
		"You said \"%s\", and the same choices met every goal in %d of %d versions: you could have been surer."
	return L.f(words,[L.t(SURE[sure]),won,total])

## #1825: a finished day to read, not to play.
static func show_example(ctx: Dictionary, example: Dictionary) -> void:
	var spanish: bool=L.spanish()
	var picks: Array=example.picks.map(func(pick): return int(pick))
	var shown: Dictionary=ctx.merged({"picks":picks,"own":{},"version":int(example.version),"day":RoleDay.play(ctx.id,picks,spanish,{},int(example.version))},true)
	begin(shown,[RoleDay.text(example.title,spanish),RoleDay.text(example.text,spanish),harm(shown),reasoning(shown),goal_lines(shown),nobody(shown),course(shown)])
	for other in ctx.role.play_examples: if other!=example: ctx.game.report_link(RoleDay.text(other.title,spanish),func(): show_example(ctx,other))
	ctx.game.report_link(L.t("Back to your own day"),func(): explain(ctx))
	finish(shown,func(): show_example(ctx,example))

## #1821: what the player expects of a result that is still to come.
static func ask_expectation(ctx: Dictionary) -> void:
	var field: LineEdit=ProjectPanel.add_input(ctx.game.report_links,"Expectation",L.t("One result is not known yet. What do you expect, and why? It stays in your private practice journal on this device, and the result arrives when you come back on another day."))
	field.max_length=Journal.LIMIT
	var button: Button=ctx.game.report_link(L.t("Save what I expect"),func(): pass)
	var save=func():
		if field.text.strip_edges().is_empty(): ctx.game.set_status(L.t("Write something first."))
		if not note(ctx,"expect",field.text): return
		var kept: Dictionary=ctx.game.shell.settings.get_value(LATER,ctx.id,{})
		kept.expects=true
		ctx.game.shell.settings.set_value(LATER,ctx.id,kept)
		ctx.game.shell.store_settings()
		field.editable=false
		button.disabled=true
		button.text=L.t("Saved in your practice journal")
	button.pressed.connect(save)
	field.text_submitted.connect(func(_text): save.call())

## The try whose result is still to come or has arrived, {} when there is none.
static func pending(game, id: String) -> Dictionary:
	var kept=game.shell.settings.get_value(LATER,id,{})
	if not kept is Dictionary or not kept.get("picks") is Array or kept.picks.size()!=RoleDay.roles().get(id,{}).get("moments",[]).size() or kept.picks.is_empty(): return {}
	return kept

static func arrived(kept: Dictionary) -> bool:
	return not kept.is_empty() and str(kept.get("day",""))!=Journal.today()

## The first day whose result arrived and was not shown yet, "" when there is none.
static func news(game) -> String:
	if not game.shell.settings.has_section(LATER): return ""
	for id in game.shell.settings.get_section_keys(LATER): if arrived(pending(game,id)) and not pending(game,id).get("shown",false): return id
	return ""

## #1824: the result that was held back, beside what the player expected.
static func show_arrival(game, id: String) -> void:
	var spanish: bool=L.spanish()
	var kept: Dictionary=pending(game,id)
	var picks: Array=kept.picks.map(func(pick): return int(pick))
	var role: Dictionary=RoleDay.roles()[id]
	var ctx: Dictionary={"game":game,"id":id,"picks":picks,"version":int(kept.get("version",0)),"role":role,"dilemma":false,"job":{},"day":RoleDay.play(id,picks,spanish,{},int(kept.get("version",0)))}
	var expected: Array=Journal.notes("expect/"+id) if kept.get("expects",false) else []
	var lines: Array=[L.f("On %s you played this day. One result was not known then. This is how it ended.",[kept.day])]
	lines.append(harm(ctx))
	lines.append("\n".join(withheld(ctx).map(func(goal): return L.f("Met: %s" if goal.met else "Not met: %s",[goal.text]))))
	lines.append(ctx.day.later)
	lines.append(L.t("You wrote nothing about what you expected.") if expected.is_empty() else L.t("What you expected")+"\n"+expected[0].text)
	lines.append(course(ctx))
	kept.shown=true
	game.shell.settings.set_value(LATER,id,kept)
	best(game,id,ctx.day.goals.filter(func(goal): return goal.met).size())
	Days.way_out(game,L.t("All role days"),func(): Days.show_list(game))
	begin(ctx,lines)
	game.report_link(L.t("Play the day again"),func(): Days.show_day(game,id,[]))
	game.report_link(L.t("All role days"),func(): game.inspector_history.up(game,"ROLE DAYS",func(): Days.show_list(game)))
	finish(ctx,func(): show_arrival(game,id))
