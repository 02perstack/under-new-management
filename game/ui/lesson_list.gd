extends RefCounted
## The list of method lessons (docs/planning/design-review-2026-12.md no. 8): the draft notice once at the top, a first
## lesson for the player's job, then topics that fold. A lesson's own page keeps its label (docs/REVIEW_POLICY.md).
const L=preload("res://game/ui/localization.gd")
const Text=preload("res://game/sim/module_text.gd")
const Module=preload("res://game/sim/method_module.gd")
const Modules=preload("res://game/sim/method_modules.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const JournalUi=preload("res://game/ui/practice_journal_ui.gd")
const FollowUp=preload("res://game/ui/follow_up_ui.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const RoleDayUi=preload("res://game/ui/role_day_ui.gd")
const Player=preload("res://game/ui/module_player.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const PASSED="passed" # the journal keeps this day beside the days of the scenarios, so a new factory still knows it

## Each topic with its method ids or whole families of them (docs/planning/method-tiers.md). A full id wins over its family.
const TOPICS=[
	["Flow and waste",["LE","OP"]],
	["Maintenance",["MA","HP9"]],
	["Quality",["QU","ST","DA","HP6"]],
	["Safety",["SA","EV","HP1","HP2","HP3","HP4","HP7","HP10"]],
	["Planning, stock and warehouse",["PR","SU","WA","HP5"]],
	["Money and customers",["FI","CM","US10"]],
	["People, projects and decisions",["HP","PE","PJ","TR","EG"]],
	["Laws and rules by country",["US","AU","CA","CP"]]]

## Where each job of role_day_ui.gd begins. None of these builds on another lesson in the list.
const FIRST={
	"new_starter":"sa1-hierarchy-of-controls","production_operator":"hp9-operator-early-fault-finding","apprentice_tradesperson":"ma6-autonomous-maintenance",
	"maintenance_technician":"ma12-mtbf-mttr","quality_inspector":"hp27-problem-analysis","storeperson":"su1-reorder-eoq","dispatch_coordinator":"cm5-service-level",
	"worker_safety_representative":"sa1-hierarchy-of-controls","team_leader":"le13-takt-line-balancing","shift_supervisor":"le16-oee",
	"production_planner":"pr2-master-schedule","process_engineer":"le13-takt-line-balancing","continuous_improvement_lead":"le2-eight-wastes",
	"product_design_engineer":"pr3-bill-of-materials","project_manager":"pj1-critical-path","systems_manager":"su3-demand-forecasting",
	"customer_service_officer":"cm5-service-level","sales_representative":"fi4-break-even","estimator":"fi4-break-even","procurement_officer":"su1-reorder-eoq",
	"commercial_manager":"fi4-break-even","supply_chain_manager":"su3-demand-forecasting",
	"accounts_officer":"fi4-break-even","finance_controller":"fi4-break-even","internal_auditor":"hp12-target-gaming","people_adviser":"hop27-human-performance",
	"environmental_officer":"hp3-precursor-severity","safety_adviser":"sa2-risk-matrix","safety_consultant":"hp12-target-gaming",
	"small_business_owner":"fi4-break-even","department_manager":"le16-oee","warehouse_manager":"su1-reorder-eoq","maintenance_manager":"ma1-asset-criticality",
	"quality_manager":"qu1-control-charts","plant_manager":"hp11-safety-quality-cost-tradeoff","operations_director":"hp12-target-gaming",
	"chief_people_officer":"hp8-bad-news-up","chief_commercial_officer":"cm5-service-level","chief_technology_officer":"le16-oee",
	"chief_financial_officer":"fi4-break-even","chief_executive_officer":"hp8-bad-news-up","board_director":"sa4-human-performance-learning"}

## The lessons that match a cause the shift report names (report_insights.gd cause_kind), the first to learn first. A cause without
## a fitting lesson is left out: a missing machine is placed, not studied. A lesson that is not installed is passed over.
const FOR_CAUSE={
	"breakdown":["ma12-mtbf-mttr","hp9-operator-early-fault-finding"],"material":["su1-reorder-eoq","su3-demand-forecasting"],
	"capacity":["le13-takt-line-balancing"],"wait":["le2-eight-wastes","le13-takt-line-balancing","le19-go-and-see"],"wip":["pr11-wip-limits"]}

## T-024: what a new starter does first, before the lessons of any topic. Each stands after the lessons it builds on.
## A safety professional has not checked the choice.
const SAFETY_FIRST=["sa1-hierarchy-of-controls","sa24-machine-guarding","sa3-job-safety-analysis","sa7-energy-isolation","le2-eight-wastes"]

static var open_topics: Dictionary={} # the topics the player unfolded, until the game closes

## Every lesson a player may open: in a topic the families in the order of TOPICS, then by method number, LE2 before LE13.
static func lessons() -> Array:
	var all: Array=[]
	for id in Module.list():
		var loaded: Dictionary=Module.load_file(Module.DIR+id+".json")
		if not loaded.has("error") and loaded.module.kind!="framework_example": all.append(loaded.module) # the example is for authors
	all.sort_custom(func(a,b):
		var gap: int=family_rank(a.method_id)-family_rank(b.method_id)
		return gap<0 if gap!=0 else str(a.method_id).naturalnocasecmp_to(str(b.method_id))<0)
	return all

## The place in TOPICS: the topic times 100 plus the family in it. -1 when no topic holds the method.
static func family_rank(method_id: String) -> int:
	for wanted in [method_id,method_id.rstrip("0123456789")]:
		for i in TOPICS.size(): if wanted in TOPICS[i][1]: return i*100+TOPICS[i][1].find(wanted)
	return -1

static func topic(method_id: String) -> int:
	return floori(family_rank(method_id)/100.0)

static func short_title(m: Dictionary) -> String: return Module.plain_title(m,Player.lang())

## T-023: the one mark every list of lessons shows at its head, so that no title has to carry it.
static func badge() -> String: return L.t("Not reviewed: no qualified person has checked these lessons yet.")

## The same mark on a lesson's own page.
static func page_badge() -> String: return L.t("Not reviewed: no qualified person has checked this lesson yet.")

## The Learn page reaches the private journal only through these two, daily_habit_ui.gd and same_bench_ui.gd, so that the menu, which exports things, never reads it.
static func passed_count() -> int: return Journal.read().practised.keys().filter(func(key): return key.ends_with("/"+PASSED)).size()

static func open_journal(game) -> void: JournalUi.open(game)

## What the player did: tried in this factory, passed or last practised on this device in any factory.
static func progress(model, m: Dictionary, practised: Dictionary) -> Dictionary:
	var score: Dictionary=Rubric.evaluate(m,Modules.book(model,str(m.id)),Player.lang())
	var days: Array=practised.keys().filter(func(key): return key.begins_with(str(m.id)+"/")).map(func(key): return practised[key])
	return {"passed":score.status=="passed" or practised.has(str(m.id)+"/"+PASSED),"tried":m.scenarios.size()-score.missing.size(),"total":m.scenarios.size(),"last":"" if days.is_empty() else str(days.max())}

static func started(done: Dictionary) -> bool:
	return not done.passed and (done.tried>0 or done.last!="")

static func row_text(m: Dictionary, done: Dictionary) -> String:
	var parts: Array=[short_title(m)]
	if done.passed: parts.append(L.t("passed"))
	elif done.tried==done.total: parts.append(L.t("not passed yet"))
	elif done.tried>0: parts.append(L.f("%d of %d scenarios tried",[done.tried,done.total]))
	if done.last!="": parts.append(JournalUi.ago(done.last))
	if Module.label_for(m)!=Module.DRAFT_LABEL or Module.is_reviewed(m): parts.append(Module.review_label(m,Player.lang())) # not what the top of the list says
	return " · ".join(parts)

## The lessons in the list that this one says it builds on.
static func builds_on(m: Dictionary, all: Array) -> Array:
	var named: Array=RegEx.create_from_string("\\b[A-Z]{2}\\d+\\b").search_all(str(m.prior_knowledge.en)).map(func(found): return found.get_string())
	return all.filter(func(other): return other.method_id in named and other.id!=m.id)

## The first lesson of a job; once that is passed, the next one of its topic that builds on nothing still open, its own
## family of methods first. {} when all are passed.
static func next_lesson(job: String, all: Array, done: Dictionary) -> Dictionary:
	var first: Dictionary=all.filter(func(m): return m.id==FIRST[job])[0]
	if job=="new_starter":
		for id in SAFETY_FIRST:
			first=all.filter(func(m): return m.id==id)[0]
			if not done[id].passed: return first
	if not done[first.id].passed: return first
	var left: Array=all.filter(func(m): return topic(m.method_id)==topic(first.method_id) and not done[m.id].passed)
	var ready: Array=left.filter(func(m): return builds_on(m,all).all(func(other): return done[other.id].passed))
	var near: Array=ready.filter(func(m): return family_rank(m.method_id)==family_rank(first.method_id))
	for choice in [near,ready,left]: if not choice.is_empty(): return choice[0]
	return {}

## The picture before a row: a chevron for a topic; for a lesson, set in from the edge, a ring that is empty, half full or ticked.
static func mark(kind: String, side: int) -> Texture2D:
	var ink: String="#"+UiTheme.INK.to_html(false)
	var line: String="<path d='%s' fill='none' stroke='"+ink+"' stroke-width='3' stroke-linecap='round' stroke-linejoin='round'/>"
	if kind=="folded": return UiTheme.picture(line % "M8 4 L15 11 L8 18",Vector2i(side,side))
	if kind=="unfolded": return UiTheme.picture(line % "M4 8 L11 15 L18 8",Vector2i(side,side))
	var ring: String="<circle cx='31' cy='11' r='9' fill='#%s' stroke='%s' stroke-width='2'/>" % [(UiTheme.LEAF if kind=="passed" else UiTheme.CREAM).to_html(false),ink]
	if kind=="started": ring+="<path d='M31 2 A9 9 0 0 0 31 20 Z' fill='%s'/>" % ink
	if kind=="passed": ring+=line % "M27 11 L30 14 L35 8"
	return UiTheme.picture(ring,Vector2i(side*2,side),Vector2(44,22))

## The one lesson for a cause, {} when there is none.
static func for_cause(model, kind: String) -> Dictionary: return first_open(model,FOR_CAUSE.get(kind,[]))

## The first of these lessons that is installed and that the player has not passed, {} when there is none.
static func first_open(model, ids: Array) -> Dictionary:
	var practised: Dictionary=Journal.read().practised
	for id in ids:
		var loaded: Dictionary=Module.load_file(Module.DIR+id+".json")
		if not loaded.has("error") and not progress(model,loaded.module,practised).passed: return loaded.module
	return {}

## A finished shift offers the lesson for its cause, first among its links.
static func add_report_link(game) -> void:
	var m: Dictionary=for_cause(game.model,Insights.cause_kind(game.model)) if game.session_ended() else {}
	if m.is_empty(): return
	var link: Button=game.report_link(L.f("Lesson on this cause: %s",[short_title(m)]),func(): Player.open(game,str(m.id)))
	link.name="CauseLesson"
	link.set_meta("navigates",true)
	game.report_links.move_child(link,0)

static func show(game, opening: String="") -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("METHOD MODULES")
	game.report_text.text=L.f("%s. This holds for every lesson here, unless its row says otherwise.",[Text.pick(Module.DRAFT_LABEL,Player.lang())])
	var all: Array=lessons()
	var settings: ConfigFile=game.shell.settings
	var ctx: Dictionary={"game":game,"all":all,"rows":{},"heads":[],"job":str(settings.get_value("player","job","new_starter"))}
	if not FIRST.has(ctx.job): ctx.job="new_starter"
	ctx.resume=game.report_link("",func(): open(ctx,ctx.resume.get_meta("lesson")))
	ctx.resume.name="Continue"
	ctx.start=game.report_link("",func(): open(ctx,ctx.start.get_meta("lesson")))
	ctx.start.name="StartHere"
	job_picker(ctx)
	for i in TOPICS.size():
		var mine: Array=all.filter(func(m): return topic(m.method_id)==i)
		if mine.is_empty(): continue
		var head: Button=game.report_link("",func():
			open_topics[i]=not open_topics.get(i,false)
			fill(ctx))
		head.name="Topic%d" % i
		ctx.heads.append([head,i,mine])
		for m in mine:
			var row: Button=game.report_link("",func(): open(ctx,str(m.id)))
			row.name="Lesson_"+str(m.id)
			row.theme_type_variation="ChipButton"
			ctx.rows[m.id]=row
	if not Journal.due_actions().is_empty(): game.report_link(L.t("An agreed action is due"),func(): FollowUp.open(game)).name="ActionDue"
	if not Journal.due_checks().is_empty(): game.report_link(L.t("A sixty-day check is due"),func(): FollowUp.open(game)).name="CheckDue"
	game.report_link(L.t("My practice journal"),func(): JournalUi.open(game))
	var finger: float=UiTheme.on_screen(UiTheme.TARGET,UiTheme.window_pixels(game.get_window()))
	for link in game.report_links.get_children():
		link.alignment=HORIZONTAL_ALIGNMENT_LEFT
		link.custom_minimum_size.y=finger
	# The rows of the list of jobs are as tall as the others: text plus the space around it.
	var words: float=UiTheme.body_size(UiTheme.window_pixels(game.get_window()))*1.4
	game.report_links.get_node("JobPicker").get_popup().add_theme_constant_override("v_separation",ceili(finger-words))
	fill(ctx)
	game.open_detail_report()
	if game.session_panels.primary_action.visible: game.session_panels.primary_action.grab_focus()
	if opening!="": open(ctx,opening)

## The words, marks and folds of every row, from what the player has done now.
static func fill(ctx: Dictionary) -> void:
	if not is_instance_valid(ctx.start): return # the player left the list while a lesson was open
	var practised: Dictionary=Journal.read().practised
	var done: Dictionary={}
	for m in ctx.all: done[m.id]=progress(ctx.game.model,m,practised)
	var going: Array=ctx.all.filter(func(m): return started(done[m.id]))
	var newest: Array=going.filter(func(m): return done[m.id].last==going.map(func(other): return done[other.id].last).max())
	ctx.resume.visible=not newest.is_empty()
	if ctx.resume.visible:
		ctx.resume.text=L.f("Continue: %s",[short_title(newest[0])])
		ctx.resume.set_meta("lesson",str(newest[0].id))
	var next: Dictionary=next_lesson(ctx.job,ctx.all,done)
	ctx.start.visible=not next.is_empty() and (newest.is_empty() or next.id!=newest[0].id)
	if not next.is_empty():
		ctx.start.text=L.f("Start here: %s" if next.id==FIRST[ctx.job] else "Next: %s",[short_title(next)])
		ctx.start.set_meta("lesson",str(next.id))
	# The one next step stands above the list, in the colour of every next step, and is the first thing in focus.
	ctx.game.session_panels.clear_primary_action()
	for lead in [ctx.resume,ctx.start]:
		if not lead.visible: continue
		ctx.game.session_panels.pin_report_action(lead)
		break
	var side: int=int(UiTheme.on_screen(18.0,UiTheme.window_pixels(ctx.game.get_window())))
	for m in ctx.all:
		ctx.rows[m.id].text=row_text(m,done[m.id])
		ctx.rows[m.id].icon=mark("passed" if done[m.id].passed else ("started" if started(done[m.id]) else "new"),side)
	for entry in ctx.heads:
		var head: Button=entry[0]
		var unfolded: bool=open_topics.get(entry[1],false)
		var passed: int=entry[2].filter(func(m): return done[m.id].passed).size()
		var title: String=L.t(TOPICS[entry[1]][0])
		head.text=L.f("%s: %d of %d passed",[title,passed,entry[2].size()]) if passed>0 else L.f("%s: %d lessons",[title,entry[2].size()])
		head.icon=mark("unfolded" if unfolded else "folded",side)
		head.accessibility_name="%s. %s" % [head.text,L.t("Unfolded") if unfolded else L.t("Folded")]
		for m in entry[2]: ctx.rows[m.id].visible=unfolded
	ctx.game.session_panels.layout_report_links()

static func open(ctx: Dictionary, id: String) -> void:
	var dialog: AcceptDialog=Player.open(ctx.game,id)
	if dialog!=null: dialog.tree_exited.connect(func(): fill(ctx))

static func job_picker(ctx: Dictionary) -> void:
	var picker:=OptionButton.new()
	picker.name="JobPicker"
	picker.accessibility_name=L.t("Your job")
	var roles: Dictionary=RoleDay.roles()
	for area in RoleDayUi.AREAS:
		picker.add_separator(L.t(area[0]))
		for job in area[1]:
			if not roles.has(job): continue
			picker.add_item(RoleDay.text(roles[job].title,L.spanish()))
			picker.set_item_metadata(-1,job)
			if job==ctx.job: picker.select(picker.item_count-1)
	var name_it:=func(): picker.text=L.f("Your job: %s",[picker.get_item_text(picker.selected)])
	name_it.call()
	picker.item_selected.connect(func(index: int):
		ctx.job=str(picker.get_item_metadata(index))
		ctx.game.shell.settings.set_value("player","job",ctx.job)
		ctx.game.shell.save_settings()
		name_it.call()
		fill(ctx))
	ctx.game.report_links.add_child(picker)
