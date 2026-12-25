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
	await edit(exported)
	await share(exported)
	print("PASS: a campaign is built from installed scenarios and a scenario file, reordered, played in order with its place shown, saved mid-way and reloaded, and shared as a pack; a removed or changed pack is said and nothing crashes (ACC-4301 to ACC-4303); a saved campaign is edited in place or as a copy, with a warning when progress no longer fits (ACC-4443, ACC-4444); an import says what it replaces and every built-in case fits a campaign (ACC-4720, ACC-4721).")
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
	var picker: ItemList=library().find_child("CasePicker",true,false)
	assert(picker.get_item_text(picker.get_selected_items()[0]).get_slice("\n",0)=="Three floors","The library opens on the new campaign.")
	assert(picker.get_item_text(picker.get_selected_items()[0]).get_slice("\n",1)=="Campaign · 3 scenarios","T-117: a player's campaign has no tags of ours.")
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
	assert(game.session_panels.primary_action.visible and game.session_panels.primary_action.text=="Play this campaign again")
	# T-116: the report opens on the end of the campaign, with its totals.
	var played: Array=game.model.s[Campaign.KEY].history+[Campaign.result(game.model)]
	var told: String=" ".join(game.report_panel.find_children("*","Label",true,false).filter(func(label): return label.is_visible_in_tree()).map(func(label): return label.text))
	assert(told.contains("Campaign finished: Three floors") and told.contains("3 scenarios played. %d of %d orders on time in all." % [played.reduce(func(sum,row): return sum+int(row.on_time),0),played.reduce(func(sum,row): return sum+int(row.orders),0)]),told)
	return exported

func continues(name: String) -> bool:
	return game.session_panels.primary_action.visible and game.session_panels.primary_action.text=="Continue to "+name

