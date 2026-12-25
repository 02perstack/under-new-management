extends "res://tests/test_case.gd"

## #166: the single-player market is one file on disk. It is offered back after a restart, plays on exactly as if the
## game had never closed, says when a round was lost, and is never silently replaced or lost when damaged.
const MarketPanel=preload("res://game/ui/market_panel.gd")
const Session=preload("res://game/sim/market_session.gd")
const Round=preload("res://game/sim/market_round.gd")
const Model=preload("res://game/sim/simulation.gd")
const L=preload("res://game/ui/localization.gd")
const SHIFTS=4

var folder: String="user://market_save_tests_%d" % Time.get_ticks_usec()
var shell

func settle() -> void:
	for frame in 3: await process_frame

func button(text: String) -> Button:
	for child in shell.page_bar.get_children()+shell.menu_box.get_children():
		if child is Button and child.text.begins_with(text) and not child.is_queued_for_deletion(): return child
	return null

func says(text: String) -> bool:
	return shell.message.text.contains(text)

func dialogs() -> Array:
	return shell.get_children().filter(func(child): return child is ConfirmationDialog and not child.is_queued_for_deletion())

func click(text: String) -> void:
	button(text).pressed.emit()
	await settle()

## What a new start of the game does: nothing in memory, only the files in `path`.
func reopen(path: String) -> void:
	for meta in ["market","market_store"]:
		if shell.has_meta(meta): shell.remove_meta(meta)
	MarketPanel.folder=path
	MarketPanel.open(shell)
	await settle()

func file(path: String, name: String="market.save") -> String:
	return path.path_join(name)

func aside(path: String) -> Array:
	return Array(DirAccess.get_files_at(path)).filter(func(name): return name.contains(".corrupt-"))

func copy(sub: String) -> String:
	var to: String=folder.path_join(sub)
	DirAccess.make_dir_recursive_absolute(to)
	for name in DirAccess.get_files_at(folder): DirAccess.copy_absolute(file(folder,name),file(to,name))
	return to

## One byte changed in the middle, the length kept.
func damage(path: String) -> PackedByteArray:
	var bytes: PackedByteArray=FileAccess.get_file_as_bytes(path)
	bytes[bytes.size()/2]=bytes[bytes.size()/2]^0xff
	var out=FileAccess.open(path,FileAccess.WRITE)
	out.store_buffer(bytes)
	out.close()
	return bytes

func state(market) -> String:
	return var_to_str([market.step,market.demand,market.class_seed,market.report,
		market.firms.map(func(firm): return firm.merged({"model":firm.model.s},true))])

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	shell=game.shell
	MarketPanel.folder=folder
	MarketPanel.open(shell,true,"",7)
	await settle()
	check(not FileAccess.file_exists(file(folder)),"Looking at a new market writes nothing.")
	shell.menu_box.get_children().filter(func(child): return child is CheckBox)[0].button_pressed=true
	await click("Run next shift")
	await click("Run next shift")
	var live=shell.get_meta("market")
	check(live.step==2 and says("Saved after shift 2. Finished rounds: 0."),"A finished shift is saved and marked.")
	await resume(live)
	await rounds()
	await start_over()
	await damaged()
	formats()
	await older_rules()
	if failures.is_empty(): print("PASS: ACC-3680 market save %d checks" % checks)
	quit(0 if failures.is_empty() else 1)

func resume(live) -> void:
	await reopen(folder)
	check(button("Resume the saved market")!=null and button("Run next shift")==null and shell.message.text.contains("Shifts played: 2."),"A restart offers the saved market and says where it stands.")
	shell.close_menu()
	check(shell.screen=="door_Play","Back leaves the offer.")
	MarketPanel.open(shell)
	await settle()
	await click("Resume the saved market")
	var back=shell.get_meta("market")
	check(back!=live and state(back)==state(live),"The resumed market is the one that was saved: firms, decisions, step, seed and results.")
	# The same decisions on both: a machine bought, stock from another supplier, outside events from the seed.
	var choices: Dictionary={"price":860,"quality_spend":0,"capacity_change":[{"action":"upgrade","station":0}],"markets":[0,1],"supplier":1}
	var twin=Session.open_local(copy("twin")).market
	var uninterrupted: Dictionary=Round.play(live,0,choices,SHIFTS)
	check(not uninterrupted.has("refusal") and Round.play(twin,0,choices,SHIFTS)==uninterrupted and state(twin)==state(live),"The next round plays exactly as it would have without the restart.")

func rounds() -> void:
	await click("Play a quarter")
	while shell.get_meta("market").step<4: await process_frame
	check(says("Round 1 is in progress") and says("back to the end of shift 2"),"A round in progress is marked.")
	var cut: String=copy("cut")
	await click("Stop the round")
	while shell.has_meta("market_busy"): await process_frame
	await settle()
	var market=shell.get_meta("market")
	var last: Dictionary=shell.get_meta("market_store").last
	check(says("Finished rounds: 1.") and not says("in progress"),"A finished round is marked.")
	await reopen(folder)
	check(not says("round was not finished"),"A finished round is not called lost.")
	await click("Resume the saved market")
	check(shell.get_meta("market").step==market.step and shell.get_meta("market_store").last==last and shell.menu_box.get_node_or_null("MarketRound")!=null,"The round's result survives the restart.")
	await reopen(cut)
	check(says("round was not finished") and says("back at the end of shift 2"),"A game closed in a round says so and names the shift it went back to.")
	await click("Resume the saved market")
	check(shell.get_meta("market").step==2 and not shell.has_meta("market_busy"),"It opens at the last finished point, ready to play.")

