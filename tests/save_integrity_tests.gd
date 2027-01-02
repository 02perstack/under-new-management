extends "res://tests/test_case.gd"
## ACC-040: save integrity for every save-format-3 field and migration through the real load path.
## Crafted saves are rejected by save_validation.check_state, by the model's validate_state where the
## field is model-checked, and by main.gd parse_save_text / read_slot. Baseline-era (r67-dev) and
## build-4 (candidate-build4-crew-r2) saves are loaded from a slot file exactly as a player loads them.
## All files are written under user://, which the harness isolates per suite.

const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Pack=preload("res://game/sim/content_pack.gd")
const DayPack=preload("res://game/sim/role_day_pack.gd")
const Session=preload("res://game/sim/workshop_session.gd")
const Layout=preload("res://game/sim/scenario_layout.gd")
const Module=preload("res://game/sim/method_module.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const Record=preload("res://game/sim/learner_record.gd")
const PassedUi=preload("res://game/ui/passed_on_ui.gd")
const BrandPack=preload("res://game/ui/brand_pack.gd")
const TranslationPack=preload("res://game/ui/translation_pack.gd")
## #2157: at most this many damages for one kind of file, and no reading may take longer.
const DAMAGES=32
const SLOWEST_MS=2000
const R67="res://fixtures/baseline-2026-11-18-campaign-save.json"
const BUILD4="res://fixtures/build4-crew-r2-campaign-save.json"
const SLOT=1

var game

func run() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(ProjectSettings.globalize_path("user://")!=ProjectSettings.globalize_path("res://"),"user profile is separate from the source tree")
	catalogue_station_fields_validate()
	campaign_field_corruption_is_rejected()
	workshop_field_corruption_is_rejected()
	tampered_processing_time_never_reaches_the_simulation()
	r67_save_loads_through_the_slot()
	build4_save_loads_through_the_slot()
	tampered_legacy_save_is_rejected_by_the_slot()
	null_containers_are_rejected_before_migration_fails()
	damaged_older_saves_are_refused_in_words()
	fixed_damages_to_saves()
	a_damaged_order_is_named()
	fixed_damages_to_shared_files()
	if failures.is_empty():
		print("PASS: format-3 fields (cost, process_minutes, name, stage_count/save_format, fleet, rooms, crane zones, crew look, carrying cost, wellbeing) reject crafted saves; r67-dev and build-4 saves migrate through read_slot and parse_save_text.")
	quit(1 if not failures.is_empty() else 0)

func envelope(state: Dictionary) -> String:
	return JSON.stringify({"version":1,"build":"crafted","name":"Crafted","current":state,"ghost":null})

## A crafted case must be rejected everywhere a save is checked; the untouched state must pass.
func expect_rejected(state: Dictionary, mutate: Callable, label: String, model_checked: bool=false) -> void:
	var crafted: Dictionary=state.duplicate(true)
	mutate.call(crafted)
	check(not Save.check_state(crafted),"check_state rejects "+label)
	if model_checked:
		var model=Model.new(); model.s=crafted
		check(not model.validate_state(),"validate_state rejects "+label)
	var text: String=envelope(crafted)
	if not text.is_empty():
		check(game.parse_save_text(text).is_empty(),"parse_save_text rejects "+label)

func catalogue_model() -> Model:
	var model=Model.new()
	model.start_sandbox(0)
	for kind in [0,1,2]:
		var machine: Dictionary=Catalogue.machines(kind).filter(func(m): return int(m.footprint[0])==1 and int(m.footprint[1])==1)[0]
		var placed: bool=false
		for y in range(1,model.site_height()-1):
			for x in range(1,model.site_width()-1):
				if not placed and model.place_catalogue_machine(machine,Vector2i(x,y)).begins_with("Layout updated"): placed=true
		check(placed,"catalogue machine placed for stage %d" % kind)
	for minute in 12: model.tick()
	return model

func catalogue_station_fields_validate() -> void:
	var model=catalogue_model()
	var state: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	var station: Dictionary=state.stations.back()
	check(station.has("name") and station.has("process_minutes") and station.has("cost"),"catalogue machines save name, process_minutes and cost")
	check(Save.check_state(state) and model.validate_state(),"a catalogue build validates")
	check(not game.parse_save_text(envelope(state)).is_empty(),"a catalogue build loads")
	# Free-text scenario names and scenario minutes stay valid; a catalogue name must keep its stage.
	var renamed: Dictionary=state.duplicate(true)
	renamed.stations.back().name="Chassis preparation"
	renamed.stations.back().process_minutes=220
	check(Save.check_state(renamed),"a scenario-style free-text name and 220-minute cycle validate")
	var plain: Dictionary=state.duplicate(true)
	plain.stations.back().erase("name"); plain.stations.back().erase("process_minutes")
	check(Save.check_state(plain),"name and process_minutes are optional")
	var last: int=state.stations.size()-1
	var other_stage: String=Catalogue.machines(4)[0].name
	var cases: Dictionary={
		"process_minutes as text":func(s): s.stations[last].process_minutes="fast",
		"process_minutes fractional":func(s): s.stations[last].process_minutes=12.5,
		"process_minutes zero":func(s): s.stations[last].process_minutes=0,
		"process_minutes negative":func(s): s.stations[last].process_minutes=-8,
		"process_minutes above the catalogue bound":func(s): s.stations[last].process_minutes=Model.MAX_PROCESS_MINUTES+1,
		"process_minutes as an array":func(s): s.stations[last].process_minutes=[12],
		"name not a string":func(s): s.stations[last].name=42,
		"name empty":func(s): s.stations[last].name="   ",
		"name too long":func(s): s.stations[last].name="x".repeat(61),
		"catalogue name on another stage":func(s): s.stations[last].name=other_stage,
		"cost as text":func(s): s.stations[last].cost="cheap",
		"cost zero":func(s): s.stations[last].cost=0,
		"cost fractional":func(s): s.stations[last].cost=99.5,
		"cost above a million":func(s): s.stations[last].cost=1000001,
	}
	var model_checked: Array=["process_minutes as text","process_minutes fractional","process_minutes zero","process_minutes negative",
		"process_minutes above the catalogue bound","process_minutes as an array","name not a string","name empty","name too long","catalogue name on another stage"]
	for label in cases:
		expect_rejected(state,cases[label],label,label in model_checked)
	var infinite: Dictionary=state.duplicate(true)
	infinite.stations[last].process_minutes=INF
	check(not Save.check_state(infinite) and not Model.valid_station_record(infinite.stations[last]),"infinite process_minutes rejected")

func campaign_field_corruption_is_rejected() -> void:
	var model=Model.new()
	model.start_business(1)
	for minute in 40: model.tick()
	var state: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(state) and state.finance.shift.has("carrying"),"campaign state with a carrying ledger validates")
	check(not game.parse_save_text(envelope(state)).is_empty(),"campaign state loads")
	var cases: Dictionary={
		"stage_count three with format 3":func(s): s.stage_count=3,
		"stage_count as text":func(s): s.stage_count="8",
		"save_format from the future":func(s): s.save_format=Model.SAVE_FORMAT+1,
		"save_format as text":func(s): s.save_format="3",
		"carrying cost as text":func(s): s.finance.shift.carrying="lots",
		"carrying cost as a dictionary":func(s): s.finance.shift.carrying={},
		"wellbeing fatigue above maximum":func(s): s.workers[0].wellbeing.fatigue=5000,
		"wellbeing morale as text":func(s): s.workers[0].wellbeing.morale="happy",
		"crew rapport not a dictionary":func(s): s.crew_rapport=[],
		"crew department unknown":func(s): s.workers[0].department="astronauts",
		"crew appearance skin out of range":func(s): s.workers[0].appearance={"skin":99,"hair_style":0,"hair_colour":0,"headwear":"none","glasses":false,"ppe":[]},
		"crew appearance unknown PPE":func(s): s.workers[0].appearance={"skin":0,"hair_style":0,"hair_colour":0,"headwear":"none","glasses":false,"ppe":["jetpack"]},
		"crew appearance unknown key":func(s): s.workers[0].appearance={"skin":0,"hair_style":0,"hair_colour":0,"headwear":"none","glasses":false,"ppe":[],"cape":true},
		"room shift change too long":func(s): s.shift_change_minutes=999,
		"room shift change hold beyond its window":func(s): s.workers[0].shift_change_until=int(s.minute)+999,
	}
	for label in cases:
		expect_rejected(state,cases[label],label)
	# A well-formed look and room record still validates (the cases above are not over-strict).
	var dressed: Dictionary=state.duplicate(true)
	dressed.workers[0].appearance={"skin":1,"hair_style":0,"hair_colour":1,"headwear":"hard_hat","glasses":true,"ppe":[]}
	dressed.shift_change_minutes=10
	check(Save.check_state(dressed),"a valid crew look and shift-change room record validate")
	# A format-2 save (no save_format) still migrates; a future one does not.
	var format2: Dictionary=state.duplicate(true)
	format2.erase("save_format")
	check(not game.parse_save_text(envelope(format2)).is_empty(),"a format-2 save migrates through parse_save_text")

