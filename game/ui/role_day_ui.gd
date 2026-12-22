extends RefCounted
## #452: the shared role-day screen. Any role in role-days.json that lists `moments` appears here; the day itself is
## RoleDay.play() over the one simulation, so this file only shows it and remembers the picks of the visit.

const L=preload("res://game/ui/localization.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const SECTION="role_days" # the best result of each role, kept with the player's settings

static func show_list(game) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("ROLE DAYS")
	var spanish: bool=L.spanish()
	for id in RoleDay.roles():
		var role: Dictionary=RoleDay.roles()[id]
		if role.has("moments"): game.report_link(RoleDay.text(role.title,spanish),func(): show_day(game,id,[]))
	game.report_text.text=L.t("Role days (draft, not reviewed)")+"\n\n"+L.t("One working day in one job, on the same business simulation. You choose, and see what your choices caused.")
	game.open_detail_report()

## A seen value in the player's language; a list of machines is translated name by name.
static func seen(value: String) -> String:
	if value.is_empty(): return "—"
	var whole: String=L.dynamic(value)
	return whole if whole!=value else ", ".join(Array(value.split(", ")).map(func(part): return L.dynamic(part)))

static func show_day(game, id: String, picks: Array) -> void:
	var spanish: bool=L.spanish()
	var role: Dictionary=RoleDay.roles()[id]
	var day: Dictionary=RoleDay.play(id,picks,spanish)
	game.clear_report_links()
	game.session_panels.set_report_style("ROLE DAYS")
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
			game.report_link(day.options[index],func(): show_day(game,id,picks+[choice]))
	else:
		var met: int=day.goals.filter(func(goal): return goal.met).size()
		var settings: ConfigFile=game.shell.settings
		var best: int=maxi(met,int(settings.get_value(SECTION,id,0)))
		settings.set_value(SECTION,id,best)
		game.shell.store_settings()
		lines.append(L.f("Goals met: %d of %d. Your best: %d.",[met,day.goals.size(),best]))
		lines.append("\n".join(day.goals.map(func(goal): return ("[x] " if goal.met else "[ ] ")+str(goal.text))))
		lines.append(day.debrief)
		lines.append(happened)
		lines.append(L.t("Trade-offs")+"\n"+"\n".join(day.tradeoffs.map(func(row): return "%s\n  + %s\n  − %s" % [row.choice,row.gain,row.cost])))
		game.report_link(L.t("Play the day again"),func(): show_day(game,id,[]))
	lines.append(L.t("No person who does this job has checked this day."))
	game.report_link(L.t("All role days"),func(): show_list(game))
	game.report_text.text="\n\n".join(lines)
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()
