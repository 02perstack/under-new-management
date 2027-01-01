extends Control
## V12: the small chart on a page that is named after one. Each is drawn only from records the model already holds; the
## page's own text stays beside it as the written form. Series differ by marker shape and name as well as by colour.

const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const INKS=[Color("00857a"),Color("bd5418"),Color("6d4fc4"),Color("6f685d")]
const GRID=Color("d5dadd")

## The marker of each of up to four series on one chart: circle, square, triangle, diamond (#1687).
const SERIES=[0,1,2,6]

const COMPARE_NAME=64

## An attempt on a curve: [ink, shape, name].
const CURVE={"right":[0,0,"Went well"],"wrong":[1,1,"Did not go well"],"again":[3,5,"Same case again, not counted"],"stopped":[3,2,"Started and not finished, not counted"],"unsorted":[3,3,"Kind of mistake not kept, not counted"]}
const OUTSIDE=["stopped","unsorted"] # these have no result, so they stand under the line of 0 per cent

var title: String=""
var kind: String=""
var data: Dictionary={}
var legend: Array=[] # [ink index, shape, text]
var words: int=14
var hits: Array=[] # [Rect2, text] of every mark, for the tooltip

func _init(chart_kind: String="", heading: String="", content: Dictionary={}) -> void:
	kind=chart_kind
	title=heading
	data=content
	name="PageChart"
	mouse_filter=Control.MOUSE_FILTER_PASS
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	UiTheme.set_accessible(self,L.f("Chart: %s. The same figures are written in the text of this page.",title))
	resized.connect(fit)

## Percentages by shift. `rows` are {"label","values"}, one value per name, null where nothing was measured.
static func trend(heading: String, names: Array, rows: Array):
	var chart=new("trend",heading,{"rows":rows})
	for i in names.size():
		var last=rows.back().values[i]
		chart.legend.append([i,SERIES[i],names[i]+" "+(L.t("n/a") if last==null else percent(last))])
	return chart

## One point per shift, or per `across`, against its own limits; `points` as performance_trend.gd:chart gives them.
static func control(heading: String, points: Array, center: float, across: String="Shift"):
	var chart=new("control",heading,{"points":points,"center":center,"across":across})
	chart.legend=[[0,0,L.t("Share failing")],[1,1,L.t("Outside its limits")],[3,3,L.f("Baseline %s",percent(center))],[3,4,L.t("Limits")]]
	return chart

## Work against the clock. `rows` are {"name","from","to","open"}; `waits` are minutes at which the work stood waiting.
static func spans(heading: String, rows: Array, waits: Array, now: int):
	var chart=new("spans",heading,{"rows":rows,"waits":waits,"now":now})
	chart.legend=[[0,1,L.t("Finished")],[1,5,L.t("Still running")]]
	if not waits.is_empty(): chart.legend.append([2,2,L.t("Waiting")])
	return chart

## A plan's jobs on one clock that starts at 0, `rows` as method_module.gd:network_bars gives them: filled bars have no spare time.
static func network(heading: String, rows: Array, minutes: bool=false):
	var ends: float=rows.reduce(func(most,row): return maxf(most,row.to),0.0)
	var chart=new("spans",heading,{"rows":rows,"waits":[],"now":ceili(ends),"start":0,"across":"Minutes from the start" if minutes else "Hours from the start","bar":"minute %d to %d" if minutes else "hour %d to %d"})
	chart.legend=[[0,1,L.t("No spare time")],[1,5,L.t("Has spare time")]]
	return chart

## What each station can finish in a day: filled bars are the ones that hold up the line. `rows` as method_module.gd:line_plan gives them.
static func line(heading: String, rows: Array):
	var most: int=rows.reduce(func(top_now,row): return maxi(top_now,row.can),0)
	var spans_of: Array=rows.map(func(row): return {"name":row.name,"from":0,"to":row.can,"open":not row.limit})
	var chart=new("spans",heading,{"rows":spans_of,"waits":[],"now":most,"start":0,"across":"Pieces a day","bar":"%d to %d a day"})
	chart.legend=[[0,1,L.t("Holds up the line")],[1,5,L.t("Has spare time")]]
	return chart

## One total split into its parts: [name, minutes].
static func parts(heading: String, split: Array):
	var total: int=split.reduce(func(sum,part): return sum+int(part[1]),0)
	var chart=new("parts",heading,{"parts":split,"total":total})
	for i in split.size(): chart.legend.append([i,1,"%d. %s %s (%s)" % [i+1,split[i][0],L.duration(int(split[i][1])),percent(float(split[i][1])/maxi(1,total))]])
	return chart

## How one total of orders splits between firms: [name, count].
static func shares(heading: String, split: Array):
	var total: int=split.reduce(func(sum,part): return sum+int(part[1]),0)
	var chart=new("parts",heading,{"parts":split,"total":total})
	for i in split.size(): chart.legend.append([i,1,"%d. %s %s" % [i+1,split[i][0],percent(float(split[i][1])/maxi(1,total))]])
	return chart

## Money over time, one line a firm. `rows` are {"label","values"}, one amount per name.
static func cash(heading: String, names: Array, rows: Array):
	var chart=new("cash",heading,{"rows":rows})
	for i in names.size(): chart.legend.append([i,SERIES[i],names[i]+" "+L.money(roundi(rows.back().values[i]))])
	return chart

## Who can do what: `rows` are {"name","cells"}, `counts` how many can do each column, `least` how many are wanted.
static func matrix(heading: String, columns: Array, rows: Array, counts: Array, least: int):
	var chart=new("matrix",heading,{"columns":columns,"rows":rows,"counts":counts,"least":least})
	chart.legend=[[0,0,L.t("Qualified")],[3,3,L.t("Not qualified")]]
	if counts.any(func(count): return count<least): chart.legend.append([1,2,L.f("Fewer than %d",least)])
	return chart

## Plain readings in time order, without limits: working those out is the player's task.
static func readings(heading: String, values: Array):
	return new("readings",heading,{"values":values})

## The same few measures for up to three answers, side by side. `rows` are {"name","values","shown"}, one value per answer;
## each row has its own scale, unless `data.most` gives one for all. Long answers are shortened here and written in full in the tooltip and the page's text.
## `guessed` is the answer the player expected to be highest in the first row, -1 for none: it gets a frame there.
static func compare(heading: String, answers: Array, rows: Array, chosen: int, guessed: int=-1):
	var chart=new("compare",heading,{"answers":answers,"rows":rows,"guessed":guessed})
	for i in answers.size():
		var name_now: String=short(answers[i])
		chart.legend.append([i,i,L.f("Your choice: %s",[name_now]) if i==chosen else name_now])
	if guessed>=0: chart.legend.append([3,5,L.t("Your guess for the highest figure")])
	return chart

## In how many of `total` tries each thing happened: `rows` are {"name","count"}, one filled square for each time (#1817).
static func chances(heading: String, rows: Array, total: int):
	var chart=new("chances",heading,{"rows":rows,"total":total})
	chart.legend=[[0,1,L.t("Goal met")],[1,5,L.t("Goal missed")]]
	return chart