func workshop_field_corruption_is_rejected() -> void:
	var parsed=Scenario.parse(FileAccess.get_file_as_string("res://Training/mature-workshop.json"))
	check(parsed.has("model"),"mature workshop parses")
	if not parsed.has("model"): return
	var model=parsed.model
	for minute in 20: model.tick()
	var state: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(state.has("fleet") and state.workplace.has("overhead_cranes"),"workshop state carries a fleet and crane zones")
	check(Save.check_state(state),"workshop state validates")
	check(not game.parse_save_text(envelope(state)).is_empty(),"workshop state loads")
	var cases: Dictionary={
		"fleet without units":func(s): s.fleet.units=[],
		"fleet not a dictionary":func(s): s.fleet="trucks",
		"fleet unit load zero":func(s): s.fleet.unit_kg=0,
		"fleet move counter as text":func(s): s.fleet.next_move="7",
		"fleet rack height too tall":func(s): s.fleet.rack_heights_m=[999.0],
		"crane zone outside the site":func(s): s.workplace.overhead_cranes[0].bounds=[0,0,99,99],
		"crane zone capacity too small":func(s): s.workplace.overhead_cranes[0].capacity_kg=10,
		"crane zone without a name":func(s): s.workplace.overhead_cranes[0].name="",
		"crane zones empty":func(s): s.workplace.overhead_cranes=[],
		"worker role unknown":func(s): s.workers[0].role="pilot",
	}
	for label in cases:
		expect_rejected(state,cases[label],label)

