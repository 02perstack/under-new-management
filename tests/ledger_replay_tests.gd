extends SceneTree
## Build 15A review fixes.
## ACC-228: the inventory ledger advances in simulation.gd:tick, so a headless model-only replay,
## a copy_model replay (as Ghost and experiment runs use) and the game-driven run (main.gd:_process)
## reach the same ledger state. Before the fix only inventory_surface.gd:after_tick advanced it and
## the headless runs kept stock in transit and unexpired.
## ACC-229: scheduling rules, packaging and outbound state written in an older shape migrate,
## idempotently, through simulation.gd:migrate_state.

const Model=preload("res://game/sim/simulation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Ledger=preload("res://game/sim/inventory_policy.gd")
const Scheduling=preload("res://game/sim/scheduling.gd")
const Packaging=preload("res://game/sim/packaging.gd")
const LoadPlan=preload("res://game/sim/load_plan.gd")
const PackagingFixture=preload("res://tests/packaging_tests.gd")
const Save=preload("res://game/sim/save_validation.gd")
const MINUTES=40

var failures: Array[String]=[]
var checks: int=0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)

func scenario() -> String:
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.name="Ledger replay"
	data.inventory_ledger={"items":{"BRKT@1":{"unit":"ea"},"GLUE@1":{"unit":"l"}},
		"zones":[{"id":"Rack A","kind":"raw","capacity":300,"cell":[3,5]},{"id":"Line","kind":"lineside","capacity":10,"cell":[9,3]}],
		"opening":[{"item":"BRKT@1","quantity":30,"zone":"Rack A"},{"item":"GLUE@1","quantity":5,"zone":"Rack A","expires_at":25}]}
	return JSON.stringify(data)

func lot_id(ledger: Dictionary, item: String) -> int:
	for record in ledger.lots:
		if record.item==item and record.state=="available": return int(record.id)
	return -1

## The same movements at minute 0 in every run: a transfer to Line and a second one that queues
## behind it because Line holds only 10.
func stage_moves(model) -> void:
	var ledger: Dictionary=model.s[Ledger.KEY]
	var brackets: int=lot_id(ledger,"BRKT@1")
	Ledger.move(ledger,brackets,8,"Line",int(model.s.minute))
	Ledger.move(ledger,brackets,8,"Line",int(model.s.minute))

func states(ledger: Dictionary) -> Array:
	return ledger.lots.map(func(record): return "%s %s %s %d" % [record.item,record.state,record.zone,int(record.quantity)])

