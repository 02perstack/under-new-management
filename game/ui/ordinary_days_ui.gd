extends RefCounted
## #1679: the page of ordinary_days.gd. First thirty days to look at, then ten days to react to or wait out, then the two ways side by
## side. The choices live only in the buttons of the page.
const L=preload("res://game/ui/localization.gd")
const Days=preload("res://game/sim/ordinary_days.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const Lessons=preload("res://game/ui/lesson_list.gd")

## `chosen` is null before the first day is judged, then one bool for each day judged (true: reacted).
static func show(game, chosen=null) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILES")
	game.session_panels.report_header.text=L.t("An ordinary day or a change").to_upper()
	game.report_text.set_meta("story",true)
	var lines: Array=[]
	var drawn=null
	if chosen==null:
		lines.append(L.t("A packing line. Each day it finishes a share of its plan, in per cent. Look at many days before you judge one."))
		lines.append(listed(1,Days.seen()))
		lines.append(L.f("On average %d per cent. No day here has a reason of its own: the lowest is %d and the highest %d.",[Days.aim(),Days.seen().min(),Days.seen().max()]))
		drawn=chart(1,[L.t("Finished")],[Days.seen()])
		game.report_link(L.t("Go on to day 31"),func(): show(game,[])).name="Start"
	elif chosen.size()<Days.WATCHED:
		var shown: Array=Days.run(chosen.size()+1,chosen)
		lines.append(L.f("Day %d: %d per cent of the plan. The usual is %d.",[Days.SEEN+shown.size(),shown.back(),Days.aim()]))
		if shown.size()>1: lines.append(listed(Days.SEEN+1,shown))
		lines.append(L.t("If you react, you change the work you release by the gap to the usual: more after a low day, less after a high day. The change stays until you change it again."))
		drawn=chart(1,[L.t("Finished")],[Days.seen()+shown])
		game.report_link(L.t("React: change the released work"),func(): show(game,chosen+[true])).name="React"
		game.report_link(L.t("Wait: leave it as it is"),func(): show(game,chosen+[false])).name="Wait"
	else:
		results(game,chosen,lines)
		drawn=chart(Days.SEEN+1,[L.t("Your choices"),L.t("Always wait"),L.t("Always react")],ways(chosen))
	lines.append(Lessons.page_badge()+" "+L.t("The line and its figures are invented."))
	game.report_text.text="\n\n".join(lines)
	game.session_panels.briefing.add_child(drawn)
	game.session_panels.briefing.visible=true
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()

static func ways(chosen: Array) -> Array:
	return [Days.run(Days.WATCHED,chosen),Days.run(Days.WATCHED,[]),Days.run(Days.WATCHED,Days.every_day(Days.WATCHED))]

static func results(game, chosen: Array, lines: Array) -> void:
	var count: int=chosen.count(true)
	lines.append(L.t("You reacted on one day.") if count==1 else L.f("You reacted on %d days.",[count]))
	var names: Array=[L.t("Your choices"),L.t("Always wait"),L.t("Always react")]
	var three: Array=ways(chosen)
	lines.append(L.t("The same ten days, three ways. Off means the average distance from the usual, in points."))
	for i in 3: lines.append("%s. %s %s" % [names[i],listed(Days.SEEN+1,three[i]),L.f("Off: %s.",[one(Days.off(three[i]))])])
	var waited: Array=Days.run(Days.LONG,[])
	var reacted: Array=Days.run(Days.LONG,Days.every_day(Days.LONG))
	lines.append(L.f("Ten days can mislead, so here are %d days. Waiting: from %d to %d per cent, off %s. Reacting every day: from %d to %d per cent, off %s.",[Days.LONG,waited.min(),waited.max(),one(Days.off(waited)),reacted.min(),reacted.max(),one(Days.off(reacted))]))
	lines.append(L.t("A day with no reason is over when it ends. A change made for it stays, and the next day's chance comes on top of it."))
	# Waiting is not always right: the same days once more, with a real fall in them.
	var fallen: Array=Days.run(Days.AFTER,[],Days.FALL)
	var found: int=Days.signal_day(fallen)
	var once: Array=range(Days.AFTER).map(func(i): return i==found)
	var mended: Array=Days.run(Days.AFTER,once,Days.FALL)
	lines.append(L.f("Now suppose something had really changed: from day %d on, the line loses %d points. A day more than %d points from the usual, or eight days in a row on one side, is a sign that chance does not explain. Here the sign comes on day %d.",[Days.SEEN+Days.FALL_AT+1,Days.FALL,Days.limit(),Days.SEEN+found+1]))
	lines.append(L.f("On the days after it, waiting leaves the line off %s points. One correction on the day of the sign leaves it off %s.",[one(Days.off(fallen.slice(found+1))),one(Days.off(mended.slice(found+1)))])+" "+L.t("At a real line, first find out why."))
	game.report_link(L.t("Judge the ten days again"),func(): show(game,[])).name="Again"

static func one(value: float) -> String:
	return L.num(snappedf(value,0.1))

## Every figure of the chart in words, for a reader that does not see it.
static func listed(first: int, values: Array) -> String:
	return L.f("Days %d to %d, per cent: %s.",[first,first+values.size()-1,", ".join(values.map(func(value): return str(value)))])

static func chart(first: int, names: Array, series: Array):
	var rows: Array=range(series[0].size()).map(func(i): return {"shift":first+i,"values":series.map(func(values): return values[i]/100.0)})
	var drawn=PageChart.trend(L.t("Output by day, per cent of the plan"),names,rows)
	drawn.data.across="Day"
	return drawn
