extends RefCounted
## #1679: the page of ordinary_days.gd. First thirty days to look at, then ten days to react to or wait out, then the two ways side by
## side; then three lines of which some have really changed, and how much to correct. The choices live only in the buttons of the page.
const L=preload("res://game/ui/localization.gd")
const Days=preload("res://game/sim/ordinary_days.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const Lessons=preload("res://game/ui/lesson_list.gd")

## `chosen` is null before the first day is judged, then one bool for each day judged (true: reacted).
static func show(game, chosen=null) -> void:
	var lines: Array=[]
	var drawn=null
	game.clear_report_links()
	if chosen==null:
		lines.append(L.t("A packing line. Each day it finishes a share of its plan, in per cent. Look at many days before you judge one."))
		lines.append(listed(1,Days.seen()))
		lines.append(L.f("On average %d per cent. No day here has a reason of its own: the lowest is %d and the highest %d.",[Days.aim(),Days.seen().min(),Days.seen().max()]))
		lines.append(rule())
		drawn=limits(1,Days.seen())
		game.report_link(L.t("Go on to day 31"),func(): show(game,[])).name="Start"
	elif chosen.size()<Days.WATCHED:
		var shown: Array=Days.run(chosen.size()+1,chosen)
		lines.append(L.f("Day %d: %d per cent of the plan. The usual is %d.",[Days.SEEN+shown.size(),shown.back(),Days.aim()]))
		if shown.size()>1: lines.append(listed(Days.SEEN+1,shown))
		lines.append(L.t("If you react, you change the work you release by the gap to the usual: more after a low day, less after a high day. The change stays until you change it again."))
		drawn=limits(1,Days.seen()+shown)
		game.report_link(L.t("React: change the released work"),func(): show(game,chosen+[true])).name="React"
		game.report_link(L.t("Wait: leave it as it is"),func(): show(game,chosen+[false])).name="Wait"
	else:
		results(game,chosen,lines)
		drawn=chart(Days.SEEN+1,[L.t("Your choices"),L.t("Always wait"),L.t("Always react")],ways(chosen))
	page(game,lines,drawn)

static func page(game, lines: Array, drawn) -> void:
	game.session_panels.set_report_style("CASE FILES")
	game.session_panels.report_header.text=L.t("An ordinary day or a change").to_upper()
	game.report_text.set_meta("story",true)
	lines.append(Lessons.page_badge()+" "+L.t("The line and its figures are invented."))
	game.report_text.text="\n\n".join(lines)
	game.session_panels.briefing.add_child(drawn)
	game.session_panels.briefing.visible=true
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()

static func rule() -> String:
	return L.f("By chance a day lies between %d and %d per cent nearly always: these are the limits. A day outside them, or %d days in a row on one side of the average, is a sign that chance seldom explains.",[Days.aim()-Days.limit(),Days.aim()+Days.limit(),Days.ROW])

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
	lines.append(L.f("Seldom is not never: in these %d ordinary days the first sign comes on day %d, and nothing had changed.",[Days.LONG,Days.SEEN+Days.signal_day(waited)+1]))
	lines.append(L.t("But waiting is not always right. Next come three lines, and something may really have changed in some of them."))
	game.report_link(L.t("Go on to the three lines"),func(): judge(game,[])).name="Lines"
	game.report_link(L.t("Judge the ten days again"),func(): show(game,[])).name="Again"

## `answers`: one bool for each line judged (true: something has changed). `told`: the last one is explained before the next comes.
static func judge(game, answers: Array, told: bool=false) -> void:
	game.clear_report_links()
	if answers.size()==Days.LINES.size() and not told:
		correct(game,answers)
		return
	var at: int=answers.size()-int(told)
	var days: Array=Days.line(at)
	var lines: Array=[L.f("Line %d of %d. The usual is %d per cent, as before.",[at+1,Days.LINES.size(),Days.aim()]),listed(1,days)]
	if told:
		lines.append(L.t("You were right.") if answers[at]==(Days.LINES[at].change!=0) else L.t("You were wrong."))
		lines.append(because(at,days))
		game.report_link(L.t("Go on to the next line") if answers.size()<Days.LINES.size() else L.t("How much to correct"),func(): judge(game,answers)).name="Next"
	else:
		lines.append(rule())
		lines.append(L.t("Has something changed, or is it chance?"))
		game.report_link(L.t("It is chance: wait"),func(): judge(game,answers+[false],true)).name="Chance"
		game.report_link(L.t("Something has changed: look for the cause"),func(): judge(game,answers+[true],true)).name="Change"
	page(game,lines,limits(1,days))

static func because(at: int, days: Array) -> String:
	var found: int=Days.signal_day(days)
	var change: int=Days.LINES[at].change
	if change==0: return L.f("Nothing had changed. No day lies outside the limits, and there are never %d in a row on one side. Even the lowest day, with %d per cent, was chance.",[Days.ROW,days.min()])
	var what: String=L.f("From day %d on, this line really gained %d points.",[Days.LINES[at].from+1,change]) if change>0 else L.f("From day %d on, this line really lost %d points.",[Days.LINES[at].from+1,-change])
	if absi(days[found]-Days.aim())>Days.limit(): return what+" "+L.f("Day %d, with %d per cent, lies outside the limits.",[found+1,days[found]])
	return what+" "+L.f("No day lies outside the limits, but days %d to %d all lie on one side of the average.",[found+2-Days.ROW,found+1])

## The last page: the line that fell, corrected by one day and by the average of several.
static func correct(game, answers: Array) -> void:
	var at: int=Days.LINES.size()-1
	var days: Array=Days.line(at,Days.AFTER)
	var signal_at: int=Days.signal_day(days)
	var both: Array=Days.gaps(days,signal_at)
	var from: int=signal_at+1+Days.MEASURED
	var mended: Array=both.map(func(gap): return days.slice(from).map(func(value): return value-gap))
	var right: int=range(answers.size()).filter(func(i): return answers[i]==(Days.LINES[i].change!=0)).size()
	var missed: Dictionary=Days.misses(Days.LINES[at].change)
	var lines: Array=[L.f("Lines judged right: %d of %d.",[right,answers.size()]),
		L.f("The last line lost %d points, and waiting would leave it there. First find the cause and repair that. If you then still have to change the released work, by how much?",-Days.LINES[at].change),
		L.f("The day of the sign lay %d points low. You noticed it because it was so low, so part of that is its own chance. The %d days after it lay %d points low on average: their chances nearly cancel out.",[-both[0],Days.MEASURED,-both[1]]),
		L.f("Corrected by the one day, the line then gives %s per cent on average. Corrected by the average of %d days, it gives %s. The usual is %d.",[one(Days.mean(mended[0])),Days.MEASURED,one(Days.mean(mended[1])),Days.aim()]),
		listed(from+1,mended[0]),listed(from+1,mended[1]),
		L.f("One example can mislead. If the same fall began on any one of %d days, the correction by one day would miss it by %s points on average, and the correction by %d days by %s.",[missed.starts,one(missed.one),Days.MEASURED,one(missed.several)])]
	game.report_link(L.t("Judge the three lines again"),func(): judge(game,[])).name="Lines"
	page(game,lines,chart(from+1,[L.t("Corrected by one day"),L.t("Corrected by several days")],mended))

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

## The days with their average and limits. A day outside the limits has another marker.
static func limits(first: int, days: Array):
	var near: float=(Days.aim()-Days.limit())/100.0
	var far: float=(Days.aim()+Days.limit())/100.0
	var points: Array=range(days.size()).map(func(i): return {"shift":first+i,"proportion":days[i]/100.0,"lower":near,"upper":far,"fails":days[i],"checks":100,"signal":"none" if absi(days[i]-Days.aim())<=Days.limit() else "outside"})
	var drawn=PageChart.control(L.t("Output by day, per cent of the plan"),points,Days.aim()/100.0,"Day")
	drawn.legend[0][2]=L.t("Finished")
	drawn.legend[2][2]=L.f("Average %s",PageChart.percent(Days.aim()/100.0))
	drawn.legend[3][2]=L.f("Limits %s and %s",[PageChart.percent(near),PageChart.percent(far)])
	return drawn
