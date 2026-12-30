extends RefCounted
## #1752: a tested plan on one printed A4 page, for somebody who has never seen the game: one sentence, the drawing with the
## way the parts take, the figures, what the crew fears, the open questions and what the model leaves out.
const Scenario=preload("res://game/sim/scenario_io.gd")
const LayoutTest=preload("res://game/sim/layout_trial.gd")
const Strain=preload("res://game/sim/layout_strain.gd")
const Voices=preload("res://game/sim/layout_voices.gd")
const BadDays=preload("res://game/sim/layout_bad_days.gd")
const Report=preload("res://game/sim/experiment_report.gd")
const L=preload("res://game/ui/localization.gd")
const TILE=40
## More than this does not fit on the page beside the drawing.
const MAX_VOICES=4
const MAX_QUESTIONS=5
const MAX_SENTENCE=140
const MAX_NAMES=160
const STYLE="@page{size:A4 landscape;margin:8mm}*{box-sizing:border-box}body{margin:0 auto;max-width:281mm;font:11px/1.35 system-ui,sans-serif;color:#16282d}h1{font-size:23px;line-height:1.2;margin:0 0 1mm}h2{font-size:13px;margin:2.5mm 0 1mm;border-bottom:2px solid #d98b39}p,ul,ol{margin:0}ul,ol{padding-left:4.5mm}main{display:grid;grid-template-columns:165mm 1fr;gap:0 6mm}header,footer{grid-column:1/-1}svg{width:100%;height:118mm}table{border-collapse:collapse;width:100%}th,td{padding:.7mm 1mm;border-bottom:1px solid #9eb4ad;text-align:left}td{text-align:right;font-weight:600}.write{border-bottom:1px solid #666;height:6mm}footer{font-size:10px;margin-top:2mm}@media screen{body{padding:16px;font-size:14px}main{gap:0 24px}svg{height:auto}}"

## The sentence the sheet starts with until the designer writes a better one.
static func first_sentence(result: Dictionary) -> String:
	if result.on_time==result.orders: return L.f("All %d orders leave on time, the last one after %d min.",[result.orders,result.minutes])
	return L.f("%d of %d orders leave on time. This plan is not ready.",[result.on_time,result.orders])

## `result` comes from LayoutTest.run with its frames; `rows` are the bad days this plan went through, or empty.
static func html(result: Dictionary, sentence: String, names: String="", rows: Array=[]) -> String:
	var study: Dictionary=Strain.study(result)
	var places: Dictionary=Strain.together(study.people)
	var worst: Array=Strain.worst(places)
	var model=Scenario.parse(result.plan).model
	var name: String=L.t(str(JSON.parse_string(result.plan).name))
	var page: Array[String]=['<!doctype html><html lang="%s"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>%s</title><style>%s</style><main>' % ["es" if L.spanish() else "en",said(name),STYLE]]
	page.append("<header><h1>%s</h1><p>%s</p></header>" % [said(sentence.strip_edges().left(MAX_SENTENCE)),said(L.f("Floor plan: %s. A plan to talk about, tested in a game.",[name]))])
	page.append("<div>"+drawing(model,result,worst)+"<p>"+said(legend(worst))+"</p></div><div>")
	page.append("<h2>%s</h2><table>" % said(L.t("The numbers of one shift")))
	for row in figures(result,model): page.append("<tr><th>%s</th><td>%s</td></tr>" % [said(row[0]),said(row[1])])
	page.append("</table>")
	if not worst.is_empty():
		page.append("<h2>%s</h2><ol>" % said(L.t("The hardest places")))
		for cell in worst: page.append("<li>%s: %s</li>" % [said(Strain.place_name(study,cell)),said(L.t(Strain.LABELS[Strain.main_kind(places[cell])]).to_lower())])
		page.append("</ol>")
	page.append("<h2>%s</h2><ul>" % said(L.t("What the crew of the game fears")))
	for person in study.people.slice(0,MAX_VOICES): page.append("<li>%s: “%s”</li>" % [said(person.name),said(Voices.fear(study,person).text)])
	page.append("</ul><h2>%s</h2><ul>" % said(L.t("Open questions")))
	for question in questions(result,study,places,worst,rows): page.append("<li>%s</li>" % said(question))
	page.append("</ul><h2>%s</h2><div class=\"write\"></div><div class=\"write\"></div><div class=\"write\"></div></div>" % said(L.t("What do you like, and what do you fear?")))
	page.append("<footer><h2>%s</h2><p>%s</p>" % [said(L.t("What this plan does not tell you")),said(" ".join(limits(model)))])
	if not names.strip_edges().is_empty(): page.append("<p><strong>%s</strong> %s</p>" % [said(L.t("Made with the help of:")),said(names.strip_edges().left(MAX_NAMES))])
	page.append("</footer></main></html>")
	return "\n".join(page)

