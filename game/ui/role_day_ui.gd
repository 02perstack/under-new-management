extends RefCounted
## #452: the shared role-day screen. Any role in role-days.json that lists `moments` appears here; the day itself is
## RoleDay.play() over the one simulation, so this file only shows it and remembers the picks of the visit.

const L=preload("res://game/ui/localization.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const SECTION="role_days" # the best result of each role, kept with the player's settings

## The five areas of the business, each with its jobs from the first rung up. Every playable role belongs to exactly one.
const AREAS=[
	["On the shop floor",["new_starter","production_operator","apprentice_tradesperson","maintenance_technician","quality_inspector","storeperson","dispatch_coordinator","worker_safety_representative","team_leader","shift_supervisor"]],
	["Planning and engineering",["production_planner","process_engineer","continuous_improvement_lead","product_design_engineer","project_manager","systems_manager"]],
	["Customers and suppliers",["customer_service_officer","sales_representative","estimator","procurement_officer","commercial_manager","supply_chain_manager"]],
	["Money, people and environment",["accounts_officer","finance_controller","internal_auditor","people_adviser","environmental_officer"]],
	["Running the business",["small_business_owner","department_manager","warehouse_manager","maintenance_manager","quality_manager","plant_manager","operations_director","chief_people_officer","chief_commercial_officer","chief_technology_officer","chief_financial_officer","chief_executive_officer","board_director"]]]

static func playable(roles: Dictionary, area: Array) -> Array:
	return area[1].filter(func(id): return roles.has(id) and roles[id].has("moments"))

static func show_list(game) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("ROLE DAYS")
	var roles: Dictionary=RoleDay.roles()
	var lines: Array[String]=[L.t("Role days (draft, not reviewed)")+"\n\n"+L.t("One working day in one job, on the same business simulation. You choose, and see what your choices caused.")]
	for area in AREAS:
		var ids: Array=playable(roles,area)
		if ids.is_empty(): continue
		game.report_link(L.t(area[0]),func(): show_area(game,area))
		lines.append(L.f("%s: %d played of %d",[L.t(area[0]),ids.filter(func(id): return game.shell.settings.has_section_key(SECTION,id)).size(),ids.size()]))
	game.report_text.text="\n\n".join(lines)
	game.open_detail_report()

static func show_area(game, area: Array) -> void:
	var spanish: bool=L.spanish()
	game.clear_report_links()
	game.session_panels.set_report_style("ROLE DAYS")
	var roles: Dictionary=RoleDay.roles()
	var lines: Array[String]=[L.t(area[0])]
	for id in playable(roles,area):
		var role: Dictionary=roles[id]
		game.report_link(RoleDay.text(role.title,spanish),func(): show_day(game,id,[]))
		var best: String=L.f("Your best: %d of %d goals.",[int(game.shell.settings.get_value(SECTION,id,0)),role.play_goals.size()]) if game.shell.settings.has_section_key(SECTION,id) else L.t("Not played yet.")
		lines.append("%s. %s %s" % [RoleDay.text(role.title,spanish),RoleDay.text(role.question,spanish),best])
	game.report_link(L.t("All role days"),func(): show_list(game))
	game.report_text.text="\n\n".join(lines)
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()

## A seen value in the player's language; a list of machines is translated name by name.
static func seen(value: String) -> String:
	if value.is_empty(): return "—"
	var whole: String=L.dynamic(value)
	return whole if whole!=value else ", ".join(Array(value.split(", ")).map(func(part): return L.dynamic(part)))

## `back` leads to the case files for a dilemma (#541), which plays the same way but has no goals, no score and no best.
static func show_day(game, id: String, picks: Array, back: Callable=Callable()) -> void:
	var spanish: bool=L.spanish()
	var dilemma: bool=back.is_valid()
	var role: Dictionary=RoleDay.dilemmas()[id] if dilemma else RoleDay.roles()[id]
	var day: Dictionary=RoleDay.play(id,picks,spanish)
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILE" if dilemma else "ROLE DAYS")
	var happened: String="" if day.log.is_empty() else L.t("What happened")+"\n"+"\n".join(day.log.map(func(line): return "• "+L.dynamic(line)))
	var sees: String="\n".join(day.view.sees.map(func(row): return "%s: %s" % [row.label,seen(str(row.value))]))
	var lines: Array[String]=[]
	if not day.done:
		# The question comes first: a compact window shows the first lines until Details is opened.
		lines=[day.prompt]
		if picks.is_empty(): lines.append(RoleDay.text(role.get("play_question",role.question),spanish))
		if not happened.is_empty(): lines.append(happened)
		lines.append(L.t("What you can see")+"\n"+sees)
		lines.append(L.t("Not yours to see")+"\n"+"\n".join(day.view.hidden.map(func(row): return "• "+str(row.why))))
		for index in day.options.size():
			var choice: int=index
			game.report_link(day.options[index],func(): show_day(game,id,picks+[choice],back))
	elif dilemma: lines.append(day.debrief)
	else:
		var met: int=day.goals.filter(func(goal): return goal.met).size()
		var settings: ConfigFile=game.shell.settings
		var best: int=maxi(met,int(settings.get_value(SECTION,id,0)))
		settings.set_value(SECTION,id,best)
		game.shell.store_settings()
		lines.append(L.f("Goals met: %d of %d. Your best: %d.",[met,day.goals.size(),best]))
		lines.append("\n".join(day.goals.map(func(goal): return ("[x] " if goal.met else "[ ] ")+str(goal.text))))
		lines.append(day.debrief)
	if day.done:
		lines.append(happened)
		lines.append(L.t("Trade-offs")+"\n"+"\n".join(day.tradeoffs.map(func(row): return "%s\n  + %s\n  − %s" % [row.choice,row.gain,row.cost])))
		game.report_link(L.t("Play the day again"),func(): show_day(game,id,[],back))
	if dilemma:
		lines.insert(1,L.t("This dilemma is a draft. Nobody has reviewed it."))
		game.report_link(L.t("All case files"),back)
	else:
		lines.append(L.t("No person who does this job has checked this day."))
		game.report_link(L.t("All role days"),func(): show_list(game))
	game.report_text.text="\n\n".join(lines)
	game.report_text.set_meta("story",true) # read before choosing, so a small window never folds it away
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()
