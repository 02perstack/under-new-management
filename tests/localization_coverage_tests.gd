extends "res://tests/test_case.gd"
## ACC-022: localisation coverage. Fails when a player-facing catalogue string (80 machines, storage,
## handling, packing, rooms, site items, stages, departments, field names and code values) has no
## Spanish key; when catalogue UI, wall or crew-UI source text bypasses localization.gd or lacks
## Spanish; when the Spanish catalogue screen still shows an English source string; or when crew
## events and customer memory produced by the real simulation have untranslated parts.
## English stays the fallback for anything without a key.

const ProjectPanel=preload("res://game/ui/project_panel.gd")
const InventorySurface=preload("res://game/ui/inventory_surface.gd")
const StandardWork=preload("res://game/sim/standard_work.gd")
const ValueStream=preload("res://game/sim/value_stream.gd")
const ConstraintAnalysis=preload("res://game/sim/constraint_analysis.gd")
const FieldGuide=preload("res://game/ui/field_guide.gd")
const ConceptIndex=preload("res://game/ui/concept_index.gd")
const Model=preload("res://game/sim/simulation.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Templates=preload("res://game/sim/planner_equipment_templates.gd")
const BuildCatalogue=preload("res://game/ui/build_catalogue_ui.gd")
const WallView=preload("res://game/ui/wall_view.gd")
const L=preload("res://game/ui/localization.gd")
const EventText=preload("res://game/sim/event_text.gd")
const Products=preload("res://game/sim/product_catalog.gd")
const Zones=preload("res://game/sim/planner_zones.gd")
const Structure=preload("res://game/sim/planner_structure.gd")
const Areas=preload("res://game/sim/planner_area_templates.gd")
const FloorCamera=preload("res://game/ui/floor_camera.gd")
const SiteEditor=preload("res://game/planner/site_editor.gd")
const GuideState=preload("res://game/sim/workshop_guide_state.gd")

## Catalogue fields: shown text keyed by id, code values shown through a keyed word, or not shown.
const SHOWN_TEXT=["name","long","capability","note","format"]
const CODE_VALUES={"kind":"kind","ability":"ability","direction":"direction"}
const NOT_SHOWN=["id","colour","role","department","dress"]
const SECTIONS=["machines","storage","handling","packing","rooms","site"]
## main.gd was split into modules; its moved functions (and their literals) live in the module files.
const SOURCES=["game/ui/build_catalogue_ui.gd","game/ui/casual_mode.gd","game/ui/experiment_ui.gd","game/ui/floor_camera.gd","game/ui/floor_hud.gd","game/render/floor_painter.gd","game/ui/hud_panels.gd","game/main.gd","game/ui/placement_tool.gd","game/ui/report_dialogs.gd","game/ui/shell.gd","game/sim/site_placement.gd","game/sim/room_works.gd","game/ui/room_works_ui.gd","game/ui/wall_view.gd"]

var counts: Dictionary={}

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func run() -> void:
	L.install()
	catalogue_keys()
	source_routing()
	changeover_routing()
	planner_routing()
	shipped_names()
	pieces()
	composed_lines()
	event_templates()
	cases_and_projects()
	wall_and_fallback()
	crew_and_customer_text()
	await spanish_screen()
	reviewed_strings()
	await live_ui_walk()
	await panel_walk()
	L.select_locale("en")
	if failures.is_empty():
		print("Scanned %d literals in %d game files." % [counts.get("scanned",0),counts.get("files",0)])
		print("PASS: Spanish keys for %d catalogue strings (80 machines, storage, handling, packing, rooms, site, stages, departments, fields and codes), %d routed UI literals in the catalogue, wall and crew UI, %d planner strings, %d crew-event and customer-memory messages from the simulation, a Spanish catalogue screen with no English source text left, and English fallback; a live walk compared %d visible HUD, crew card, Development goal dialog and menu texts, tooltips and accessible names in English and Spanish with none left in English outside the allowlist." % [counts.get("catalogue",0),counts.get("literals",0),counts.get("planner",0),counts.get("crew",0),counts.get("walked",0)])
		quit(0)
	else:
		print("FAIL: %d localisation coverage checks failed." % failures.size())
		quit(1)

func key_for(section: String, row: Dictionary, index: int, field: String) -> String:
	if section=="stages": return "catalogue.stage.%d.%s" % [index,field]
	if section=="departments": return "catalogue.department.%s.%s" % [row.id,field]
	return "catalogue.%s.%s" % [row.id,field]

func catalogue_keys() -> void:
	var data: Dictionary=Catalogue.data()
	check(data.get("machines",[]).size()==80,"catalogue has its 80 machines")
	var total: int=0
	for section in SECTIONS+["stages","departments"]:
		var rows: Array=data.get(section,[])
		check(not rows.is_empty(),"catalogue section %s is present" % section)
		for index in rows.size():
			var row: Dictionary=rows[index]
			for field in row:
				var value=row[field]
				if field in NOT_SHOWN: continue
				if section=="departments" and field!="name": continue
				if field in SHOWN_TEXT:
					var key: String=key_for(section,row,index,field)
					check(L.has_spanish(key),"missing Spanish key %s (%s)" % [key,str(value)])
					total+=1
				elif CODE_VALUES.has(field):
					var key: String="catalogue.%s.%s" % [CODE_VALUES[field],str(value)]
					check(L.has_spanish(key),"missing Spanish key %s" % key)
					total+=1
				elif value is String:
					check(false,"unclassified catalogue text field %s.%s = %s: key it in localization_es.gd and this test" % [section,field,value])
				if section in ["storage","handling","packing","rooms","site"] and not field in ["id","name","note"]:
					check(L.has_spanish("catalogue.field."+field),"missing Spanish name for detail field %s" % field)
	counts.catalogue=total
	for key in L.Es.CATALOGUE:
		check(not str(L.Es.CATALOGUE[key]).strip_edges().is_empty(),"empty Spanish text for %s" % key)

## Literal strings handed to the localiser must have Spanish; catalogue UI may not assign raw text.
func source_routing() -> void:
	var literal=RegEx.create_from_string("(?:L\\.(?:t|f)|fixed\\([^,]+,|caption\\([^,]+,|chip\\([^,]+,)\\(?\\s*\"((?:[^\"\\\\]|\\\\.)*)\"")
	var raw=RegEx.create_from_string("\\.(?:text|placeholder_text|tooltip_text)\\s*\\+?=\\s*\"[^\"]*[A-Za-z]{2}")
	var total: int=0
	for path in SOURCES:
		var source: String=FileAccess.get_file_as_string("res://"+path)
		check(not source.is_empty(),"read %s" % path)
		for found in literal.search_all(source):
			var text: String=found.get_string(1).replace("\\n","\n").replace("\\\"","\"")
			check(L.has_spanish(text),"%s: no Spanish for \"%s\"" % [path,text])
			total+=1
		if path=="game/ui/build_catalogue_ui.gd":
			for found in raw.search_all(source):
				check(false,"build_catalogue_ui.gd assigns raw text: %s" % found.get_string())
	for text in BuildCatalogue.UI_STRINGS+BuildCatalogue.FILTERS+BuildCatalogue.SITE_TABS.map(func(tab): return tab[1]):
		check(L.has_spanish(text),"catalogue UI string without Spanish: %s" % text)
		total+=1
	for marker in ["NOTICE","AWAY","TIME OFF","OFF SHIFT","BREAK","DOCK","UNLOAD","EQUIPMENT","OFFICE","AISLE WAIT","MENTOR","TRAINING","SIGN-OFF","STEADY","TIRED","EXHAUSTED"]:
		check(L.has_spanish(marker),"floor marker without Spanish: %s" % marker)
		total+=1
	counts.literals=total
	all_sources_scan()


## #1219, #1004: every game script, not a listed few. A literal handed to L.t / L.f needs Spanish. A literal assigned
## to a property the player sees needs Spanish too, and must be the whole value: Godot translates a whole key on
## its own, but never a piece glued to other text or filled with %, which therefore has to go through L.t / L.f.
## In game/sim the "text" variables are log lines translated on display, so a piece there is covered when it is
## part of a Spanish key, EventText template or pattern.
const PROPERTIES=["text","tooltip_text","placeholder_text","title","dialog_text","ok_button_text","cancel_button_text","accessibility_name","accessibility_description"]
## Literals that are not looked up as written.
const COMPOSED=[
	# Logged by the simulation; EventText holds one template for each filled-in form.
	"#%02d %s waits for %s arriving at %dm%s.",
	"%s completed %s sign-off with %s %s.",
	# Lines with an optional end; EventText holds each form, or L.Es.PATTERNS matches them.
	"Last shift review %+d: %s",
	"Request: %dm–%dm away for %s · %s",
	"NOTICE · leaves at shift %d · %s%s",
	"#%d · minute %d · %s (%s) · %s: %s%s%s",
	"  %s · used %d times · %s%s",
	"It %s takt.",
	"%d × %s for order %s%s.",
	"  %2d  %2d/%d  p=%.3f  limits %.3f–%.3f  %s%s",
	"%d batches (%d still open): elapsed %d = processing %d + queue %d + handling %d + other %d min%s.",
	"Shift %d · %s %s%s · %d on time · $%d · crew %s%s",
	"%s%s · %d/%d units%s",
	"%s#%02d %s · Due at minute %d\n%s",
	"%d batches sent to rework.%s",
	"Minute %d%s · %s",
	"\n[save]\n", # a mark in an exported file
]

var tokens: Array=[]

func all_sources_scan() -> void:
	var lexer=RegEx.create_from_string("(?<str>\"\"\"[\\s\\S]*?\"\"\"|\"(?:[^\"\\\\]|\\\\[\\s\\S])*\"|'(?:[^'\\\\\\n]|\\\\.)*')|(?<com>#[^\\n]*)|(?<id>[A-Za-z_]\\w*)|(?<nl>\\n)|(?<ws>[ \\t\\r]+|\\\\\\r?\\n)|(?<op>\\+=|==|!=|<=|>=|.)")
	var fields=RegEx.create_from_string("%[-+0-9.]*[sdf%]|\\\\[nt]")
	var words=RegEx.create_from_string("[A-Za-z]{2}")
	var decimals=RegEx.create_from_string("%[0-9]*\\.[0-9]+f|%\\+d") # reach the template already written out
	var keys: PackedStringArray=[]
	for table in L.TABLES:
		for key in table: keys.append(str(key))
	for pattern in L.Es.PATTERNS: keys.append(str(pattern[0]))
	var spanish_keys: String="\n".join(keys)
	var files: Array[String]=[]
	scripts("res://game",files)
	for path in files:
		tokens=[]
		for found in lexer.search_all(FileAccess.get_file_as_string(path)):
			for kind in ["str","id","nl","op"]:
				if found.get_start(kind)>=0: tokens.append([kind,found.get_string()])
		for i in tokens.size():
			var word: String=tokens[i][1]
			var routed: bool=word=="L" and token(i+1)=="." and token(i+2) in ["t","f"] and token(i+3)=="("
			var listed: bool=word=="append" and token(i-2)=="lines" and not path.contains("/render/") # a report page, matched line by line when it is shown
			var literals: Array=[]
			if routed: literals=operands(i+4,true)
			elif word in PROPERTIES and token(i+1) in ["=","+="] and not token(i-1) in ["var","const"]: literals=operands(i+2,false)
			elif (word in ["add_item","report_link","report_navigation_link","begin","set_report_style","tool_button","tool_group","dimension"] or listed) and token(i+1)=="(" and token(i-1)!="func": literals=operands(i+2,true)
			elif word=="set_accessible" and token(i+1)=="(" and token(i-1)!="func":
				var at: int=i+2
				var depth: int=0
				while at<tokens.size() and not (token(at)=="," and depth==0):
					depth+=int(token(at) in ["(","[","{"])-int(token(at) in [")","]","}"])
					at+=1
				literals=operands(at+1,false)
			for literal in literals:
				var quote: int=3 if literal[0].begins_with("\"\"\"") else 1
				var body: String=literal[0].substr(quote,literal[0].length()-quote*2)
				if words.search(fields.sub(body,"  ",true))==null: continue
				var text: String=body.c_unescape()
				counts.scanned=counts.get("scanned",0)+1
				if text in COMPOSED: continue
				if routed: check(L.has_spanish(text),"%s: no Spanish for \"%s\"" % [path,body])
				elif listed or path.begins_with("res://game/sim/"):
					for line in decimals.sub(text,"%s",true).split("\n"):
						if words.search(fields.sub(line,"  ",true))==null: continue
						check(spanish_keys.contains(line.lstrip(" ·.")),"%s: composed text with no Spanish template: \"%s\"" % [path,line])
				else:
					check(literal[1] and L.has_spanish(text),"%s: \"%s\" bypasses L.t / L.f or has no Spanish" % [path,body])
	counts.files=files.size()
	check(files.size()>300 and counts.get("scanned",0)>3000,"the whole-game scan finds its files and strings (%d, %d)" % [files.size(),counts.get("scanned",0)])

## #1004: names that reach the screen from data files, which the source scan cannot see.
func shipped_names() -> void:
	for page in FieldGuide.PAGES:
		for text in page: check(L.has_spanish(text),"field guide: no Spanish for \"%s\"" % text)
	var names: Array=ConceptIndex.scenarios().keys()
	for name in names: check(L.has_spanish(name),"no Spanish for the workplace \"%s\"" % name)
	check(names.size()>40,"the shipped workplaces were read (%d)" % names.size())

## Names that go into a longer sentence need Spanish of their own: a translated pattern leaves them as they are.
func pieces() -> void:
	var words: Array=Zones.LABELS.values()+Structure.LABELS.values()+Model.TYPES+Model.MATERIALS
	for area in Areas.AREAS: words.append(area[0])
	words.append_array(["Unmarked","both","north","east","south","west","Both ways","lane","lanes","unlimited","Unlimited entries","Moving","Awaiting putaway","cancelled","Machine outage","Handoff outage","Staff absence"])
	for word in words: check(L.has_spanish(word),"no Spanish for \"%s\", which goes into a sentence" % word)
	L.select_locale("es")
	check(FloorCamera.chip_name({"kind":"station","label":"Cutting"})==L.t("Cutting") and L.t("Cutting")!="Cutting","the badge on a stacked tile names the machine in Spanish")
	check(FloorCamera.chip_name({"kind":"worker","label":"Cutting"})=="Cutting","a person keeps the name they have")
	var editor=SiteEditor.new()
	var detail: String=editor.traffic_tile_detail(Vector2i(2,3),{"tiles":{}},{Vector2i(2,3):"storage"})
	check(detail.contains(L.t("Storage")) and not detail.contains("Storage") and not detail.contains("steps"),"a tile of the traffic study is described in Spanish: %s" % detail)
	if editor is Node: editor.free()
	L.select_locale("en")

## #1004: report lines as the simulation and the desks fill them in; every part of each has Spanish.
func composed_lines() -> void:
	var lines: Array=["  hammer · used 3 times · floor, has a location",
		"It meets takt.","It misses takt.","3 × BRK for order O1 lots L1, L2.","3 × BRK for order O1.","   1   2/20  p=0.100  limits 0.000–0.301  ##",
		"Lot 2 · 4 Sheet stock · Northline · recorded at 12m · split from lot 1 · ON HOLD","Shift 2 · Cutting mastered (replay) · 4 on time · $900 · crew Ana, Bo · customers Cedar",
		"Intake (viewing) · 4/9 units · 3 incoming units reserved","! #03 Field enclosure · Due at minute 90","Minute 12 · #03 · Waiting to start",
		"Repair in progress · 9m remaining","Preventive service costs $120 and takes 8m. It waits for a safe opening.","Planned start at minute 40 · Waiting to start",
		"Expansion · 2 qualifying shifts left. Commissioning checks ready.","Decisions: NOT YET — none · latest outcome same than baseline (scored separately; luck earns no pass)",
		"Future state: A future state can remove only queue time that was observed.","Ana · 4m unloading remaining","Waiting for qualified crew · 4m unloading remaining"]
	lines.append_array(StandardWork.describe(420,60,[{"id":"Cutting","cycle":9.0,"machines":1}],InventorySurface.REFERENCE_SEQUENCE).split("\n"))
	lines.append_array(ValueStream.describe({"batches":2,"open":0,"elapsed":90,"processing":30,"queue":50,"handling":5,"other":5,"reconciled":true,"mean_lead":45.0,"process_ratio":0.33,"average_wip":1.5,"window":60},{"elapsed":65,"mean_lead":32.5,"process_ratio":0.46,"reduction":0.27}).split("\n"))
	lines.append_array(ConstraintAnalysis.describe({"text":"none"},"none").split("\n"))
	for line in lines:
		var misses: Array=L.untranslated_parts(line).filter(func(part): return not part in ["Northline","Ana","Bo","Ana, Bo","##","Intake"] and not RegEx.create_from_string("[A-Za-z]{2}").search(part)==null)
		check(misses.is_empty(),"untranslated %s in the report line: %s" % [str(misses),line])
	counts.composed=lines.size()

func scripts(folder: String, into: Array[String]) -> void:
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd") and not file.ends_with("_es.gd"): into.append(folder+"/"+file)
	for child in DirAccess.get_directories_at(folder): scripts(folder+"/"+child,into)

func token(at: int) -> String:
	return tokens[at][1] if at>=0 and at<tokens.size() else ""

## [literal, whole] for each string that is a direct operand of the expression starting at `at`: not an argument of
## a call, a subscript, a comparison or a dictionary key. Whole means nothing is added to it or formats it.
func operands(at: int, one_argument: bool) -> Array:
	var found: Array=[]
	var open: Array=[]  # [is a call or subscript, is glued to other text]
	const GLUE=["+","%","+="]
	while at<tokens.size():
		var value: String=tokens[at][1]
		if open.is_empty() and (tokens[at][0]=="nl" or value==";" or (one_argument and value in [",",":"])): break
		if value in ["(","[","{"]:
			var before: String=token(at-1)
			var call: bool=before in [")","]"] or (at>0 and tokens[at-1][0]=="id" and not before in ["if","else","and","or","not","in"])
			var depth: int=0
			var end: int=at
			while end<tokens.size():
				depth+=int(token(end) in ["(","[","{"])-int(token(end) in [")","]","}"])
				end+=1
				if depth==0: break
			var method: bool=token(end)=="." and token(end+1) in ["join","format"]
			open.append([call,before in GLUE or token(end) in GLUE or method])
		elif value in [")","]","}"]:
			if open.is_empty(): break
			open.pop_back()
		elif tokens[at][0]=="str" and not open.any(func(level): return level[0]):
			var before: String=token(at-1)
			var after: String=token(at+1)
			var key: bool=after==":" and not open.is_empty()
			if not key and not before in ["==","!="] and not after in ["==","!=","in"]:
				found.append([value,not before in GLUE and not after in GLUE and after!="." and not open.any(func(level): return level[1])])
		at+=1
	return found

## #238: cover all literal translation keys of the new practice (legacy workshop guide
## strings retain their existing coverage) and the authored case's displayed data.
func changeover_routing() -> void:
	var source: String=FileAccess.get_file_as_string("res://game/ui/workshop_guide.gd")
	var marker: int=source.find("func open_changeover_practice(")
	check(marker>=0,"changeover practice source exists")
	if marker<0: return
	var literal=RegEx.create_from_string('L\\.(?:t|f)\\("((?:[^"\\\\]|\\\\.)*)"')
	var keys: Array[String]=[]
	for found in literal.search_all(source.substr(marker)):
		keys.append(found.get_string(1))
	var spec: Dictionary=GuideState.load_learning().get("smed_preparer",{})
	check(not spec.is_empty(),"authored changeover case exists")
	if spec.is_empty(): return
	for key in ["story","decision","question"]: keys.append(str(spec[key]))
	for option in spec.options: keys.append(str(option.label))
	check(keys.size()>=20,"the practice scan finds its player-facing strings")
	var placeholders=RegEx.create_from_string("%[sdf]")
	for key in keys:
		var translated: String=L.spanish_entry(key)
		check(not translated.is_empty() and translated!=key,"changeover practice: missing Spanish for "+key)
		var original_fields: Array=placeholders.search_all(key).map(func(match_result): return match_result.get_string())
		var translated_fields: Array=placeholders.search_all(translated).map(func(match_result): return match_result.get_string())
		check(original_fields==translated_fields,"changeover practice: placeholder mismatch for "+key)
	counts.literals=counts.get("literals",0)+keys.size()

## R5: every planner label, tooltip, title, picker item and localised literal has Spanish, so a new planner
## string without a translation fails here.
func planner_routing() -> void:
	var shown=RegEx.create_from_string("(?:\\b(?:text|tooltip_text|placeholder_text|title|ok_button_text|cancel_button_text|dialog_text|accessibility_name)\\s*=\\s*|add_item\\(|L\\.(?:t|f)\\(|wrapped\\([^,()]+,\\s*|add_equipment_field\\([^,()]+,\\s*)\"((?:[^\"\\\\]|\\\\.)*)\"")
	var letters=RegEx.create_from_string("[A-Za-z]{2}")
	var total: int=0
	for file in DirAccess.get_files_at("res://game/planner"):
		if not file.ends_with(".gd"): continue
		var source: String=FileAccess.get_file_as_string("res://game/planner/"+file)
		for found in shown.search_all(source):
			var text: String=found.get_string(1).replace("\\n","\n").replace("\\\"","\"")
			if letters.search(text)==null: continue
			check(L.has_spanish(text),"game/planner/%s: no Spanish for \"%s\"" % [file,text])
			total+=1
	check(total>300,"the planner scan finds its strings (%d)" % total)
	counts.planner=total

## ACC-4023: rooms, racks, dock doors, vehicles and yards the game names read in Spanish; typed names stay.
func place_names() -> void:
	for pair in [["Door 2","Puerta 2"],["Forklift 3","Carretilla elevadora 3"],["Aisle A1","Pasillo A1"],["Break room 2","Sala de descanso 2"],["Reach truck","Carretilla retráctil"]]:
		check(L.site_name(pair[0])==pair[1],"%s reads %s, not %s" % [pair[0],pair[1],L.site_name(pair[0])])
	for typed in ["Home","Door of Ana","Ana's rack 2","Door 2b","7","Metro Steel","Ana ",""]: check(L.site_name(typed)==typed,"a typed name stays: "+typed)
	var line: String=L.dynamic("Lot 3 put away in Rack A.")
	check("Estantería A" in line and not "Rack" in line,"an event line names the rack as the floor does: "+line)
	var names:={}
	for file in DirAccess.get_files_at("res://Training"):
		if file.ends_with(".json"): shipped_places(JSON.parse_string(FileAccess.get_file_as_string("res://Training/"+file)),"",names)
	check(names.size()>40,"the shipped cases name their places (%d)" % names.size())
	for name in names: check(L.site_name(name)!=name,"no Spanish for the place "+name)
	names.clear()
	for file in DirAccess.get_files_at("res://Training"):
		if file.ends_with(".json"): shipped_places(JSON.parse_string(FileAccess.get_file_as_string("res://Training/"+file)),"",names,["stations"])
	for spec in Templates.all_process(): names[spec[0]]=true
	check(names.size()>120,"the shipped machines name themselves (%d)" % names.size())
	for name in names: check(L.dynamic(name)!=name,"no Spanish for the machine "+name)
	order_names()
	# L.t knows no catalogue rows, so a machine shown through it stays English.
	var plain:=RegEx.create_from_string("L\\.t\\([\\w.()]*station_name\\(")
	for file in DirAccess.get_files_at("res://game/ui"):
		if file.ends_with(".gd"): check(plain.search(FileAccess.get_file_as_string("res://game/ui/"+file))==null,file+" shows a machine name with L.t; use L.dynamic")

## ACC-5195: the orders of the shipped cases have Spanish names, and every page shows them through L.job or L.dynamic.
func order_names() -> void:
	var names: Dictionary={}
	for file in DirAccess.get_files_at("res://Training"):
		if file.ends_with(".json"): shipped_places(JSON.parse_string(FileAccess.get_file_as_string("res://Training/"+file)),"",names,["orders"])
	check(names.size()>120,"the shipped orders were read (%d)" % names.size())
	for name in names: check(L.job(name)!=name and L.dynamic(name)!=name,"no Spanish for the order "+name)
	check(L.job("Pump frame 02")=="Bastidor de bomba 02" and L.job("Ana's frame 2")=="Ana's frame 2","an order keeps its number, and a typed name stays")
	var bare:=RegEx.create_from_string("(?<!L\\.job\\()(?<!L\\.job\\(str\\()(?<!L\\.dynamic\\()(?<!L\\.dynamic\\(str\\()(?<!orders\\[)\\b(?:job|order)\\.name\\b")
	check(bare.search("L.t(job.name)")!=null and bare.search("L.job(job.name)")==null,"the search finds a bare name")
	for file in DirAccess.get_files_at("res://game/ui"):
		if not file.ends_with(".gd"): continue
		for text in FileAccess.get_file_as_string("res://game/ui/"+file).split("\n"):
			if "L.f(" in text: check(bare.search(text)==null,"%s shows an order's name untranslated: %s" % [file,text.strip_edges().left(140)])

func shipped_places(value, key: String, names: Dictionary, lists: Array=["rooms","locations","docks","units","terrain","overhead_cranes"]) -> void:
	if value is Array: for item in value: shipped_places(item,key,names,lists)
	elif value is Dictionary:
		if key in lists and value.get("name") is String: names[value.name]=true
		for field in value: shipped_places(value[field],field,names,lists)

func wall_and_fallback() -> void:
	for index in WallView.MODE_NAMES.size():
		check(L.has_spanish(WallView.MODE_NAMES[index]) and L.has_spanish(WallView.MODE_NAMES[index].to_lower()) and L.has_spanish(WallView.MODE_HELP[index]),"wall mode %s is translated" % WallView.MODE_NAMES[index])
	L.select_locale("en")
	check(WallView.sign_caption("QC lab")=="QC LAB","English room sign")
	check(L.t("Cutaway")=="Cutaway" and L.dynamic("Sam is tired. New batches will take 15% longer until they rest.")=="Sam is tired. New batches will take 15% longer until they rest.","English locale shows English")
	L.select_locale("es")
	check(WallView.sign_caption("QC lab")=="LABORATORIO DE CALIDAD","Spanish room sign: "+WallView.sign_caption("QC lab"))
	check(WallView.sign_caption("Owner's shed")=="OWNER'S SHED","a custom room name falls back to itself")
	place_names()
	check(L.t("Cutaway")=="Corte","Spanish wall mode")
	check(L.t("No such source string")=="No such source string","untranslated text falls back to English")
	check(L.catalogue("m99.name","Future machine")=="Future machine","an unknown catalogue id falls back to its English name")
	# B8: generated campaign products read in Spanish on order lists; a scenario author's own name stays.
	for sector in Products.NAMES:
		for name in sector: check(L.has_spanish(name) and L.job(name)!=name,"product name %s is translated" % name)
	check(L.job("Field enclosure")=="Carcasa de campo" and L.job("Owner's trailer")=="Owner's trailer","order names translate and custom names stay")
	L.select_locale("en")

func business() -> Model:
	var model=Model.new()
	model.start_business(1)
	return model

func worker_index(model, name: String) -> int:
	for index in model.s.workers.size():
		if model.s.workers[index].name==name: return index
	return -1

func gather(model, into: Dictionary) -> void:
	for event in model.s.events: into[str(event)]=true
	for job in model.s.jobs:
		for line in job.get("trace",[]):
			if str(line).contains("fatigue") or str(line).contains("Familiar handover"): into[str(line)]=true

func tick(model, minutes: int, into: Dictionary) -> void:
	for minute in minutes:
		if model.shift_ended(): break
		model.tick()
		gather(model,into)

func crew_and_customer_text() -> void:
	var found: Dictionary={}
	# Fatigue events, self breaks and traced penalties.
	var tired=business()
	tired.tick()
	for worker in tired.s.workers: worker.wellbeing.fatigue=598
	tick(tired,20,found)
	for worker in tired.s.workers: worker.wellbeing.fatigue=820
	tick(tired,150,found)
	for worker in tired.s.workers: found[Wellbeing.summary(tired,worker)]=true
	for note in Wellbeing.observations(tired): found[note]=true
	for worker in tired.s.workers: found[Wellbeing.badge(tired,worker).trim_prefix(" · ")]=true
	# Rapport becoming familiar, and familiar handovers.
	var rapport=business()
	Wellbeing.ensure(rapport)
	for a in rapport.s.workers.size():
		for b in range(a+1,rapport.s.workers.size()): rapport.s.crew_rapport[Wellbeing.pair_key(a,b)]=Wellbeing.RAPPORT_FAMILIAR-1
	tick(rapport,200,found)
	# Notice, commitment, broken commitment and departure.
	var model=business()
	var sam: int=worker_index(model,"Sam")
	model.tick()
	var record: Dictionary=model.s.workers[sam].wellbeing
	record.morale=32
	model.s.business.lead=sam
	tick(model,1000,found)
	model.next_business_shift()
	gather(model,found)
	for worker in model.s.workers: found[Wellbeing.summary(model,worker)]=true
	for note in Wellbeing.observations(model): found[note]=true
	found[Wellbeing.badge(model,model.s.workers[sam]).trim_prefix(" · ")]=true
	found[Wellbeing.retention_talk(model,sam,"ambition")]=true
	found[Wellbeing.retention_talk(model,sam,"rest")]=true
	found[Wellbeing.retention_talk(model,-1,"rest")]=true
	found[Wellbeing.retention_talk(model,worker_index(model,"Mara"),"rest")]=true
	tick(model,1000,found)
	model.next_business_shift()
	tick(model,60,found)
	found[Wellbeing.summary(model,model.s.workers[sam])]=true
	# A kept commitment withdraws the notice.
	var kept=business()
	var ren: int=worker_index(kept,"Ren")
	kept.tick()
	kept.s.workers[ren].wellbeing.morale=20
	tick(kept,1000,found)
	kept.next_business_shift()
	gather(kept,found)
	found[Wellbeing.retention_talk(kept,ren,"rest")]=true
	tick(kept,1000,found)
	kept.next_business_shift()
	gather(kept,found)
	# Life events: requests raised, answered and reviewed at close.
	var life=business()
	life.tick()
	life.s.business.shift=2
	Wellbeing.raise_requests(life)
	gather(life,found)
	for note in Wellbeing.observations(life): found[note]=true
	var jules: int=worker_index(life,"Jules")
	found[Wellbeing.summary(life,life.s.workers[jules])]=true
	found[Wellbeing.respond_request(life,jules,true)]=true
	found[Wellbeing.respond_request(life,jules,true)]=true
	for event in Wellbeing.LIFE_EVENTS:
		var index: int=int(event.place)
		if index==jules and not event.get("illness",false): continue
		life.s.business.shift=int(event.shift)
		Wellbeing.raise_requests(life)
		found[Wellbeing.respond_request(life,index,false)]=true
	gather(life,found)
	life.s.business.shift=2
	Wellbeing.close_shift(life)
	for worker in life.s.workers: found[Wellbeing.summary(life,worker)]=true
	# Customer memory on quotes and in the shift report.
	var customers=business()
	found[customers.customer_relationship_line("Northline Service")]=true
	for record_case in [{"on_time":0,"delivered":1},{"on_time":2,"delivered":4},{"on_time":0,"delivered":2},{"on_time":2,"delivered":2},{"on_time":1,"delivered":1,"revised":1}]:
		customers.s.business.customer_delivery={"Northline Service":record_case}
		for line in customers.bid_summary(0).split("\n"):
			if line.begins_with("Relationship") or line.begins_with("This customer"): found[line]=true
		found[customers.bid_summary(0,true).split("\n")[1]]=true
		for line in customers.customer_delivery_summary().split("\n"): found[line]=true
	var messages: Array=found.keys().filter(func(text): return not str(text).strip_edges().is_empty())
	var expected: Array=["is tired.","is exhausted.","recovery break","(fatigue","Familiar handover","hand work over smoothly","handed in notice",
		"Committed to","You already agreed","has not handed in notice","Choose a worker.","retention commitment was not kept","has left the company",
		"withdrew their notice","Agreed a lighter load","asked for","Approved","has no open request","Declined","Relationship: new customer",
		"Wary after 1 late delivery","Wary after 2 late deliveries","At risk","Preferred supplier","renegotiated","This customer will only",
		"on time","Fatigue ","Morale ","NOTICE · leaves at shift","Left at shift","Last shift review","I've handed in my notice",
		"could I have","Request: ","on my feet"]
	for fragment in expected:
		check(messages.any(func(text): return str(text).contains(fragment)),"the crew fixture produced a message containing \"%s\"" % fragment)
	var crew_words=RegEx.create_from_string("fatigue|Fatigue|Morale|notice|NOTICE|tired|exhausted|break|rapport|handover|hand work|commitment|ambition|left the company|leave|asked for|time away|request|Request|Relationship|customer|\\d+/\\d+ on time|on time, |Approved|Declined|worker|Wary|Preferred|At risk|Building trust|Tired|Exhausted|Left")
	L.select_locale("es")
	var total: int=0
	for text in messages:
		if crew_words.search(text)==null: continue
		total+=1
		var misses: Array[String]=L.untranslated_parts(text)
		var names: Array=Model.new().s.workers.map(func(worker): return worker.name)+["Northline Service","Cedar Works","Avery","Dani","Kit","Noor","Tomas","Lena"]
		misses=misses.filter(func(part): return not part in names and not part.strip_edges().is_empty() and RegEx.create_from_string("[A-Za-z]").search(part)!=null)
		check(misses.is_empty(),"untranslated crew/customer text %s in: %s" % [str(misses),text])
		check(L.dynamic(text)!=text,"Spanish differs from English for: %s" % text)
	counts.crew=total
	L.select_locale("en")

func spanish_screen() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.restart()
	L.select_locale("es")
	await settle()
	var english: Dictionary={}
	var data: Dictionary=Catalogue.data()
	for section in SECTIONS:
		for row in data.get(section,[]):
			for field in SHOWN_TEXT:
				if row.has(field) and L.catalogue("%s.%s" % [row.id,field],str(row[field]))!=str(row[field]): english[str(row[field])]=true
	for index in data.stages.size():
		english[str(data.stages[index].long)]=true
	for text in BuildCatalogue.UI_STRINGS:
		if not text.contains("%") and L.t(text)!=text: english[text]=true
	game.open_build_catalogue("stage:0")
	await settle(4)
	var screen=game.build_catalogue
	for tab in screen.tab_buttons.keys():
		screen.select_tab(tab)
		for index in screen.cards.size():
			screen.selected=index
			screen.show_detail()
			for control in visible_text(screen):
				for part in control.text.split(" · "):
					var clean: String=part.strip_edges().trim_prefix(BuildCatalogue.SELECTED_MARK.strip_edges()).strip_edges()
					check(not english.has(clean),"English \"%s\" shown on the Spanish catalogue (%s, %s)" % [clean,tab,control.name])
				if "accessibility_name" in control and control.get("accessibility_name") is String:
					var spoken: String=control.get("accessibility_name")
					check(not english.has(spoken),"English accessible name \"%s\" (%s)" % [spoken,tab])
	screen.close()
	game.set_build_mode(false)
	game.hud.sync()
	for button in game.hud.wall_buttons:
		check(button.text.trim_prefix("• ") in ["Arriba","Corte","Abajo"],"Spanish wall button: "+button.text)
	L.select_locale("en")
	game.hud.sync()
	check(game.hud.wall_buttons.any(func(button): return button.text.ends_with("Cutaway")),"English wall buttons return")
	game.queue_free()
	await settle()

func visible_text(node: Node) -> Array:
	var found: Array=[]
	for child in node.get_children():
		if child is Control and child.is_visible_in_tree():
			if (child is Label or child is Button) and not child.text.strip_edges().is_empty(): found.append(child)
			found.append_array(visible_text(child))
	return found

## ACC-030: strings an earlier review found bypassing localisation. Each must have Spanish.
const REVIEWED=["Live floor","Talk","Crew file","Close","Mini-map","Click to centre the camera there.","No qualifications yet","Changing for shift",
	"Development goal","Development follow-up","Set goal","Record follow-up","Complete %d %s operations","Set a development goal",
	"Rotate camera left (Q)","Rotate camera right (E)","Zoom out","Zoom in","Manage","Shift plan, products, save a Ghost and other tools.",
	"Return to the live factory floor","Open the Build controls","Catalogue…","%s overlay","CASH","ON TIME","SHIFT %d"]

## Allowlist for the live walk. Every entry is a name or a word that is spelled the same in Spanish;
## nothing else may stay English on a walked screen.
##  - BRAND: the product name is not translated.
##  - SAME_IN_SPANISH: Spanish words identical to their English source ("Cursor", "Normal", "Audio").
## Worker names, product and customer names come from the live model and are removed before checking;
## single capital letters and Ctrl+letter are keyboard keys; digits, times, money and symbols are numbers.
const BRAND=["Under New Management: A Matter of Process","Under New Management:\nA Matter of Process","Under New Management","A Matter of Process","UNDER NEW\nMANAGEMENT","UNDER NEW","MANAGEMENT"]
const SAME_IN_SPANISH=["Cursor","Normal","Audio"]

func reviewed_strings() -> void:
	for text in REVIEWED:
		check(L.has_spanish(text),"reviewed string without Spanish: %s" % text)
	for text in L.Es.HUD:
		check(not str(L.Es.HUD[text]).strip_edges().is_empty(),"empty Spanish HUD text for %s" % text)

## What the player sees: Labels and Buttons draw atr(text) and tooltips are auto-translated the same way.
func shown(control: Control, text: String) -> String:
	return control.atr(text) if not text.is_empty() else text

## Visible texts under `node`, keyed by child-index path, so a rebuilt screen keys the same way.
func collect(node: Node, skip: Array, into: Dictionary, path: String="") -> void:
	for index in node.get_child_count():
		var child: Node=node.get_child(index)
		if not child is Control or not child.is_visible_in_tree() or child in skip: continue
		var key: String="%s/%d" % [path,index]
		if (child is Label or child is Button) and not child.text.strip_edges().is_empty():
			into[key+":text"]={"control":child,"text":shown(child,child.text)}
		if not child.tooltip_text.strip_edges().is_empty():
			into[key+":tooltip"]={"control":child,"text":shown(child,child.tooltip_text)}
		if "accessibility_name" in child and str(child.get("accessibility_name")).strip_edges()!="":
			into[key+":spoken"]={"control":child,"text":str(child.get("accessibility_name"))}
		collect(child,skip,into,key)

func names_in(game) -> Array:
	var names: Array=BRAND.duplicate()
	for worker in game.model.s.workers: names.append(str(worker.name))
	for job in game.model.s.jobs:
		names.append(str(job.get("name","")))
		names.append(str(job.get("customer","")))
	names=names.filter(func(name): return not name.is_empty())
	names.sort_custom(func(a,b): return a.length()>b.length())
	return names

## A piece of shown text still carries English words once names, keys and numbers are removed.
func still_english(part: String, names: Array) -> bool:
	var rest: String=part.strip_edges().trim_prefix("•").strip_edges()
	if rest in SAME_IN_SPANISH: return false
	for name in names: rest=rest.replace(name,"")
	rest=RegEx.create_from_string("\\b(?:Ctrl\\+)?[A-Z]\\b").sub(rest,"",true)
	return RegEx.create_from_string("[A-Za-z]{2,}").search(rest)!=null

## Compares the same controls in English and Spanish part by part; an unchanged part with words is a
## string that bypassed localization.gd (or has no Spanish entry).
func compare_walk(english: Dictionary, spanish: Dictionary, names: Array, label: String) -> void:
	check(not spanish.is_empty(),"the %s walk found visible text" % label)
	for key in spanish:
		if not english.has(key):
			check(false,"%s: %s appears only in Spanish (%s)" % [label,key,spanish[key].text])
			continue
		counts.walked=counts.get("walked",0)+1
		var before: String=english[key].text
		var after: String=spanish[key].text
		var english_parts: PackedStringArray=before.replace("\n"," · ").split(" · ")
		var spanish_parts: PackedStringArray=after.replace("\n"," · ").split(" · ")
		if english_parts.size()!=spanish_parts.size():
			english_parts=PackedStringArray([before])
			spanish_parts=PackedStringArray([after])
		for index in spanish_parts.size():
			if spanish_parts[index]==english_parts[index] and still_english(spanish_parts[index],names):
				check(false,"%s: English \"%s\" left in Spanish %s on %s (%s)" % [label,spanish_parts[index],key.get_slice(":",1),spanish[key].control.name,after.replace("\n"," | ")])

## ACC-080: build mode (hints before and while placing) and the report, business, materials, crew and
## experiment panels, walked in both languages with the same no-English-left rule, including the business
## status and campaign chapter brief (#1004, ACC-2260). Skipped, each for a reason outside this text: the
## materials status label and the report body are composed from simulation text (order lines), and the
## crew observations likewise.
func panel_walk() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.launch_business(1)
	await settle()
	var names: Array=names_in(game)
	# Build mode: the choose-a-machine hint, then a placement hint with and without a blocker.
	game.set_build_mode(true)
	await settle()
	var hints: Array=[]
	for locale in ["en","es"]:
		L.select_locale(locale)
		game.set_build_mode(true)
		var texts: Dictionary={"choose":{"control":game.build_hint,"text":game.build_hint.text}}
		game.build_kind=0
		game.hover=Vector2i(3,3)
		game.update_placement()
		texts["placing"]={"control":game.build_hint,"text":game.build_hint.text}
		game.hover=Vector2i(-5,-5)
		game.update_placement()
		texts["blocked"]={"control":game.build_hint,"text":game.build_hint.text}
		game.keyboard_floor=true
		game.hover=Vector2i(3,3)
		game.update_placement()
		texts["keyboard"]={"control":game.build_hint,"text":game.build_hint.text}
		game.keyboard_floor=false
		game.cancel_tool()
		hints.append(texts)
	check(hints[1].choose.text.begins_with("Elige una máquina"),"Spanish build hint: "+hints[1].choose.text)
	check(hints[1].placing.text!=hints[0].placing.text and hints[1].keyboard.text.contains("Intro coloca"),"Spanish placement hints: %s | %s" % [hints[1].placing.text,hints[1].keyboard.text])
	compare_walk(hints[0],hints[1],names,"build hints")
	var build_tools: Array=[]
	for locale in ["en","es"]:
		build_tools.append(await snapshot(game,locale,game.ui,[game.status,game.mission,game.event_label,game.hud.worker_card]))
	compare_walk(build_tools[0],build_tools[1],names,"build mode HUD")
	game.set_build_mode(false)
	var legacy: Array=[game.status,game.mission,game.event_label,game.inventory_text]
	for entry in [["report","show_report",game.report_panel],["business","open_business",game.business_panel],["materials","open_inventory",game.inventory_panel],
			["crew","open_people",game.people_panel],["experiment","open_experiment",game.experiment_panel]]:
		var shown_rows: Array=[]
		for locale in ["en","es"]:
			L.select_locale(locale)
			game.call(entry[1])
			await settle()
			check(entry[2].is_visible_in_tree(),"the %s panel opens" % entry[0])
			var skip: Array=legacy+[game.report_text,game.people_text]+game.report_links.get_children()
			var into: Dictionary={}
			collect(entry[2],skip,into)
			shown_rows.append(into)
		compare_walk(shown_rows[0],shown_rows[1],names,"%s panel" % entry[0])
		entry[2].hide()
	L.select_locale("es")
	game.open_business()
	await settle()
	check(game.business_text.text.contains("Dominio opcional · Entrega también") and game.business_text.text.contains("Liberación de pedidos"),"ACC-2260: business panel shows the chapter brief and status in Spanish: "+game.business_text.text.replace("\n"," | "))
	game.business_panel.hide()
	game.open_people()
	await settle()
	check(game.people_text.text.contains("/ hora con la plantilla actual") and RegEx.create_from_string("\\$\\s*\\d").search(game.people_text.text)==null,"crew panel header in Spanish money: "+game.people_text.text.split("
")[0])
	game.people_panel.hide()
	L.select_locale("en")
	game.queue_free()
	await settle()

func snapshot(game, locale: String, node: Node, skip: Array) -> Dictionary:
	L.select_locale(locale)
	game.refresh()
	await settle(2)
	var into: Dictionary={}
	collect(node,skip,into)
	return into

## Walks the live floor HUD with a selected worker at two window sizes, the Development goal dialog,
## the crew roster and the title, new game, settings, display and pause menus in both languages.
func live_ui_walk() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.launch_business(1)
	await settle()
	var names: Array=names_in(game)
	# ACC-062 routes the metrics and Ghost comparison lines through L.f templates with locale money, so
	# they are walked. Still skipped, each for a reason outside main.gd text:
	#  - status: a one-shot message set by the action that caused it (here select_worker); refresh()
	#    does not recompose it, so after a locale switch it keeps the language it was written in.
	#  - event_label: simulation.gd log events composed in English ("Installed %s ($%d)." and others),
	#    with no L.dynamic patterns yet.
	var legacy: Array=[game.status,game.event_label]
	for window in [Vector2i(1440,900),Vector2i(800,600)]:
		root.size=window
		game.layout_floor_toolbar()
		game.select_worker(0)
		game.model.s.jobs[0].due=-1
		var english: Dictionary=await snapshot(game,"en",game.ui,legacy)
		var spanish: Dictionary=await snapshot(game,"es",game.ui,legacy)
		check(game.hud.worker_card.is_visible_in_tree() and game.hud.rail_button("Select").is_visible_in_tree(),"the walk covers the worker card and rail at %s" % window)
		compare_walk(english,spanish,names,"floor HUD %d × %d" % [window.x,window.y])
	root.size=Vector2i(1440,900)
	game.layout_floor_toolbar()
	# Development goal dialog.
	var dialogs: Array=[]
	for locale in ["en","es"]:
		L.select_locale(locale)
		game.open_crew_development(0,false)
		await settle()
		var dialog: ConfirmationDialog=game.get_children().filter(func(node): return node is ConfirmationDialog and node.visible).back()
		var texts: Dictionary={"title":{"control":dialog,"text":dialog.title},"ok":{"control":dialog,"text":dialog.get_ok_button().text},"cancel":{"control":dialog,"text":dialog.get_cancel_button().text}}
		collect(dialog,[],texts)
		dialogs.append(texts)
		dialog.canceled.emit()
		await settle()
	check(dialogs[1].title.text==L.Es.HUD["Development goal"],"Spanish Development goal title: %s" % dialogs[1].title.text)
	compare_walk(dialogs[0],dialogs[1],names,"Development goal dialog")
	# Crew roster: changing for shift and the fatigue badge.
	var worker: Dictionary=game.model.s.workers[1]
	worker.shift_change_until=game.model.s.minute+5
	Wellbeing.ensure(game.model)
	game.model.s.workers[2].wellbeing.fatigue=650
	L.select_locale("es")
	game.open_people(1)
	await settle()
	for row in game.people_roster.item_count:
		var text: String=game.people_roster.get_item_text(row)
		for english_word in ["Changing for shift","m left","Tired","Available"]:
			check(not text.contains(english_word),"Spanish roster row %d still shows \"%s\": %s" % [row,english_word,text])
	check(game.people_roster.get_item_text(1).contains("Cambiándose para el turno · quedan 5 min"),"roster shows the shift change in Spanish: "+game.people_roster.get_item_text(1))
	check(game.people_roster.get_item_text(2).contains("Cansancio 65 %"),"roster shows the fatigue badge in Spanish: "+game.people_roster.get_item_text(2))
	game.people_panel.hide()
	# Menus.
	var shell=game.shell
	for screen in ["title","door_Play","settings","display","pause"]:
		var pages: Array=[]
		for locale in ["en","es"]:
			shell.settings.set_value("accessibility","locale",locale)
			L.select_locale(locale)
			match screen:
				"title": shell.open_title()
				"door_Play": shell.open_door("Play")
				"settings": shell.open_settings()
				"display": shell.open_display_settings()
				"pause": shell.open_pause()
			await settle()
			var texts: Dictionary={"heading":{"control":shell.heading,"text":shown(shell.heading,shell.heading.text)}} if shell.heading.visible else {}
			collect(shell.menu_box,shell.menu_box.get_children().filter(func(node): return screen=="title" and node is Label),texts)
			pages.append(texts)
		compare_walk(pages[0],pages[1],names,"%s menu" % screen)
		if screen=="settings":
			var note: Label=shell.menu_box.get_node("LocaleNote")
			check(note.text.contains("herramientas de IA") and note.text.contains("hablante nativo"),"the settings say who wrote the Spanish and that nobody checked it: "+note.text)
	shell.settings.set_value("accessibility","locale","en")
	shell.close_menu()
	L.select_locale("en")
	game.queue_free()
	await settle()

## G-222: lines that came up in English, one or two of each kind, with real values. message_templates_tests.gd checks
## that every message template reads back with its own values.
const WAS_ENGLISH=["Upgrade equipment","Undo tile","Hand cart","Order value ($)","Provide both workpiece limits, or set both to zero.","Pallet rack",
	"Order 3 · Panel batch needs a Cutting machine that fits 40 kg and 90 cm.","2 carrier pickups are cancelled. The first available pickup is minute 90.",
	"Average work in progress: 4.5.","2 of 3 goals met","Kingman G/G/1, ca=1.00 cs=0.50; workers shared across processes, so hours are an upper bound",
	"Month 2 closed: forecast 40, actual 44 (error +4), 3 unmet carried forward.","Load stability: Pallet stacked to 2.4 m (scenario limit 1.8 m).",
	"Difference: +1 on time · +0 delivered · +400 cash · -0.5 average WIP","Estimated operating result $+120 · Cash movement $-40",
	"3 completed attempts of 2 different cases. 1 incomplete attempts are not counted.","Arrival in 12m.","Booked Mara for next shift."]

## G-222: every case of the Casual list and every field of the improvement projects is in Spanish too.
func cases_and_projects() -> void:
	L.select_locale("es")
	for line in WAS_ENGLISH: check(L.dynamic(line)!=line and L.untranslated_parts(line).is_empty(),"in Spanish: %s -> %s" % [line,L.dynamic(line)])
	for case in preload("res://game/ui/casual_mode.gd").built_in_cases():
		check(L.untranslated_parts(case[2]).is_empty(),"the Casual case %s is described in Spanish: %s" % [case[0],case[2].left(90)])
	var model=business()
	var seen: Array=[]
	for method in ProjectPanel.NAMES:
		check(ProjectPanel.start(model,method)=="","a project starts: "+method)
		var project: Dictionary=model.s[ProjectPanel.R.KEY][-1]
		check(L.dynamic(str(project.title))!=str(project.title) and L.untranslated_parts(str(project.title)).all(func(part): return part in ["PDCA","DMAIC","A3","8D"]),"project title in Spanish: "+str(project.title))
		for step in ProjectPanel.R.method(method).STEPS:
			check(not L.spanish_entry(step).is_empty(),"%s: the step '%s' has a Spanish name" % [method,step])
			for field in ProjectPanel.fields(project,5):
				if field[2]=="fixed": continue
				var words: Array=[field[1]]
				if field[2]=="choice": words+=field[3].map(func(value): return ("yes" if value else "no") if value is bool else str(value).replace("_"," "))
				seen.append_array(words)
				for text in words: check(text in ["ID"] or not L.spanish_entry(text).is_empty() or L.dynamic(text)!=text,"%s, %s: '%s' in Spanish" % [method,step,text])
			project.steps.append({"step":step,"minute":0,"data":{"metric":"Assembly","hypothesis":"Assembly","evidence":[["E1","Assembly"]]}})
	check("Metric" in seen and "Leader" in seen and seen.size()>60,"every project showed its fields (%d)" % seen.size())
	# a button, a field or a list row shows Spanish only when its exact text is in the tables
	for text in ["Remove order","Machine","Hazard","Receiving capacity","Transfer (min)","0° · south","East →","Payload (kg)"]:
		check(not L.spanish_entry(text).is_empty(),"the field or button is in Spanish: "+text)
	L.select_locale("en")

## E5: every declared event template has Spanish with the same placeholders in order, a logged line
## translates through its template (no regex table entry), and crew wellbeing logs only through templates.
func event_templates() -> void:
	L.select_locale("es")
	for template in EventText.TEMPLATES:
		var spanish: String=L.spanish_entry(template)
		check(not spanish.is_empty() and spanish!=template,"event template has Spanish: "+template)
		check(EventText.kinds(spanish)==EventText.kinds(template),"Spanish keeps the placeholders of: "+template)
		var args: Array=EventText.kinds(template).map(func(kind): return 7 if kind=="d" else "Ana")
		check(L.dynamic(template % args)==L.f(template,args),"a logged line translates through its template: "+template)
	check(EventText.parse("Nothing declared here.").is_empty(),"undeclared lines are left to the table")
	var source: String=FileAccess.get_file_as_string("res://game/sim/crew_wellbeing.gd")
	check(not RegEx.create_from_string("log_event[(]").search(source),"crew wellbeing formats events only through log_f")
	L.select_locale("en")
