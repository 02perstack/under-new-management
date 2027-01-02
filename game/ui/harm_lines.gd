extends RefCounted
## #1633: who paid for a day (harm_check.gd), in words, for every page that shows the result of a day. The person and the cause come before
## the figures. No total, no score and no comparison between people.
const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const HarmCheck=preload("res://game/sim/harm_check.gd")
const SHOWN=6
const NOT_A_WIN="Whatever the figures below say, this day does not count as a win."
const NOBODY="On the floor nobody was hurt, worked beside an open danger or went on working exhausted, as far as the records show."
const DRAFT="This check is a draft. Nobody who knows this work has reviewed it. Exhaustion is a number in the game and says nothing about anybody's health."

static func line(row: Dictionary) -> String:
	if row.has("text"): return row.text
	var place: String=L.dynamic(row.station)
	match row.kind:
		"hurt": return L.f("%s had to leave the work after an accident at %s.",[row.who,place]) if row.hazard.is_empty() else L.f("%s had to leave the work after this at %s: %s.",[row.who,place,L.t(row.hazard)])
		"exposed": return L.f("%s worked %d min at %s beside a danger that nobody had made safe.",[row.who,int(row.minutes),place]) if row.hazard.is_empty() else L.f("%s worked %d min at %s beside a danger that was reported and still open: %s.",[row.who,int(row.minutes),place,L.t(row.hazard)])
	return L.f("%s was exhausted and went on working for %d min.",[row.who,int(row.minutes)]) if int(row.order)<0 else L.f("%s was exhausted and went on working for %d min, beginning with order %d.",[row.who,int(row.minutes),int(row.order)+1])

## "" when nobody paid. `judged` is false where a day has no goals and cannot be won.
static func told(rows: Array, judged: bool=true) -> String:
	if rows.is_empty(): return ""
	var lines: Array=[L.t("WHO PAID FOR THIS DAY")]+rows.slice(0,SHOWN).map(line)
	if rows.size()>SHOWN: lines.append(L.f("and %d more like this",[rows.size()-SHOWN]))
	if judged: lines.append(L.t(NOT_A_WIN))
	return "\n".join(lines+[L.t(DRAFT)])

## The first thing in the report of a finished shift. A phone shows few lines: there
## the first name stands above the verdict and the others under it, so the first screen has both. A large window has room for all of it in one place.
static func report(game) -> void:
	var rows: Array=HarmCheck.paid(game.model)
	if rows.is_empty(): return
	var page: Node=game.session_panels.comparison
	var pixels: Vector2i=UiTheme.window_pixels(game.get_window())
	if not UiTheme.compact_window(pixels):
		var whole: Label=game.session_panels.note(page,told(rows),UiTheme.WARN_TINT)
		whole.name="ShiftHarm"
		page.move_child(whole,0)
		return
	var phone: bool=UiTheme.phone_window(pixels)
	var lead: int=1 if phone else SHOWN
	var verdict: Array=[L.t(NOT_A_WIN)]
	var first: Label=game.session_panels.note(page,"\n".join([L.t("WHO PAID FOR THIS DAY")]+rows.slice(0,lead).map(line)+([] if phone else verdict)),UiTheme.WARN_TINT)
	first.name="ShiftHarm"
	page.move_child(first,0)
	var below: Array=rows.slice(lead,SHOWN).map(line)
	if rows.size()>SHOWN: below.append(L.f("and %d more like this",[rows.size()-SHOWN]))
	var rest: Label=game.session_panels.note(page,"\n".join(below+(verdict if phone else [])+[L.t(DRAFT)]),UiTheme.WARN_TINT)
	rest.name="ShiftHarmMore"
	page.move_child(rest,page.get_node("ShiftCause" if page.has_node("ShiftCause") else "ShiftVerdict").get_index()+1 if page.has_node("ShiftVerdict") else 1)
