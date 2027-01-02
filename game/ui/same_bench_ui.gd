extends RefCounted
## #1574: the page of the bench that is improved ten times (same_bench.gd). One question on a page: what to change, how long to time it,
## and what the timing shows. After the tenth gain the page lists all ten changes.
const L=preload("res://game/ui/localization.gd")
const Bench=preload("res://game/sim/same_bench.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const Text=preload("res://game/sim/module_text.gd")
const Lessons=preload("res://game/ui/lesson_list.gd")

static func say(words: Dictionary) -> String:
	return Text.pick(words,"es" if L.spanish() else "en")

static func done_count() -> int:
	return Bench.kept().done.size()

static func one(value: float) -> String:
	return L.num(snappedf(value,0.1))

static func show(game, problem: String="") -> void:
	var data: Dictionary=Bench.file()
	var bench: Dictionary=Bench.kept()
	var layer: int=bench.done.size()
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILES")
	game.session_panels.report_header.text=L.t("The same bench, ten times").to_upper()
	game.report_text.set_meta("story",true) # read before choosing, so a small window never folds it away
	var lines: Array=[]
	if problem!="": lines.append(L.t(problem))
	if layer==data.layers.size(): show_all(game,data,bench,lines)
	else:
		lines.append(L.f("Visit %d of %d. One pump takes %d seconds now.",[layer+1,data.layers.size(),int(Bench.seconds(data,layer))]))
		if int(bench.pick)<0: choose(game,data,bench,lines)
		else: trial(game,data,bench,lines)
	lines.append(Lessons.page_badge()+" "+L.t("The bench and its seconds are invented."))
	game.report_text.text="\n\n".join(lines)
	if layer>0: game.session_panels.briefing.add_child(chart(data,bench)) # above the text, so that it is seen whole
	game.session_panels.briefing.visible=layer>0
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()

static func keep(game, bench: Dictionary, changes: Dictionary) -> void:
	show(game,Bench.store(bench.merged(changes,true)))

static func choose(game, data: Dictionary, bench: Dictionary, lines: Array) -> void:
	var layer: Dictionary=data.layers[bench.done.size()]
	if bench.done.is_empty(): lines.append(L.t("Nobody complains about this bench. You come back to it ten times. Each time there is less to find."))
	lines.append(say(layer.see))
	lines.append(L.t("What do you change?"))
	for index in Text.mixed(layer.options.size(),["bench",bench.done.size()]):
		var pick: int=index
		game.report_link(say(layer.options[index].text),func(): keep(game,bench,{"pick":pick,"units":0})).name="Change%d" % index

static func trial(game, data: Dictionary, bench: Dictionary, lines: Array) -> void:
	var at: int=bench.done.size()
	var option: Dictionary=data.layers[at].options[int(bench.pick)]
	lines.append(L.f("You try: %s",[say(option.text)]))
	var verdict: String="untimed"
	if int(bench.units)>0:
		var result: Dictionary=Bench.timed(data,at,int(bench.pick),int(bench.units))
		verdict=Bench.verdict(result)
		lines.append(L.f("%d pumps timed before and %d after: %s and %s seconds on average. Difference: %s seconds, give or take %s.",[result.units,result.units,one(result.before),one(result.after),one(result.gain),one(result.doubt)]))
		match verdict:
			"gain":
				lines.append(L.t("This is a measured gain: the difference is larger than its doubt. It stays.")+" "+say(option.why))
				var row: Dictionary={"units":result.units,"before":result.before,"after":result.after,"doubt":result.doubt}
				game.report_link(L.t("Show all ten changes") if at+1==data.layers.size() else L.t("Come back to the bench"),func(): keep(game,bench,{"done":bench.done+[row],"pick":-1,"units":0})).name="NextVisit"
				return
			"unclear": lines.append(L.t("This is not a measured gain yet: the doubt is as large as the difference. No two pumps take the same time, so a small gain needs more of them. Time more pumps, or put the change back."))
			"slower": lines.append(L.t("It looks slower so far, but with this few pumps that can be chance. Time more pumps, or put the change back."))
			"loss": lines.append(L.t("The work takes longer than before.")+" "+say(option.why))
			"none": lines.append(L.t("Even the longest timing shows no gain.")+" "+say(option.why))
	else: lines.append(L.t("How many pumps do you time, before the change and after it?"))
	if verdict in ["untimed","unclear","slower"]:
		for units in Bench.SAMPLES:
			if units<=int(bench.units): continue
			game.report_link(L.f("Time %d pumps before and %d after (%s of work)",[units,units,length(Bench.minutes(data,at,units))]),func(): keep(game,bench,{"units":units})).name="Time%d" % units
	game.report_link(L.t("Put it back and look again"),func(): keep(game,bench,{"pick":-1,"units":0,"tries":int(bench.tries)+1})).name="PutBack"

static func length(minutes: int) -> String:
	return L.f("about %d minutes",[minutes]) if minutes<120 else L.f("about %d hours",[roundi(minutes/60.0)])

static func show_all(game, data: Dictionary, bench: Dictionary, lines: Array) -> void:
	var total: int=data.layers.size()
	lines.append(L.f("All ten changes. One pump took %d seconds at first and takes %d now.",[int(Bench.seconds(data,0)),int(Bench.seconds(data,total))]))
	var rows: Array=[]
	for i in total:
		var row: Dictionary=bench.done[i]
		rows.append("%d. %s: %s" % [i+1,say(data.layers[i].change),L.f("%s seconds less, give or take %s (%d pumps timed)",[one(row.before-row.after),one(row.doubt),int(row.units)])])
	lines.append("\n".join(rows))
	# The sums of the rounded figures in the list, so that they can be checked by hand.
	var saved=func(from: int, to: int) -> String: return one(bench.done.slice(from,to).reduce(func(sum,row): return sum+snappedf(row.before-row.after,0.1),0.0))
	lines.append(L.f("The first five changes took away %s seconds and the last five %s, as you timed them. The first line and the chart show what the bench really needs: no timing hits that exactly. Changes you put back: %d.",[saved.call(0,5),saved.call(5,total),int(bench.tries)]))
	lines.append(L.f("The last one saved %s seconds for each pump you timed. Is that worth the hours of timing? It depends on how many pumps you make, and on what else you would do with the hours. Write down your answer before you ask somebody else for theirs.",[saved.call(total-1,total)]))
	game.report_link(L.t("Begin again with the bench as it was"),func(): keep(game,Bench.fresh(),{})).name="Again"

## What one pump takes at first and after each change, with the part that the customer pays for.
static func chart(data: Dictionary, bench: Dictionary):
	var marks: Array=range(bench.done.size()+1).map(func(i): return {"label":str(i),"value":Bench.seconds(data,i),"out":false})
	return PageChart.plot({"kind":"bars","title":L.t("Seconds for one pump after each change"),"x":L.t("Changes made"),"y":L.t("Seconds"),"marks":marks,
		"lines":[{"name":L.t("Work the customer pays for"),"at":float(data.work),"side":""}]})