## Previously a non-integer process_minutes passed validation and failed inside the typed int
## read in station_processing_time. The load path now refuses it before a model is built.
func tampered_processing_time_never_reaches_the_simulation() -> void:
	var model=catalogue_model()
	var text: String=envelope(Save.normalize(JSON.parse_string(JSON.stringify(model.s))))
	var tampered: Dictionary=JSON.parse_string(text)
	tampered.current.stations[0].process_minutes="slow"
	check(game.parse_save_text(JSON.stringify(tampered)).is_empty(),"a text processing time is refused at load")
	var good: Dictionary=game.parse_save_text(text)
	check(not good.is_empty(),"untampered save loads")
	if good.is_empty(): return
	var loaded=Model.new(); loaded.s=good.current
	for minute in 60: loaded.tick()
	check(loaded.validate_state(),"loaded catalogue save keeps simulating")

func write_slot(text: String) -> void:
	var paths: Array=game.slot_paths(SLOT)
	for path in paths:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(String(paths[0]).begins_with("user://"),"slot file is in the user profile")
	var file=FileAccess.open(paths[0],FileAccess.WRITE)
	file.store_string(text)
	file.close()

func fixture(path: String) -> Dictionary:
	check(FileAccess.file_exists(path),path+" exists")
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}

func r67_save_loads_through_the_slot() -> void:
	var text: String=FileAccess.get_file_as_string(R67)
	var raw: Dictionary=fixture(R67)
	check(raw.get("build")=="r67-dev" and not raw.current.has("save_format") and not raw.current.has("stage_count"),"r67 fixture is a format-1 envelope")
	write_slot(text)
	var data: Dictionary=game.read_slot(SLOT)
	check(not data.is_empty(),"r67-dev save loads through read_slot")
	if data.is_empty(): return
	check(not data.recovered,"loaded from the main slot file, not a backup")
	check(data.current.save_format==Model.SAVE_FORMAT and data.current.stage_count==Model.TYPES.size(),"r67 save migrated to format 3")
	check(data.ghost.save_format==Model.SAVE_FORMAT,"r67 ghost migrated")
	if raw.get("opening_shift") is Dictionary and not raw.opening_shift.is_empty():
		check(data.has("opening_shift") and data.opening_shift.get("save_format")==Model.SAVE_FORMAT,"r67 opening shift migrated and kept for restart")
	check(float(data.current.cash)==float(raw.current.cash) and int(data.current.minute)==int(raw.current.minute) and int(data.current.completed)==int(raw.current.completed),"cash, clock and completions kept")
	check(data.current.stations.all(func(s): return int(s.cost)==Model.PRICES[int(s.kind)]),"stations priced at their stage price")
	check(data.current.workers.all(func(w): return w.has("wellbeing")),"campaign crew gets wellbeing records")
	check(data.current.crew_plan.size()==Model.TYPES.size(),"crew plan widened")
	var direct: Dictionary=game.parse_save_text(text)
	check(not direct.is_empty() and direct.current==data.current and direct.ghost==data.ghost,"parse_save_text and read_slot agree")
	game.restore_save_data(data)
	check(game.model.validate_state() and game.ghost.validate_state(),"restored r67 save validates in the running game")
	for minute in 60:
		game.model.tick(); game.ghost.tick()
	check(game.model.validate_state() and game.ghost.validate_state(),"restored r67 save keeps simulating")
	check(Save.check_state(game.model.s),"r67 save still validates after play")

