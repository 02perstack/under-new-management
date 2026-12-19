extends "res://tests/test_case.gd"
## Six save and file faults from an audit: damaged saves, save cost, comparison size, crashed suites,
## translation pack writes and market copies.

const Model=preload("res://game/sim/simulation.gd")
const Market=preload("res://game/sim/market.gd")
const Cohort=preload("res://game/sim/cohort_view.gd")
const Variants=preload("res://game/sim/ghost_variants.gd")
const Packs=preload("res://game/ui/translation_pack.gd")
const OrderLog=preload("res://game/sim/order_log.gd")

class Counting extends "res://game/sim/simulation.gd":
	var copies: Array=[0]
	func copy_model():
		copies[0]+=1
		return super()

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	checkpoint_saves(game)
	damaged_saves(game)
	checked_backups(game)
	restarted_damaged_log_keeps_backup(game)
	large_comparisons()
	translation_pack_write()
	market_copies()
	crashed_suite()
	if failures.is_empty(): print("PASS: save and file faults, %d checks" % checks)
	quit(1 if not failures.is_empty() else 0)

func checkpoint_saves(game) -> void:
	game.reset_shift(false)
	game.shell.session_open=true
	game.model.tick()
	game.running=true
	game.toggle_run()
	check(game.read_slot(3).get("current",{}).get("minute",-1)==game.model.s.minute,"pausing a standard shift checkpoints it")
	game.model.tick()
	game.placement_tool.set_build_mode(true)
	game.placement_tool.set_build_mode(false)
	check(game.read_slot(3).get("current",{}).get("minute",-1)==game.model.s.minute,"leaving Build checkpoints the floor")
	game.model.tick()
	check(game.checkpoint_for_close() and game.read_slot(3).get("current",{}).get("minute",-1)==game.model.s.minute,"window close saves an open shift")
	game.shell.session_open=false
	game.model.tick()
	check(game.checkpoint_for_close() and game.read_slot(3).get("current",{}).get("minute",-1)!=game.model.s.minute,"title screen preserves the last shift")

func damaged_saves(game) -> void:
	game.reset_shift(false)
	game.model.start_business(1,0)
	while not game.model.shift_ended(): game.model.tick()
	game.model.next_business_shift()
	var text: String=game.portable_save_text()
	check(not game.parse_save_text(text).is_empty(),"the undamaged save loads: "+game.save_problem)
	var damage: Dictionary={
		"history is not a list":func(s): s.business.history="x",
		"history row is empty":func(s): s.business.history=[{}],
		"no shift lead":func(s): s.business.erase("lead"),
		"product plan is not a record":func(s): s.business.product_plan=[],
		"product module out of range":func(s): s.business.product_plan.module=999,
		"product plan lacks quantity":func(s): s.business.product_plan.erase("quantity"),
		"no supply":func(s): s.erase("supply"),
		"completed count is null":func(s): s.completed_before_shift=null,
		"recovery funding is text":func(s): s.finance.recovery_funding="x",
		"order cost is null":func(s): s.jobs[0].cost_cents=null,
		"journal entry is not a record":func(s): s.ledger.entries[0]="x",
		"journal entry has no minute":func(s): s.ledger.entries[0].erase("minute"),
		"journal ref points nowhere":func(s): s.ledger.refs[s.ledger.refs.keys()[0]]=999999}
	for label in damage:
		var data: Dictionary=JSON.parse_string(text)
		damage[label].call(data.current)
		check(game.parse_save_text(JSON.stringify(data)).is_empty(),"rejects a save where "+label)
	# An older record without the counter stays loadable and closes a shift.
	var old: Dictionary=JSON.parse_string(text)
	for worker in old.current.workers:
		if worker.has("wellbeing"):
			worker.wellbeing.erase("unserved_shifts")
			worker.wellbeing.ambition="mentor"
	var loaded: Dictionary=game.parse_save_text(JSON.stringify(old))
	check(not loaded.is_empty(),"a record without unserved_shifts loads: "+game.save_problem)
	if loaded.is_empty(): return
	game.restore_save_data(loaded)
	while not game.model.shift_ended(): game.model.tick()
	game.model.next_business_shift()
	check(game.model.s.workers.any(func(worker): return int(worker.get("wellbeing",{}).get("unserved_shifts",0))==1),"and counts the unsupported shift")