## The mean of each group on a scale from 0 to 100, on the line of the range that fits the data (#1789). `rows` as cohort_view.gd:summary gives them.
static func ranges(heading: String, rows: Array):
	var chart=new("ranges",heading,{"rows":rows})
	chart.legend=[[0,0,L.t("Mean score")],[3,3,L.t("Range that fits the data (95%)")]]
	return chart

## Attempts in their order, and the share of each group of them with the range that fits it (#1583). `tries` and `points` as skill_curve.gd
## gives them.
static func curve(heading: String, tries: Array, points: Array):
	var chart=new("curve",heading,{"tries":tries,"points":points})
	var kinds: Array=tries.map(attempt_kind)
	for shown in CURVE: if shown in kinds: chart.legend.append([CURVE[shown][0],CURVE[shown][1],L.t(CURVE[shown][2])])
	if not points.is_empty(): chart.legend.append([2,6,L.t("Share of several cases, with the range that fits (95%)")])
	return chart

static func attempt_kind(one: Dictionary) -> String:
	return one.state if one.state!="first" else "right" if one.right else "wrong"

## A long answer cut at a comma, or at a whole word when a comma would leave too little to tell two answers apart.
static func short(answer: String) -> String:
	if answer.length()<=COMPARE_NAME: return answer
	var start: String=answer.left(COMPARE_NAME)
	var comma: int=start.rfind(",")
	return start.left(comma if comma*2>=COMPARE_NAME else start.rfind(" "))+"…"

## The player's value stream map, as method_module.gd:stream_map gives it: the stock before each step, the step, and below them
## the whole time to scale. The legend adds up what is filled in so far.
static func stream(heading: String, map: Dictionary):
	var chart=new("stream",heading,map)
	var days: float=map.steps.reduce(func(sum,step): return sum+(0.0 if step.days==null else step.days),0.0)
	var work: float=map.steps.reduce(func(sum,step): return sum+(0.0 if step.work==null else step.work),0.0)
	var share: String="" if days<=0.0 else L.f(" = %s%% of that time",L.num(snappedf(100.0*work/(days*map.day),0.01)))
	chart.legend=[[1,2,L.f("Waiting: %s days in all",L.num(snappedf(days,0.01)))],[0,1,L.f("Work: %s %s in all",[L.num(snappedf(work,0.01)),map.unit])+share]]
	return chart

## What the player's own refill rules leave at each pick place, wave by wave: `rows` as method_module.gd:refills gives them.
## Card loops have no minimum and run by the day.
static func refills(heading: String, rows: Array):
	if not rows[0].has("min"):
		var loops=new("refills",heading,{"rows":rows,"bar":"%s, day %d: %s left","mark":"%s missing"})
		loops.legend=[[0,1,L.t("Left after each day")]]
		if rows.any(func(row): return row.short.max()>0): loops.legend.append([1,2,L.t("Missing")])
		return loops
	var chart=new("refills",heading,{"rows":rows,"bar":"%s, round %d: %s left","mark":"%s missing"})
	chart.legend=[[0,1,L.t("Left after each round")],[2,4,L.t("Minimum")]]
	if rows.any(func(row): return row.short.max()>0): chart.legend.append([1,2,L.t("Missing")])
	return chart

## What the player's own shipping plan leaves of each lot, day by day: `rows` as method_module.gd:issue_lots gives them.
static func issued_lots(heading: String, rows: Array):
	var chart=new("refills",heading,{"rows":rows,"bar":"%s, day %d: %s left","mark":"%s past the date"})
	chart.legend=[[0,1,L.t("Left after each day")]]
	if rows.any(func(row): return row.short.max()>0): chart.legend.append([1,2,L.t("Past the date")])
	return chart

## A chart of the player's own table or figures, as method_module.gd:charts gives it. `show_plot` draws it again as they type.
static func plot(content: Dictionary):
	var chart=new("plot",content.title,content)
	chart.show_plot(content)
	return chart

func show_plot(content: Dictionary) -> void:
	data=content
	if data.kind=="fish":
		legend=range(data.states.size()).map(func(i): return [i,i,data.states[i]])
		fit()
		return
	legend=[[0,1 if data.kind=="bars" else 0,data.y]]
	if data.marks.any(func(one): return one.has("share")): legend.append([1,0,L.t("Running share of the total")])
	if data.marks.any(func(one): return one.out): legend.append([1,1,L.t("Outside its limits")])
	for i in data.lines.size(): legend.append([2 if data.lines[i].side=="" else 3,3 if data.lines[i].side=="" else 4,"%s %s" % [data.lines[i].name,L.num(snappedf(data.lines[i].at,0.01))]])
	fit()

## The place a lesson walks through, stop by stop: [[place, what is seen there]].
static func walk(heading: String, stops: Array):
	return new("walk",heading,{"stops":stops})

## The player's plan on the map, as method_module.gd gives it in `floor`. Rounds each get a line of their own; where every
## trip fetches one thing (`times` a day), one line grows thicker with the trips that pass.
static func floor_map(heading: String, plan: Dictionary):
	var rounds: bool=plan.trips.all(func(trip): return trip.times==1)
	var chart=new("floor",heading,plan.merged({"rounds":rounds}))
	if rounds:
		for i in plan.trips.size(): chart.legend.append([i%4,SERIES[i%4],"%s: %s m" % [plan.trips[i].name,L.num(plan.trips[i].metres)]])
	else: chart.legend=[[0,3,L.t("Thicker line: more trips")]]
	return chart

static func percent(value: float) -> String:
	return "%d%%" % roundi(100.0*value)

func set_words(size_now: int) -> void:
	words=size_now
	fit()

## In a lesson the chart follows the size of the text around it, which grows on a small screen.
func _notification(what: int) -> void:
	if what==NOTIFICATION_THEME_CHANGED and get_window() is AcceptDialog:
		var near: int=UiTheme.drawing_text(get_theme_font_size("font_size","Label"))
		if near!=words: set_words(near)

func line_height() -> float:
	return words*1.55

func text_width(text: String) -> float:
	return get_theme_font("font","Label").get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,words).x

## Where each legend entry sits; entries wrap to a new row when the page is narrow.
func legend_places() -> Array:
	var at:=Vector2(12.0,0.0)
	var places: Array=[]
	for entry in legend:
		var wide: float=text_width(entry[2])+words*2.6
		if at.x>12.0 and at.x+wide>size.x-8.0: at=Vector2(12.0,at.y+line_height())
		places.append(at)
		at.x+=wide
	return places

func top() -> float:
	return line_height()*1.5+(0.0 if legend.is_empty() else legend_places().back().y+line_height())+4.0