static func said(text: String) -> String: return Report.escape(text)

static func legend(worst: Array) -> String:
	var parts: Array=[L.t("Lines between the places: the way people carry parts; a thicker line is used more often."),L.t("Dot: where somebody stands to work.")]
	if not worst.is_empty(): parts.append(L.t("Numbers in a circle: the hardest places."))
	parts.append(L.t("Dark squares: walls, columns or no floor."))
	return " ".join(parts)

static func figures(result: Dictionary, model) -> Array:
	return [[L.t("Orders on time"),L.f("%d of %d",[result.on_time,result.orders])],
		[L.t("Last order out after"),L.f("%d min",[result.minutes]) if result.out==result.orders else L.t("Not all out")],
		[L.t("Steps walked"),str(result.steps)],
		[L.t("Price of the machines"),L.money(result.cost)],
		[L.t("People and machines"),"%d · %d" % [result.crew,result.stations.size()]],
		[L.t("Size of the floor"),L.f("%d × %d squares",[model.site_width(),model.site_height()])]]

## What the test leaves open, the most telling first.
static func questions(result: Dictionary, study: Dictionary, places: Dictionary, worst: Array, rows: Array) -> Array:
	var asked: Array=[]
	var broken: Dictionary=BadDays.first_break(rows)
	if rows.is_empty(): asked.append(L.t("Which bad day breaks this plan? Nobody has tried yet."))
	elif not broken.is_empty(): asked.append(L.f("What do we do on this day: %s?",[L.t(BadDays.name_of(broken.id)).to_lower()]))
	for index in worst.size():
		match Strain.main_kind(places[worst[index]]):
			"alone": asked.append(L.f("Place %d: who notices when somebody needs help here?",[index+1]))
			"blind": asked.append(L.f("Place %d: how do people see each other before they meet?",[index+1]))
			"reach": asked.append(L.f("Place %d: how does somebody get to the far side of %s?",[index+1,LayoutTest.shown_name(study.machines[worst[index]].name)]))
			"walk": asked.append(L.f("Place %d: can this way be shorter?",[index+1]))
	if str(JSON.parse_string(result.plan).get("input_sources",{}).get("process_minutes","estimate"))!="measured": asked.append(L.t("The working times are guesses. Who can measure them?"))
	return asked.slice(0,MAX_QUESTIONS)

static func limits(model) -> Array:
	var tile: int=int(model.s.site.get("tile_cm",0))
	return [L.t("One shift was played once; no two real days are the same."),
		L.f("One square is %d cm wide, and nothing smaller is drawn.",[tile]) if tile>0 else L.t("The real size of a square has not been set, so do not measure on this drawing."),
		L.t("Noise, heat, light, dust and weather are not in the model."),
		L.t("The hardest places only compare squares with one another."),
		L.t("This is not a safety check, an ergonomic assessment or a building permit, and no expert has reviewed it.")]