func build4_save_loads_through_the_slot() -> void:
	var text: String=FileAccess.get_file_as_string(BUILD4)
	var raw: Dictionary=Save.normalize(fixture(BUILD4))
	check(raw.get("build")=="build4-dev" and not raw.current.has("save_format") and not raw.current.has("stage_count"),"build-4 fixture predates save format 2")
	check(raw.current.workers.all(func(w): return w.has("wellbeing")) and raw.current.has("crew_rapport"),"build-4 fixture already has crew wellbeing")
	check(raw.current.stations.all(func(s): return not s.has("cost")),"build-4 stations have no cost")
	write_slot(text)
	var data: Dictionary=game.read_slot(SLOT)
	check(not data.is_empty(),"build-4 save loads through read_slot")
	if data.is_empty(): return
	var direct: Dictionary=game.parse_save_text(text)
	check(not direct.is_empty() and direct.current==data.current,"parse_save_text and read_slot agree")
	check(data.current.save_format==Model.SAVE_FORMAT and data.current.stage_count==Model.TYPES.size(),"build-4 save migrated to format 3")
	check(raw.opening_shift is Dictionary and raw.opening_shift.is_empty() and not data.has("opening_shift"),"the build-4 save had no opening shift and none is invented")
	check(float(data.current.cash)==float(raw.current.cash) and int(data.current.minute)==int(raw.current.minute) and int(data.current.business.shift)==int(raw.current.business.shift),"cash, clock and shift kept")
	var kept: bool=true
	for i in raw.current.workers.size():
		if data.current.workers[i].wellbeing!=raw.current.workers[i].wellbeing: kept=false
	check(kept,"existing fatigue, morale and ambitions are kept, not reset by migration")
	check(data.current.crew_rapport==raw.current.crew_rapport,"crew rapport kept")
	check(data.current.crew_plan.slice(0,3)==raw.current.crew_plan and data.current.crew_plan.size()==Model.TYPES.size(),"crew plan kept and widened")
	var done_before: int=raw.current.jobs.filter(func(j): return int(j.stage)==Model.CORE_STAGES).size()
	check(done_before>0 and data.current.jobs.filter(func(j): return int(j.stage)==Model.DONE_STAGE).size()==done_before,"finished orders move to the eight-stage done marker")
	check(data.current.stations.all(func(s): return int(s.cost)==Model.PRICES[int(s.kind)]),"stations priced at their stage price")
	game.restore_save_data(data)
	check(game.model.validate_state() and game.ghost.validate_state(),"restored build-4 save validates in the running game")
	var refund_index: int=-1
	for step in 200:
		for i in game.model.s.stations.size():
			if refund_index<0 and game.model.station_available(game.model.s.stations[i]) and game.model.station_output_count(i)==0: refund_index=i
		if refund_index>=0 or game.model.shift_ended(): break
		game.model.tick(); game.ghost.tick()
	if refund_index>=0:
		var station: Dictionary=game.model.s.stations[refund_index]
		var before: float=game.model.s.cash
		var message: String=game.model.dismantle_station(refund_index)
		check(not message.begins_with("Dismantled") or game.model.s.cash-before==int(int(station.cost)*0.4),"dismantling a migrated build-4 station refunds 40% of its migrated cost")
	for minute in 60:
		game.model.tick(); game.ghost.tick()
	check(game.model.validate_state() and Save.check_state(game.model.s),"restored build-4 save keeps simulating")

