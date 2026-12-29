extends "res://tests/test_case.gd"
## #1755 (ACC-6170): a quiet floor shows energy that no record has. Every machine has its own use, the walk finds motors
## left on, leaks and heat, each with a price for a year, and a loud floor hides the first two.
const Model=preload("res://game/sim/simulation.gd")
const Energy=preload("res://game/sim/energy_walk.gd")
const Rollup=preload("res://game/sim/environment_rollup.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")

var game

func run() -> void:
	L.install()
	L.select_locale("en")
	model_rules()
	records()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	after_the_shift()
	on_the_floor()
	loud()
	await by_keys()
	await sizes()
	texts()
	if failures.is_empty(): print("PASS: energy walk %d checks: ACC-6170" % checks)
	quit(0 if failures.is_empty() else 1)

## A business floor after work: every machine has run, the second one is worn.
func evening():
	var m=Model.new()
	m.start_business(1)
	for station in m.s.stations: station.worked=40
	m.s.stations[1].wear=Energy.LEAK_WEAR
	return m

func kinds(rows: Array) -> Array: return rows.map(func(row): return "%d %s" % [int(row.station),row.kind])

func model_rules() -> void:
	var m=evening()
	var all: Array=Energy.survey(m)
	check(["running","leak","heat"].all(func(kind): return all.any(func(row): return row.kind==kind)),"a worked floor wastes energy in all three ways: %s" % [kinds(all)])
	check(kinds(all).has("1 leak") and all.filter(func(row): return row.kind=="leak").size()==1,"air leaks where the machine is worn")
	check(all.filter(func(row): return row.kind=="heat").size()==1,"heat goes out of one gate")
	# Nothing of this is in the records.
	var before: Dictionary=Rollup.totals(m)
	check(Energy.start(m)=="" and m.s[Energy.KEY].quiet and m.s[Energy.KEY].key==all,"on a quiet floor the walk can find all of it")
	check(Rollup.totals(m)==before,"and the electricity on record does not know it")
	check(Energy.start(m)=="A walk is already under way.","one walk at a time")
	# The same floor while a machine works.
	var busy=evening()
	busy.s.workers[0].merge({"task":"Processing","station":0},true)
	check(Energy.start(busy)=="" and not busy.s[Energy.KEY].quiet and kinds(busy.s[Energy.KEY].key)==kinds(all.filter(func(row): return row.kind=="heat")),"beside a running machine only the gate can be noticed")
	check(Energy.survey(busy).any(func(row): return row.kind=="leak"),"although the leak is there")
	check(Energy.noticed(busy,0)[0][0].begins_with("It is working") and Energy.noticed(busy,1)[0][0].contains("too loud"),"and the machines say why")
	# A new floor has nothing left on.
	var fresh=Model.new()
	fresh.start_business(1)
	check(Energy.survey(fresh).all(func(row): return row.kind=="heat"),"before the first order only the gate wastes anything")
	# Notes, and the price of a year.
	var on: int=int(all.filter(func(row): return row.kind=="running")[0].station)
	check(Energy.note(m,on,"running")=="" and Energy.note(m,on,"heat")=="" and Energy.note(m,on,"heat")=="" and m.s[Energy.KEY].notes.size()==1,"a second press takes a note back")
	check(not Energy.note(m,99,"leak").is_empty() and not Energy.note(m,0,"noise").is_empty(),"a place that is not there is refused")
	for index in m.s.stations.size(): for kind in Energy.KINDS: if not (index==on and kind=="running"): Energy.note(m,index,kind)
	check(m.s[Energy.KEY].notes.size()==all.size()+Energy.SPARE_NOTES,"nobody sweeps the floor by noting everything")
	m.s[Energy.KEY].notes=[{"station":on,"kind":"running"},{"station":0,"kind":"leak"}]
	Energy.finish(m)
	var end: Dictionary=Energy.debrief(m)
	check(end.found.size()==1 and end.missed.size()==all.size()-1 and end.unproven.size()==1,"found, missed and unproven: %s" % end)
	for kind in Energy.KINDS: check(Energy.year_cents(kind)==int(Energy.KINDS[kind].watts)*int(Energy.KINDS[kind].hours)/1000*Energy.CENTS_PER_KWH and Energy.year_cents(kind)>0,"a year of "+kind)
	check(end.found_cents==Energy.year_cents("running") and end.cents==all.reduce(func(sum,row): return sum+Energy.year_cents(row.kind),0),"the walk adds them up")
	# What follows: a motor that was found stays off, a service ends the leak, the gate stays.
	Energy.start(m)
	check(not kinds(m.s[Energy.KEY].key).has("%d running" % on) and kinds(m.s[Energy.KEY].key).has("1 leak"),"a motor that was found on is off the next time")
	Energy.finish(m)
	Energy.start(m)
	check(not kinds(m.s[Energy.KEY].key).has("%d running" % on),"and stays off")
	Energy.finish(m)
	m.s.stations[1].wear=0
	check(not Energy.survey(m).any(func(row): return row.kind=="leak"),"a serviced machine does not leak")

