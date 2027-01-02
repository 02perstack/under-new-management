extends "res://game/ui/desk_page.gd"
## #1630: the yearly page on who got which chance (chances.gd). It counts, names what stands out, and asks; it does not accuse.

const Chances=preload("res://game/sim/chances.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const LINK="Who got which chance"
const DRAFT="This page counts what you did. It does not know why, and there can be good reasons. Draft, not reviewed."
const TITLES={"training":"Training","post":"A post","overtime":"Overtime","hearing":"A hearing"}
const MOST={"training":"More than half of the training went to %s.","post":"More than half of the time in a post went to %s.",
	"overtime":"More than half of the overtime went to %s.","hearing":"More than half of the hearings went to %s."}

var back: Callable

static func shifts(count: int) -> String: return L.t("1 shift") if count==1 else L.f("%d shifts",[count])

## The rows of the whole business; with a second site its name stands beside each person.
static func table_of(model, of_year: int) -> Array:
	return Chances.rows(model,of_year).map(func(row): return row if row.site.is_empty() else row.merged({"name":"%s (%s)" % [row.name,L.dynamic(row.site)]},true))

## What stands out, a sentence each.
static func found(table: Array) -> Array:
	return Chances.pattern(table).map(func(row):
		match row[0]:
			"early": return L.t("There is too little yet to see a pattern.")
			"most": return L.f(MOST[row[1]],[row[2]])
			"none": return L.f("%s was here for %s and had none of the four.",[row[2],shifts(int(row[1]))])
		return L.t("No person stands out in these numbers."))

func open(of_year: int=0) -> void:
	var now: int=Chances.year(Chances.shift(model()))
	if of_year==0: of_year=now
	var table: Array=table_of(model(),of_year)
	var seen: Array=Chances.covered(model(),of_year)
	begin("CULTURE","chances")
	main.report_text.set_meta("story",true)
	var over: bool=of_year<now or int(seen[1])==Chances.YEAR and model().shift_ended()
	var parts: Array=[(L.f("Year %d is over.",[of_year]) if over else L.f("Year %d so far: shift %d of %d.",[of_year,int(seen[1]),Chances.YEAR]))+" "+L.t("The number beside a name says in how many shifts that person got the chance.")]
	if seen[0]<seen[1]: parts.append(L.f("The count began later: it has seen %d of %d shifts.",seen))
	if table.any(func(row): return not row.site.is_empty()): parts.append(L.t("All your sites are counted. Beside each name stands the site where that person is now."))
	parts.append(L.t("WHAT STANDS OUT")+"\n"+"\n".join(found(table)))
	for kind in Chances.KINDS: parts.append(L.t(TITLES[kind]).to_upper()+"\n"+given(table,kind))
	parts.append(L.t("AT WORK THIS YEAR")+"\n"+" · ".join(table.map(func(row): return row.name+": "+shifts(row.here)+(", "+L.t("has left") if row.left else ""))))
	parts.append(L.t("WORTH ASKING")+"\n"+L.t("Who else would have liked a chance, and did anybody ask them? Who can only come at other hours? Who got a chance because they stood nearest?"))
	parts.append(L.t("A post is lead, purchasing backup or a role at the People desk, held when the shift ends. A hearing is a talk that began with their view, or a huddle with time to listen."))
	parts.append(L.t(DRAFT))
	if of_year==now and now>1: link(L.t("The year before"),func(): open(now-1))
	elif of_year<now: link(L.t("This year so far"),func(): open(now))
	link(L.t("Back"),back)
	finish(["\n\n".join(parts)])

func given(table: Array, kind: String) -> String:
	var some: Array=table.filter(func(row): return row[kind]>0)
	if some.is_empty(): return L.t("Nobody this year.")
	some.sort_custom(func(a,b): return a[kind]>b[kind])
	var none: Array=table.filter(func(row): return row[kind]==0 and not row.left)
	return " · ".join(some.map(func(row): return "%s %d" % [row.name,row[kind]]))+("" if none.is_empty() else "\n"+L.f("Not this year: %s",[", ".join(none.map(func(row): return row.name))]))

## Under the report of the last shift of a year.
static func report(game) -> void:
	if not game.model.s.has("business") or Chances.shift(game.model)%Chances.YEAR!=0: return
	var table: Array=table_of(game.model,Chances.year(Chances.shift(game.model)))
	game.session_panels.note(game.session_panels.comparison,"\n".join([L.t("THE YEAR IS OVER: WHO GOT WHICH CHANCE")]+found(table)+[L.t(DRAFT)]),UiTheme.CREAM).name="Chances"
	game.report_navigation_link(L.t(LINK),game.show_report,func(): show(game,game.show_report))

static func show(game, leave: Callable) -> void:
	var page_=load("res://game/ui/chances_ui.gd").new(game)
	page_.back=leave
	page_.open()