## A saved campaign opens filled in, and is saved over or as a copy. Progress that no longer fits is named first, then refused.
func edit(exported: String) -> void:
	var with_spare: Dictionary=JSON.parse_string(exported)
	with_spare.scenarios.append({"id":"spare","name":"Spare","scenario":named("Spare floor",5000)})
	assert(Packs.install(JSON.stringify(with_spare)).get("installed",false))
	# Slot 2 is at the first scenario and the open shift is at the second.
	game.casual_mode.open_workshop_library("three-floors").confirmed.emit()
	await process_frame
	assert(game.save_game(1,"At the start"),game.save_problem)
	finish()
	game.session_panels.primary_action.pressed.emit()
	assert(game.model.s.workplace.name=="My floor")
	game.casual_mode.open_workshop_library()
	assert(library().find_child("EditCampaign",true,false).disabled,"Only a campaign can be edited.")
	var shut=func():
		for child in game.get_children():
			if child is ConfirmationDialog and child.title=="Workshop scenario library": child.free()
	shut.call()
	var form=func() -> ConfirmationDialog:
		shut.call()
		game.casual_mode.open_workshop_library("three-floors").find_child("EditCampaign",true,false).pressed.emit()
		return library().find_children("*","ConfirmationDialog",true,false)[0]
	var order=func(dialog) -> Array: return range(dialog.find_child("CampaignOrder",true,false).item_count).map(func(i): return dialog.find_child("CampaignOrder",true,false).get_item_text(i))
	var stored=func() -> Dictionary: return Packs.load_installed().packs.filter(func(pack): return pack.id=="three-floors")[0]
	var before: Dictionary=stored.call()
	var dialog: ConfirmationDialog=form.call()
	assert(dialog.title=="Edit campaign" and dialog.find_child("CampaignName",true,false).text=="Three floors" and order.call(dialog)==["1. Morning","2. My floor","3. Noon"],str(order.call(dialog)))
	# A change after both places is saved without a question, and both can go on.
	dialog.find_child("InstalledScenario",true,false).select(1)
	dialog.find_child("AddInstalled",true,false).pressed.emit()
	dialog.find_child("CampaignName",true,false).text="Four floors"
	dialog.confirmed.emit()
	await process_frame
	var pack: Dictionary=stored.call()
	assert(pack.name=="Four floors" and pack.campaign.stages.size()==4 and pack.scenarios.back().name=="Spare","The name, the order and the scenario outside the campaign are kept.")
	assert(not Campaign.next_stage(game.model.s[Campaign.KEY]).has("error"))
	# Moving a played scenario names the progress it strands, and nothing is replaced until that is confirmed.
	dialog=form.call()
	dialog.find_child("CampaignOrder",true,false).select(0)
	dialog.find_child("CampaignOrder",true,false).item_selected.emit(0)
	dialog.find_child("MoveDown",true,false).pressed.emit()
	dialog.confirmed.emit()
	var asks: Array=dialog.find_children("*","ConfirmationDialog",true,false)
	assert(asks.size()==1 and asks[0].dialog_text.contains("the shift now open") and asks[0].dialog_text.contains("At the start"),str(asks))
	assert(stored.call()==pack,"Nothing is replaced before the answer.")
	asks[0].canceled.emit()
	# As a copy it needs a name of its own and leaves the original and its progress alone.
	dialog.custom_action.emit("copy")
	assert(dialog.find_child("CampaignFeedback",true,false).text=="Give the copy a name of its own.")
	dialog.find_child("CampaignName",true,false).text="Other order"
	dialog.custom_action.emit("copy")
	await process_frame
	assert(stored.call()==pack and Packs.load_installed().packs.any(func(row): return row.id=="other-order" and Campaign.stages(row)[0].name=="My floor"))
	assert(not Campaign.next_stage(game.model.s[Campaign.KEY]).has("error"))
	# Confirmed, the campaign is replaced: the shifts still open and finish, and going on is refused with the reason.
	dialog=form.call()
	dialog.find_child("CampaignOrder",true,false).select(0)
	dialog.find_child("CampaignOrder",true,false).item_selected.emit(0)
	dialog.find_child("MoveDown",true,false).pressed.emit()
	dialog.confirmed.emit()
	dialog.find_children("*","ConfirmationDialog",true,false)[0].confirmed.emit()
	await process_frame
	assert(Campaign.stages(stored.call())[0].name=="My floor")
	for slot in [-1,1]:
		if slot>=0: game.load_game(slot)
		assert(game.model.validate_state() and game.model.s.has(Campaign.KEY))
		finish()
		assert(game.report_text.text.contains("your place in it is gone") and not (game.session_panels.primary_action.visible and game.session_panels.primary_action.text.begins_with("Continue to")),game.report_text.text)
	L.select_locale("es")
	game.show_report()
	assert(game.report_text.text.contains("tu lugar en ella ya no existe"),game.report_text.text)
	L.select_locale("en")
	# Starting it again plays the new order. A scenario edited under its own name keeps everyone's place.
	assert(Packs.install(JSON.stringify(before)).get("installed",false))
	shut.call()
	game.casual_mode.open_workshop_library("three-floors").confirmed.emit()
	await process_frame
	var context: Dictionary=game.model.s[Campaign.KEY]
	before.scenarios[0].scenario.cash=11000
	assert(not Campaign.next_in(before,context).has("error"))
	before.scenarios[0].name="Another floor"
	assert(Campaign.next_in(before,context).has("error"))
	await replaces()
	await built_in()

