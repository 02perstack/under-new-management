extends RefCounted
## #1636: the page THE CREW'S OWN STANDARDS (crew_standards.gd). The crew proposes and agrees, colleagues remind each other, and the page
## shows what became of it when the supervisor was quicker. It names both people of one scene, never how often somebody forgot.
const L=preload("res://game/ui/localization.gd")
const Standards=preload("res://game/sim/crew_standards.gd")
const ThanksUi=preload("res://game/ui/recognition_ui.gd")
const PATH="res://game/data/crew_standards.json"
const SHOWN=6
const DRAFT="A draft that an AI tool wrote. Nobody has reviewed it."
const DANGER="These standards are about good work. A danger is something else: whoever sees one says so at once, and so do you."
const FREE="{by} has seen it, stops, and looks across."
const WAITING="{by} has seen it too, and looks at you. So do the others."
const CAME={"colleague":"%s said it, after %d min. You did not have to.","soon":"You said it after %d min. %s was about to, and turned back.","needed":"You said it after %d min. Nobody else would have.","nobody":"Nobody said anything. The standard was left out that day."}

static func texts() -> Array: return JSON.parse_string(FileAccess.get_file_as_string(PATH)).standards
static func say(id: int, part: String, names: Dictionary={}) -> String: return str(texts()[id][part]["es" if L.spanish() else "en"]).format(names)

static func open(game) -> void: show(game)

static func show(game, problem: String="") -> void:
	var model=game.model
	game.clear_report_links()
	game.session_panels.set_report_style("CREW CLIPBOARD")
	game.session_panels.report_header.text=L.t("The crew's own standards").to_upper()
	game.report_text.set_meta("story",true)
	var no: String=Standards.refusal(model)
	var lines: Array=[L.t(problem),L.t(no)] if problem!=no else [L.t(no)]
	if not model.s.has(Standards.KEY):
		lines.append(L.t("A standard that the crew sets itself is kept when nobody is watching. Ask them for theirs. They choose three, and you have no vote."))
		if no=="": proposed(game,lines)
	else: agreed(game,lines,no)
	lines.append_array([L.t(DANGER),L.t(DRAFT)])
	game.report_text.text="\n\n".join(lines.filter(func(line): return line!=""))
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()

static func proposed(game, lines: Array) -> void:
	lines.append("\n".join([L.t("WHAT THEY PROPOSE")]+Standards.proposals(game.model).map(func(row):
		return "• "+L.f("%s: “%s” Wanted by: %s.",[row.by,say(row.id,"rule"),", ".join(row.wanted)]))))
	lines.append(L.f("The talk takes everybody off the floor for %d minutes.",[Standards.MEET_MINUTES]))
	ThanksUi.button(game,"LetThemAgree",L.t("Leave the choice to them"),func(): answered(game,Standards.agree(game.model),L.t("The crew has agreed its standards.")))

static func agreed(game, lines: Array, no: String) -> void:
	var now: Dictionary=game.model.s[Standards.KEY]
	lines.append("\n".join([L.f("AGREED BY THE CREW ON SHIFT %d",[int(now.shift)])]+now.rules.map(func(rule): return "• "+L.f("%s Proposed by %s.",[say(int(rule.id),"rule"),rule.by]))))
	if not now.slip.is_empty():
		lines.append(L.t("JUST NOW")+"\n"+say(int(now.rules[int(now.slip.rule)].id),"slip",{"name":now.slip.who})+" "+L.t(FREE if int(now.habit)>0 else WAITING).format({"by":now.slip.by}))
		if Standards.refusal(game.model,0)=="":
			ThanksUi.button(game,"StepIn",L.t("Say it yourself, now"),func(): answered(game,Standards.step_in(game.model),L.t("You said it.")))
			ThanksUi.button(game,"LeaveIt",L.t("Leave it to them and go on"),func(): game.report_panel.hide())
	lines.append(habit(now))
	if int(now.habit)==0 and no=="":
		ThanksUi.button(game,"AskWho",L.f("Ask the crew who says it next time (%d minutes, everybody)",[Standards.ASK_MINUTES]),func(): answered(game,Standards.ask_who(game.model),L.t("You asked.")))
	if now.past.is_empty(): return
	var rows: Array=now.past.slice(-SHOWN)
	rows.reverse()
	lines.append("\n\n".join([L.t("WHAT HAPPENED WHEN ONE SLIPPED")]+rows.map(func(row): return came(now,row))))

## What the crew does without you, in minutes, and since when it changed.
static func habit(now: Dictionary) -> String:
	var wait: int=Standards.waits(int(now.habit))
	var first: int=Standards.waits(Standards.START)
	if wait<0: return L.t("When something slips now, nobody says anything. Everybody waits for you, and it stays as it is when you are away.")
	var words: String=L.f("When something slips now, a colleague says so after about %d min, whether you are here or not.",[wait])
	if wait!=first: words+=" "+L.f("When they agreed, it was %d.",[first])
	return words

static func came(now: Dictionary, row: Dictionary) -> String:
	var rule: int=int(now.rules[int(row.rule)].id)
	var how: String=row.how
	var words: String=L.f(CAME[how],[row.by,int(row.after)]) if how=="colleague" else L.f(CAME[how],[int(row.after),row.by]) if how=="soon" else L.f(CAME[how],[int(row.after)]) if how=="needed" else L.t(CAME[how])
	var parts: Array=[L.f("Shift %d. %s",[int(row.shift),say(rule,"rule")]),words]
	if how=="colleague": parts.insert(1," ".join(["slip","said"].map(func(part): return say(rule,part,{"name":row.who,"by":row.by}))))
	if row.more: parts.append(L.t("Then they noticed one more small thing that nobody had mentioned, and put it right as well."))
	if how=="soon":
		var before: int=Standards.waits(int(row.habit))
		var after: int=Standards.waits(int(row.habit)-1)
		parts.append(L.f("Too soon: in %d min the crew would have done it alone. Next time a colleague waits %d min, not %d, because you may be quicker.",[before-int(row.after),after,before]) if after>0 else
			L.f("Too soon: in %d min the crew would have done it alone. Now nobody speaks up any more. They wait for you.",[before-int(row.after)]))
	return "\n".join(parts)

static func answered(game, refused: String, done: String) -> void:
	show(game,refused)
	game.answer(refused,done)
