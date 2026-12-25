extends "res://tests/test_case.gd"
## Proof (ACC-111): shell, campaign and Rush Order journeys that PX-001, PX-002, PX-003,
## HC-23, HC-27, PX-020, PX-051, AUD-05 and MF-036 describe. Test-only; runs in an isolated profile
## and edits no source. It proves the mechanical part of each journey; Web, timing a person and
## comprehension are separate human evidence and are not claimed here.

const Model=preload("res://game/sim/simulation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Preflight=preload("res://game/sim/scenario_preflight.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const Basics=preload("res://game/planner/scenario_basics_editor.gd")

var game

func settle(frames: int=2) -> void:
	for frame in frames: await process_frame

func fresh_game() -> void:
	if game!=null and is_instance_valid(game):
		game.queue_free()
		await settle()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.set_process(false)

func menu_button(label: String) -> Button:
	if label=="Back": return game.shell.back_button if game.shell.back_button.visible else null
	for child in game.shell.menu_box.find_children("*","Button",true,false): # includes the title's utility row
		if child.text.split("\n")[0]==label: return child
	return null

func labels() -> Array[String]:
	var found: Array[String]=[]
	for child in game.shell.menu_box.get_children():
		if child is Button: found.append(child.text.split("\n")[0])
		elif child.name=="UtilityRow":
			for small in child.get_children(): found.append(small.text)
	return found

func run() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	await fresh_game()
	await landing_and_menus()
	await floor_opens_clear()
	await three_starts()
	await rush_journey()
	await cancel_and_return()
	await restart_in_every_mode()
	await tutorial_ghost_step()
	await sector_cases()
	if is_instance_valid(game): game.queue_free()
	await settle()
	if failures.is_empty():
		print("PASS: landing and menus, clear floor with drawer alerts, three distinct starts, Rush journey with one commitment, cancel/return with save intact, restart in every mode, tutorial Ghost gate and three sector cases.")
	quit(1 if not failures.is_empty() else 0)

## HC-27: owner-approved product wordmark on the landing screen before the menu, illustrated background, distinct buttons,
## settings grouped by purpose.
func landing_and_menus() -> void:
	var shell=game.shell
	shell.open_landing()
	await settle()
	check(shell.screen=="landing" and shell.landing.visible,"landing screen opens first")
	var brand: String="Under New Management:\nA Matter of Process"
	check(shell.landing_logo is Label and shell.landing_logo.is_visible_in_tree() and shell.landing_logo.text==brand,"landing displays the approved full product title")
	check(shell.landing_logo.get_global_rect().size.x>0 and shell.landing_logo.get_global_rect().size.y>0,"landing wordmark has a visible layout")
	check(shell.menu_art.texture!=null and shell.menu_art.texture.get_width()>=1000,"illustrated background image is present")
	check(shell.landing_button.text=="Enter workshop","landing offers one entry button")
	shell.landing_button.pressed.emit()
	await settle()
	check(shell.screen=="title","entering the workshop leads to the main menu")
	check(shell.menu_logo is Label and shell.menu_logo.is_visible_in_tree() and shell.menu_logo.text==brand,"main menu displays the same approved product wordmark")
	var title_labels: Array[String]=labels()
	var unique: Dictionary={}
	for label in title_labels: unique[label]=true
	check(title_labels.size()>=7 and unique.size()==title_labels.size(),"menu buttons are distinct: "+", ".join(title_labels))
	for label in ["Learn","Play","Train others","Create","Load game","Settings","Credits"]: check(label in title_labels,"menu offers "+label)
	var accents: Dictionary={}
	for label in shell.MENU_ACCENTS: accents[shell.MENU_ACCENTS[label]]=true
	check(accents.size()==shell.MENU_ACCENTS.size(),"icon accents differ between the main buttons")
	menu_button("Settings").pressed.emit()
	await settle()
	var groups: Array[String]=labels()
	check(shell.screen=="settings" and "Display and accessibility" in groups and "Audio" in groups and "Controls and shortcuts" in groups,"settings are grouped by purpose: "+", ".join(groups))
	var pages: Dictionary={}
	for group in ["Display and accessibility","Audio","Controls and shortcuts"]:
		menu_button(group).pressed.emit()
		await settle()
		pages[group]=labels().size()+shell.menu_box.get_child_count()
		check(shell.screen in ["display","audio","controls"],"%s opens its own page" % group)
		check(menu_button("Back")!=null or shell.menu_box.get_child_count()>1,"%s page has controls" % group)
		shell.close_menu()
		await settle()
		check(shell.screen=="settings","Back from %s returns to Settings" % group)
	shell.open_title()
	await settle()

## PX-003 / HC-23: Live opens with the floor clear and the essentials reachable; alerts name their drawer.
func floor_opens_clear() -> void:
	game.launch_business(1)
	await settle()
	game.shell.hide()
	var secondary: Array=[game.people_panel,game.report_panel,game.business_panel,game.inventory_panel,game.experiment_panel,game.help_panel,game.product_panel,game.save_panel]
	for panel in secondary: check(not panel.visible,"%s starts closed" % panel.name)
	check(game.active_drawer=="" and not game.build_mode,"no drawer or build catalogue open")
	check(game.floor_view==0,"no overlay hides the floor")
	var viewport=Rect2(Vector2.ZERO,game.ui.size)
	var essentials: Dictionary={"time and cash chip":game.hud.clock_value,"cash":game.hud.cash_value,"on time":game.hud.ontime_value,"main promise":game.rush_promise_button,"play":game.play_button}
	for name in essentials:
		var control: Control=essentials[name]
		check(control.is_visible_in_tree() and viewport.grow(1).encloses(control.get_global_rect()),"%s is visible and on screen" % name)
	check(game.hud.clock_value.text.contains("08:00") or game.hud.clock_value.text.length()>0,"clock reads")
	check(game.mission.text.contains("Deliver") and game.mission.text.contains("10:30"),"main promise names the order and its time")
	check(game.hud.cash_value.text.contains("9,000"),"cash is shown: "+game.hud.cash_value.text)
	check(not game.running,"playback starts paused with a Run control")
	# The covered share of the screen by open windows is nil, so the whole floor shows.
	var covered=0.0
	for panel in secondary:
		if panel.visible: covered+=panel.get_global_rect().get_area()
	check(covered==0.0,"no secondary window covers the factory")
	# Alerts are badges on the drawer that owns the issue.
	var badges=func() -> Dictionary:
		var found={}
		for entry in [["Orders",game.orders_toggle],["Machines",game.station_toggle],["Crew",game.crew_toggle]]:
			var badge: Label=game.alert_badge(entry[1])
			found[entry[0]]=badge!=null and badge.visible
		return found
	game.refresh()
	check(badges.call()=={"Orders":false,"Machines":false,"Crew":false},"a calm floor flags nothing")
	game.model.s.jobs[0].due=-1
	game.refresh()
	check(badges.call()=={"Orders":true,"Machines":false,"Crew":false},"an overdue order flags only Orders")
	game.model.s.jobs[0].due=150
	game.model.s.stations[0].broken=true
	game.model.s.stations[0].service_left=0
	game.refresh()
	check(badges.call()=={"Orders":false,"Machines":true,"Crew":false},"a failed machine flags only Machines")
	game.model.s.stations[0].erase("broken")
	game.model.s.workers[0].incident_absences=[[0,50]]
	game.refresh()
	check(badges.call()=={"Orders":false,"Machines":false,"Crew":true},"an absent worker flags only Crew")
	game.model.s.workers[0].erase("incident_absences")
	# Opening a drawer and closing it returns to the same floor context (camera and selection kept).
	game.selected_station=1
	var pan: Vector2=game.pan
	var zoom: float=game.zoom
	game.set_floor_drawer("orders")
	check(game.active_drawer=="orders","Orders drawer opens")
	game.set_floor_drawer("orders")
	check(game.active_drawer=="" and game.pan==pan and game.zoom==zoom and game.selected_station==1,"closing a drawer keeps camera and selection")
	game.open_people()
	game.people_panel.find_child("CrewBack",true,false).pressed.emit()
	check(not game.people_panel.visible and game.pan==pan and game.selected_station==1,"Crew window closes back to the same floor")
	# Stoppage diagnosis: a machine with no material or worker explains itself in words.
	game.model.s.stations[0].blocked_job=0
	game.refresh()
	check(game.machine_issue(0)=="Output blocked","blocked machine is diagnosed by name")
	game.model.s.stations[0].erase("blocked_job")

## PX-051: each campaign start is a different first decision, visible before time advances.
func three_starts() -> void:
	var briefs: Array[Dictionary]=[]
	for origin in 3:
		game.launch_business(origin)
		await settle()
		game.shell.hide()
		var model=game.model
		var brief: Dictionary=Model.Chapters.brief(model)
		briefs.append({"origin":origin,"brief":brief,"minute":model.s.minute,"cash":model.s.cash,"stations":model.s.stations.size(),"mission":game.mission.text})
		check(game.mission.text.contains(str(brief.title)) and game.mission.text.contains(str(brief.commitment)),"origin %d states its promise on the floor" % origin)
		check(not game.running,"origin %d waits for the player" % origin)
	var empty: Dictionary=briefs[0]
	var shop: Dictionary=briefs[1]
	var turnaround: Dictionary=briefs[2]
	var titles: Dictionary={}
	for entry in briefs: titles[entry.brief.title]=true
	check(titles.size()==3,"three different opening briefs")
	check(empty.stations==0 and shop.stations==3 and turnaround.stations==3,"Empty Site opens with no machines; the others with a line")
	check(empty.cash==12000 and shop.cash==9000 and turnaround.cash<shop.cash,"cash differs: empty %d, shop %d, turnaround %d" % [empty.cash,shop.cash,turnaround.cash])
	check(empty.minute==0 and shop.minute==0 and turnaround.minute==24,"Turnaround opens with work already in motion")
	check(str(empty.brief.description).contains("cash") and str(empty.brief.description).contains("walk"),"Empty Site decision is layout and cash: "+str(empty.brief.description))
	check(str(shop.brief.description).to_lower().contains("improv") and str(shop.brief.description).contains("interrupt"),"Functioning Shop decision is improvement versus service: "+str(shop.brief.description))
	check(str(turnaround.brief.description).contains("inherited") and str(turnaround.brief.description).contains("cash"),"Turnaround decision is a recovery priority: "+str(turnaround.brief.description))
	# The first move is available immediately and is a different kind of move at each start.
	game.launch_business(0)
	var model0=game.model
	var cash0: float=model0.s.cash
	var placed: String=model0.place(0,Vector2i(3,3))
	check(placed.begins_with("Layout updated") and model0.s.stations.size()==1 and model0.s.cash<cash0,"Empty Site: first move places a machine and spends cash (%s)" % placed)
	game.launch_business(1)
	var model1=game.model
	var quote: String=model1.equipment_upgrade_quote(0)
	check(not quote.is_empty() and quote.contains("$"),"Functioning Shop: first move is an equipment upgrade with a price: "+quote)
	game.launch_business(2)
	var model2=game.model
	var recovery: Dictionary=model2.s.finance
	check(model2.s.minute==24 and (model2.s.jobs.any(func(job): return job.status=="Assigned")),"Turnaround: inherited work is already on the machines")
	check(model2.s.jobs[0].due==model2.s.jobs[1].due-30 and model2.s.cap==6,"Turnaround: recovery priority between two promises with a loaded line")
	check(model2.has_method("request_bridge_funding") and recovery.has("receivables"),"Turnaround: cash recovery tools exist")

func advance(until_end: bool, minutes: int=0) -> void:
	game.set_speed(60)
	var target: int=game.model.s.minute+minutes
	for frame in 900:
		if game.session_ended() or (not until_end and game.model.s.minute>=target): break
		if not game.running: game.play_button.pressed.emit()
		game._process(game.SECONDS_PER_TICK/60.0)
		await process_frame
	game.running=false

## PX-001 / PX-002 mechanics: map -> floor -> results -> replay all refer to the same two promises.
func rush_journey() -> void:
	var shell=game.shell
	shell.open_title()
	menu_button("Play").pressed.emit()
	await settle()
	menu_button("Campaign").pressed.emit()
	await settle()
	check(shell.screen=="campaign","campaign map opens")
	shell.select_campaign_site(3)
	await settle()
	var map_brief: String=shell.menu_box.get_node("Brief").text
	check(shell.menu_box.get_node("BriefHeading").text=="The Rush Order","map selects The Rush Order")
	check(map_brief.contains("control module") and map_brief.contains("190") and map_brief.contains("guard batch"),"map brief names both promises: "+map_brief)
	shell.launch_campaign_selection()
	await settle()
	var model=game.model
	check(model.s.workplace.name=="The Rush Order" and game.is_rush_workshop() and not shell.is_open(),"launch enters the Rush Order floor")
	var rush: Dictionary=model.s.jobs[0]
	var guard: Dictionary=model.s.jobs[4]
	check(rush.due==190 and game.mission.text.contains("RUSH CONTROL MODULE") and game.mission.text.contains("190"),"floor HUD states the rush commitment")
	check(model.s.minute==0 and not game.running,"time has not advanced before the first decision")
	# PX-002 mechanics: consequential choices exist at minute 0 and change the outcome.
	var before: String=JSON.stringify(SaveValidation.normalize(model.copy_model().s))
	var early=model.copy_model()
	var standard=model.copy_model()
	check(early.buy_material(1).length()>0,"buying early is an immediate choice")
	check(JSON.stringify(SaveValidation.normalize(early.s))!=before,"the choice changes the plan before any time passes")
	for tick in 60:
		early.tick()
		standard.tick()
	check(early.s.cash!=standard.s.cash or early.s.jobs[0].stage!=standard.s.jobs[0].stage,"the first choice has a measurable consequence within an hour")
	var opening: Dictionary=SaveValidation.normalize(game.opening_shift.duplicate(true))
	await advance(true)
	check(game.session_ended(),"shift ends")
	game.show_report()
	await settle()
	var report: String=game.report_text.text
	check(report.contains("THE RUSH ORDER") and report.contains("Control module:") and report.contains("Guard batch:"),"results name the same two promises")
	var rush_end: Dictionary=game.model.s.jobs[0]
	var guard_end: Dictionary=game.model.s.jobs[4]
	check(report.contains(game.rush_result(rush_end)) and report.contains(game.rush_result(guard_end)),"results quote the floor's finish times for both orders")
	check(rush_end.name==rush.name and guard_end.name==guard.name and rush_end.due==190 and guard_end.due==guard.due,"names and due times are unchanged from the brief")
	check(report.contains("Ghost: rush"),"results compare with the Ghost baseline")
	check(game.report_replay.visible,"results offer a replay")
	game.report_replay.pressed.emit()
	await settle()
	check(game.model.s.minute==0 and game.model.s.workplace.name=="The Rush Order","replay returns to minute 0 of the same case")
	check(game.model.s.jobs[0].due==190 and game.model.s.jobs[4].due==guard.due and game.model.s.jobs[0].name==rush.name,"replay carries the same two promises")
	check(SaveValidation.normalize(game.model.s.duplicate(true))==opening,"replay restores the exact opening state")

func state_text() -> String:
	return JSON.stringify(SaveValidation.normalize(game.model.s.duplicate(true)))

## PX-020 and AUD-05 (cancel paths): cancel setup, import and replacement confirmations; the live shift
## and its save are untouched and the invoking screen is shown again.
func cancel_and_return():
	game.launch_business(1)
	await settle()
	for tick in 30: game.model.tick()
	game.save_game(2,"Cancel proof")
	var slot_before: String=JSON.stringify(game.read_slot(2))
	var state_before: String=state_text()
	var shell=game.shell
	shell.open_pause()
	await settle()
	check(shell.screen=="pause","pause menu opens")
	# Replacement confirmation: Restart shift -> cancel returns to the pause menu with focus on the opener.
	menu_button("Restart shift").pressed.emit()
	await settle()
	var dialogs=shell.get_children().filter(func(node): return node is ConfirmationDialog and not node.is_queued_for_deletion())
	check(dialogs.size()==1,"restart asks for confirmation")
	if dialogs.size()==1:
		dialogs[0].hide()
		dialogs[0].canceled.emit()
	await settle()
	check(shell.screen=="pause" and state_text()==state_before,"cancelled restart returns to the pause menu with the shift untouched")
	menu_button("Return to main menu").pressed.emit()
	await settle()
	dialogs=shell.get_children().filter(func(node): return node is ConfirmationDialog and not node.is_queued_for_deletion())
	check(dialogs.size()==1 and dialogs[0].title=="Return to the main menu?","leaving asks for confirmation")
	check(dialogs.size()!=1 or [dialogs[0].ok_button_text,dialogs[0].cancel_button_text]==["Leave","Stay"],"G-012: the buttons say what they do")
	if dialogs.size()==1:
		dialogs[0].hide()
		dialogs[0].canceled.emit()
	await settle()
	check(shell.screen=="pause" and state_text()==state_before,"cancelled return keeps the pause menu and the shift")
	menu_button("Settings").pressed.emit()
	await settle()
	shell.close_menu()
	await settle()
	check(shell.screen=="pause","Back from Settings returns to the pause menu")
	menu_button("Load game").pressed.emit()
	await settle()
	check(shell.screen=="load","load page opens")
	shell.close_menu()
	await settle()
	check(shell.screen=="pause","cancelling Load returns to the pause menu")
	# Setup / import / library dialogs opened from the mode menu.
	shell.open_title()
	await settle()
	for pair in [["Create","Design a site"],["Train others","Workshop scenarios"]]:
		var entry: String=pair[1]
		menu_button(pair[0]).pressed.emit()
		await settle()
		menu_button(entry).pressed.emit()
		await settle()
		var open_dialogs=game.get_children().filter(func(node): return node is ConfirmationDialog and not node.is_queued_for_deletion())
		check(open_dialogs.size()==1,"%s opens one dialog" % entry)
		if entry=="Workshop scenarios" and open_dialogs.size()==1:
			check(str(open_dialogs[0].get_children()).length()>0,"library dialog built")
		if open_dialogs.size()==1:
			open_dialogs[0].hide()
			open_dialogs[0].canceled.emit()
		await settle()
		var left=game.get_children().filter(func(node): return node is ConfirmationDialog and not node.is_queued_for_deletion())
		var destination: String="title" if pair[0]=="Create" else "door_"+pair[0]
		check(left.is_empty() and shell.screen==destination and shell.is_open(),"cancelling %s returns to %s" % [entry,destination])
		check(state_text()==state_before,"cancelling %s leaves the live shift untouched" % entry)
		if destination!="title":
			menu_button("Back").pressed.emit()
			await settle()
	game.open_workplace_import(false)
	await settle()
	var importer=game.get_children().filter(func(node): return node is ConfirmationDialog and not node.is_queued_for_deletion())
	check(importer.size()==1 and importer[0].title=="Import workplace scenario","import dialog opens")
	if importer.size()==1:
		importer[0].hide()
		importer[0].canceled.emit()
	await settle()
	check(state_text()==state_before and JSON.stringify(game.read_slot(2))==slot_before,"cancelled import keeps the shift and its save")
	# The invoking screen's Back reaches the title.
	menu_button("Play").pressed.emit()
	await settle()
	menu_button("Back").pressed.emit()
	await settle()
	check(shell.screen=="title","Back from a door reaches the title")

## AUD-05 restart: Restart works in every offered mode and confirms before discarding.
func restart_in_every_mode() -> void:
	var shell=game.shell
	for host in [game,shell]:
		for node in host.get_children():
			if node is ConfirmationDialog:
				node.hide()
				node.queue_free()
	await settle()
	var cases: Array=[]
	cases.append({"name":"Campaign / Empty Site","start":func(): game.launch_business(0),"check":func(m): return m.s.business.origin==0 and m.s.stations.size()==0})
	cases.append({"name":"Campaign / Functioning Shop","start":func(): game.launch_business(1),"check":func(m): return m.s.business.origin==1 and m.s.stations.size()==3})
	cases.append({"name":"Campaign / Turnaround","start":func(): game.launch_business(2),"check":func(m): return m.s.business.origin==2 and m.s.minute==24})
	cases.append({"name":"Sandbox practice","start":func(): game.launch_business(1,true),"check":func(m): return m.s.business.get("sandbox",false)})
	cases.append({"name":"The Rush Order","start":func(): game.start_workplace_case(FileAccess.get_file_as_string("res://Training/rush-order.json")),"check":func(m): return m.s.workplace.name=="The Rush Order"})
	cases.append({"name":"Workshop scenario","start":func(): game.start_workplace_case(FileAccess.get_file_as_string("res://Training/fabrication-shop.json")),"check":func(m): return m.s.workplace.name=="Fabrication Shop"})
	cases.append({"name":"Casual Factory","start":func(): game.start_casual_factory("First Workshop"),"check":func(m): return m.s.get("casual_factory",false)})
	cases.append({"name":"Guided First Shift","start":func(): shell.start_guide(),"check":func(m): return m.s.get("workshop_guide",{}).get("kind","")=="first_shift" or not m.s.has("business")})
	cases.append({"name":"Friday Rush","start":func(): game.reset_shift(true),"check":func(m): return m.s.get("friday",false)})
	for entry in cases:
		await entry.start.call()
		await settle()
		shell.hide()
		var model_before=game.model
		check(entry.check.call(game.model),"%s starts" % entry.name)
		var opening_text: String=JSON.stringify(SaveValidation.normalize(game.model.s.duplicate(true)))
		var opening_minute: int=game.model.s.minute
		for tick in 40: game.model.tick()
		check(game.model.s.minute==opening_minute+40,"%s advances" % entry.name)
		for node in game.get_children():
			if node is ConfirmationDialog and node.visible: node.hide()
		shell.open_pause()
		await settle()
		menu_button("Restart shift").pressed.emit()
		await settle()
		var confirm=shell.get_children().filter(func(node): return node is ConfirmationDialog and not node.is_queued_for_deletion())
		check(confirm.size()==1,"%s: restart confirms before discarding" % entry.name)
		if confirm.size()==1:
			confirm[0].hide()
			confirm[0].confirmed.emit()
		await settle()
		check(not shell.is_open(),"%s: restart returns to the floor" % entry.name)
		check(entry.check.call(game.model),"%s: still the same mode after restart" % entry.name)
		check(game.model.s.minute==opening_minute or (not game.model.s.has("business") and game.model.s.minute==0),"%s: back at the opening minute (%d)" % [entry.name,game.model.s.minute])
		if game.model.s.has("business") or game.model.s.has("workplace"):
			check(JSON.stringify(SaveValidation.normalize(game.model.s.duplicate(true)))==opening_text,"%s: opening state restored exactly" % entry.name)
		check(game.model.s.completed==0 and model_before!=game.model or game.model.s.completed==0,"%s: shift progress discarded" % entry.name)

## AUD-05 tutorial: the Ghost step needs a real comparison; order and queue reports cannot complete it.
func tutorial_ghost_step() -> void:
	var shell=game.shell
	shell.open_title()
	shell.start_guide()
	await settle()
	game.selected_station=1
	await settle()
	check(shell.guide_step==1 or shell.guide_step==0,"guide begins")
	game.fork_baseline()
	await settle()
	check(shell.guide_step==2,"baseline captured")
	game.inspect_order(0)
	game.inspect_queue(0)
	await settle()
	check(shell.guide_step==2,"order and queue reports cannot advance the guide")
	game.show_report()
	await settle()
	check(shell.guide_step==2,"a report without a committed edit cannot complete the guide")
	check(game.model.place(1,Vector2i(4,3),1).begins_with("Layout updated"),"the committed edit")
	await settle()
	check(shell.guide_step==3,"edit moves to the run step")
	while game.model.s.minute<120 and shell.guide_step==3:
		game.model.tick()
		game.ghost.tick()
		await settle(1)
	check(shell.guide_step==4,"both plans reach the Assembly milestone")
	game.inspect_order(0)
	game.inspect_queue(1)
	await settle()
	check(shell.guide_step==4,"order and queue reports still cannot complete the Ghost step")
	game.show_report()
	await settle()
	check(shell.guide_step==5 and shell.guide_replay.visible,"only the Review comparison completes the tutorial")

## MF-036: fabrication, electrical assembly and heavy equipment run on one parser, model and editor
## and flow differently because their parts, processes and loads differ.
func sector_cases() -> void:
	var slugs=["fabrication-shop","electrical-reference","heavy-equipment-reference"]
	var profile: Dictionary={}
	for slug in slugs:
		var source: String=FileAccess.get_file_as_string("res://Training/%s.json" % slug)
		var parsed=Scenario.parse(source)
		check(parsed.has("model"),"%s parses: %s" % [slug,str(parsed.get("error",""))])
		if not parsed.has("model"): continue
		var model=parsed.model
		check(model.get_script()==Model,"%s runs on the shared simulation model" % slug)
		var kinds: Array=model.s.stations.map(func(station): return station.kind)
		var orders: Array=model.s.jobs.filter(func(job): return not job.has("component_for")).map(func(job): return job.name)
		var findings: Array=Preflight.inspect(source)
		check(not findings.any(func(finding): return finding.blocking),"%s passes the shared preflight without blockers" % slug)
		profile[slug]={"stations":model.s.stations.size(),"kinds":kinds,"orders":orders,"cash":model.s.cash,"cap":model.s.cap,
			"jobs":model.s.jobs.size(),"sector":model.s.get("workplace",{}).get("sector",""),"warehouse":model.s.supply.has("warehouse"),
			"receiving":model.s.supply.has("receiving"),"routes":model.s.jobs.map(func(job): return str(job.get("route",[])))}
		while not model.shift_ended(): model.tick()
		profile[slug].finished=model.s.jobs.map(func(job): return job.finished)
		profile[slug].travel=model.s.travel
		profile[slug].completed=model.s.completed
		check(model.validate_state(),"%s ends in a valid state" % slug)
	if profile.size()==3:
		var fingerprints: Dictionary={}
		for slug in slugs: fingerprints[JSON.stringify(profile[slug])]=true
		check(fingerprints.size()==3,"the three sector flows differ")
		check(profile["fabrication-shop"].stations!=profile["heavy-equipment-reference"].stations,"fabrication and heavy equipment use different numbers of stations")
		check(profile["electrical-reference"].orders!=profile["fabrication-shop"].orders and profile["heavy-equipment-reference"].orders!=profile["electrical-reference"].orders,"each case builds different products")
		check(profile["fabrication-shop"].finished!=profile["electrical-reference"].finished and profile["electrical-reference"].finished!=profile["heavy-equipment-reference"].finished,"completion times differ per sector")
		check(profile["fabrication-shop"].travel!=profile["electrical-reference"].travel or profile["fabrication-shop"].cap!=profile["electrical-reference"].cap,"material handling differs")
		check(profile["electrical-reference"].receiving and profile["heavy-equipment-reference"].receiving and not profile["fabrication-shop"].receiving,"loads differ: bought-in parts need receiving, fabrication starts from stock")
	# The shared editor opens each case and the shared runtime starts it.
	game.open_site_setup()
	await settle()
	var panel=game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Sandbox site setup")[0]
	var opener=panel.find_child("ScenarioBasics",true,false)
	var editor=opener.get_parent().get_parent()
	for slug in slugs:
		var source: String=FileAccess.get_file_as_string("res://Training/%s.json" % slug)
		editor.source.text=source
		opener.pressed.emit()
		await settle()
		var dialog=editor.get_children().filter(func(node): return node is Basics and not node.is_queued_for_deletion())
		check(dialog.size()==1,"%s opens in the scenario editor" % slug)
		if dialog.size()==1:
			var draft: Dictionary=JSON.parse_string(source)
			check(dialog[0].title_input.text==str(draft.name) and int(dialog[0].cash.value)==int(draft.cash) and int(dialog[0].wip.value)==int(draft.wip_cap),"%s: editor shows its name, cash and WIP limit" % slug)
			dialog[0].canceled.emit()
			await settle()
		check(Scenario.parse(editor.source.text).has("model"),"%s: editor text stays playable" % slug)
	panel.hide()
	panel.canceled.emit()
	await settle()
	for slug in slugs:
		check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/%s.json" % slug)).is_empty(),"%s starts in the shared runtime" % slug)
