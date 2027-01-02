extends RefCounted
## #452: the shared role-day screen. Any role in role-days.json that lists `moments` appears here; the day itself is
## RoleDay.play() over the one simulation, so this file only shows it and remembers the picks of the visit.

const L=preload("res://game/ui/localization.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const Portrait=preload("res://game/ui/floor_hud.gd").CrewPortrait
const Reviews=preload("res://game/sim/review_register.gd")
const DayPack=preload("res://game/sim/role_day_pack.gd")
const WorkCase=preload("res://game/sim/work_case.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")
const Place=preload("res://game/sim/lesson_place.gd")
const Own=preload("res://game/ui/role_day_own.gd")
const HardScene=preload("res://game/ui/hard_scene.gd")
const Clock=preload("res://game/ui/role_day_clock.gd")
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

## The pages after the last choice; loaded when needed, because they lead back here.
static func after():
	return load("res://game/ui/role_day_end.gd")

static func show_list(game) -> void:
	var news: String=after().news(game)
	if not news.is_empty(): # once; afterwards it opens from the day itself
		after().show_arrival(game,news)
		return
	game.clear_report_links()
	game.session_panels.set_report_style("ROLE DAYS")
	game.session_panels.directory=true
	game.session_panels.other_floor=true
	game.report_link(L.t("Your career")+" · "+L.t("four jobs in one company"),func(): game.inspector_history.step(game,"ROLE DAYS",func(): show_list(game),func(): load("res://game/ui/career_ui.gd").show_career(game)))
	game.report_link(L.t("Days without a question")+" · "+L.t("you say what the problem or the goal is"),func(): game.inspector_history.step(game,"ROLE DAYS",func(): show_list(game),func(): show_cases(game)))
	var roles: Dictionary=RoleDay.roles()
	for area in AREAS:
		var ids: Array=playable(roles,area)
		if ids.is_empty(): continue
		game.report_link(L.t(area[0])+" · "+L.f("%d played of %d",[ids.filter(func(id): return game.shell.settings.has_section_key(SECTION,id)).size(),ids.size()]),func(): game.inspector_history.step(game,"ROLE DAYS",func(): show_list(game),func(): show_area(game,area)))
	game.report_text.text=L.t("Role days (draft, not reviewed)")
	game.open_detail_report()

## #1812: a refused file says why and opens nothing.
static func open_assessed(game, area: Array, file: Dictionary) -> void:
	var found: Dictionary=file if file.has("error") else DayPack.parse(str(file.get("text","")))
	if found.has("error"): game.set_status(L.f(found.error,[found.detail]) if found.has("detail") else L.t(found.error))
	else: game.inspector_history.step(game,"ROLE AREA",func(): show_area(game,area),func(): show_start(game,found.id))

## #1816: which kind of day this is, at its start, while it is played and in its result.
static func kind(id: String) -> String:
	return L.t("assessed day" if RoleDay.assessed.has(id) else "practice day")

## The line under every page of a day.
static func foot(id: String) -> String:
	return kind(id).left(1).to_upper()+kind(id).substr(1)+". "+checked(id)

## #1488: who checked this day, from the review register; an assessed day comes from a file and is never in it.
static func checked(id: String) -> String:
	return Reviews.line("role_day/"+id,{} if RoleDay.assessed.has(id) else RoleDay.roles().get(id,{}),L.t("No person who does this job has checked this day."))

## What the day is judged by. In an open case it can be the player's to agree with the others first (#1570).
static func goals_text(role: Dictionary) -> String:
	return L.t("Your goals for the day")+"\n"+(RoleDay.text(role.play_goals_open,L.spanish()) if role.has("play_goals_open") else bullets(role.play_goals.map(func(goal): return RoleDay.text(goal.text,L.spanish()))))

static func goals_known(id: String) -> bool:
	return not RoleDay.assessed.has(id) or RoleDay.assessed[id].goals_shown

## What the day is about, in the card of a job: the end of its question, as many whole sentences as fit three lines.
static func hook(question: String) -> String:
	var parts: PackedStringArray=question.split(". ")
	var short: String=parts[-1]
	for index in range(parts.size()-2,-1,-1):
		if parts[index].length()+short.length()>105: break
		short=parts[index]+". "+short
	return short

static func card(game, id: String, role: Dictionary, back: Callable) -> void:
	var words: String=RoleDay.text(role.title,L.spanish()).to_upper()+"\n"+hook(RoleDay.text(role.get("play_question",role.question),L.spanish()))
	if game.shell.settings.has_section_key(SECTION,id): words+="\n"+L.f("Your best: %d of %d goals.",[int(game.shell.settings.get_value(SECTION,id,0)),role.play_goals.size()])
	game.report_link(words,func(): game.inspector_history.step(game,"ROLE AREA",back,func(): show_start(game,id)))

## Epic #1493: the days on which nobody tells the player what the problem or the goal is.
static func show_cases(game) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("ROLE DAYS")
	game.session_panels.directory=true
	game.session_panels.other_floor=true
	for id in RoleDay.open_cases(): card(game,id,RoleDay.open_cases()[id],func(): show_cases(game))
	game.report_link(L.t("A case from your own work"),func(): game.inspector_history.step(game,"ROLE AREA",func(): show_cases(game),func(): load("res://game/ui/work_case_ui.gd").show_form(game))) # #1681
	game.report_link(L.t("All role days"),func(): game.inspector_history.up(game,"ROLE DAYS",func(): show_list(game)))
	game.report_text.text=L.t("Days without a question")
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()

static func show_area(game, area: Array) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("ROLE DAYS")
	game.session_panels.directory=true
	game.session_panels.other_floor=true
	var roles: Dictionary=RoleDay.roles()
	for id in playable(roles,area):
		card(game,id,roles[id],func(): show_area(game,area))
	game.report_link(L.t("Open an assessed day from a trainer's file…"),func(): Exchange.open_json(game,DayPack.Pack.MAX_BYTES,func(file: Dictionary): open_assessed(game,area,file)))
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

## Out of a painful scene: to the list it was opened from, or where Back leads.
static func leave(game, back: Callable) -> Callable:
	return back if back.is_valid() else func(): game.inspector_history.back(game)

static func bullets(lines: Array) -> String:
	return "\n".join(lines.map(func(line): return "• "+str(line)))

## #1689: the decisions of a day that was stopped, {} when there are none. A career lays `setup` over its days.
static func place(key: String, id: String, setup: Dictionary={}) -> Dictionary:
	return Place.at(key,[RoleDay.entry_for(id),setup])

static func go_on_link(game, kept: Dictionary, role: Dictionary, show: Callable) -> Button:
	return game.report_link(L.f("Go on with decision %d of %d",[kept.picks.size()+1,RoleDay.followed(role.duplicate(true),kept.picks).moments.size()]),func():
		show.call())

## The first page of a day (T-071): the question, what the day is judged by, and who does what in this company.
static func show_start(game, id: String) -> void:
	var spanish: bool=L.spanish()
	var role: Dictionary=RoleDay.entry_for(id)
	way_out(game,L.t("All role days"),func(): show_list(game))
	game.clear_report_links()
	game.session_panels.set_report_style("ROLE DAYS")
	game.session_panels.directory=true
	game.session_panels.other_floor=true
	game.session_panels.report_header.text=heading(role,0,id)
	game.report_text.text="\n\n".join([RoleDay.text(role.get("play_question",role.question),spanish),
		goals_text(role) if goals_known(id) else L.t("The goals of this assessed day are shown with your result."),
		L.t("This is an assessed day from a trainer's file. Your result is kept as assessed in your learner record.") if RoleDay.assessed.has(id) else L.t("This is a practice day. Its answers are public, and it is never kept as assessed."),
		L.t("Every day has a company of its own. The faces are the ones you know, but here they may do another job."),
		checked(id)])
	var kept: Dictionary=after().pending(game,id)
	if not kept.is_empty() and not after().arrived(kept): game.report_text.text+="\n\n"+L.t("One result of your last try is still to come. Look again on another day.")
	game.report_text.set_meta("story",true)
	var start: Button=game.report_link(L.t("Start the day"),func(): show_day(game,id,[]))
	var stopped: Dictionary=place("role_day/"+id,id)
	if not stopped.is_empty(): start=go_on_link(game,stopped,role,func(): show_day(game,id,stopped.picks,Callable(),"",{},int(stopped.version)))
	if after().arrived(kept): game.report_link(L.t("How your last try ended"),func(): after().show_arrival(game,id))
	if Clock.offered(id): game.report_link(L.t("Play against a running clock (optional)"),func(): Clock.show_offer(game,id))
	var count: int=RoleDay.versions(role) # none for an assessed day
	if count>0: # #1813: the day as written comes first for everybody; a version is a choice, by a number that can be told to others
		var number: LineEdit=ProjectPanel.add_input(game.report_links,"Version",L.f("This day has %d versions in which some facts are different. Enter a number from 1 to %d; the same number is always the same day.",[count,count]))
		number.text="1"
		var open_version=func():
			if number.text.is_valid_int() and int(number.text)>=1 and int(number.text)<=count: show_day(game,id,[],Callable(),"",{},int(number.text))
			else: game.set_status(L.f("Enter a number from 1 to %d.",[count]))
		number.text_submitted.connect(func(_text): open_version.call())
		game.report_link(L.t("Play this version"),open_version)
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

## #1678: what the learner's company wrote about a decision, for the page after the answer. An assessed day comes from a file with an
## id of its own, which no note can name, so its pages never show one.
static func company_notes(id: String, role: Dictionary, picks: Array, at: int) -> Array:
	return DayPack.Pack.notes_after(id,at,role.moments[at],int(picks[at])).map(func(note): return "\n".join([L.f("Your company's own text on decision %d. The game did not write it and has not checked it.",[at+1]),note.text,L.t("From the pack:")+" "+note.pack]))

## Cards of their own and not part of the story, whose words are translated line by line: a company's text stays as typed.
static func show_company(parent: Control, game, notes: Array) -> void:
	for words in notes: game.session_panels.note(parent,words,UiTheme.BUTTER_TINT).name="CompanyNote"
	if not notes.is_empty(): parent.show()

static var checks: Dictionary={} # decision -> the line a second source gave there (#1593); one for each decision of the visit

## One figure at each decision can be compared with a second source. Every figure that may ever fail has the button, so the
## button does not say which one does.
static func offer_check(parent: Control, game, day: Dictionary, at: int) -> Control:
	var box:=VBoxContainer.new()
	box.name="SecondSource"
	parent.add_child(box)
	var said:=func(line: String): game.session_panels.note(box,line).name="Finding"
	if checks.has(at): said.call(checks[at].line)
	else:
		game.session_panels.note(box,L.t("There is time to check one figure at another source before you decide."))
		for row in day.sources:
			var ask:=Button.new()
			ask.text=L.f("Check: %s",[row.label])
			ask.custom_minimum_size.y=UiTheme.TARGET
			ask.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			box.add_child(ask)
			ask.pressed.connect(func():
				checks[at]={"fact":row.id,"line":L.f("%s says: %s",[row.source,seen(str(row.value))])}
				for child in box.get_children(): child.queue_free()
				said.call(checks[at].line)
				parent.get_node("Fold").grab_focus()) # the button that had the focus is gone
	return box

static var unfolded: bool=false # once opened, the figures stay open from decision to decision

## What a player may look up while deciding stands folded under the choices, so that the page is the story (T-070).
static func fold(parent: Control, game, body: String, title: String, more: Control=null) -> void:
	var toggle:=Button.new()
	toggle.name="Fold"
	toggle.toggle_mode=true
	toggle.custom_minimum_size.y=UiTheme.TARGET
	parent.add_child(toggle)
	var note: Label=game.session_panels.note(parent,body)
	if more!=null: parent.move_child(more,-1)
	var set_open=func(open: bool):
		unfolded=open
		note.visible=open
		if more!=null: more.visible=open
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
## A case that a player wrote is not kept: the record can be exported, and the title could name somebody (#1681).
static func keep(game, id: String, picks: Array, dilemma: bool, carried: Dictionary={}, version: int=0) -> void:
	if RoleDay.written.has(id): return
	var role: Dictionary=RoleDay.entry_for(id)
	var day: Dictionary={} if dilemma else RoleDay.play(id,picks,false,carried,version)
	var goals: Array=day.get("goals",[])
	var later: int=goals.filter(func(goal): return not goal.later.is_empty()).size() if carried.is_empty() and not RoleDay.assessed.has(id) else 0
	var met: int=goals.filter(func(goal): return goal.met and (later==0 or goal.later.is_empty())).size()
	var result: String="finished" if dilemma else "%d of %d goals met" % [met,goals.size()] if later==0 else "%d of %d goals met, %d known later" % [met,goals.size(),later]
	var extra: Dictionary={} if version==0 else {"version":version}
	if not dilemma: extra.use="assessed" if RoleDay.assessed.has(id) else "practice"
	var reasons: Array=day.get("reasons",[])
	if not reasons.is_empty(): extra.reasoning="%d of %d checks of reasoning" % [reasons.filter(func(reason): return reason.met).size(),reasons.size()]
	RoleDay.followed(role,picks)
	for index in picks.size(): if role.moments[index].has("quiet"): extra.noticed=Own.noticed(role.moments[index],int(picks[index])) # #1568
	var problem: String=LearnerRecord.keep_lesson("dilemma" if dilemma else "role_day",id,RoleDay.text(role.title,false),result,extra)
	if not problem.is_empty(): game.set_status(L.t(problem))

static func heading(role: Dictionary, version: int, id: String) -> String:
	return (RoleDay.text(role.title,L.spanish())+(" · "+kind(id) if RoleDay.assessed.has(id) else "")+("" if version==0 else " · "+L.f("version %d",[version]))).to_upper()

## `back` leads to the case files for a dilemma (#541), which plays the same way but has no goals, no score and no best.
## In a career (#540) `job` holds what the player brings along, what to do with the finished day, and the way back.
## Only the pages of the same play pass `warned`, so every door into a painful scene shows its warning first (#1641).
static func show_day(game, id: String, picks: Array, back: Callable=Callable(), home: String="All dilemmas", job: Dictionary={}, version: int=0, warned: bool=false) -> void:
	var spanish: bool=L.spanish()
	var dilemma: bool=back.is_valid()
	var role: Dictionary=RoleDay.followed(RoleDay.entry_for(id),picks)
	var show_again: Callable=func(): show_day(game,id,picks,back,home,job,version,true)
	var key: String=("dilemma/" if dilemma else "role_day/" if job.is_empty() else "career/")+id
	if job.is_empty(): way_out(game,L.t(home if dilemma else "All role days"),back if dilemma else func(): show_list(game))
	else: way_out(game,L.t("Your career"),job.back)
	if role.has("warning") and not warned: return HardScene.warn(game,RoleDay.entry_for(id),picks,func(from: Array): show_day(game,id,from,back,home,job,version,true),leave(game,back))
	var stopped: Dictionary=place(key,id,job.get("setup",{}))
	Own.enter(id,picks,stopped.get("asked",[]))
	var clock: Dictionary=Clock.of(picks,stopped) if job.is_empty() and not dilemma and version==0 and Clock.offered(id) else {}
	var day: Dictionary=RoleDay.play(id,picks,spanish,job.get("setup",{}),version,clock.get("late",[]))
	if day.done: Place.drop(key)
	elif not picks.is_empty():
		Own.kept=Own.visit
		var unsaved: String=Place.keep(key,[RoleDay.entry_for(id),job.get("setup",{})],{"picks":picks,"version":version}.merged({} if Own.visit.asked.is_empty() else {"asked":Own.visit.asked}).merged({} if clock.is_empty() else {"clock":{"wpm":clock.wpm,"late":clock.late}}))
		if not unsaved.is_empty(): game.set_status(L.t(unsaved))
	if day.done:
		after().open({"game":game,"id":id,"picks":picks,"back":back,"home":home,"job":job,"version":version,"day":day,"role":role,"dilemma":dilemma,"own":Own.visit.said,"asked":Own.visit.asked}.merged({} if clock.is_empty() else {"waited":range(picks.size()).map(func(at): return RoleDay.waited(role,clock.late,at))}))
		return
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILE" if dilemma else "ROLE DAYS")
	game.session_panels.other_floor=true
	game.session_panels.directory=true # the story first and as wide as the page, the choices under it
	var told=func(title: String, entries: Array) -> String: return "" if entries.is_empty() else L.t(title)+"\n"+bullets(entries.map(func(line): return L.dynamic(str(line),true)))
	if picks.is_empty(): checks={}
	var lines: Array=[]
	var before: int=0 if day.marks.is_empty() else int(day.marks[-1])
	var latest: String=told.call("What happened",day.log.slice(before))
	var below: Array=[] # what can wait is folded away under the choices
	var named: Array=[]
	var company: Array=[] if picks.is_empty() else company_notes(id,role,picks,picks.size()-1)
	if RoleDay.written.has(id): lines.append(L.t(WorkCase.MARK))
	elif dilemma: lines.append(L.t("This dilemma is a draft made by an AI tool. Nobody has reviewed it."))
	game.session_panels.report_header.text=L.f("%s · decision %d of %d",[heading(role,version,id),picks.size()+1,RoleDay.followed(RoleDay.entry_for(id),picks+[0]).moments.size()]).to_upper()
	if version>0 and picks.is_empty(): lines.append(L.f("This is version %d of the day. Some facts differ from the day as it was written.",[version]))
	if picks.is_empty(): lines.append(RoleDay.text(role.get("play_question",role.question),spanish))
	lines.append(latest)
	lines.append(day.prompt)
	var waits: bool=Own.waits(role,picks.size()) # #1549: the learner's own words come before the answers
	lines.append(Own.heard(role.moments[picks.size()]))
	if not waits: lines.append(Own.beside(role,picks.size()))
	var page_words: String=latest+day.prompt+("" if waits else "".join(day.options))
	named=role.get("cast",{}).keys().filter(func(person): return page_words.contains(person))
	if not dilemma and goals_known(id): below.append(goals_text(role))
	below.append("  |  ".join(day.view.sees.map(func(row): return "%s: %s" % [row.label,seen(str(row.value))])))
	below.append(told.call("Not yours to see",day.view.hidden.map(func(row): return row.why)))
	below.append(told.call("Earlier",day.log.slice(0,before)))
	var choose: Callable=func(choice: int):
		Clock.take(clock,picks.size())
		Own.again(func(): show_day(game,id,picks+[choice],back,home,job,version,true))
		if picks.size()+1==role.moments.size(): keep(game,id,picks+[choice],dilemma,job.get("setup",{}),version)
	if waits: Own.ask(game,id,role,picks.size(),show_again)
	for index in 0 if waits else day.options.size():
		var choice: int=index
		if not role.moments[picks.size()].options[index].has("join"): game.report_link(day.options[index],func(): choose.call(choice))
	Own.offer_crew(game,id,role,picks.size(),show_again)
	if not waits:
		Own.offer_join(game,id,role.moments[picks.size()],day.prompt,choose,show_again)
		Own.offer_copy(game,picks.size())
	if role.has("warning"): HardScene.ways_out(game,leave(game,back),func(): Own.again(show_again))
	var page=func(parts: Array) -> String: return "\n\n".join(parts.filter(func(part): return not part.is_empty()))
	game.report_text.text=page.call(lines)
	game.inspector_history.guard("" if picks.is_empty() or role.has("warning") else ("Leave this dilemma?" if dilemma else "Leave this day?")) # T-022
	var under: Control=game.session_panels.story # the foot of the page; the next page hides it
	game.session_panels.empty_panel(under)
	if not page.call(below).is_empty(): fold(under,game,page.call(below),L.t("Figures and what happened earlier" if dilemma else "Goals, figures and what happened earlier"),null if day.sources.is_empty() else offer_check(under,game,day,picks.size()))
	if not dilemma: game.session_panels.note(under,foot(id))
	under.show()
	var timed: Label=null if clock.is_empty() or waits else Clock.start(under,game,clock,id,role,picks,day,page.call(lines+company+day.options+below))
	game.report_text.set_meta("story",true) # read before choosing, so a small window never folds it away
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()
	if timed!=null: game.session_panels.pin_report_action(timed.button)
	show_company(game.session_panels.briefing,game,company)
	if UiTheme.window_pixels(game.get_window()).y>=480: show_people(game,role.get("cast",{}),named) # on a phone the first choice comes before the faces