func fit() -> void:
	var body: float=line_height()*6.5
	match kind:
		"spans": body=line_height()*(data.rows.size()+2.2)
		"curve": body=line_height()*(8.0 if data.tries.all(func(one): return not one.state in OUTSIDE) else 9.2)
		"parts": body=line_height()*1.6
		"walk": body=line_height()*6.6
		"matrix": body=line_height()*(data.rows.size()+2.3)
		"refills": body=line_height()*(data.rows.size()*2.4+0.4)
		"stream": body=line_height()*5.4
		"floor": body=line_height()*(9.0 if data.places.values().any(func(at): return at[1]>0) else 6.0)
		"plot": body=line_height()*8.0 if data.kind!="fish" else 2.0*fish_side()+4.0
		"compare","chances","ranges": body=line_height()*(data.rows.size()*2.1+0.4)
	var tall: float=ceilf(top()+body)
	if not is_equal_approx(custom_minimum_size.y,tall): custom_minimum_size.y=tall
	queue_redraw()

func _get_tooltip(at: Vector2) -> String:
	for hit in hits:
		if hit[0].has_point(at): return hit[1]
	return ""

func write(text: String, at: Vector2, width: float=-1.0, align: HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT, ink: Color=UiTheme.INK, font: Font=null) -> void:
	draw_string(get_theme_font("font","Label") if font==null else font,at,text,align,width,words,ink)

## Marker shapes: circle, square, triangle, line, dashed line, open bar, diamond.
func mark(shape: int, at: Vector2, ink: Color) -> void:
	var r: float=words*0.36
	match shape:
		0: draw_circle(at,r,ink)
		1: draw_rect(Rect2(at-Vector2(r,r),Vector2(r,r)*2.0),ink)
		2: draw_colored_polygon(PackedVector2Array([at+Vector2(0,-r*1.2),at+Vector2(r*1.2,r),at+Vector2(-r*1.2,r)]),ink)
		3: draw_line(at-Vector2(r*1.6,0),at+Vector2(r*1.6,0),ink,3.0) # a small window shrinks the page: 2 pixels can fall between two rows
		4: draw_dashed_line(at-Vector2(r*1.8,0),at+Vector2(r*1.8,0),ink,3.0,4.0)
		5: draw_rect(Rect2(at-Vector2(r*1.6,r),Vector2(r*3.2,r*2.0)),ink,false,2.0)
		6: draw_colored_polygon(PackedVector2Array([at+Vector2(0,-r*1.5),at+Vector2(r*1.5,0),at+Vector2(0,r*1.5),at+Vector2(-r*1.5,0)]),ink)

func _draw() -> void:
	hits.clear()
	draw_style_box(UiTheme.panel_style(Color.WHITE,9,GRID,1,0),Rect2(Vector2.ZERO,size))
	write(title,Vector2(12.0,line_height()),size.x-24.0,HORIZONTAL_ALIGNMENT_LEFT,UiTheme.INK,UiTheme.heading_font())
	var places: Array=legend_places()
	for i in legend.size():
		var at: Vector2=places[i]+Vector2(0.0,line_height()*2.0)
		mark(legend[i][1],at+Vector2(words*0.6,-words*0.35),INKS[legend[i][0]])
		write(legend[i][2],at+Vector2(words*1.4,0.0))
	match kind:
		"trend","control": draw_shifts()
		"readings": draw_readings()
		"cash": draw_cash()
		"plot": draw_plot()
		"spans": draw_spans()
		"parts": draw_parts()
		"matrix": draw_matrix()
		"compare": draw_compare()
		"chances": draw_chances()
		"ranges": draw_ranges()
		"refills": draw_refills()
		"floor": draw_floor()
		"stream": draw_stream()
		"walk": draw_walk()
		"curve": draw_curve()

## Both charts by shift share one frame: per cent up, shift across.
func draw_shifts() -> void:
	var control: bool=kind=="control"
	var rows: Array=data.points if control else data.rows
	var high: float=1.0
	if control: high=clampf(ceilf(rows.reduce(func(most,point): return maxf(most,maxf(point.upper,point.proportion)),data.center)*10.0+0.5)/10.0,0.1,1.0)
	var area:=Rect2(words*4.2,top()+4.0,size.x-words*5.4,size.y-top()-line_height()*2.0)
	for step in 3:
		var y: float=area.end.y-area.size.y*step/2.0
		draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),GRID,1.0)
		write(percent(high*step/2.0),Vector2(0.0,y+words*0.35),area.position.x-8.0,HORIZONTAL_ALIGNMENT_RIGHT,UiTheme.MUTED)
	var slot: float=area.size.x/rows.size()
	var spot=func(i: int, value: float) -> Vector2: return Vector2(area.position.x+slot*(i+0.5),area.end.y-area.size.y*value/high)
	if control: draw_line(spot.call(0,data.center)-Vector2(slot*0.5,0),spot.call(rows.size()-1,data.center)+Vector2(slot*0.5,0),INKS[3],2.0)
	var every: int=ceili(words*2.0/slot) # many points: only some of the numbers fit under them
	for i in range(0,rows.size(),every):
		var label: String=L.t("Now") if (int(rows[i].shift)==0 if control else i==rows.size()-1) else str(int(rows[i].shift))
		write(label,Vector2(area.position.x+slot*(i+0.5)-words*2.0,area.end.y+line_height()*0.85),words*4.0,HORIZONTAL_ALIGNMENT_CENTER,UiTheme.MUTED)
	write(L.t(data.get("across","Shift")),Vector2(area.position.x,area.end.y+line_height()*1.65),area.size.x,HORIZONTAL_ALIGNMENT_CENTER,UiTheme.MUTED)
	if control:
		for i in rows.size():
			var point: Dictionary=rows[i]
			for limit in [point.lower,point.upper]: draw_dashed_line(spot.call(i,limit)-Vector2(slot*0.4,0),spot.call(i,limit)+Vector2(slot*0.4,0),INKS[3],2.0,5.0)
			if i>0: draw_line(spot.call(i-1,rows[i-1].proportion),spot.call(i,point.proportion),INKS[0],2.0,true)
		for i in rows.size():
			var outside: bool=rows[i].signal!="none"
			var at: Vector2=spot.call(i,rows[i].proportion)
			mark(int(outside),at,INKS[int(outside)])
			remember(at,L.f("%d of %d",[int(rows[i].fails),int(rows[i].checks)])+" · "+percent(rows[i].proportion))
		return
	for s in legend.size():
		for i in rows.size():
			if rows[i].values[s]==null: continue
			var at: Vector2=spot.call(i,rows[i].values[s])
			# A shift with nothing measured leaves a gap: no line is drawn across it.
			if i>0 and rows[i-1].values[s]!=null: draw_line(spot.call(i-1,rows[i-1].values[s]),at,INKS[s],2.0,true)
			mark(SERIES[s],at,INKS[s])
			remember(at,percent(rows[i].values[s]))

