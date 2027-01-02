extends "res://game/ui/desk_page.gd"
## #1638: pay for a year (pay_plan.gd): what is agreed, what it did to turnover, service and cost, and what to agree next.

const Pay=preload("res://game/sim/pay_plan.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const LINK="Pay for a year"
const WAGES={90:"Wages a tenth below the usual",100:"The usual wages",110:"Wages a tenth above the usual"}
const TEAMS={"none":"Nothing on top","bonus":"A bonus for the team","share":"A share in the profit"}

const SHORT="The shift that fulfilled the last chapter of the campaign ended this agreement before its sixteen shifts."

var back: Callable
var level: int=100
var team: String="none"

func open() -> void:
	begin("PAY FOR A YEAR","pay")
	main.report_text.set_meta("story",true)
	if not Pay.available(model()):
		link(L.t("Back"),back)
		finish([L.t("An agreement on pay is for a campaign or sandbox business.")])
		return
	var pay: Dictionary=Pay.book(model())
	var now: Dictionary=Pay.current(model())
	var parts: Array=[]
	if now.is_empty(): parts.append(L.t("No agreement runs.")+" "+L.t(WAGES[Pay.percent(model())])+".")
	else: parts.append(L.f("AGREED UNTIL THE END OF SHIFT %d",[Pay.Chances.shift(model()) if Pay.cut_short(model(),now) else int(now.from)+Pay.YEAR-1])+"\n"+said(now))
	if pay.has("next"): parts.append(L.t("FROM THE NEXT SHIFT")+"\n"+said(pay.next))
	for year in Pay.years(model()): parts.append(result(year))
	if Pay.closed(model()): parts.append(unpaid(model()))
	elif now.is_empty() or Pay.ends(model()): offer(parts)
	parts.append(L.t("The figures are invented for the game. This page says nothing about the law on wages."))
	link(L.t("Back"),back)
	finish(["\n\n".join(parts)])

func offer(parts: Array) -> void:
	var chapters: Dictionary=model().s.business.get("chapters",{})
	parts.append(L.t("WHAT YOU CAN AGREE")+"\n"+"\n".join([
		L.t("It begins with the next shift and holds for sixteen shifts, a game year. After that the wages stay as they are, and a bonus or a share ends unless you agree it again.")]
		+([] if chapters.is_empty() or chapters.has("finale_record") else [L.t("The shift that fulfils the last chapter of the campaign ends the year sooner. A bonus ends then too, and a share is paid for the shifts so far.")])+[
		L.f("Wages: each shift a higher wage lifts morale by %d and a lower one takes %d. People with low morale give notice.",[Pay.MOOD,Pay.MOOD]),
		L.f("Bonus: %s for each person at work after a shift with at least %d deliveries on time. It lifts morale by %d and brings people closer. A missed one costs as much and lets them blame each other. In every shift people speak less about problems, because a problem can cost the bonus. Whoever is ill gets none.",[L.money(Pay.BONUS),model().delivery_target(),Pay.MOOD]),
		L.f("Share: %d%% of the year's profit, by the shifts each person was with the company, also for people who are ill, who came later or who left. People help each other more and speak up more. A year without profit pays nothing, and nobody has to pay anything back. People hired for one shift have no part.",[Pay.SHARE]),
		L.t("A share is due when the year ends, even if customers have not paid you yet. The six weeks of cash on the finance desk show the day.")]))
	parts.append(L.t("YOUR CHOICE")+"\n"+said({"percent":level,"team":team}))
	link(L.t("Agree this for a year"),func(): act(Pay.agree(model(),level,team),open))
	for percent in WAGES: if percent!=level: link(L.t(WAGES[percent]),func(): choose(percent,team))
	for kind in TEAMS: if kind!=team: link(L.t(TEAMS[kind]),func(): choose(level,kind))

func choose(percent: int, kind: String) -> void:
	level=percent
	team=kind
	open()

static func said(terms: Dictionary) -> String:
	return L.t(WAGES[int(terms.percent)])+" · "+L.t(TEAMS[terms.team])

## Turnover, service and cost of one year, side by side.
func result(year: Dictionary) -> String:
	var over: bool=year.has("to") or Pay.ends(model()) and model().shift_ended()
	var lines: Array=[L.f("SHIFTS %d TO %d" if over else "SHIFTS %d TO %d, STILL RUNNING",[int(year.from),int(year.get("to",Pay.Chances.shift(model())))]),said(year),
		L.f("People who left: %d",[Pay.left(model(),year)]),
		L.f("Deliveries on time: %d of %d",[int(year.on_time),int(year.shipped)]),
		L.f("Wages: %s · bonus: %s · share: %s",[L.money(roundi(year.wages)),L.money(int(year.bonus)),L.money(int(year.share))]),
		L.f("Profit before the share, without wear of machines: %s",[L.money_cents(int(year.profit)/100.0)])]
	if Pay.cut_short(model(),year): lines.insert(1,L.t(SHORT))
	if year.team=="share": lines.append(shared(year))
	return "\n".join(lines)

static func shared(year: Dictionary) -> String:
	if int(year.profit)<=0: return L.t("No profit, no share.")
	return L.t("The share for each person")+": "+" · ".join(year.rows.map(func(row): return "%s %s" % [row[0],L.money(int(row[2]))]))

static func unpaid(model) -> String:
	var due: Dictionary=Pay.owed(model)
	var sum: int=int(due.bonus)+(int(due.share) if due.ends else 0)
	return L.t("The business has closed, so no agreement on pay goes on.") if sum==0 else L.f("The business has closed. The %s that the crew has earned on top of the wages cannot be paid.",[L.money(sum)])

## Under the report of the last shift of the year: the cash shown there still holds this money.
static func report(game) -> void:
	if not game.model.shift_ended() or not Pay.ends(game.model): return
	var year: Dictionary=Pay.years(game.model).back()
	var lines: Array=[L.t("THE YEAR OF PAY IS OVER"),said(year)]
	if Pay.cut_short(game.model,year): lines.insert(1,L.t(SHORT))
	if year.team=="share": lines.append(shared(year))
	var due: Dictionary=Pay.owed(game.model)
	if Pay.closed(game.model): lines.append(unpaid(game.model))
	elif due.bonus+due.share>0: lines.append(L.f("Of the cash, %s belongs to the crew. It is paid when the next shift opens.",[L.money(due.bonus+due.share)]))
	game.session_panels.note(game.session_panels.comparison,"\n".join(lines),UiTheme.CREAM).name="PayYear"
	game.report_navigation_link(L.t(LINK),game.show_report,func(): show(game,game.show_report))

static func show(game, leave: Callable) -> void:
	var page_=load("res://game/ui/pay_ui.gd").new(game)
	page_.back=leave
	var terms: Dictionary=Pay.book(game.model).get("next",Pay.current(game.model))
	page_.level=int(terms.get("percent",Pay.percent(game.model)))
	page_.team=terms.get("team","none")
	page_.open()
