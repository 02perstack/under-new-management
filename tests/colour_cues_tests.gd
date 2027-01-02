extends "res://tests/test_case.gd"
## #1687 (ACC-6060 to ACC-6062): nothing in the game is told by colour alone.
##  - ACC-6060: PLACES lists every line of the game that chooses a colour by a condition, with what says the same without
##    colour. A new line of that kind fails here until it has its shape, pattern or word and a place in the list.
##  - ACC-6061: the marks on the floor, the series and parts of the charts and the names in the 3D views.
##  - ACC-6062: no text tells the player to find something by its colour alone.
## Limitation: this reads the source and what is handed to the renderer. No person with another colour vision has looked at it.

const L=preload("res://game/ui/localization.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const Painter=preload("res://game/render/floor_painter.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const SafetyWork=preload("res://game/sim/safety_work.gd")

## Colour that carries no meaning: skins, materials, light, shadow, texture, or the look of a control in use.
const LOOK="looks only"
## file -> {part of the line: what says the same without colour}
const PLACES={
	"main.gd":{
		"TEAL if j.status==\"Delivered\"":"the row says the order's state in words, with ! before a problem",
		"GOLD if count>0 else INK":"a badge with ! and the number",
	},
	"planner/layout_trial_panel.gd":{"row.better>0 else UiTheme":"the words better and worse, and + or −"},
	"planner/site_plan.gd":{
		"Color(\"ffd98a\") if entry[4]":"an outline round what is picked up",
		"if busy else UiTheme.CREAM":"the word Working on the plate",
		"if remark.fear else":"the plate says likes this or fears this",
		"if problem.is_empty() else Color(\"c9503c\")":"a plate with the reason, or Fits here",
	},
	"render/campaign_map_art.gd":{"if selected else Color(\"755644\")":"an outline round the chosen place","if selected else Color(\"f1e2be\")":"an outline round the chosen place"},
	"render/crew_look.gd":{"var hand: Color=":LOOK,"var sleeve: Color=":LOOK,"var shell: Color=":LOOK},
	"render/daybreak.gd":{"if (i+j)%2 else":LOOK},
	"render/dock_truck_art.gd":{"if pose.get(\"inbound\",false) else":"the truck's label: ARRIVING, CARRIER or DEPARTING"},
	"render/floor_art.gd":{"if RealArt.covers(canvas) else Color.WHITE":LOOK},
	"render/floor_painter.gd":{
		"main.floor_geometry.seams,":LOOK,
		"if phase in [1,2] else":LOOK,
		"if marks[tile]==\"medium\" else":"! for a medium risk and !! for a high one",
		"if region.surface==\"gravel\" else":LOOK,
		"if i%2 else Color(\"fff5cc\")":LOOK,
		"if stopped else Color(\"b4e0d2\")":"a cross on a belt that stands still",
		"if obj.index==main.selected_station else Color(\"96998d\")":"the selected machine is the only one with its name on the floor",
		"var color: Color=FLOOR_TEAL if main.placement_error.is_empty() else WARNING_RED":"a cross on every tile that is refused, and the reason in words",
		"var color: Color=WARNING_RED if closed else FLOOR_GOLD":"a bar on every closed tile, and the room's sign in words",
		"main.session_ended() else Color(0.06,0.10,0.24,alpha)":LOOK,
		"if commissioning else Color(\"b66d41\")":"stripes that lean the other way",
		"var tint: Color=FLOOR_TEAL if main.placement_tool.paint_error()":"a cross on every tile that is refused",
		"var tint: Color=FLOOR_TEAL if main.placement_error.is_empty() else FLOOR_GOLD":"a cross on every tile when a pulled wall is refused, and the reason in words",
		"Company.chosen(main.model.s) else UiTheme.CREAM":LOOK,
		"var colour: Color=WARNING_RED if output_full(index)":"a cross for stopped or full, a ring for waiting",
		"var colour: Color=WARNING_RED if tags.any(":"a cross, and the reason in words",
		"if finding.ok else (FLOOR_GOLD if finding[\"class\"]==\"unknown\"":"a cross, and the reason in words",
		"if not seen.breaches.is_empty() else FLOOR_TEAL":"a cross, and the reason in words",
		"FLOOR_GOLD if index==main.selected_worker":"a ring under the selected person",
		"FINDING_COLOURS[finding.check] if finding.ok else WARNING_RED":"cross, ring, bars or dots",
	},
	"render/screen_art.gd":{"else Color.MAGENTA":LOOK},
	"render/vehicle_art.gd":{"if truck.direction==\"in\" else STRIPE_TEAL":"the sign of the door says IN or OUT"},
	"ui/build_catalogue_ui.gd":{
		"if swatch.a>0 else":LOOK,
		"\"CardButtonOn\" if key==tab":"a mark before the open tab",
		"\"ChipButtonOn\" if index==filter":"a line under the chosen filter",
		"else UiTheme.TEAL":LOOK,
		"\"CardButtonOn\" if on else \"CardButton\"":"a tick on the chosen card",
	},
	"ui/build_shelf.gd":{"if state==\"disabled\" else Color.WHITE":LOOK},
	"ui/catalogue_print.gd":{"PEACH if open else":"a mark before the open tab","WHITE_PAPER if state==\"normal\"":"a thicker outline"},
	"ui/diagram_builder.gd":{"UiTheme.TEAL_TINT if id==picked":"a second outline round the box in hand"},
	"ui/floor_3d.gd":{"if thumb.dot(way)>0.35":LOOK,"if event.pressed else Color.WHITE":LOOK},
	"ui/floor_camera.gd":{"if index==int(chip.nth) else UiTheme.MUTED":"the place in words, such as 2 / 3"},
	"ui/floor_hud.gd":{
		"if index!=game.selected_worker else UiTheme.TANGERINE":"a larger dot",
		"UiTheme.INK if index<=at else":"the speed in figures",
		"if host.model.s.cash>=0 else UiTheme.WARN_INK":"the minus sign",
		"\"ChipButtonOn\" if on else \"ChipButton\"":"a dot before the open view",
		"\"ChipButtonAccent\" if on else \"ChipButton\"":"a dot before the chosen walls",
		"\"RailButtonOn\" if rail_on.get":"a thick edge",
		"if host.foreman.on_card() else \"IconButton\"":"the foreman names the button",
		"var hues=[":"the figure and its caption",
		"face.border_color=[":"the figure and its caption",
	},
	"sim/market_rule.gd":{"PAPER if mine.way==\"paper\"":"no colour: PAPER is a price for papers"},
	"ui/energy_hunt.gd":{"\"ChipButtonAccent\" if flagged":"a tick before a kind you noted"},
	"ui/hazard_hunt.gd":{"\"ChipButtonAccent\" if flagged":"a tick before a kind you noted"},
	"ui/hud_panels.gd":{"\"AccentButton\" if short.get(":"the first line of the page says what to do","\"AccentButton\" if kind in short.get(":"the line of the material says how many are short","\"AccentButton\" if stopped or":"the line of the spare parts says how many there are"},
	"ui/inventory_surface.gd":{"HIGHLIGHT_CORAL if mark.highlight":"the word FULL"},
	"ui/lesson_list.gd":{"UiTheme.LEAF if kind==\"passed\"":"a tick in the ring"},
	"ui/market_year.gd":{"if i==Season.seat(market) else Color.WHITE":"the name Your firm on the card"},
	"ui/module_player.gd":{"UiTheme.LEAF_TINT if done":"one word for the result on the card"},
	"ui/page_chart.gd":{"Color.WHITE if tall else UiTheme.INK":LOOK,"UiTheme.INK if not here.is_empty() else INKS[3]":"the names of the trips that stop there"},
	"ui/placement_tool.gd":{"if main.placement_error.is_empty() else Color(\"f28b82\")":"a cross on every tile that is refused, and the reason in words"},
	"ui/session_panels.gd":{
		"if mode==\"paper\" else":LOOK,"if surface_kind==\"ledger\"":LOOK,
		"UiTheme.WARN_TINT if delta>0":"the words Late and On time",
		"UiTheme.WARN_TINT if minutes<0":"the words Overdue by and Due in",
		"if entry.event in [\"ignored\",\"broken\"]":"the event in words",
		"var process=note(":"the word Qualified or Skill gap in the same row",
		"var team=note(":"the number of people and their names",
		"\"Qualified\" if kind in worker.skills":"the word Qualified or Skill gap",
		"fill.color=Color(\"ad4d30\") if late":"the words Late and On time in the same row",
		"var timing=note(":"the words Late and On time",
		"L.t(\"Next deadline\")":"the words Overdue by and Due in",
		"var tint=UiTheme.TEAL_TINT if i<3":LOOK,"colour if slot==\"fill\"":LOOK,"if key==\"background\" else colour":LOOK,
	},
	"ui/shell.gd":{"UiTheme.MUTED if button.disabled":LOOK,"if button==landing_button or label==":LOOK,"UiTheme.MUTED if screen!=TITLE":LOOK,"style.border_color=accent if state":"a button that cannot be pressed has no shadow","UiTheme.CARD if paper":LOOK,"UiTheme.BUTTER if id==TITLE":LOOK},
	"ui/talk_page.gd":{"UiTheme.TEAL_TINT if mine":"who speaks, by name and by side"},
	"ui/workshop_3d.gd":{"UiTheme.CREAM if station else":"the name, and a state after a machine's"},
}
## theme_contrast_tests.gd checks the theme itself; the other two hold text.
const NOT_READ=["ui/ui_theme.gd","ui/localization_es.gd","ui/learning_es.gd"]

var game

## Records what is drawn, so marks can be compared without a screen.
class Canvas:
	var zoom: float=1.0
	var shapes: Array=[]
	func draw_primitive(points, _colors, _uvs, _texture=null) -> void: shapes.append(Array(points).map(func(at): return at.round()))

func run() -> void:
	L.install()
	L.select_locale("en")
	every_choice_of_colour()
	marks_differ()
	charts()
	instructions()
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	await floor_marks()
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: colour cues %d checks: ACC-6060 ACC-6061 ACC-6062" % checks)
	quit(0 if failures.is_empty() else 1)

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

# ------------------------------------------------------------------ ACC-6060

func scripts(folder: String) -> Array:
	var out: Array=[]
	for sub in DirAccess.get_directories_at(folder): out.append_array(scripts(folder.path_join(sub)))
	for file in DirAccess.get_files_at(folder): if file.ends_with(".gd"): out.append(folder.path_join(file))
	return out

func every_choice_of_colour() -> void:
	var name: String="\\b(?:[A-Z]+_)*(?:TINT|INK|INKS|RED|GOLD|TEAL|LEAF|CORAL|PEACH|CREAM|BUTTER|STONE|PAPER|SAND|TANGERINE|MUTED)(?:_(?:DARK|MID|TINT))?\\b"
	var button: String="\"\\w*(?:ButtonOn|ButtonAccent|AccentButton|Tint)\""
	var chosen:=RegEx.create_from_string("(?:Color\\([^()]*(?:\\([^()]*\\))?[^()]*\\)|(?:[A-Za-z_.]*%s)(?:\\[[^\\]]*\\])?|%s)\\)? if .* else |.* if .* else \\(?(?:Color\\b|%s|[A-Za-z_.]*%s\\b)" % [name,button,button,name])
	var used: Dictionary={}
	for path in scripts("res://game"):
		var file: String=path.trim_prefix("res://game/")
		if file in NOT_READ: continue
		var row: int=0
		for line in FileAccess.get_file_as_string(path).split("\n"):
			row+=1
			var code: String=line.strip_edges().get_slice(" # ",0)
			if code.begins_with("#") or code.begins_with("const ") or chosen.search(code)==null: continue
			var known: Array=PLACES.get(file,{}).keys().filter(func(part): return code.contains(part))
			check(not known.is_empty(),"ACC-6060: %s:%d chooses a colour. Say the same with a shape, a pattern or a word, then add the line to PLACES: %s" % [file,row,code.left(150)])
			for part in known: used[file+part]=true
	for file in PLACES:
		for part in PLACES[file]: check(used.has(file+part),"ACC-6060: PLACES has a line that is gone: %s: %s" % [file,part])

# ------------------------------------------------------------------ ACC-6061

func marks_differ() -> void:
	var seen: Dictionary={}
	for mark in Painter.TILE_MARKS:
		var canvas:=Canvas.new()
		var painter=Painter.new(canvas)
		painter.mark_tile(Vector2(50,50),mark,Color.RED)
		check(not canvas.shapes.is_empty() and not seen.has(str(canvas.shapes)),"%s is a drawing of its own" % mark)
		seen[str(canvas.shapes)]=mark
		check(painter.tile_marks==[[canvas,mark,Vector2(50,50)]],"%s is noted for its layer" % mark)

func luminance(colour: Color) -> float:
	var part=func(value: float): return value/12.92 if value<=0.03928 else pow((value+0.055)/1.055,2.4)
	return 0.2126*part.call(colour.r)+0.7152*part.call(colour.g)+0.0722*part.call(colour.b)

func charts() -> void:
	for ink in PageChart.INKS:
		check(1.05/(luminance(ink)+0.05)>=4.5,"a chart's %s has 4.5:1 against its white page, as text and as a mark (%.2f)" % [ink.to_html(false),1.05/(luminance(ink)+0.05)])
	var firms: Array=["North","East","South","West"]
	var cash=PageChart.cash("Cash",firms,[{"label":"1","values":[1.0,2.0,3.0,4.0]},{"label":"2","values":[4.0,3.0,2.0,1.0]}])
	var plan: Dictionary={"places":{"A":[4,0],"B":[8,0]},"trips":firms.map(func(firm): return {"name":firm,"stops":["A","B"],"times":1,"metres":10})}
	for chart in [cash,PageChart.floor_map("Rounds",plan),PageChart.trend("Trend",firms,[{"label":"1","shift":1,"values":[0.1,0.2,0.3,0.4]}])]:
		var shapes: Array=chart.legend.map(func(entry): return entry[1])
		check(shapes==PageChart.SERIES,"four lines on the %s chart have four different markers: %s" % [chart.kind,shapes])
		check(3 not in shapes and 4 not in shapes,"and no marker is a dash that disappears in its own line")
		chart.free()
	for chart in [PageChart.parts("Time",[["Walking",60],["Working",30],["Waiting",10]]),PageChart.shares("Orders",[["Walking",60],["Working",30],["Waiting",10]])]:
		root.add_child(chart)
		check(range(3).all(func(i): return chart.legend[i][2].begins_with("%d. " % (i+1))),"the parts of a bar are numbered in its legend: %s" % [chart.legend])
		check(chart.part_label(0,200.0)=="1. 60%" and chart.part_label(2,20.0)=="3" and chart.part_label(2,3.0)=="","and the same number stands in the bar")
		chart.free()

func mark_names(layer) -> Array:
	return game.floor_painter.tile_marks.filter(func(row): return row[0]==layer).map(func(row): return row[1])

func drawn() -> Array:
	game.queue_redraw()
	game.floor_backdrop.queue_redraw()
	await settle()
	return mark_names(game)

func floor_marks() -> void:
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/mature-workshop.json")).is_empty(),"the large workshop opens")
	await settle()
	var model=game.model
	var painter=game.floor_painter
	game.set_floor_view(0)
	check((await drawn()).is_empty(),"a floor with nothing to tell has no marks: %s" % [mark_names(game)])
	# Machines: the 3D views have only a lamp, so the name says the state.
	model.s.stations[0].broken=true
	game.set_floor_view(2)
	var states: Array=range(model.s.stations.size()).map(func(index): return painter.machine_state(index))
	var marks: Array=await drawn()
	check(marks.count("cross")>=1 and marks.count("cross")==states.filter(func(state): return state in ["failed","blocked"]).size(),"every stopped machine has a cross in the Capacity view: %s" % [marks])
	check(marks.count("ring")==states.filter(func(state): return state in ["starved","material","serviced"]).size(),"every waiting one has a ring: %s" % [states])
	check(painter.lens_legend().contains("cross: stopped or full") and painter.lens_legend().contains("ring: waiting"),"and the legend says so")
	model.s.stations[0].erase("broken")
	# Zones carry the site designer's letters.
	game.set_floor_view(1)
	var letters: String=L.t("S storage · H handoff · A aisle")
	model.s.site.erase("zones")
	check(not painter.lens_legend().contains(letters),"no letters are explained where no zone is marked")
	model.s.site.zones={"storage":[[1,1]],"aisle":[[2,1]]}
	check(painter.lens_legend().contains(letters),"the letters of the zones are explained")
	model.s.site.erase("zones")
	# Belts.
	game.set_floor_view(0)
	if not model.s.has("links"): model.s.links=[]
	var still: int=(await drawn()).count("cross")
	model.s.links.append({"from":[1,1],"to":[3,1],"route":[[1,1],[2,1],[3,1]],"minutes":2,"outages":[[0,99999]]})
	check((await drawn()).count("cross")==still+1,"a belt that stands still has a cross")
	model.s.links.pop_back()
	# Risk at a machine: medium and high are ! and !!.
	Hazards.add_area(model,0,"guarding",10)
	Hazards.add_area(model,0,"noise",10)
	Hazards.add_area(model,0,"spill",10)
	Hazards.add_area(model,1,"spill",5)
	var bands: Array=SafetyWork.floor_marks(model).values()
	await drawn()
	var risks: Array=mark_names(game.floor_backdrop)
	check(not bands.is_empty() and risks.count("notice")==bands.count("medium") and risks.count("alarm")==bands.count("high"),"each risk on the floor has ! or !!: %s, %s" % [bands,risks])
	# The way out, beside machines in nearly the same green.
	Hazards.mark_egress(model,[[0,4],[1,4]])
	game.set_floor_view(5)
	check((await drawn()).count("bars")==2,"each tile of the way out has bars")
	check(painter.lens_legend().contains("a cross marks a problem"),"the Services view explains its cross")
	model.s.erase("hazards")
	game.set_floor_view(0)
	# Placing: what is refused has a cross.
	game.set_build_mode(true)
	game.begin_build(0)
	game.hover=model.cell_vec(model.s.stations[0].cell)
	game.placement_tool.update_placement()
	check(not game.placement_error.is_empty() and "cross" in await drawn(),"a machine that does not fit shows a cross: "+game.placement_error)
	var free:=Vector2i(-1,-1)
	for y in model.site_height():
		for x in model.site_width():
			if free.x>=0: break
			game.hover=Vector2i(x,y)
			game.placement_tool.update_placement()
			if game.placement_error.is_empty() and game.placement_findings.all(func(finding): return finding.ok): free=game.hover
	if free.x>=0:
		game.hover=free
		game.placement_tool.update_placement()
		marks=await drawn()
		check("cross" not in marks and "ring" in marks and "bars" in marks,"one that fits shows its working space and its clear side, and no cross: %s" % [marks])
	check(free.x>=0,"the workshop has room for a machine")
	game.placement_tool.cancel_tool()
	game.set_build_mode(false)

# ------------------------------------------------------------------ ACC-6062

## Every English text of the game that names a colour. Each names the thing too, or the colour is the subject itself.
const COLOUR_TEXTS=["%s is not red-tagged.","Colour of the floor","Red-tag %s before disposing of it.","Red-tagged %s (%d crew minutes).","Sign colour · %s","Company colour","No company colour","The look of the site names a finish or colour that does not exist.","Company colour: signs, vehicles and clothing",
	"Blue tiles","Grey carpet","Green epoxy","Sage green","Sky blue", # the finishes a builder chooses from
	"Sort: red-tag %s","Teal","Top green","Top yellow",
	"In 3D, the emergency route is the strip of floor inside a painted outline (green).",
	"Shift complete. The orange button in the report is your next step. It is already selected.",
	# A mug, and a sheet of paper that an office writes about.
	"\"Who has got the blue mug?\"","\"The cover sheet of the weekly report is light blue from now on.\"",
	# The weekly review: Green and Red are the words that an owner says. The page paints nothing in them.
	"The chair asks each owner in turn. Green or red, what helps, one action.","Who has a red line? Say it now, before the chair asks. It earns credit.","The figure is red.","Green","Red",
	"Said it was red before anybody asked: %s","Every owner says green or red first."]

func instructions() -> void:
	var colour:=RegEx.create_from_string("(?i)\\b(red|green|blue|orange|yellow|gold|golden|teal|amber|purple|pink|grey|gray|colou?red|colou?rs?|coral)\\b")
	var found: Array=[]
	var read: int=0
	for table in L.TABLES:
		read+=table.size()
		for text in table: if colour.search(text)!=null and text not in COLOUR_TEXTS: found.append(text)
	check(read>5000,"the texts of the game are read: %d" % read)
	check(found.is_empty(),"ACC-6062: these texts name a colour. Name the thing, its shape or its word as well: %s" % [found])