func draw_cash() -> void:
	var every: Array=[]
	for row in data.rows: every+=row.values
	var steps: Array=scale_marks(every.min(),maxf(every.max(),every.min()+1.0))
	var left: float=steps.reduce(func(most,at): return maxf(most,text_width(L.money(roundi(at)))),0.0)+14.0
	var area:=Rect2(left,top()+line_height()*0.4,size.x-left-words,size.y-top()-line_height()*1.8)
	var high=func(value: float) -> float: return area.end.y-area.size.y*(value-steps[0])/(steps.back()-steps[0])
	for at in steps:
		draw_line(Vector2(area.position.x,high.call(at)),Vector2(area.end.x,high.call(at)),GRID,1.0)
		write(L.money(roundi(at)),Vector2(0.0,high.call(at)+words*0.35),left-8.0,HORIZONTAL_ALIGNMENT_RIGHT,UiTheme.MUTED)
	var slot: float=area.size.x/data.rows.size()
	for i in data.rows.size():
		write(data.rows[i].label,Vector2(area.position.x+slot*i,area.end.y+line_height()*0.95),slot,HORIZONTAL_ALIGNMENT_CENTER,UiTheme.MUTED)
	for s in legend.size():
		for i in data.rows.size():
			var at:=Vector2(area.position.x+slot*(i+0.5),high.call(data.rows[i].values[s]))
			if i>0: draw_line(Vector2(at.x-slot,high.call(data.rows[i-1].values[s])),at,INKS[s],2.0,true)
			mark(SERIES[s],at,INKS[s])
			remember(at,L.money(roundi(data.rows[i].values[s])))

func draw_readings() -> void:
	var values: Array=data.values
	var low: float=floorf(values.min())
	var high: float=maxf(low+1.0,ceilf(values.max()))
	var area:=Rect2(words*4.2,top()+4.0,size.x-words*5.4,size.y-top()-line_height()*1.4)
	for step in 3:
		var y: float=area.end.y-area.size.y*step/2.0
		draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),GRID,1.0)
		write(L.num(low+(high-low)*step/2.0),Vector2(0.0,y+words*0.35),area.position.x-8.0,HORIZONTAL_ALIGNMENT_RIGHT,UiTheme.MUTED)
	var slot: float=area.size.x/values.size()
	var before:=Vector2.ZERO
	for i in values.size():
		var at:=Vector2(area.position.x+slot*(i+0.5),area.end.y-area.size.y*(values[i]-low)/(high-low))
		if i>0: draw_line(before,at,INKS[0],2.0,true)
		mark(0,at,INKS[0])
		remember(at,L.num(values[i]))
		write(str(i+1),Vector2(at.x-slot*0.5,area.end.y+line_height()*0.9),slot,HORIZONTAL_ALIGNMENT_CENTER,UiTheme.MUTED)
		before=at

## Round figures for an axis: about four steps of 1, 2 or 5 times a power of ten, from at or below `low` to at or above `high`.
static func scale_marks(low: float, high: float) -> Array:
	var rough: float=maxf((high-low)/4.0,0.000001)
	var ten: float=pow(10.0,floorf(log(rough)/log(10.0)+0.000001))
	var step: float=ten*[1.0,2.0,5.0,10.0].filter(func(n): return n*ten>=rough*0.999999)[0]
	return range(floori(low/step+0.000001),ceili(high/step-0.000001)+1).map(func(n): return n*step)

## The name of a reading in time order, or its number where the name does not fit: "Hour 12" would be cut to "Hour".
func short_name(text: String, i: int, width: float) -> String:
	return text if get_theme_font("font","Label").get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,words).x<=width else str(i+1)

## The room a fish needs above its spine, and as much below it: the name of the bone, and one line for each cause on the fullest one.
func fish_side() -> float:
	return line_height()*(1.7+maxi(2,data.bones.map(func(bone): return bone.causes.size()).max()))

## Where a fish stands: the head with the effect on the right, the bones in pairs along the spine, each cause on a twig to the left of its bone.
## {head: Rect2, spine: y, bones: [{foot, tip, name: Rect2, causes: [{box, say}]}]}; the twig is the lower edge of the box. A
## cause is written in full where there is room, else by its short name.
func fish_places() -> Dictionary:
	var font: Font=get_theme_font("font","Label")
	var spine: float=top()+fish_side()+2.0
	var wide: float=size.x*0.17
	var tall: float=font.get_multiline_string_size(data.effect,HORIZONTAL_ALIGNMENT_CENTER,wide-12.0,words).y+12.0
	var out: Dictionary={"head":Rect2(size.x-12.0-wide,spine-tall*0.5,wide,tall),"spine":spine,"bones":[]}
	var slot: float=(size.x-wide-24.0-words*2.0)/ceili(data.bones.size()/2.0)
	for i in data.bones.size():
		var up: bool=i%2==0
		var foot:=Vector2(12.0+slot*(i/2+1),spine)
		var reach:=Vector2(minf(slot*0.3,line_height()*2.0),fish_side()-line_height()*1.3)
		var tip: Vector2=foot+Vector2(-reach.x,-reach.y if up else reach.y)
		var named: float=text_width(data.bones[i].name)+words*1.2
		var bone: Dictionary={"foot":foot,"tip":tip,"name":Rect2(tip.x-named*0.5,tip.y-line_height()*1.3 if up else tip.y,named,line_height()*1.3),"causes":[]}
		for n in data.bones[i].causes.size():
			var y: float=tip.y+line_height()*(n+1) if up else spine+line_height()*(n+1)
			var x: float=lerpf(foot.x,tip.x,absf(y-spine)/reach.y)
			var most: float=slot-reach.x-words
			var beside: float=words*2.4+(line_height()*reach.x/reach.y if up else 0.0) # an upper bone leans over the words
			var cause: Dictionary=data.bones[i].causes[n]
			var say: String=cause.text if text_width(cause.text)+beside<=most else cause.label
			var room: float=minf(text_width(say)+beside,most)
			bone.causes.append({"box":Rect2(x-room,y-line_height(),room,line_height()),"say":say})
		out.bones.append(bone)
	return out

## A cause somebody has seen hangs on a full line; one that was only said or guessed, or not judged yet, on a broken one.
func draw_fish() -> void:
	var at: Dictionary=fish_places()
	var font: Font=get_theme_font("font","Label")
	draw_line(Vector2(12.0,at.spine),Vector2(at.head.position.x,at.spine),UiTheme.INK,4.0)
	for i in data.bones.size():
		var bone: Dictionary=at.bones[i]
		draw_line(bone.foot,bone.tip,UiTheme.INK,3.0)
		draw_rect(bone.name,GRID)
		write(data.bones[i].name,bone.name.position+Vector2(0.0,line_height()*0.92),bone.name.size.x,HORIZONTAL_ALIGNMENT_CENTER,UiTheme.INK,UiTheme.heading_font())
		for n in bone.causes.size():
			var cause: Dictionary=data.bones[i].causes[n]
			var box: Rect2=bone.causes[n].box
			var ink: Color=INKS[cause.state if cause.state>=0 else 3]
			if cause.state==0: draw_line(Vector2(box.position.x,box.end.y),box.end,ink,3.0)
			else: draw_dashed_line(Vector2(box.position.x,box.end.y),box.end,ink,3.0,6.0)
			if cause.state>=0: mark(cause.state,box.position+Vector2(words*0.6,line_height()*0.5),ink)
			else: write("?",box.position+Vector2(words*0.3,line_height()*0.75),-1.0,HORIZONTAL_ALIGNMENT_LEFT,ink)
			write(bone.causes[n].say,box.position+Vector2(words*1.4,line_height()*0.75),box.size.x-words*1.4)
			hits.append([box,"%s. %s" % [cause.text,data.states[cause.state] if cause.state>=0 else "?"]])
	draw_rect(at.head,UiTheme.INK)
	draw_multiline_string(font,at.head.position+Vector2(6.0,6.0+font.get_ascent(words)),data.effect,HORIZONTAL_ALIGNMENT_CENTER,at.head.size.x-12.0,words,-1,Color.WHITE)

