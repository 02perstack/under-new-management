extends RefCounted
## #1631: the page that follows somebody who spoke up (spoke_up.gd): what happened to them, what the supervisor did and what came of it.
## While a small thing stands open, two buttons step in. Every text is a draft and says so.
const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const Spoke=preload("res://game/sim/spoke_up.gd")
const Recognition=preload("res://game/ui/recognition_ui.gd")
const PATH="res://game/data/spoke_up.json"
const DRAFT="A draft that an AI tool wrote. Nobody has reviewed it."

static func texts() -> Dictionary: return JSON.parse_string(FileAccess.get_file_as_string(PATH))

static func say(text: Dictionary, model, who: int, row: Dictionary={}) -> String:
	var rec: Dictionary=model.s.workers[who][Spoke.KEY]
	return str(text["es" if L.spanish() else "en"]).format({"name":str(model.s.workers[who].name),"peer":row.get("peer",""),"place":L.dynamic(rec.place)})

## The link that belongs on a page about this person, or about the crew when `who` is -1.
static func offer(game, back: Callable, who: int=-1) -> void:
	var model=game.model
	var at: int=Spoke.followed(model) if who<0 else who
	if at<0 or not model.s.workers[at].has(Spoke.KEY): return
	game.report_navigation_link(L.f("%s spoke up: what came of it",[str(model.s.workers[at].name)]),back,func(): show(game,at))

## The line of the morning, "" when nothing stands open.
static func morning(model) -> String:
	var who: int=Spoke.followed(model)
	if who<0 or not Spoke.waiting(model.s.workers[who][Spoke.KEY]): return ""
	var rows: Array=model.s.workers[who][Spoke.KEY].rows
	return say(texts().steps[rows.size()-1].seen,model,who,rows.back())

## What became of this person, "" while the story goes on.
static func became(model, who: int) -> String:
	var worker: Dictionary=model.s.workers[who]
	var rec: Dictionary=worker[Spoke.KEY]
	var key: String=rec.end
	if worker.has("departed"):
		if key!="left" or str(worker.departed.cause)!=Spoke.CAUSE: key="gone"
	elif key=="left" and not worker.get("wellbeing",{}).has("notice"): key="stayed"
	elif key=="passed" and Spoke.only_quiet(rec): key="passed_quiet"
	return "" if key=="" else say(texts().ends[key],model,who)

static func story(model, who: int, at: int) -> String:
	var row: Dictionary=model.s.workers[who][Spoke.KEY].rows[at]
	var step: Dictionary=texts().steps[at]
	var lines: Array=[L.f("Shift %d",[int(row.shift)])+": "+say(step.seen,model,who,row)]
	if row.answer=="" and model.s.workers[who].has("departed"): pass
	elif row.answer=="": lines.append(L.t("If you do nothing until the shift ends, it stays like this."))
	else:
		lines.append(L.t("You did nothing.") if row.answer=="none" else L.f("You stepped in: %s",[say(step.do[row.answer],model,who,row)]))
		lines.append(say(step.came[row.answer],model,who,row))
	return "\n".join(lines)

static func show(game, who: int, problem: String="") -> void:
	var model=game.model
	var rec: Dictionary=model.s.workers[who][Spoke.KEY]
	game.clear_report_links()
	game.session_panels.set_report_style("CREW CLIPBOARD")
	game.session_panels.report_header.text=L.t("Somebody spoke up").to_upper()
	game.report_text.set_meta("story",true)
	var lines: Array=[L.dynamic(problem),L.f("In shift %d %s said what was wrong at %s. This page follows what came of it, for twelve shifts.",[int(rec.since),str(model.s.workers[who].name),L.dynamic(rec.place)])]
	for at in rec.rows.size(): lines.append(story(model,who,at))
	var end: String=became(model,who)
	if end!="": lines.append(L.t("WHAT BECAME OF IT")+"\n"+end)
	elif not Spoke.waiting(rec): lines.append(L.t("Nothing to see today. What happens to somebody who spoke up is seldom one big thing."))
	elif not model.shift_ended():
		var step: Dictionary=texts().steps[rec.rows.size()-1]
		for how in Spoke.MINUTES:
			Recognition.button(game,"Step_"+how,say(step.do[how],model,who,rec.rows.back())+" · "+L.f("Everybody stops for %d minutes" if how=="open" else "%d minutes for the two of you",[Spoke.MINUTES[how]]),func():
				var refused: String=Spoke.step_in(model,how)
				show(game,who,refused)
				game.answer(refused,L.t("You stepped in.")))
	lines.append(L.t(DRAFT))
	game.report_text.text="\n\n".join(lines.filter(func(line): return line!=""))
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()

## In the evening: what happened to this person in the shift that has just ended.
static func report(game) -> void:
	var model=game.model
	for who in model.s.workers.size():
		var rec: Dictionary=model.s.workers[who].get(Spoke.KEY,{})
		if rec.get("rows",[]).is_empty() or int(rec.rows.back().shift)!=int(model.s.business.shift): continue
		var lines: Array=[L.t("SOMEBODY SPOKE UP"),story(model,who,rec.rows.size()-1)]
		lines.append(became(model,who))
		game.session_panels.note(game.session_panels.comparison,"\n\n".join(lines.filter(func(line): return line!="")+[L.t(DRAFT)]),UiTheme.CREAM).name="SpokeUp"
		offer(game,game.show_report,who)