func tampered_legacy_save_is_rejected_by_the_slot() -> void:
	var raw: Dictionary=fixture(BUILD4)
	raw.current.stations[0].process_minutes="slow"
	write_slot(JSON.stringify(raw))
	check(game.read_slot(SLOT).is_empty(),"a tampered build-4 save is refused by read_slot after migration")
	raw=fixture(BUILD4)
	raw.current.stations[0].name=Catalogue.machines(4)[0].name
	write_slot(JSON.stringify(raw))
	check(game.read_slot(SLOT).is_empty(),"a build-4 save naming a machining machine on another stage is refused")
	raw=fixture(BUILD4)
	raw.current.save_format=Model.SAVE_FORMAT+1
	write_slot(JSON.stringify(raw))
	check(game.read_slot(SLOT).is_empty(),"a save claiming a newer format is refused, not downgraded")

## Migration runs before validation, so a null where a list belongs must be rejected, not raise a
## script error (the harness fails a suite on any script error in its log).
func null_containers_are_rejected_before_migration_fails() -> void:
	var cases: Array=[
		{"save_format":0,"jobs":null},
		{"save_format":2,"stations":null},
		{"save_format":2,"business":{},"workers":null},
		{"save_format":0,"jobs":[{"stage":null}]},
		{"production_definition":{"items":null,"work_orders":null}},
		{"production_definition":{"items":[{"revisions":null}]}},
		{"inventory_ledger":{"lots":null}},
	]
	for state in cases:
		check(game.parse_save_text(envelope(state)).is_empty(),"parse_save_text rejects "+JSON.stringify(state))

## An older save gets its journal before it is checked, so a damaged amount or section must not stop that step.
func damaged_older_saves_are_refused_in_words() -> void:
	for path in [R67,BUILD4,"res://fixtures/format2-sandbox-save.json"]:
		var good: Dictionary=fixture(path)
		check(good.current.has("finance") and not good.current.has("ledger"),path+" is older than the journal")
		for damage in [["cash",[]],["cash","many"],["cash",null],["cash",{"damaged":true}],["minute",[]],["minute",null],["finance",[]],["finance",null],["finance","x"],["finance/receivables",{"damaged":true}],["finance/receivables",null],["supply",[]],["workers",null]]:
			for journal in [false,true]:
				var raw: Dictionary=good.duplicate(true)
				if journal: Model.Ledger.open(raw.current) # the first journals held no stock, and get it when they are opened
				var keys: PackedStringArray=damage[0].split("/")
				if keys.size()>1: raw.current[keys[0]][keys[1]]=damage[1]
				else: raw.current[keys[0]]=damage[1]
				var label: String="%s with %s %s" % [path.get_file(),damage[0],str(damage[1])]
				check(game.parse_save_text(JSON.stringify(raw)).is_empty(),label+" is refused")
				check(game.save_problem.length()>10,label+" is refused in words: "+game.save_problem)

