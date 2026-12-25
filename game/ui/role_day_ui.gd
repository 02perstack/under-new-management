extends RefCounted
## #452: the shared role-day screen. Any role in role-days.json that lists `moments` appears here; the day itself is
## RoleDay.play() over the one simulation, so this file only shows it and remembers the picks of the visit.

const L=preload("res://game/ui/localization.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const Portrait=preload("res://game/ui/floor_hud.gd").CrewPortrait
const SECTION="role_days" # the best result of each role, kept with the player's settings

## The five areas of the business, each with its jobs from the first rung up. Every playable role belongs to exactly one.
const AREAS=[
	["On the shop floor",["new_starter","production_operator","apprentice_tradesperson","maintenance_technician","quality_inspector","storeperson","dispatch_coordinator","worker_safety_representative","team_leader","shift_supervisor"]],
	["Planning and engineering",["production_planner","process_engineer","continuous_improvement_lead","product_design_engineer","project_manager","systems_manager"]],
	["Customers and suppliers",["customer_service_officer","sales_representative","estimator","procurement_officer","commercial_manager","supply_chain_manager"]],
	["Money, people and environment",["accounts_officer","finance_controller","internal_auditor","people_adviser","environmental_officer","safety_adviser","safety_consultant"]],
	["Running the business",["small_business_owner","department_manager","warehouse_manager","maintenance_manager","quality_manager","plant_manager","operations_director","chief_people_officer","chief_commercial_officer","chief_technology_officer","chief_financial_officer","chief_executive_officer","board_director"]]]

static func playable(roles: Dictionary, area: Array) -> Array:
	return area[1].filter(func(id): return roles.has(id) and roles[id].has("moments"))

static func show_list(game) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("ROLE DAYS")
	game.session_panels.directory=true
	game.session_panels.other_floor=true
	game.report_link(L.t("Your career")+"\n"+L.t("From one job to the next in one company. What you did before comes back to you."),func(): game.inspector_history.step(game,"ROLE DAYS",func(): show_list(game),func(): load("res://game/ui/career_ui.gd").show_career(game)))
	var roles: Dictionary=RoleDay.roles()
	for area in AREAS:
		var ids: Array=playable(roles,area)
		if ids.is_empty(): continue
		game.report_link(L.t(area[0])+" · "+L.f("%d played of %d",[ids.filter(func(id): return game.shell.settings.has_section_key(SECTION,id)).size(),ids.size()]),func(): game.inspector_history.step(game,"ROLE DAYS",func(): show_list(game),func(): show_area(game,area)))
	game.report_text.text=L.t("Role days (draft, not reviewed)")+"\n\n"+L.t("One working day in one job, on the same business simulation. You choose, and see what your choices caused.")
	game.open_detail_report()

## What the day is about, in the card of a job: the end of its question, as many whole sentences as fit three lines.
static func hook(question: String) -> String:
	var parts: PackedStringArray=question.split(". ")
	var short: String=parts[-1]
	for index in range(parts.size()-2,-1,-1):
		if parts[index].length()+short.length()>105: break
		short=parts[index]+". "+short
	return short

static func show_area(game, area: Array) -> void:
	var spanish: bool=L.spanish()
	game.clear_report_links()
	game.session_panels.set_report_style("ROLE DAYS")
	game.session_panels.directory=true
	game.session_panels.other_floor=true
	var roles: Dictionary=RoleDay.roles()
	for id in playable(roles,area):
		var role: Dictionary=roles[id]
		var card: String=RoleDay.text(role.title,spanish).to_upper()+"\n"+hook(RoleDay.text(role.get("play_question",role.question),spanish))
		if game.shell.settings.has_section_key(SECTION,id): card+="\n"+L.f("Your best: %d of %d goals.",[int(game.shell.settings.get_value(SECTION,id,0)),role.play_goals.size()])
		game.report_link(card,func(): game.inspector_history.step(game,"ROLE AREA",func(): show_area(game,area),func(): show_start(game,id)))
	game.report_link(L.t("All role days"),func(): game.inspector_history.up(game,"ROLE DAYS",func(): show_list(game)))
	game.report_text.text=L.t(area[0])
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()

## The corner button and Escape lead out of a day, so that leaving never looks like one more answer (T-070). A day opened
## from its list already goes back there.
static func way_out(game, caption: String, to: Callable) -> void:
	var from: String=game.inspector_history.entries.back().get("page","") if game.inspector_history.has_entries(game) else ""
	if from=="ROLE AREA": return
	if from not in ["DILEMMAS","CAREER"]:
		if game.inspector_history.has_entries(game) and game.inspector_history.entries.back().get("caption","")==caption: return
		game.inspector_history.push(game,to)
	game.inspector_history.entries.back().caption=caption

static func bullets(lines: Array) -> String:
	return "\n".join(lines.map(func(line): return "• "+str(line)))

## The first page of a day (T-071): the question, what the day is judged by, and who does what in this company.
static func show_start(game, id: String) -> void:
	var spanish: bool=L.spanish()
	var role: Dictionary=RoleDay.roles()[id]
	way_out(game,L.t("All role days"),func(): show_list(game))
	game.clear_report_links()
	game.session_panels.set_report_style("ROLE DAYS")
	game.session_panels.directory=true
	game.session_panels.other_floor=true
	game.session_panels.report_header.text=RoleDay.text(role.title,spanish).to_upper()
	game.report_text.text="\n\n".join([RoleDay.text(role.get("play_question",role.question),spanish),
		L.t("Your goals for the day")+"\n"+bullets(role.play_goals.map(func(goal): return RoleDay.text(goal.text,spanish))),
		L.t("Every day has a company of its own. The faces are the ones you know, but here they may do another job."),
		L.t("No person who does this job has checked this day.")])
	game.report_text.set_meta("story",true)
	var start: Button=game.report_link(L.t("Start the day"),func(): show_day(game,id,[]))
	game.open_detail_report()
	game.session_panels.pin_report_action(start) # above the text, which in Spanish fills a small window
	show_people(game,role.cast,role.cast.keys())

static var crew: Array=[] # the four people as they look on the first floor

## The faces of these people above the story, each with their job in this company (T-072, T-073).
static func show_people(game, jobs: Dictionary, names: Array) -> void:
	if names.is_empty(): return
	if crew.is_empty(): crew=RoleDay.Model.new().s.workers
	var row:=HFlowContainer.new()
	row.name="People"
	row.add_theme_constant_override("h_separation",18)
	for person in crew.filter(func(worker): return worker.name in names):
		var card:=HBoxContainer.new()
		var face:=Portrait.new()
		face.custom_minimum_size=Vector2(52,52)
		face.present(person)
		card.add_child(face)
		var words:=Label.new()
		words.text="%s\n%s" % [person.name,RoleDay.text(jobs[person.name],L.spanish())]
		words.add_theme_color_override("font_color",UiTheme.INK)
		card.add_child(words)
		row.add_child(card)
	game.session_panels.briefing.add_child(row)
	game.session_panels.briefing.show()

static var unfolded: bool=false # once opened, the figures stay open from decision to decision

## What a player may look up while deciding stands folded under the choices, so that the page is the story (T-070).
static func fold(parent: Control, game, body: String, title: String) -> void:
	var toggle:=Button.new()
	toggle.name="Fold"
	toggle.toggle_mode=true
	toggle.custom_minimum_size.y=UiTheme.TARGET
	parent.add_child(toggle)
	var note: Label=game.session_panels.note(parent,body)
	var set_open=func(open: bool):
		unfolded=open
		note.visible=open
		toggle.text=("- " if open else "+ ")+title
	toggle.toggled.connect(set_open)
	toggle.set_pressed_no_signal(unfolded)
	set_open.call(unfolded)

## A seen value in the player's language; a list of machines is translated name by name.
static func seen(value: String) -> String:
	if value.is_empty(): return "—"
	var whole: String=L.dynamic(value,true) # the day's own minutes, as its story tells them
	return whole if whole!=value else ", ".join(Array(value.split(", ")).map(func(part): return L.dynamic(part,true)))

## A finished day goes to the learner record. A dilemma has no goals, so only that it was finished is kept.
static func keep(game, id: String, picks: Array, dilemma: bool, carried: Dictionary={}) -> void:
	var role: Dictionary=RoleDay.dilemmas()[id] if dilemma else RoleDay.roles()[id]
	var goals: Array=[] if dilemma else RoleDay.play(id,picks,false,carried).goals
	var result: String="finished" if dilemma else "%d of %d goals met" % [goals.filter(func(goal): return goal.met).size(),goals.size()]
	var problem: String=LearnerRecord.keep_lesson("dilemma" if dilemma else "role_day",id,RoleDay.text(role.title,false),result)
	if not problem.is_empty(): game.set_status(L.t(problem))

## `back` leads to the case files for a dilemma (#541), which plays the same way but has no goals, no score and no best.
## In a career (#540) `job` holds what the player brings along, what to do with the finished day, and the way back.
static func show_day(game, id: String, picks: Array, back: Callable=Callable(), home: String="All dilemmas", job: Dictionary={}) -> void:
	var spanish: bool=L.spanish()
	var dilemma: bool=back.is_valid()
	var role: Dictionary=RoleDay.dilemmas()[id] if dilemma else RoleDay.roles()[id]
	var day: Dictionary=RoleDay.play(id,picks,spanish,job.get("setup",{}))
	if job.is_empty(): way_out(game,L.t(home if dilemma else "All role days"),back if dilemma else func(): show_list(game))
	else: way_out(game,L.t("Your career"),job.back)
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILE" if dilemma else "ROLE DAYS")
	game.session_panels.other_floor=true
	game.session_panels.directory=true # the story first and as wide as the page, the choices under it
	var told=func(title: String, entries: Array) -> String: return "" if entries.is_empty() else L.t(title)+"\n"+bullets(entries.map(func(line): return L.dynamic(str(line),true)))
	var lines: Array=[]
	var before: int=0 if day.marks.is_empty() else int(day.marks[-1])
	var latest: String=told.call("What happened",day.log.slice(before))
	var below: Array=[] # what can wait is folded away under the choices
	var named: Array=[]
	if dilemma: lines.append(L.t("This dilemma is a draft. Nobody has reviewed it."))
	if not day.done:
		game.session_panels.report_header.text=L.f("%s · decision %d of %d",[RoleDay.text(role.title,spanish),picks.size()+1,role.moments.size()]).to_upper()
		if picks.is_empty(): lines.append(RoleDay.text(role.get("play_question",role.question),spanish))
		lines.append(latest)
		lines.append(day.prompt)
		var page_words: String=latest+day.prompt+"".join(day.options)
		named=role.get("cast",{}).keys().filter(func(person): return page_words.contains(person))
		if not dilemma: below.append(L.t("Your goals for the day")+"\n"+bullets(role.play_goals.map(func(goal): return RoleDay.text(goal.text,spanish))))
		below.append("  |  ".join(day.view.sees.map(func(row): return "%s: %s" % [row.label,seen(str(row.value))])))
		below.append(told.call("Not yours to see",day.view.hidden.map(func(row): return row.why)))
		below.append(told.call("Earlier",day.log.slice(0,before)))
		for index in day.options.size():
			var choice: int=index
			game.report_link(day.options[index],func():
				show_day(game,id,picks+[choice],back,home,job)
				if picks.size()+1==role.moments.size(): keep(game,id,picks+[choice],dilemma,job.get("setup",{})))
	elif not job.is_empty():
		job.done.call(picks,day)
		lines.append(L.f("Goals met: %d of %d.",[day.goals.filter(func(goal): return goal.met).size(),day.goals.size()]))
	elif not dilemma:
		var met: int=day.goals.filter(func(goal): return goal.met).size()
		var settings: ConfigFile=game.shell.settings
		var best: int=maxi(met,int(settings.get_value(SECTION,id,0)))
		settings.set_value(SECTION,id,best)
		game.shell.store_settings()
		lines.append(L.f("Goals met: %d of %d. Your best: %d.",[met,day.goals.size(),best]))
	if day.done:
		game.session_panels.report_header.text=RoleDay.text(role.title,spanish).to_upper()
		lines.append(day.debrief) # the explanation is the lesson, so it comes before the list of what was picked (T-074)
		if not dilemma: lines.append("\n".join(day.goals.map(func(goal): return L.f("Met: %s" if goal.met else "Not met: %s",[goal.text]))))
		var course: Array=["" if day.marks[0]==0 else "\n".join(day.log.slice(0,day.marks[0]).map(func(line): return "• "+L.dynamic(line,true)))] # each choice with what followed it: cause beside effect
		for index in picks.size():
			var news: Array=day.log.slice(day.marks[index],day.marks[index+1] if index+1<picks.size() else day.log.size())
			course.append("\n".join([str(index+1)+". "+RoleDay.text(role.moments[index].options[picks[index]].text,spanish)]+news.map(func(line): return "   → "+L.dynamic(line,true))))
		lines.append("\n".join([L.t("Your choices, and what followed")]+course.filter(func(part): return not part.is_empty())))
		# T-037: the figures can reward a lie, so the page asks before anybody closes it.
		if dilemma: lines.append("\n".join([L.t("Talk about it"),"1. "+L.t("Who pays for this choice, and do they know it yet?"),"2. "+L.t("The figures may look good. Would you choose the same if everybody could read how you got them?")]))
		lines.append(L.t("Trade-offs")+"\n"+"\n".join(day.tradeoffs.map(func(row): return "%s\n  + %s\n  − %s" % [row.choice,row.gain,row.cost])))
		if job.is_empty(): game.report_link(L.t("Play the day again"),func(): show_day(game,id,[],back,home))
		if not job.is_empty(): game.report_link(L.t("Your career"),func(): game.inspector_history.up(game,"CAREER",job.back))
		elif dilemma: game.report_link(L.t(home),back)
		else: game.report_link(L.t("All role days"),func(): game.inspector_history.up(game,"ROLE DAYS",func(): show_list(game)))
	var page=func(parts: Array) -> String: return "\n\n".join(parts.filter(func(part): return not part.is_empty()))
	game.report_text.text=page.call(lines)
	game.inspector_history.guard("" if day.done or picks.is_empty() else ("Leave this dilemma?" if dilemma else "Leave this day?")) # T-022
	var under: Control=game.session_panels.story # the foot of the page; the next page hides it
	game.session_panels.empty_panel(under)
	if not page.call(below).is_empty(): fold(under,game,page.call(below),L.t("Figures and what happened earlier" if dilemma else "Goals, figures and what happened earlier"))
	if not dilemma: game.session_panels.note(under,L.t("No person who does this job has checked this day."))
	under.show()
	game.report_text.set_meta("story",true) # read before choosing, so a small window never folds it away
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()
	if UiTheme.window_pixels(game.get_window()).y>=480: show_people(game,role.get("cast",{}),named) # on a phone the first choice comes before the faces