func draw_plot() -> void:
	if data.kind=="fish": return draw_fish()
	var bars: bool=data.kind=="bars"
	var known: Array=data.marks.filter(func(one): return one.value!=null and one.get("along",0)!=null)
	var levels: Array=known.map(func(one): return float(one.value))
	var shares: bool=data.marks.any(func(one): return one.has("share"))
	var area:=Rect2(words*4.2,top()+4.0,size.x-words*(9.0 if shares else 5.4),size.y-top()-line_height()*2.2)
	draw_line(area.position+Vector2(0,area.size.y),area.end,INKS[3],1.0)
	write(data.x,Vector2(area.position.x,area.end.y+line_height()*1.75),area.size.x,HORIZONTAL_ALIGNMENT_CENTER,UiTheme.MUTED)
	if levels.is_empty():
		write(L.t("Your chart grows here as you fill in the figures."),Vector2(area.position.x,area.get_center().y),area.size.x,HORIZONTAL_ALIGNMENT_CENTER,UiTheme.MUTED)
		return
	for l in data.lines: levels.append(l.at)
	# With a running share the axis ends at the total, so that the share starts at the corner of the first bar.
	var total: float=levels.reduce(func(a,b): return a+b,0.0)
	var ticks: Array=[0.0,total*0.25,total*0.5,total*0.75,total] if shares and total>0.0 else scale_marks(0.0 if bars else levels.min(),maxf(levels.max(),levels.min()+0.01))
	var low: float=ticks[0]
	var high: float=ticks[-1]
	var y=func(value: float) -> float: return area.end.y-area.size.y*clampf((value-low)/(high-low),-0.03,1.03)
	for tick in ticks:
		draw_line(Vector2(area.position.x,y.call(tick)),Vector2(area.end.x,y.call(tick)),GRID,1.0)
		write(L.num(snappedf(tick,0.01 if high<1000.0 else 1.0)),Vector2(0.0,y.call(tick)+words*0.35),area.position.x-8.0,HORIZONTAL_ALIGNMENT_RIGHT,UiTheme.MUTED)
		if shares: write(percent((tick-low)/(high-low)),Vector2(area.end.x+8.0,y.call(tick)+words*0.35))
	for l in data.lines:
		var ends: Array=[Vector2(area.position.x,y.call(l.at)),Vector2(area.end.x,y.call(l.at))]
		if l.side=="": draw_line(ends[0],ends[1],INKS[2],3.0)
		else: draw_dashed_line(ends[0],ends[1],INKS[3],3.0,6.0)
	if data.kind=="dots":
		var across: Array=scale_marks(known.map(func(one): return float(one.along)).min(),known.map(func(one): return float(one.along)).max()+0.01)
		for tick in across: write(L.num(snappedf(tick,0.01)),Vector2(area.position.x+area.size.x*(tick-across[0])/(across[-1]-across[0])-words*3.0,area.end.y+line_height()*0.85),words*6.0,HORIZONTAL_ALIGNMENT_CENTER,UiTheme.MUTED)
		var names: Array=[] # where a name stands already: the next one goes under its dot
		for one in known:
			var at:=Vector2(area.position.x+area.size.x*(one.along-across[0])/(across[-1]-across[0]),y.call(one.value))
			mark(0,at,INKS[0])
			var spot:=Rect2(at+Vector2(words*0.6,-words*1.4),Vector2(get_theme_font("font","Label").get_string_size(one.label,HORIZONTAL_ALIGNMENT_LEFT,-1,words).x,words*1.2))
			if names.any(func(taken): return taken.intersects(spot)): spot.position.y+=words*2.0
			names.append(spot)
			write(one.label,spot.position+Vector2(0.0,words))
			remember(at,"%s: %s, %s" % [one.label,L.num(one.along),L.num(one.value)])
		return
	var slot: float=area.size.x/data.marks.size()
	var before=null
	var share_before=null
	for i in data.marks.size():
		var one: Dictionary=data.marks[i]
		var middle: float=area.position.x+slot*(i+0.5)
		write(one.label if bars else short_name(one.label,i,slot-2.0),Vector2(middle-slot*0.5+1.0,area.end.y+line_height()*0.85),slot-2.0,HORIZONTAL_ALIGNMENT_CENTER,UiTheme.MUTED)
		var at=null if one.value==null else Vector2(middle,y.call(one.value))
		if bars and at!=null:
			draw_rect(Rect2(middle-slot*0.35,at.y,slot*0.7,area.end.y-at.y),INKS[0])
			var tall: bool=area.end.y-at.y>words*1.6 # a short bar carries its figure on top
			write(L.num(one.value),Vector2(middle-slot*0.5,at.y+(words*1.2 if tall else -words*0.3)),slot,HORIZONTAL_ALIGNMENT_CENTER,Color.WHITE if tall else UiTheme.INK)
		elif at!=null and before!=null: draw_line(before,at,INKS[0],2.0,true) # a reading that is missing leaves a gap
		before=at
		if at!=null: remember(at,"%s: %s" % [one.label,L.num(one.value)])
		if one.get("share")!=null:
			var spot:=Vector2(middle+slot*0.35,area.end.y-area.size.y*clampf(one.share/100.0,0.0,1.03))
			if share_before!=null: draw_line(share_before,spot,INKS[1],2.0,true)
			mark(0,spot,INKS[1])
			share_before=spot
		else: share_before=null
	if not bars:
		for i in data.marks.size():
			if data.marks[i].value!=null: mark(int(data.marks[i].out),Vector2(area.position.x+slot*(i+0.5),y.call(data.marks[i].value)),INKS[int(data.marks[i].out)])

func remember(at: Vector2, text: String) -> void:
	hits.append([Rect2(at-Vector2(words,words),Vector2(words,words)*2.0),text])