## #2157: the same fixed damages on every computer. Cut text, other roots, and each needed part taken away or
## given another type, until there are 32.
func damages(good: Dictionary, needed: Array) -> Array:
	var text: String=JSON.stringify(good)
	var out: Array=[["nothing",""],["blank","  \n "],["a list","[]"],["null","null"],["a number","42"],["a string",'"shift"'],["an empty object","{}"],
		["a letter first","x"+text],["a brace too many",text+"}"]]
	for part in [1,2,3]: out.append(["cut at %d quarters" % part,text.left(text.length()*part/4)])
	out.append(["the last character cut",text.left(text.length()-1)])
	for path in needed:
		for erase in [true,false]:
			var file: Dictionary=good.duplicate(true)
			var at: Dictionary=file
			var keys: PackedStringArray=str(path).split("/")
			for i in keys.size()-1: at=at[keys[i]]
			var key: String=keys[-1]
			check(at.has(key),"the good file has "+str(path))
			if erase: at.erase(key)
			else: at[key]=[] if at.get(key) is Dictionary else {"damaged":true}
			out.append(["%s %s" % ["without" if erase else "another type of",path],JSON.stringify(file)])
	return out.slice(0,DAMAGES)

## Reads one damaged file and says what took too long.
func timed(read: Callable, text: String, label: String):
	var start: int=Time.get_ticks_msec()
	var result=read.call(text)
	check(Time.get_ticks_msec()-start<SLOWEST_MS,"%s is answered within %d ms" % [label,SLOWEST_MS])
	return result

## #2155: no suite noticed when loading stopped checking the order records.
func a_damaged_order_is_named() -> void:
	var model=Model.new()
	model.start_business(1)
	var state: Dictionary=model.s.duplicate(true)
	check(Save.problem(state)=="","the untouched shift passes")
	state.jobs[0].name=5
	check(Save.problem(state)=="Job records are invalid.","an order without a readable name is refused: "+Save.problem(state))

func fixed_damages_to_saves() -> void:
	var model=Model.new()
	model.start_business(1)
	var good: Dictionary={"version":1,"build":"crafted","name":"Good","current":model.s.duplicate(true),"ghost":null}
	var paths: Array[String]=game.slot_paths(SLOT)
	var backup:=FileAccess.open(paths[1],FileAccess.WRITE)
	backup.store_string(JSON.stringify(good))
	backup.close()
	var kept: PackedByteArray=FileAccess.get_file_as_bytes(paths[1])
	var live=game.model
	var live_state: String=JSON.stringify(game.model.s)
	var cases: Array=damages(good,["version","current","current/minute","current/cash","current/stations","current/workers","current/jobs","current/events","current/policy","current/mode"])
	check(cases.size()==DAMAGES,"32 damaged saves, not %d" % cases.size())
	for case in cases:
		var label: String="the save with "+case[0]
		check(timed(game.parse_save_text,case[1],label).is_empty(),label+" is refused")
		var said: String=PassedUi.check_file(game,case[1])
		check(said.length()>10,label+" is refused in words: "+said)
		var primary:=FileAccess.open(paths[0],FileAccess.WRITE)
		primary.store_string(case[1])
		primary.close()
		check(game.read_slot(SLOT).get("recovered",false),label+": the slot opens the last good save")
		check(FileAccess.get_file_as_bytes(paths[1])==kept,label+": the good save is untouched")
	check(game.model==live and JSON.stringify(game.model.s)==live_state,"the running shift is untouched")
	for path in paths: DirAccess.remove_absolute(path)