## The floor from above, drawn to be printed: walls, machines with their names, where people stand, and the way of the parts.
static func drawing(model, result: Dictionary, worst: Array) -> String:
	var wide: int=model.site_width()*TILE
	var deep: int=model.site_height()*TILE
	var out: Array[String]=['<svg viewBox="-4 -4 %d %d" role="img" aria-label="%s"><defs><marker id="way" viewBox="0 0 8 8" refX="5" refY="4" markerWidth="13" markerHeight="13" markerUnits="userSpaceOnUse" orient="auto"><path d="M0 0L8 4L0 8z" fill="#a8430f"/></marker></defs>' % [wide+8,deep+8,said(L.t("Floor plan seen from above"))]]
	for y in model.site_height():
		for x in model.site_width():
			out.append('<rect x="%d" y="%d" width="%d" height="%d" fill="%s" stroke="#cfd8d3"/>' % [x*TILE,y*TILE,TILE,TILE,"#fbfaf4" if model.floor_has(Vector2i(x,y)) else "#5d6966"])
	for door in [[model.receiving_cell(),"Entry"],[model.dispatch_cell(),"Exit"]]:
		out.append('<rect x="%d" y="%d" width="%d" height="%d" fill="#f4bb61" stroke="#16282d" stroke-width="2"/>' % [door[0].x*TILE+2,door[0].y*TILE+2,TILE-4,TILE-4])
	for index in model.s.stations.size():
		for cell in model.station_cells(model.s.stations[index]): out.append('<rect x="%d" y="%d" width="%d" height="%d" fill="#bcd6cd" stroke="#0f6f66" stroke-width="2"/>' % [cell.x*TILE,cell.y*TILE,TILE,TILE])
	for link in model.s.get("links",[]):
		var route: Array=link.get("route",[]) if link.get("route",[]).size()>1 else [link.from,link.to]
		out.append('<polyline points="%s" fill="none" stroke="#16282d" stroke-width="3" stroke-dasharray="7 5"/>' % " ".join(route.map(func(point): return "%d,%d" % middle(model.cell_vec(point)))))
	var ways: Dictionary=carried(result)
	var most: float=ways.values().max() if not ways.is_empty() else 1.0
	for way in ways:
		var from: Array=middle(Vector2i(way.x,way.y))
		var to: Array=middle(Vector2i(way.z,way.w))
		out.append('<path d="M%d %dL%d %dL%d %d" fill="none" stroke="#e8743b" stroke-opacity=".8" stroke-width="%.1f" marker-mid="url(#way)"/>' % [from[0],from[1],(from[0]+to[0])/2,(from[1]+to[1])/2,to[0],to[1],2.0+5.0*ways[way]/most])
	for index in model.s.stations.size():
		var stand: Array=middle(model.service_cell(index))
		out.append('<circle cx="%d" cy="%d" r="6" fill="#0f6f66"/>' % stand)
		var box: Vector2i=model.cell_vec(model.s.stations[index].cell)
		var size: Vector2i=model.footprint_size(model.s.stations[index])
		out.append(label((box.x+size.x/2.0)*TILE,(box.y+size.y/2.0)*TILE,LayoutTest.shown_name(model.station_name(model.s.stations[index])),wide))
	var shared: bool=model.receiving_cell()==model.dispatch_cell()
	for door in [[model.receiving_cell(),L.t("Entry")+(" · "+L.t("Exit") if shared else "")]]+([] if shared else [[model.dispatch_cell(),L.t("Exit")]]):
		out.append(label((door[0].x+0.5)*TILE,(door[0].y+0.5)*TILE,door[1],wide))
	for index in worst.size():
		out.append('<circle cx="%d" cy="%d" r="11" fill="#fff" stroke="#c9503c" stroke-width="3"/><text x="%d" y="%d" font-size="14" font-weight="700" text-anchor="middle">%d</text>' % [worst[index].x*TILE+11,worst[index].y*TILE+11,worst[index].x*TILE+11,worst[index].y*TILE+16,index+1])
	out.append("</svg>")
	return "".join(out)

static func middle(cell: Vector2i) -> Array: return [cell.x*TILE+TILE/2,cell.y*TILE+TILE/2]

## A name with a light edge, so that it reads over lines and squares, kept inside the drawing.
static func label(x: float, y: float, words: String, wide: int) -> String:
	var half: float=words.length()*3.6
	return '<text x="%d" y="%d" font-size="13" font-weight="600" text-anchor="middle" fill="#16282d" stroke="#fff" stroke-width="4" paint-order="stroke">%s</text>' % [clampf(x,half,maxf(half,wide-half)),y+5,said(words)]

## How often parts were carried from one tile to the next: Vector4i(from, to) -> steps.
static func carried(result: Dictionary) -> Dictionary:
	var ways: Dictionary={}
	for index in range(1,result.frames.size()):
		for person in result.crew:
			var was: Array=result.frames[index-1].crew[person]
			var cell=Vector2i(result.frames[index].crew[person][0])
			if was[1]!="Carrying" or Vector2i(was[0])==cell: continue
			var way=Vector4i(int(was[0].x),int(was[0].y),cell.x,cell.y)
			ways[way]=int(ways.get(way,0))+1
	return ways
