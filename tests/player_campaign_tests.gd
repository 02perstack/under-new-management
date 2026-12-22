extends "res://tests/test_case.gd"
## #207 criterion 2: a player puts scenarios in an order, plays them one after another and shares the campaign as a file.
const Packs=preload("res://game/sim/content_pack.gd")
const Campaign=preload("res://game/sim/player_campaign.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const L=preload("res://game/ui/localization.gd")

var game

func run() -> void:
	if not isolated_profile(self): return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	assert(Packs.install(JSON.stringify({"format":Packs.FORMAT,"version":1,"id":"old-pack","name":"Old pack",
		"scenarios":[{"id":"morning","name":"Morning","scenario":named("Morning floor",12000)},{"id":"noon","name":"Noon","scenario":named("Noon floor",9000)}]})).get("installed",false))
	await build()
	var exported: String=await play()
	await share(exported)
	print("PASS: a campaign is built from installed scenarios and a scenario file, reordered, played in order with its place shown, saved mid-way and reloaded, and shared as a pack; a removed or changed pack is said and nothing crashes (ACC-4301 to ACC-4303).")
	quit()

func named(name: String, cash: int) -> Dictionary:
	var scenario: Dictionary=JSON.parse_string(Scenario.template())
	scenario.name=name
	scenario.cash=cash
	return scenario

func library():
	return game.get_children().filter(func(child): return child is ConfirmationDialog and child.title=="Workshop scenario library" and not child.is_queued_for_deletion()).back()

func build() -> void:
	game.open_campaign_builder()
	var dialog: ConfirmationDialog=library().find_children("*","ConfirmationDialog",true,false)[0]
	var at=func(key: String): return dialog.find_child(key,true,false)
	dialog.confirmed.emit()
	assert(at.call("CampaignFeedback").text=="Give the campaign a name.")
	at.call("CampaignName").text="Three floors"
	at.call("AddInstalled").pressed.emit()
	dialog.confirmed.emit()
	assert(at.call("CampaignFeedback").text=="Add at least two scenarios." and Packs.load_installed().packs.size()==1)
	at.call("InstalledScenario").select(1)
	at.call("AddInstalled").pressed.emit()
	# A scenario saved in the site designer is a file. One that does not open is refused and adds nothing.
	var path: String=ProjectSettings.globalize_path("user://mine.json")
	for text in ['{"version":1}',JSON.stringify(named("My floor",7000))]:
		var file=FileAccess.open(path,FileAccess.WRITE)
		file.store_string(text); file.close()
		at.call("AddScenarioFile").pressed.emit()
		dialog.find_children("*","FileDialog",true,false).back().file_selected.emit(path)
		await process_frame
		assert(at.call("CampaignOrder").item_count==(2 if text=='{"version":1}' else 3),at.call("CampaignFeedback").text)
	DirAccess.remove_absolute(path)
	at.call("MoveUp").pressed.emit()
	assert(range(3).map(func(i): return at.call("CampaignOrder").get_item_text(i))==["1. Morning","2. My floor","3. Noon"])
	assert(at.call("CampaignOrder").get_selected_items()[0]==1 and not at.call("MoveDown").disabled)
	dialog.confirmed.emit()
	await process_frame
	var picker: OptionButton=library().find_child("CasePicker",true,false)
	assert(picker.get_item_text(picker.selected)=="Three floors","The library opens on the new campaign.")
	assert(Packs.load_installed().packs[1].campaign.stages==["scenario-1","scenario-2","scenario-3"])

func finish() -> void:
	while not game.session_ended():
		game.model.tick()
		game.ghost.tick()
	game.show_report()

func play() -> String:
	library().confirmed.emit()
	await process_frame
	assert(game.model.s.workplace.name=="Morning floor" and game.status.text=="Three floors · scenario 1 of 3: Morning",game.status.text)
	assert(game.mission.text.begins_with("Three floors · scenario 1 of 3: Morning"),game.mission.text)
	game.show_report()
	assert(game.report_text.text.contains("Three floors · scenario 1 of 3: Morning") and not continues("My floor"),"No way on before the shift ends.")
	finish()
	assert(game.report_text.text.contains("Next: My floor.") and continues("My floor"),game.report_text.text)
	var first: Dictionary=Campaign.result(game.model)
	game.session_panels.primary_action.pressed.emit()
	assert(game.model.s.workplace.name=="My floor" and int(game.model.s.minute)==0 and int(game.model.s.cash)==7000)
	assert(game.model.s[Campaign.KEY].history==[first] and game.model.validate_state())
	# The place survives a save.
	assert(game.save_game(1,"Half way"),game.save_problem)
	var before: Dictionary=JSON.parse_string(JSON.stringify(game.model.s[Campaign.KEY]))
	game.launch_business(1)
	assert(not game.model.s.has(Campaign.KEY))
	game.load_game(1)
	assert(JSON.parse_string(JSON.stringify(game.model.s[Campaign.KEY]))==before and game.model.validate_state())
	for change in [["stage",2],["stage",-1],["digests",["x","y"]],["history",[]],["history",[{"name":"Morning","orders":1,"on_time":2,"cash":0}]],["pack",7],["name",""]]:
		var state: Dictionary=game.model.s.duplicate(true)
		state[Campaign.KEY][change[0]]=change[1]
		assert(not Campaign.valid(state),str(change))
	finish()
	var exported: String=JSON.stringify(Packs.load_installed().packs[1])
	# The pack goes away, and comes back shorter, then with a changed scenario: each is said in the report.
	assert(Packs.remove("three-floors").is_empty())
	game.show_report()
	assert(game.report_text.text.contains("The campaign “Three floors” is no longer in the library") and not continues("Noon"),game.report_text.text)
	var changed: Dictionary=JSON.parse_string(exported)
	changed.campaign.stages.pop_back()
	assert(Packs.install(JSON.stringify(changed)).get("installed",false))
	game.show_report()
	assert(game.report_text.text.contains("has no scenario 3 now") and not continues("Noon"))
	changed=JSON.parse_string(exported)
	changed.scenarios[2].scenario.cash=8500
	assert(Packs.install(JSON.stringify(changed)).get("installed",false))
	L.select_locale("es")
	game.show_report()
	assert(game.report_text.text.contains("Este escenario cambió después") and game.report_text.text.contains("escenario 2 de 3"),game.report_text.text)
	assert(game.session_panels.primary_action.text=="Continuar con Noon")
	L.select_locale("en")
	game.show_report()
	assert(game.report_text.text.contains("This scenario changed after you started") and continues("Noon"))
	game.session_panels.primary_action.pressed.emit()
	assert(int(game.model.s.cash)==8500 and game.model.s[Campaign.KEY].history.size()==2)
	finish()
	assert(game.report_text.text.contains("Campaign complete. You played all 3 scenarios.") and game.report_text.text.contains("2. My floor: "),game.report_text.text)
	assert(not (game.session_panels.primary_action.visible and game.session_panels.primary_action.text.begins_with("Continue to")))
	return exported

func continues(name: String) -> bool:
	return game.session_panels.primary_action.visible and game.session_panels.primary_action.text=="Continue to "+name

## Another player imports the file and plays it from the start.
func share(exported: String) -> void:
	DirAccess.remove_absolute(Packs.STORAGE_PATH)
	assert(Packs.install(exported).get("installed",false))
	var dialog=game.casual_mode.open_workshop_library("three-floors")
	dialog.confirmed.emit()
	await process_frame
	assert(game.model.s.workplace.name=="Morning floor" and int(game.model.s[Campaign.KEY].stage)==0)
	game.queue_free()
	await process_frame