func start_over() -> void:
	await reopen(folder)
	var before: PackedByteArray=FileAccess.get_file_as_bytes(file(folder))
	await click("Start a new market")
	check(dialogs().size()==1 and not shell.has_meta("market"),"A new market over a saved one asks first.")
	dialogs()[0].canceled.emit()
	await settle()
	check(button("Resume the saved market")!=null,"Cancel keeps the saved market on offer.")
	await click("Start a new market")
	dialogs()[0].get_ok_button().pressed.emit()
	await settle()
	check(shell.get_meta("market").step==0 and FileAccess.get_file_as_bytes(file(folder))==before,"The saved file stays until the new market runs.")
	await click("Run next shift")
	check(Session.open_local(folder).market.step==1,"Then the new market replaces it.")
	await click("Restart from the same opening")
	check(dialogs().size()==1 and shell.get_meta("market").step==1,"Restart asks too once a shift has been played.")
	dialogs()[0].canceled.emit()
	await settle()

func damaged() -> void:
	await click("Run next shift")
	var one: String=copy("one")
	var broken: PackedByteArray=damage(file(one))
	await reopen(one)
	var kept: Array=aside(one)
	check(shell.has_meta("market")==false and says("The backup of your market was loaded") and kept.size()==1 and says(kept[0]),"A damaged save falls back to the backup and names the file it kept.")
	check(FileAccess.get_file_as_bytes(file(one,kept[0]))==broken,"The damaged file is kept as it was.")
	await click("Resume the saved market")
	check(shell.get_meta("market").step==1,"The backup is the save before the damaged one.")
	await click("Run next shift")
	check(Session.open_local(one).market.step==2,"Play and saving go on from the backup.")
	var both: String=copy("both")
	damage(file(both))
	var cut=FileAccess.open(file(both,"market.save.backup"),FileAccess.WRITE)
	cut.store_string("not a market")
	cut.close()
	await reopen(both)
	check(shell.get_meta("market").step==0 and button("Run next shift")!=null and says("There was no backup to load") and aside(both).size()==2,"With no backup it says so, keeps both files and opens a new market.")
	# A path that cannot be a folder: the disk refuses, the player is told, the game plays on.
	await reopen(file(folder))
	await click("Run next shift")
	check(shell.get_meta("market").step==1 and says("could not be saved"),"A save that fails is reported and play goes on.")

## A class market saved before the digest was added still opens; other versions and a changed byte do not.
func formats() -> void:
	var path: String=folder.path_join("old.save")
	for version in [1,99]:
		var out=FileAccess.open(path,FileAccess.WRITE)
		out.store_var({"version":version,"teams":2})
		out.close()
		check((Session.read(path)!=null)==(version==1),"Version %d is %s." % [version,"read" if version==1 else "refused"])

## A market saved before the due times changed (rules 2) opens, keeps the due times it promised, and plays on.
func older_rules() -> void:
	var store=Session.new()
	store.folder=folder.path_join("rules2")
	store.market=MarketPanel.opening()
	store.market.advance(Model.SHIFT_LENGTH)
	store.market.report.rules=2
	var jobs: Array=store.market.firms[0].model.s.jobs
	for index in jobs.size(): jobs[index].due=86+index*20
	check(store.save_local(),"the older market is written")
	var written: Dictionary=Session.read(store.folder.path_join("market.save"))
	written.erase("rules") # that version did not store the number of its first shift
	check(store.write("market.save",written),"it is written as that version wrote it")
	var opened=Session.open_local(store.folder)
	check(await league(opened.market)=="Ranked on Profit after 1 shifts, rules version 2, class seed 0. Equal results share a rank.","a table of shifts played under older rules names those rules: "+shell.message.text)
	check(opened.market!=null and opened.market.report.rules==2 and range(jobs.size()).all(func(index): return int(opened.market.firms[0].model.s.jobs[index].due)==86+index*20),"it opens with the due times it had")
	opened.market.advance(Model.SHIFT_LENGTH)
	check(opened.market.report.rules==MarketPanel.Market.RULES and opened.market.firms[0].model.validate_state(),"it plays on under the new rules")
	check(opened.save_local(),"the resumed market is written")
	var again=Session.open_local(store.folder).market
	check((await league(again)).contains("The rules changed from version 2 to version %d during this market" % MarketPanel.Market.RULES),"after another restart the table still says that it mixes two rules: "+shell.message.text)
	check(not (await league(MarketPanel.opening())).contains("changed"),"a market under one version does not")
	L.select_locale("es")
	check((await league(again)).contains("Las reglas cambiaron de la versión 2 a la versión %d" % MarketPanel.Market.RULES),"and it says so in Spanish")
	L.select_locale("en")

## The line above the league table of this market.
func league(market) -> String:
	shell.set_meta("market",market)
	MarketPanel.standings(shell,"profit")
	await settle()
	return shell.message.text