## A belt with a machine at each stop; the numbers follow the walk.
func draw_walk() -> void:
	var slot: float=(size.x-24.0)/data.stops.size()
	var belt: float=top()+line_height()*2.0
	draw_line(Vector2(12.0,belt),Vector2(size.x-12.0,belt),GRID,words*0.6)
	for i in data.stops.size():
		var x: float=12.0+slot*(i+0.5)
		draw_style_box(UiTheme.panel_style(UiTheme.TEAL_TINT,6,UiTheme.INK,2,0),Rect2(x-words*2.2,belt-line_height()*1.7,words*4.4,line_height()*1.7))
		draw_circle(Vector2(x,belt-line_height()*0.85),words*0.85,INKS[0])
		write(str(i+1),Vector2(x-words,belt-line_height()*0.85+words*0.35),words*2.0,HORIZONTAL_ALIGNMENT_CENTER,Color.WHITE)
		for part in 2: # the place, then what is seen there
			draw_multiline_string(get_theme_font("font","Label") if part==1 else UiTheme.heading_font(),Vector2(x-slot*0.5+4.0,belt+line_height()*(1.1+part*1.7)),data.stops[i][part],HORIZONTAL_ALIGNMENT_CENTER,slot-8.0,words,2,UiTheme.INK)

func draw_spans() -> void:
	var rows: Array=data.rows
	var start: int=rows.reduce(func(least,row): return mini(least,row.from),data.get("start",data.now))
	for minute in data.waits: start=mini(start,minute)
	var span: float=maxf(1.0,data.now-start)
	var names: float=minf(size.x*0.36,rows.reduce(func(most,row): return maxf(most,text_width(row.name)),0.0)+24.0)
	var area:=Rect2(names,top(),size.x-names-words*3.0,line_height()*rows.size()+4.0)
	var x=func(minute: float) -> float: return area.position.x+area.size.x*(minute-start)/span
	for step in 5:
		var minute: int=roundi(start+span*step/4.0)
		draw_line(Vector2(x.call(minute),area.position.y),Vector2(x.call(minute),area.end.y),GRID,1.0)
		write(str(minute),Vector2(x.call(minute)-words*3.0,area.end.y+line_height()*0.9),words*6.0,HORIZONTAL_ALIGNMENT_CENTER,UiTheme.MUTED)
	write(L.t(data.get("across","Simulated minute")),Vector2(area.position.x,area.end.y+line_height()*1.8),area.size.x,HORIZONTAL_ALIGNMENT_CENTER,UiTheme.MUTED)
	for i in rows.size():
		var row: Dictionary=rows[i]
		var y: float=area.position.y+line_height()*(i+0.5)
		write(row.name,Vector2(12.0,y+words*0.35),names-20.0)
		var bar:=Rect2(x.call(row.from),y-words*0.45,maxf(3.0,x.call(row.to)-x.call(row.from)),words*0.9)
		if row.open: draw_rect(bar.grow(-1.0),INKS[1],false,2.0)
		else: draw_rect(bar,INKS[0])
		hits.append([bar.grow(4.0),"%s · %s" % [row.name,L.show(L.raw(data.get("bar","minute %d to %d")) % [row.from,row.to])]]) # the axis counts minutes too
	for minute in data.waits: mark(2,Vector2(x.call(minute),area.end.y),INKS[2])

## What stands in a part of the bar: its number in the legend and its share, or the number alone in a narrow one.
func part_label(i: int, wide: float) -> String:
	for text in ["%d. %s" % [i+1,percent(float(data.parts[i][1])/data.total)],"%d" % (i+1)]:
		if text_width(text)+4.0<wide: return text
	return ""

func draw_parts() -> void:
	var at: float=12.0
	for i in data.parts.size():
		var wide: float=(size.x-24.0)*int(data.parts[i][1])/maxf(1.0,data.total)
		if wide<=0.0: continue
		var bar:=Rect2(at,top(),maxf(1.0,wide-2.0),line_height())
		draw_rect(bar,INKS[i])
		var share: String=part_label(i,wide)
		if not share.is_empty(): write(share,Vector2(at,top()+line_height()*0.72),bar.size.x,HORIZONTAL_ALIGNMENT_CENTER,Color.WHITE)
		hits.append([bar,legend[i][2]])
		at+=wide

func draw_compare() -> void:
	var slot: float=(size.x-24.0)/data.answers.size()
	for r in data.rows.size():
		var row: Dictionary=data.rows[r]
		var y: float=top()+line_height()*2.1*r
		write(row.name,Vector2(12.0,y+line_height()*0.7),size.x-24.0,HORIZONTAL_ALIGNMENT_LEFT,UiTheme.INK,UiTheme.heading_font())
		var most: float=maxf(1.0,data.get("most",row.values.max()))
		for i in row.values.size():
			var x: float=12.0+slot*i
			var middle: float=y+line_height()*1.45
			mark(i,Vector2(x+words*0.6,middle),INKS[i])
			write(row.shown[i],Vector2(x+words*1.4,middle+words*0.35),words*4.0)
			var room: float=slot-words*6.4
			draw_rect(Rect2(x+words*5.4,middle-words*0.3,room,words*0.6),GRID)
			draw_rect(Rect2(x+words*5.4,middle-words*0.3,room*row.values[i]/most,words*0.6),INKS[i])
			if r==0 and i==data.guessed: draw_rect(Rect2(x-words*0.3,middle-words*0.75,slot-words*0.4,words*1.5),INKS[3],false,2.0)
			hits.append([Rect2(x,y+line_height(),slot,line_height()),"%s\n%s: %s" % [data.answers[i],row.name,row.shown[i]]])

func draw_ranges() -> void:
	var wide: float=size.x-24.0-words*3.0
	for r in data.rows.size():
		var row: Dictionary=data.rows[r]
		var y: float=top()+line_height()*2.1*r
		var at:=Vector2(12.0+wide*row.mean/100.0,y+line_height()*1.45)
		var said: String=L.f("%s: mean %s from %d learners, range %s to %s",[row.name,L.num(snappedf(row.mean,0.1)),int(row.n),L.num(snappedf(row.low,0.1)),L.num(snappedf(row.high,0.1))])
		write(row.name,Vector2(12.0,y+line_height()*0.7),size.x-24.0,HORIZONTAL_ALIGNMENT_LEFT,UiTheme.INK,UiTheme.heading_font())
		draw_line(Vector2(12.0,at.y),Vector2(12.0+wide,at.y),GRID,1.0)
		draw_line(Vector2(12.0+wide*row.low/100.0,at.y),Vector2(12.0+wide*row.high/100.0,at.y),INKS[3],3.0)
		mark(0,at,INKS[0])
		write(L.num(snappedf(row.mean,0.1)),Vector2(12.0+wide+words*0.5,at.y+words*0.35))
		hits.append([Rect2(0,y,size.x,line_height()*2.0),said])

func curve_area() -> Rect2:
	var under: float=line_height()*(1.9 if data.tries.all(func(one): return not one.state in OUTSIDE) else 3.1)
	return Rect2(words*4.2,top()+words,size.x-words*5.4,size.y-top()-words-under)