func records() -> void:
	var m=Model.new()
	m.start_business(1)
	for minute in 90: m.tick()
	var sum: float=m.s.stations.reduce(func(total,station): return total+Energy.machine_kwh(station),0.0)
	check(sum>0 and is_equal_approx(sum,m.s[Rollup.KEY].quarters.reduce(func(total,row): return total+int(row.get("machine_wh60",0)),0)/60000.0),"the machines add up to the electricity on record")
	Energy.start(m)
	Energy.note(m,2,"leak")
	Energy.note(m,0,"running")
	var kept: Dictionary=SaveValidation.normalize(JSON.parse_string(JSON.stringify(m.s)))
	check(SaveValidation.problem(kept).is_empty() and Model.valid_systems(kept),"a walk under way saves and loads: "+SaveValidation.problem(kept))
	for broken in [{"key":[{"station":99,"kind":"leak"}]},{"notes":[{"station":0,"kind":"noise"}]},{"closed":"no"},{"minute":99999},{"off":[3]}]:
		var bad: Dictionary=kept.duplicate(true)
		bad[Energy.KEY].merge(broken,true)
		check(not Energy.valid_state(bad),"refused: %s" % broken)
	var machine: Dictionary=m.station_records()
	check(machine.has(Energy.KEY),"a dismantled machine's records can be put back")
	m.renumber_station_records(0,-1)
	check(kinds(m.s[Energy.KEY].notes)==["1 leak"],"the notes follow the machines")
	check(Energy.KEY in preload("res://game/sim/site_market.gd").FLOOR_KEYS,"each site keeps its own walk")

func use(m) -> void:
	game.model=m
	game.ghost=m.copy_model()
	game.refresh()

func select(index: int) -> void: game.activate_floor_tile(game.model.cell_vec(game.model.s.stations[index].cell))

func page() -> String: return game.report_text.text

func link(text: String):
	for button in game.report_links.get_children(): if button is Button and button.text==text: return button
	return null

## A shift played to its end leaves the player on a floor that can be walked.
func after_the_shift() -> void:
	game.launch_business(1)
	var minutes: int=0
	while not game.model.shift_ended() and minutes<400:
		game.model.tick()
		minutes+=1
	game.refresh()
	check(game.model.shift_ended() and Energy.quiet(game.model),"the shift is over and nothing is being made: minute %d of %d, %s" % [game.model.s.minute,game.model.shift_limit(),game.model.s.workers.map(func(w): return w.task)])
	game.operations_desk.show_environment()
	check(page().contains("Nobody has walked the floor for it yet"),"the page says where the rest is: "+page())
	link("Energy walk on the floor").pressed.emit()
	check(game.hud.energy.walking() and game.hud.energy.bar.visible and not game.report_panel.visible,"the walk starts from the page, on the floor")
	check(game.model.s[Energy.KEY].key.any(func(row): return row.kind=="running"),"after a real shift somebody left a machine on: %s" % [kinds(game.model.s[Energy.KEY].key)])
	game.hud.energy.finish()
	game.hud.energy.close()

func on_the_floor() -> void:
	var m=evening()
	use(m)
	var walk=game.hud.energy
	game.hud.lens_menu.id_pressed.emit(107)
	check(walk.walking() and walk.bar.visible and walk.bar_text.text=="Energy walk · Notes: 0","the Lenses menu starts it: "+walk.bar_text.text)
	game.hud.open_lens_menu()
	check([105,106,107].all(func(id): return game.hud.lens_menu.is_item_disabled(game.hud.lens_menu.get_item_index(id))),"no other walk can start")
	game.hud.lens_menu.hide()
	game.hud.hunt.start()
	check(not game.hud.hunt.walking(),"one walk at a time")
	select(1)
	check(walk.section.is_visible_in_tree() and walk.buttons.size()==3 and not game.hud.ask_button.visible and not walk.reason.visible,"a pressed machine offers three kinds of waste")
	check(walk.intro.text.contains("Air hisses at the hose. No meter shows it.") and walk.intro.text.contains("In the records: 2.0 kWh, all of it while it worked."),"what is heard stands beside what is on record: "+walk.intro.text)
	walk.buttons.leak.pressed.emit()
	check(walk.bar_text.text.ends_with("1") and walk.buttons.leak.theme_type_variation=="ChipButtonAccent" and not walk.reason.visible,"one press notes it")
	walk.finish_button.pressed.emit()
	check(walk.debriefing() and walk.bar_text.text.contains("You found 1 of %d." % m.s[Energy.KEY].key.size()) and walk.bar_text.text.contains("costs about $788 a year"),"the bar gives the result and its price: "+walk.bar_text.text)
	check(walk.finish_button.disabled,"a double press starts no second walk")
	check(walk.intro.text.contains("Found · Air leak: 0.6 kW for 8,760 hours a year, about $788 (example values)") and walk.intro.text.contains("A service puts on a new hose."),"the machine names the place, its price and what helps: "+walk.intro.text)
	select(Energy.gate(m))
	check(walk.intro.text.contains("Missed · Heat lost: 5.0 kW for 1,500 hours a year, about $1,125"),"a missed place has its price too: "+walk.intro.text)
	game.operations_desk.show_environment()
	for index in m.s.stations.size(): check(page().contains(game.operations_desk.station_name(index)+": 2.0 kWh · $0.30"),"the page has the energy of machine %d: %s" % [index,page()])
	check(page().contains("WASTE THAT NO RECORD SHOWS") and page().contains(game.operations_desk.station_name(1)+": Air leak: ") and page().contains("All of it: about $%s a year" % L.number(int(Energy.debrief(m).cents)/100)),"and every place with its price for a year")
	check(link("Safety and quality desk")!=null or game.report_links.get_child_count()>1,"with the way back")
	game.report_panel.hide()
	walk.close()
	check(not walk.bar.visible and not walk.section.visible,"closing gives the floor back")
	game.hud.hunt.start()
	check(game.hud.hunt.walking(),"then a safety walk can start")
	game.hud.hunt.finish()
	game.hud.hunt.close()
	game.hud.close_inspector()