## ACC-4720: importing a pack says what it would replace, and what no longer goes on, before anything changes.
func replaces() -> void:
	var stored: Dictionary=Packs.load_installed().packs.filter(func(pack): return pack.id=="three-floors")[0]
	var asked=func(pack: Dictionary) -> Array:
		for child in game.get_children():
			if child is ConfirmationDialog and child.title=="Workshop scenario library": child.free()
		var dialog=game.casual_mode.open_workshop_library()
		var note:=Label.new()
		dialog.add_child(note)
		game.casual_mode.confirm_pack_install(dialog,JSON.stringify(pack),pack,note)
		return [note.text]+dialog.find_children("*","ConfirmationDialog",true,false)
	var same: Array=asked.call(stored)
	assert(same.size()==1 and same[0].contains("already in the library"),str(same))
	var other: Dictionary=stored.duplicate(true)
	other.id="never-seen"
	assert(asked.call(other)[1].dialog_text.contains("It is new in your library"))
	var update: Dictionary=stored.duplicate(true)
	update.name="Floors, second edition"
	update.scenarios[0].scenario.cash=12345
	update.scenarios[2].merge({"name":"Dusk","scenario":named("Dusk floor",4000)},true)
	update.campaign.stages=["scenario-2","scenario-1","scenario-3"]
	var library_bytes: PackedByteArray=FileAccess.get_file_as_bytes(Packs.STORAGE_PATH)
	for locale in ["es","en"]:
		L.select_locale(locale)
		var ask: ConfirmationDialog=asked.call(update)[1]
		var parts: Array=["Floors, second edition (%d scenarios) replaces Three floors" % stored.scenarios.size(),"New scenarios: Dusk","Changed scenarios: Morning","Scenarios that go: Noon","another order","the shift now open"] if locale=="en" \
			else ["Floors, second edition (%d escenarios) sustituye a Three floors" % stored.scenarios.size(),"Escenarios nuevos: Dusk","Escenarios que cambian: Morning","Escenarios que se quitan: Noon","otro orden","no podrá pasar"]
		for part in parts: assert(ask.dialog_text.contains(part),part+" in "+ask.dialog_text)
		if locale=="en":
			ask.canceled.emit()
			assert(FileAccess.get_file_as_bytes(Packs.STORAGE_PATH)==library_bytes,"Cancel replaces nothing.")
			ask=asked.call(update)[1]
			ask.confirmed.emit()
			await process_frame # the sound of the answer waits for the end of the frame
	assert(Packs.load_installed().packs.any(func(pack): return pack.name=="Floors, second edition"))
	update.erase("campaign")
	update.version=1
	assert(asked.call(update)[1].dialog_text.contains("the shift now open"),"A pack that drops its campaign strands the progress too.")
	assert(Packs.install(JSON.stringify(stored)).get("installed",false))

## ACC-4721: every case that comes with the game can be put in a campaign, without a file or another pack.
func built_in() -> void:
	DirAccess.remove_absolute(Packs.STORAGE_PATH)
	for child in game.get_children():
		if child is ConfirmationDialog and child.title=="Workshop scenario library": child.free()
	game.open_campaign_builder()
	var dialog: ConfirmationDialog=library().find_children("*","ConfirmationDialog",true,false)[0]
	var picker: OptionButton=dialog.find_child("InstalledScenario",true,false)
	var cases: Array=game.casual_mode.built_in_cases()
	assert(picker.item_count==cases.size() and cases.size()>=50 and picker.get_item_text(0).get_slice("\n",0)=="Small Fabrication Workshop · built in",str(picker.item_count))
	for from in range(0,cases.size(),16):
		var entries: Array=cases.slice(from,from+16).map(func(row): return {"name":str(row[0]),"scenario":JSON.parse_string(FileAccess.get_file_as_string("res://Training/%s.json" % row[1]))})
		if entries.size()<2: entries.append(entries[0])
		var checked: Dictionary=Packs.validate_pack(Campaign.make("All",entries,[]))
		assert(not checked.has("error"),str(checked.get("error","")))
	dialog.find_child("CampaignName",true,false).text="My first campaign"
	for index in [0,3]:
		picker.select(index)
		dialog.find_child("AddInstalled",true,false).pressed.emit()
	dialog.confirmed.emit()
	await process_frame
	library().confirmed.emit()
	await process_frame
	assert(game.model.s.has(Campaign.KEY) and game.model.s[Campaign.KEY].scenario=="Small Fabrication Workshop" and game.model.validate_state())
	finish()
	game.session_panels.primary_action.pressed.emit()
	assert(int(game.model.s[Campaign.KEY].stage)==1 and game.model.s[Campaign.KEY].scenario=="Food Packaging Plant","The second built-in case follows the first.")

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