## Every attempt with a result stands at 100 or 0 per cent in its order, the others in a row below; a point with its range stands over the middle of the attempts it rests on.
func draw_curve() -> void:
	var area: Rect2=curve_area()
	for step in 3:
		var y: float=area.end.y-area.size.y*step/2.0
		draw_line(Vector2(area.position.x,y),Vector2(area.end.x,y),GRID,1.0)
		write(percent(step/2.0),Vector2(0.0,y+words*0.35),area.position.x-8.0,HORIZONTAL_ALIGNMENT_RIGHT,UiTheme.MUTED)
	write(L.t("Attempts, the oldest first"),Vector2(area.position.x,size.y-line_height()*0.4),area.size.x,HORIZONTAL_ALIGNMENT_CENTER,UiTheme.MUTED)
	var outside: int=data.tries.filter(func(one): return one.state in OUTSIDE).size()
	var slot: float=area.size.x/maxi(1,data.tries.size()-outside)
	var aside: float=minf(words*2.0,area.size.x/maxi(1,outside))
	var places: Array=[0,0] # taken in the order, and below it
	var used: Array=[] # where the counted attempts stand
	for i in data.tries.size():
		var one: Dictionary=data.tries[i]
		var look: Array=CURVE[attempt_kind(one)]
		var below: bool=one.state in OUTSIDE
		var at:=Vector2(area.position.x+aside*(places[1]+0.5),area.end.y+line_height()*1.1) if below else Vector2(area.position.x+slot*(places[0]+0.5),area.end.y-area.size.y*float(one.right))
		places[int(below)]+=1
		mark(look[1],at,INKS[look[0]])
		remember(at,L.t(look[2]))
		if one.state=="first": used.append(at.x)
	var last:=Vector2.ZERO
	for i in data.points.size():
		var point: Dictionary=data.points[i]
		var x: float=(used[point.from]+used[point.to])/2.0
		var at:=Vector2(x,area.end.y-area.size.y*point.share)
		for end in [point.low,point.high]: draw_line(Vector2(x-words*0.5,area.end.y-area.size.y*end),Vector2(x+words*0.5,area.end.y-area.size.y*end),INKS[2],3.0)
		draw_line(Vector2(x,area.end.y-area.size.y*point.low),Vector2(x,area.end.y-area.size.y*point.high),INKS[2],3.0)
		if i>0: draw_dashed_line(last,at,INKS[2],2.0,5.0)
		mark(6,at,INKS[2])
		write(L.f("%d cases",[int(point.n)]),at+Vector2(words*0.8,-words*0.4))
		remember(at,L.f("%d of %d",[int(point.right),int(point.n)])+" · "+percent(point.share))
		last=at

func draw_chances() -> void:
	var step: float=minf(words*1.8,(size.x-words*7.0)/data.total)
	for r in data.rows.size():
		var row: Dictionary=data.rows[r]
		var y: float=top()+line_height()*2.1*r
		var shown: String=L.f("%d of %d",[int(row.count),int(data.total)])
		write(row.name,Vector2(12.0,y+line_height()*0.7),size.x-24.0,HORIZONTAL_ALIGNMENT_LEFT,UiTheme.INK,UiTheme.heading_font())
		for i in data.total: mark(1 if i<int(row.count) else 5,Vector2(12.0+step*(i+0.5),y+line_height()*1.45),INKS[int(i>=int(row.count))])
		write(shown,Vector2(12.0+step*data.total+words*0.6,y+line_height()*1.45+words*0.35))
		hits.append([Rect2(0,y,size.x,line_height()*2.0),"%s: %s" % [row.name,shown]])

func draw_floor() -> void:
	var far:=Vector2(1.0,0.0)
	for at in data.places.values(): far=far.max(Vector2(at[0],at[1]))
	var start:=Vector2(maxf(text_width(L.t("Start"))+20.0,words*4.0),size.y-line_height()*1.7)
	var step:=Vector2((size.x-start.x-words*13.0)/far.x,(start.y-top()-line_height()*1.2)/maxf(far.y,1.0))
	var spot=func(along: float, into: float) -> Vector2: return start+Vector2(along*step.x,-into*step.y)
	var aisles: Dictionary={} # metres along the front: how deep the aisle is
	for at in data.places.values(): aisles[float(at[0])]=maxf(aisles.get(float(at[0]),0.0),float(at[1]))
	var wide: float=words*2.0
	draw_line(start,spot.call(far.x,0.0),GRID,wide)
	for x in aisles:
		if aisles[x]>0.0: draw_line(spot.call(x,0.0)+Vector2(0,wide*0.5),spot.call(x,aisles[x])-Vector2(0,wide*0.5),GRID,wide)
		write("%s m" % L.num(x),spot.call(x,0.0)+Vector2(-words*2.5,line_height()*1.4),words*5.0,HORIZONTAL_ALIGNMENT_CENTER,UiTheme.MUTED)
	mark(1,start,INKS[3])
	write(L.t("Start"),Vector2(8.0,start.y+line_height()*1.4))
	if data.rounds:
		for i in data.trips.size():
			var shift: float=(i-(data.trips.size()-1)/2.0)*4.0
			var deepest: Dictionary={}
			for stop in data.trips[i].stops: deepest[float(data.places[stop][0])]=maxf(deepest.get(float(data.places[stop][0]),0.0),float(data.places[stop][1]))
			draw_line(start+Vector2(0,shift),spot.call(deepest.keys().max(),0.0)+Vector2(shift,shift),INKS[i%4],2.5)
			for x in deepest: draw_line(spot.call(x,0.0)+Vector2(shift,shift),spot.call(x,deepest[x])+Vector2(shift,0),INKS[i%4],2.5)
			for stop in data.trips[i].stops: mark(SERIES[i%4],spot.call(data.places[stop][0],data.places[stop][1])+Vector2(shift*2.0,0),INKS[i%4])
	else:
		var all: float=maxf(1.0,data.trips.reduce(func(sum,trip): return sum+trip.times,0))
		var passing=func(test: Callable) -> float: # line width: the share of all trips that go past
			var some: float=data.trips.reduce(func(sum,trip): return sum+(trip.times if test.call(data.places[trip.stops[0]]) else 0),0)
			return 0.0 if some==0.0 else 1.5+wide*some/all
		var before: float=0.0
		var xs: Array=aisles.keys()
		xs.sort()
		for x in xs:
			var front: float=passing.call(func(at): return at[0]>=x)
			if front>0.0: draw_line(spot.call(before,0.0),spot.call(x,0.0),INKS[0],front)
			before=x
			var ends: Array=data.places.values().filter(func(at): return float(at[0])==x and at[1]>0).map(func(at): return float(at[1]))
			ends.sort()
			var low: float=0.0
			for deep in ends:
				var inside: float=passing.call(func(at): return float(at[0])==x and at[1]>=deep)
				if inside>0.0: draw_line(spot.call(x,low),spot.call(x,deep),INKS[0],inside)
				low=deep
	for place in data.places:
		var at: Vector2=spot.call(data.places[place][0],data.places[place][1])
		var here: Array=data.trips.filter(func(trip): return place in trip.stops)
		var names: String=", ".join(here.map(func(trip): return trip.name))
		if not data.rounds: mark(0,at,UiTheme.INK if not here.is_empty() else INKS[3])
		if far.y>0.0:
			# A name ends before the next aisle: what is too long for that takes a second line.
			var next: float=aisles.keys().reduce(func(near,x): return minf(near,x) if x>data.places[place][0] else near,INF)
			var room: float=minf(words*11.0,(next-data.places[place][0])*step.x-wide*1.4)
			draw_multiline_string(get_theme_font("font","Label"),at+Vector2(wide*0.7,words*0.35),place if data.rounds or names.is_empty() else place+" "+names,HORIZONTAL_ALIGNMENT_LEFT,room,words,2,UiTheme.INK)
		else: # one corridor: names above the places, on two lines in turn so that long ones do not meet
			write(place,at-Vector2(words*5.0,wide),words*10.0,HORIZONTAL_ALIGNMENT_CENTER)
			write(names,at-Vector2(words*9.0,wide+line_height()*(1+data.places.keys().find(place)%2)),words*18.0,HORIZONTAL_ALIGNMENT_CENTER)
		hits.append([Rect2(at-Vector2(wide,wide)*0.6,Vector2(wide,wide)*1.2),place+(": "+names if not names.is_empty() else "")])