func fixed_damages_to_shared_files() -> void:
	var day: Dictionary=RoleDay.roles()["production_operator"].duplicate(true)
	for source in day.research.sources: source.erase("url")
	day.play.erase("vary")
	day.erase("play_examples")
	var pack: Dictionary={}
	for name in DirAccess.get_files_at("res://Training/library"):
		var found=JSON.parse_string(FileAccess.get_file_as_string("res://Training/library/"+name))
		if found is Dictionary and not Pack.parse(JSON.stringify(found)).has("error"):
			pack=found
			break
	var scenario: Dictionary=JSON.parse_string(Scenario.template())
	# [what, a good file, the parts it cannot do without, its reader]
	var kinds: Array=[
		["scenario",scenario,["version","name","cash","wip_cap","stock"],Scenario.parse],
		["scenario pack",pack,["format","version","id","name","scenarios"],Pack.parse],
		["session pack",Session.prepared(0),["format","version","id","name","objectives","minutes"],Session.parse],
		["role day",{"format":DayPack.FORMAT,"version":1,"id":"production-operator","goals_shown":false,"day":day},["format","version","id","day"],DayPack.parse],
		["method module",JSON.parse_string(FileAccess.get_file_as_string("res://Training/modules/fi4-break-even.json")),["id","kind","method_id","review","outcomes","sources","scope","scenarios","follow_up_case"],Module.parse],
		["layout",JSON.parse_string(str(Layout.export_layout(scenario).get("text","{}"))),["format","version"],Layout.decode],
	]
	for kind in kinds:
		var reader: Callable=kind[3]
		check(not kind[1].is_empty() and not reader.call(JSON.stringify(kind[1])).has("error"),"the untouched %s opens" % kind[0])
		if kind[1].is_empty(): continue
		for case in damages(kind[1],kind[2]):
			var label: String="the %s with %s" % [kind[0],case[0]]
			var result: Dictionary=timed(reader,case[1],label)
			check(str(result.get("error","")).length()>10,"%s is refused in words: %s" % [label,str(result).left(120)])
	var module: Dictionary=kinds[4][1]
	for part in Module.PARTS:
		for wrong in [null,true,"x"]:
			var file: Dictionary=module.duplicate(true)
			file[part]=wrong
			check(str(Module.parse(JSON.stringify(file)).get("error","")).contains(part),"a lesson whose %s is %s is refused by name" % [part,str(wrong)])
	module=module.duplicate(true)
	module.method_id=true
	check(Module.parse(JSON.stringify(module)).has("error"),"a lesson whose method_id is not text is refused")
	for reader in [BrandPack.parse,TranslationPack.parse]:
		check(str(reader.call('{"format":{"damaged":true}}').get("error","")).length()>10,"a format that is not text is refused in words")
	fixed_damages_to_the_learner_record()

## The record is a file of the game's own: it is not opened but put aside whole, with a note that says so.
func fixed_damages_to_the_learner_record() -> void:
	var record=Record.new()
	record.path="user://damaged-learner-record.json"
	check(Record.validate(record.data)=="","the untouched learner record is valid")
	for case in damages(record.data.duplicate(true),["version","learner_id","display_name","attempts"]):
		var label: String="the learner record with "+case[0]
		var file:=FileAccess.open(record.path,FileAccess.WRITE)
		file.store_string(case[1])
		file.close()
		var note: String=timed(func(_text): return record.load_record(),case[1],label)
		check(note.begins_with("Record could not be read ("),label+" is refused in words: "+note)
		var aside: String="user://"+note.get_slice(" was kept as ",1).get_slice(";",0)
		check(FileAccess.file_exists(aside) and FileAccess.get_file_as_bytes(aside)==case[1].to_utf8_buffer(),label+" is kept as it was")
		if FileAccess.file_exists(aside): DirAccess.remove_absolute(aside)