func run() -> void:
	ledger_replay()
	await game_driven()
	migrations()
	print("Ledger replay and migrations: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty(): print("PASS: ledger advances in the model tick for headless, copied and game-driven runs; scheduling, packaging and outbound saves migrate idempotently.")
	quit(1 if not failures.is_empty() else 0)

var headless_ledger: String=""

## ledger_replay_tests.gd:ledger_replay
func ledger_replay() -> void:
	var parsed: Dictionary=Scenario.parse(scenario())
	check(not parsed.has("error"),"the ledger scenario parses: "+str(parsed.get("error","")))
	if parsed.has("error"): return
	var model=parsed.model
	stage_moves(model)
	var ledger: Dictionary=model.s[Ledger.KEY]
	check(ledger.lots.any(func(record): return record.state=="in_transit") and ledger.queue.size()==1,"one transfer travels and one queues")
	var copy=model.copy_model()
	for minute in MINUTES: model.tick()
	for minute in MINUTES: copy.tick()
	check(not ledger.lots.any(func(record): return record.state=="in_transit"),"headless: the transfer arrives without the game surface: "+str(states(ledger)))
	check(ledger.lots.any(func(record): return record.item=="GLUE@1" and record.state=="expired"),"headless: the glue expires at minute 25")
	check(ledger.queue.is_empty() or ledger.queue.size()==1,"headless: the queued move is retried in the tick")
	check(Ledger.reconcile(ledger).is_empty() and model.validate_state(),"headless: custody reconciles")
	check(JSON.stringify(copy.s[Ledger.KEY])==JSON.stringify(ledger),"a copy_model replay reaches the same ledger")
	headless_ledger=JSON.stringify(ledger)

## ledger_replay_tests.gd:game_driven
func game_driven() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 3: await process_frame
	var error: String=game.start_workplace_case(scenario())
	check(error.is_empty(),"the game loads the ledger scenario: "+error)
	if not error.is_empty():
		game.queue_free()
		return
	if game.shell.is_open(): game.shell.enter_session()
	await process_frame
	game.set_process(false)
	stage_moves(game.model)
	stage_moves(game.ghost)
	game.running=true
	var guard: int=0
	while game.model.s.minute<MINUTES and guard<MINUTES*4:
		game._process(game.SECONDS_PER_TICK)
		guard+=1
	game.running=false
	check(game.model.s.minute==MINUTES and game.ghost.s.minute==MINUTES,"the game ran %d minutes with its Ghost" % MINUTES)
	check(JSON.stringify(game.model.s[Ledger.KEY])==headless_ledger,"the game-driven run and the headless replay reach the same ledger:\n%s\n%s" % [JSON.stringify(game.model.s[Ledger.KEY]),headless_ledger])
	check(JSON.stringify(game.ghost.s[Ledger.KEY])==headless_ledger,"the Ghost replay reaches the same ledger")
	game.queue_free()
	await process_frame

# ---------------------------------------------------------------- ACC-229

func current_state() -> Dictionary:
	var built: Dictionary=PackagingFixture.make_model()
	var model=built.model
	check(Scheduling.configure(model,{"release":{"kind":"wip_cap","limit":3},"dispatch":"due","assignment":"least_loaded"}).is_empty(),"scheduling rules configure")
	return Save.normalize(JSON.parse_string(JSON.stringify(model.s)))

## ledger_replay_tests.gd:migrations
func migrations() -> void:
	var state: Dictionary=current_state()
	check(Scheduling.valid_state(state) and Packaging.valid_state(state) and LoadPlan.valid_state(state),"the current shape validates")
	var unchanged: Dictionary=state.duplicate(true)
	Model.migrate_state(unchanged)
	check(JSON.stringify(unchanged)==JSON.stringify(state),"a current save is unchanged by migration")
	var old: Dictionary=state.duplicate(true)
	old.save_format=2
	old.scheduling_rules.release="all"
	old.scheduling_rules.erase("assignment")
	var pk: Dictionary=old.packaging
	pk.erase("next_load")
	pk.erase("loads")
	for profile in pk.profiles:
		for field in ["dunnage_kg","lift","stackable","returnable","supplies"]: profile.erase(field)
	for station in pk.stations:
		for field in ["staff","lift","verifies_labels"]: station.erase(field)
	var plan: Dictionary=old.outbound
	for field in ["returns","authorisers","next_return","loader_free_at","payments"]: plan.erase(field)
	# Authored slots stay; the dedicated carrier's slot list and every defaulted field are dropped.
	for carrier in plan.carriers:
		for field in ["cutoff_minutes","lead_minutes","missed_fee"]: carrier.erase(field)
		if carrier.service=="dedicated": carrier.erase("slots")
	for customer in plan.customers:
		for field in ["consolidate","partial","max_wait_minutes","terms_minutes"]: customer.erase(field)
	for order in plan.orders: order.erase("ready")
	check(not Scheduling.valid_state(old),"older scheduling rules fail validation before migration")
	check(not Packaging.valid_state(old),"older packaging fails validation before migration")
	check(not LoadPlan.valid_state(old),"older outbound state fails validation before migration")
	Model.migrate_state(old)
	check(Scheduling.valid_state(old) and old.scheduling_rules.release=={"kind":"all","limit":0} and old.scheduling_rules.assignment=="first_qualified","scheduling migrates: release object and default assignment")
	check(Packaging.valid_state(old) and old.packaging.next_load==1 and old.packaging.stations[1].staff==2 and old.packaging.stations[0].verifies_labels and old.packaging.profiles[0].lift=="hand","packaging migrates with configure defaults")
	check(LoadPlan.valid_state(old) and old.outbound.returns==[] and old.outbound.next_return==1 and old.outbound.carriers[2].slots==[] and old.outbound.orders[0].ready==0,"outbound migrates with configure defaults")
	var model=Model.new()
	model.s=old
	check(model.validate_state(),"the migrated save validates as a whole")
	var once: String=JSON.stringify(old)
	Model.migrate_state(old)
	check(JSON.stringify(old)==once,"migration is idempotent")
	var counted: Dictionary=state.duplicate(true)
	counted.outbound.shipments=[{"id":"SH-0004"}]
	counted.outbound.erase("next_shipment")
	LoadPlan.migrate(counted)
	check(counted.outbound.next_shipment==5,"a missing shipment counter starts after the newest saved shipment")
	var tampered: Dictionary=state.duplicate(true)
	tampered.packaging.next_load=0
	Model.migrate_state(tampered)
	check(tampered.packaging.next_load==0 and not Packaging.valid_state(tampered),"a saved counter is never rewritten, so a bad counter stays rejected")
	var corrupt: Dictionary=state.duplicate(true)
	corrupt.outbound.carriers="lorry"
	corrupt.packaging.profiles=7
	corrupt.scheduling_rules.release=5
	Model.migrate_state(corrupt)
	check(not LoadPlan.valid_state(corrupt) and not Packaging.valid_state(corrupt) and not Scheduling.valid_state(corrupt),"malformed sections survive migration unrepaired and stay rejected")
	var legacy: Dictionary={"minute":0,"save_format":2,"stations":[],"workers":[],"jobs":[]}
	Model.migrate_state(legacy)
	check(not legacy.has(Scheduling.KEY) and not legacy.has(Packaging.KEY) and not legacy.has(LoadPlan.KEY),"saves without these sections gain nothing")
