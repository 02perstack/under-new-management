extends RefCounted
## #1691: the page of line_seconds.gd. Each change can be made and taken back, and the cost per piece is listed after each one, for a
## short and a long run. The changes made live only in the buttons of the page.
const L=preload("res://game/ui/localization.gd")
const Line=preload("res://game/sim/line_seconds.gd")
const Lessons=preload("res://game/ui/lesson_list.gd")

static func cents(dollars: float) -> String:
	return L.num(snappedf(dollars*100.0,0.1))

static func costs(made: Array) -> String:
	return L.f("over %s pieces %s cents, over %s pieces %s cents",[L.num(Line.VOLUMES[0]),cents(Line.cost(made,Line.VOLUMES[0])),L.num(Line.VOLUMES[1]),cents(Line.cost(made,Line.VOLUMES[1]))])

static func effect(one: Dictionary) -> String:
	return L.f("%s: price %s, seconds %d, scrap %s.",[L.t(one.name),L.money(one.price),one.seconds,"%+d" % one.scrap])

## `made` lists the changes in the order they were made; `focus` names the button that keeps the keyboard.
static func show(game, made: Array=[], focus: String="") -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILES")
	game.session_panels.report_header.text=L.t("Seconds out of a line").to_upper()
	game.report_text.set_meta("story",true)
	var now: Dictionary=Line.line(made)
	var lines: Array=[L.f("One line makes one product. One cycle takes %d seconds and its operator costs %s an hour. The material of a piece costs %s, and %d of every 100 pieces are scrap. The press is good and paid for; it would fetch nothing.",[Line.SECONDS,L.money(int(Line.WAGE)),L.money_cents(Line.MATERIAL),Line.SCRAP])]
	lines.append(L.f("Cost of a good piece: its share of what the changes cost, plus material and wages, shared over the pieces that are not scrap. How many pieces are still to be made: %s or %s?",[L.num(Line.VOLUMES[0]),L.num(Line.VOLUMES[1])]))
	var steps: Array=[L.f("As it is: %s.",[costs([])])]
	for i in made.size(): steps.append("%d. %s: %s." % [i+1,L.t(Line.change(made[i]).name),costs(made.slice(0,i+1))])
	lines.append("\n".join(steps))
	lines.append(L.f("Now: %d seconds, %d of every 100 scrap, %s spent.",[now.seconds,now.scrap,L.money(now.price)]))
	lines.append("\n".join(Line.CHANGES.map(func(one): return effect(one))))
	if not made.is_empty(): lines.append(L.t("A price is shared by all the pieces still to come, a second is saved on each of them. So the same change can pay over a long run and lose over a short one. Fewer seconds with more scrap can lose too."))
	var buttons: Dictionary={}
	for one in Line.CHANGES:
		var id: String=one.id
		var has: bool=id in made
		var next: Array=made.filter(func(other): return other!=id) if has else made+[id]
		buttons[id]=game.report_link(L.f("Take back: %s" if has else "Make: %s",[L.t(one.name)]),func(): show(game,next,id))
		buttons[id].name="Change_"+id
	lines.append(Lessons.page_badge()+" "+L.t("The line and its figures are invented."))
	game.report_text.text="\n\n".join(lines)
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()
	if buttons.has(focus): buttons[focus].grab_focus.call_deferred()