func draw_stream() -> void:
	var slot: float=(size.x-24.0)/data.steps.size()
	var days: float=0.0
	var work: float=0.0
	for i in data.steps.size():
		var step: Dictionary=data.steps[i]
		var x: float=12.0+slot*i
		var y: float=top()+line_height()
		var stock: String="?" if step.days==null else L.num(snappedf(step.days,0.01))
		var effort: String="?" if step.work==null else "%s %s" % [L.num(snappedf(step.work,0.01)),data.unit]
		mark(2,Vector2(x+words*1.2,y-words*0.2),INKS[1])
		write(stock,Vector2(x,y+line_height()),words*2.4,HORIZONTAL_ALIGNMENT_CENTER,INKS[1],UiTheme.heading_font())
		var box:=Rect2(x+words*2.6,top()+2.0,slot-words*3.0,line_height()*2.4)
		draw_rect(box,INKS[0],false,2.0)
		write(step.name,box.position+Vector2(4.0,line_height()*0.9),box.size.x-8.0)
		write(effort,box.position+Vector2(4.0,line_height()*1.9),box.size.x-8.0,HORIZONTAL_ALIGNMENT_LEFT,INKS[0],UiTheme.heading_font())
		hits.append([Rect2(x,top(),slot,line_height()*2.4),L.f("%s: waits %s days, work %s",[step.name,stock,effort])])
		days+=0.0 if step.days==null else step.days
		work+=0.0 if step.work==null else step.work
	if days<=0.0: return
	# The same time as one line to scale. Work comes last and at least two pixels wide, so that it can be seen at all.
	var whole: float=days+work/data.day
	var line: float=top()+line_height()*3.1
	var at: float=12.0
	var slivers: Array=[]
	for step in data.steps:
		var wait: float=(size.x-24.0)*(0.0 if step.days==null else step.days)/whole
		var busy: float=(size.x-24.0)*(0.0 if step.work==null else step.work/data.day)/whole
		draw_rect(Rect2(at,line,wait,line_height()*0.8),INKS[1])
		if busy>0.0: slivers.append(Rect2(at+wait,line-3.0,maxf(2.0,busy),line_height()*0.8+6.0))
		at+=wait+busy
	for bar in slivers: draw_rect(bar,INKS[0])
	write(L.t("The whole time, to scale"),Vector2(12.0,line+line_height()*1.8),size.x-24.0,HORIZONTAL_ALIGNMENT_LEFT,UiTheme.MUTED)

func draw_refills() -> void:
	var names: float=minf(size.x*0.3,data.rows.reduce(func(most,row): return maxf(most,text_width(row.name)),0.0)+24.0)
	var tall: float=line_height()*1.8
	for r in data.rows.size():
		var row: Dictionary=data.rows[r]
		var ground: float=top()+line_height()*2.4*(r+1)
		var slot: float=(size.x-names-12.0)/row.left.size()
		var most: float=maxf(1.0,maxf(row.max,row.get("min",0.0)))
		write(row.name,Vector2(12.0,ground-tall*0.4),names-16.0)
		draw_line(Vector2(names,ground),Vector2(size.x-12.0,ground),GRID,1.0)
		for wave in row.left.size():
			var bar:=Rect2(names+slot*wave+2.0,ground-tall*row.left[wave]/most,slot-4.0,tall*row.left[wave]/most)
			draw_rect(bar,INKS[0])
			var text: String=L.f(data.bar,[row.name,wave+1,L.num(row.left[wave])])
			if row.short[wave]>0:
				mark(2,Vector2(bar.get_center().x,ground-tall*0.3),INKS[1])
				write(L.num(row.short[wave]),Vector2(bar.position.x,ground-tall*0.6),bar.size.x,HORIZONTAL_ALIGNMENT_CENTER,INKS[1])
				text+=", "+L.f(data.mark,L.num(row.short[wave]))
			hits.append([Rect2(bar.position.x,ground-tall,bar.size.x,tall),text])
		if not row.has("min"): continue
		var line: float=ground-tall*minf(row.min,most)/most
		draw_dashed_line(Vector2(names,line),Vector2(size.x-12.0,line),INKS[2],2.0,4.0)

func draw_matrix() -> void:
	var names: float=minf(size.x*0.36,data.rows.reduce(func(most,row): return maxf(most,text_width(row.name)),text_width(L.t("People qualified")))+24.0)
	var slot: float=(size.x-names-8.0)/maxi(1,data.columns.size())
	for c in data.columns.size():
		write(data.columns[c],Vector2(names+slot*c+2.0,top()+line_height()*0.7),slot-4.0,HORIZONTAL_ALIGNMENT_CENTER)
		hits.append([Rect2(names+slot*c,top(),slot,line_height()),data.columns[c]])
	for r in data.rows.size()+1:
		var y: float=top()+line_height()*(r+1.0)
		draw_line(Vector2(12.0,y),Vector2(size.x-12.0,y),GRID,1.0)
		var base: float=y+line_height()*0.7
		if r==data.rows.size():
			write(L.t("People qualified"),Vector2(12.0,base),names-20.0,HORIZONTAL_ALIGNMENT_LEFT,UiTheme.INK,UiTheme.heading_font())
			for c in data.columns.size():
				var middle: float=names+slot*(c+0.5)
				write(str(data.counts[c]),Vector2(middle-slot*0.5,base),slot,HORIZONTAL_ALIGNMENT_CENTER,UiTheme.INK,UiTheme.heading_font())
				if data.counts[c]<data.least: mark(2,Vector2(middle+words*1.3,y+line_height()*0.5),INKS[1])
			break
		write(data.rows[r].name,Vector2(12.0,base),names-20.0)
		for c in data.columns.size():
			var can: bool=data.rows[r].cells[c]
			mark(0 if can else 3,Vector2(names+slot*(c+0.5),y+line_height()*0.5),INKS[0 if can else 3])
			hits.append([Rect2(names+slot*c,y,slot,line_height()),"%s · %s · %s" % [data.rows[r].name,data.columns[c],L.t("Qualified") if can else L.t("Not qualified")]])