func loud() -> void:
	var m=evening()
	m.s.workers[0].merge({"task":"Processing","station":0},true)
	use(m)
	var walk=game.hud.energy
	walk.start()
	check(walk.bar_text.text.contains("The machines are loud."),"the bar warns on a loud floor: "+walk.bar_text.text)
	walk.finish()
	check(walk.bar_text.text.contains("It was too loud to count motors and leaks."),"and says what was not counted: "+walk.bar_text.text)
	walk.close()

func press_key(code: int) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.pressed=down
		root.push_input(event)
	for frame in 3: await process_frame

func by_keys() -> void:
	var m=evening()
	use(m)
	game.shell.close_menu()
	var walk=game.hud.energy
	walk.start()
	game.set_keyboard_floor(true)
	game.hover=m.cell_vec(m.s.stations[1].cell)
	await press_key(KEY_ENTER)
	check(root.gui_get_focus_owner()==walk.buttons.running,"Enter on a machine puts the focus on the first kind")
	await press_key(KEY_RIGHT)
	await press_key(KEY_ENTER)
	check(kinds(m.s[Energy.KEY].notes)==["1 leak"],"the arrows and Enter note a kind: %s" % [kinds(m.s[Energy.KEY].notes)])
	await press_key(KEY_ESCAPE)
	check(game.active_drawer=="" and walk.walking(),"Escape closes the card, not the walk")
	for step in 60:
		if root.gui_get_focus_owner()==walk.finish_button: break
		await press_key(KEY_TAB)
	check(root.gui_get_focus_owner()==walk.finish_button,"Tab reaches Finish")
	await press_key(KEY_ENTER)
	check(walk.debriefing() and walk.result.found.size()==1,"Enter finishes the walk")
	walk.close()

func sizes() -> void:
	var was: Vector2i=root.size
	for size in [Vector2i(1440,900),Vector2i(960,600),Vector2i(1920,1080)]:
		root.size=size
		for language in ["en","es"]:
			L.select_locale(language)
			use(evening())
			var walk=game.hud.energy
			walk.start()
			select(1)
			for frame in 4: await process_frame
			var view: Rect2=game.get_viewport().get_visible_rect()
			for part in [walk.bar,game.hud.worker_card]: check(view.encloses(part.get_global_rect()),"%s %s: %s fits: %s in %s" % [size,language,part.name,part.get_global_rect(),view])
			check(not walk.bar.get_global_rect().intersects(game.hud.worker_card.get_global_rect()),"%s %s: the bar keeps clear of the card: %s and %s" % [size,language,walk.bar.get_global_rect(),game.hud.worker_card.get_global_rect()])
			walk.finish()
			for frame in 4: await process_frame
			check(view.encloses(walk.bar.get_global_rect()),"%s %s: the result fits" % [size,language])
			walk.close()
			game.hud.close_inspector()
	root.size=was
	L.select_locale("en")

func texts() -> void:
	var found: Array=Energy.KINDS.values().map(func(row): return row.why)
	for path in ["res://game/ui/energy_hunt.gd","res://game/sim/energy_walk.gd"]:
		for hit in RegEx.create_from_string("\"([A-Z%][^\"]* [^\"]*)\"").search_all(FileAccess.get_file_as_string(path)): found.append(hit.get_string(1))
	check(found.size()>20,"setup: the texts are read")
	for text in found: check(L.TABLES.any(func(table): return table.has(text)),"Spanish: "+text)