func checked_backups(game) -> void:
	game.reset_shift(false)
	var paths: Array=game.slot_paths(1)
	game.save_game(1,"first")
	check(game.save_checked.get(paths[0])==FileAccess.get_md5(paths[0]),"a written save is remembered as checked")
	var first: String=FileAccess.get_file_as_string(paths[0])
	game.save_game(1,"second")
	check(FileAccess.get_file_as_string(paths[1])==first,"the checked save becomes the backup")
	var damaged=FileAccess.open(paths[0],FileAccess.WRITE)
	damaged.store_string("{")
	damaged.close()
	game.save_game(1,"third")
	check(FileAccess.get_file_as_string(paths[1])==first,"a save changed on disk is checked again and does not replace the backup")

## ACC-102, PX-098: a restart has no record of which files were checked. A live save whose order log is
## damaged or cut short cannot be loaded, so the save must not replace the last good backup.
func restarted_damaged_log_keeps_backup(game) -> void:
	for log_length in [100, 50]: # 100: the log is garbage of the referenced length; 50: the log was cut short
		game.reset_shift(false)
		var paths: Array=game.slot_paths(2)
		game.save_game(2,"good")
		game.save_game(2,"newer")
		var good: String=FileAccess.get_file_as_string(paths[1])
		check(not good.is_empty(),"a good backup exists before the restart")
		var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(paths[0]))
		var log: String=OrderLog.new_name()
		# Valid JSON that is not an order row: the log decoder refuses it without Godot logging a parse error.
		var bytes: PackedByteArray=("1\n".repeat(50)).to_utf8_buffer()
		var file
		data.history={"log":log,"bytes":100,"current":1,"ghost":0}
		file=FileAccess.open("user://"+log,FileAccess.WRITE)
		file.store_buffer(bytes.slice(0,log_length))
		file.close()
		file=FileAccess.open(paths[0],FileAccess.WRITE)
		file.store_string(JSON.stringify(data))
		file.close()
		check(game.read_candidate(paths[0]).is_empty(),"the damaged live save cannot be loaded")
		game.save_checked={} # what a restart forgets
		game.history_log={}
		game.save_game(2,"after restart")
		check(FileAccess.get_file_as_string(paths[1])==good,"restart with an order log of %d of 100 bytes keeps the last good backup" % log_length)
		check(game.read_slot(2).get("name","")=="after restart" and game.read_slot(2).backup=="kept","the save after restart is the usable one, with the backup kept")
		for path in paths+["user://"+log]:
			if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func large_comparisons() -> void:
	var model=Model.new()
	model.start_business(1,0)
	# Spaces are valid JSON, so this is a real export at the size a long game reaches.
	var text: String=Cohort.team_export(model,model.copy_model())+" ".repeat(20000000)
	check(not Cohort.team_result(text).has("error"),"a 20 MB team result is read: "+str(Cohort.team_result(text).get("error","")))
	check(not Variants.read_comparison(text).has("error"),"a 20 MB comparison is read")

func translation_pack_write() -> void:
	var pack: Dictionary={"format":Packs.FORMAT,"version":1,"locale":"fr","name":"Français","messages":{"Save":"Enregistrer"}}
	var old: String=JSON.stringify(pack)
	check(not Packs.install(old).has("error"),"a pack installs")
	var held=FileAccess.open(Packs.FOLDER+"/fr.json",FileAccess.READ)
	pack.messages.Save="Sauvegarder"
	Packs.install(JSON.stringify(pack))
	# Rewriting in place would show through the open handle, and could leave half a file behind.
	check(held.get_as_text()==old,"an installed pack is replaced whole, never rewritten in place")
	held.close()
	Packs.remove("fr")

func market_copies() -> void:
	var market=Market.new()
	market.add_firm(1)
	var counting=Counting.new()
	counting.s=market.firms[0].model.s
	market.firms[0].model=counting
	var decision: Dictionary={"price":900,"quality_spend":0,"capacity_change":[],"material_orders":[]}
	check(market.submit(0,0,decision).is_empty() and counting.copies[0]==0 and market.firms[0].price==900,"a price change copies no factory")
	check(Market.preview(counting,decision).is_empty() and counting.copies[0]==0,"classroom draft skips a no-purchase copy")
	market.step=1
	decision.material_orders=[{"material":0,"supplier":0}]
	check(market.submit(0,1,decision).is_empty() and counting.copies[0]==1,"a purchase is still tried on a copy first")

func crashed_suite() -> void:
	var output: Array=[]
	var code: int=OS.execute(OS.get_executable_path(),["--headless","--path",ProjectSettings.globalize_path("res://"),"--script","res://tests/crash_probe.gd"],output,true)
	check(code==1 and "SCRIPT ERROR" in str(output),"a crashed suite quits with a failure (exit %d)" % code)
