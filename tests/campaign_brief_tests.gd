extends "res://tests/test_case.gd"
## The campaign says what it is about: a brief at the start and at each chapter, customer trust on the top bar, the promise on
## an open ticket, and a report that says why trust moved (playtest findings G-030, G-051, G-060, G-062, G-063).

const Model=preload("res://game/sim/simulation.gd")
const Progress=preload("res://game/ui/campaign_progress_ui.gd")
const L=preload("res://game/ui/localization.gd")
var game: Node

func run() -> void:
	outlook_matches_the_rule()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	root.size=Vector2i(1440,900)
	await process_frame
	await the_brief()
	await the_ticket()
	await the_report()
	await the_board()
	await the_new_order()
	await the_ambitions()
	await the_checks()
	early_materials()
	await the_turnaround()
	await the_morning()
	await the_dilemma()
	await spanish()
	if failures.is_empty(): print("PASS: campaign brief %d checks: the goal, the next step and customer trust stay in view, and the report says why trust moved." % checks)
	game.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)

## A closed first shift of the working shop: `kept` orders on time, the chapter's own order among them or not.
func closed(kept: int, contract_kept: bool, trust: int=2) -> Model:
	var model=Model.new()
	model.start_business(1,1,true)
	model.s.business.trust=trust
	model.s.minute=model.shift_start()+Model.SHIFT_LENGTH
	var first: int=model.s.business.chapters.current.first_order
	var order: Array=range(model.s.jobs.size()).filter(func(id): return id!=first)
	if contract_kept: order.push_front(first)
	for id in order.slice(0,kept):
		model.s.jobs[id].status="Delivered"
		model.s.jobs[id].finished=mini(model.s.jobs[id].due,model.s.minute)
		model.s.completed+=1
	return model

## What the screens say must be what "Continue to next shift" then does.
func outlook_matches_the_rule() -> void:
	for case in [
		{"why":"target and contract kept","model":closed(5,true),"to":3,"reasons":0},
		{"why":"target met, contract missed","model":closed(6,false),"to":1,"reasons":1},
		{"why":"contract kept, target missed","model":closed(1,true),"to":1,"reasons":1},
		{"why":"both missed","model":closed(0,false),"to":1,"reasons":2},
		{"why":"nothing left to lose","model":closed(0,false,0),"to":0,"reasons":2},
		{"why":"already at the top","model":closed(5,true,6),"to":6,"reasons":0}]:
		var model: Model=case.model
		var outlook: Dictionary=Model.Chapters.trust_outlook(model)
		check(outlook.to==case.to and outlook.reasons.size()==case.reasons,"%s: %s" % [case.why,outlook])
		model.next_business_shift()
		check(int(model.s.business.trust)==outlook.to,"%s: the next shift opens with the trust the report promised" % case.why)
	var owing: Model=closed(5,true)
	owing.s.business.bridge_due=int(owing.s.cash)+1
	check(Model.Chapters.trust_outlook(owing).state=="missed","a bridge loan the cash cannot cover costs the trust")
	var running=Model.new()
	running.start_business(1,1,true)
	check(Model.Chapters.trust_outlook(running).state=="open","a fresh shift can still go either way")
	running.s.minute=int(running.s.jobs[running.s.business.chapters.current.first_order].due)+1
	check(Model.Chapters.trust_outlook(running).state=="missed","once the contract order is late the trust is lost, and the shift says so")

func the_brief() -> void:
	game.shell.launch(1,false)
	await process_frame
	check(game.report_panel.visible,"the campaign opens with its brief")
	var text: String=game.report_text.text
	for part in ["YOUR GOAL","NEXT STEP","THIS SHIFT","Regular enclosure contract","10:30","earn 2 more customer trust"]: check(text.contains(part),"the brief says: "+part)
	game.report_back.pressed.emit()
	await process_frame
	check(not game.report_panel.visible,"one button leaves the brief")
	var button: Button=game.hud.campaign_button
	check(button.is_visible_in_tree() and button.text.contains("0/6"),"customer trust stands on the top bar: "+button.text)
	button.pressed.emit()
	await process_frame
	check(game.report_panel.visible and game.report_text.text==text,"the button opens the brief again")
	game.report_back.pressed.emit()
	game.shell.launch(1,true)
	await process_frame
	check(not button.visible and not game.report_panel.visible,"Sandbox has no campaign, so neither shows there")
	check(not game.hud.ticket_open and game.hud.goals_box.size.y<130.0,"and with no goal of its own its ticket stays folded: %s" % game.hud.goals_box.size)

func the_ticket() -> void:
	game.shell.launch(1,false)
	game.report_back.pressed.emit()
	await process_frame
	check(game.hud.ticket_open and game.hud.goals_label.text.contains("Regular enclosure contract") and game.hud.goals_label.text.contains("customer trust"),"the ticket opens with the promise and what it does to trust")
	game.hud.ticket_toggle.pressed.emit()
	await process_frame
	check(not game.hud.ticket_open,"the player can fold it")
	game.hud.ticket_chosen=false
	root.size=Vector2i(960,600)
	await process_frame
	await process_frame
	game.refresh()
	check(not game.hud.ticket_open and game.hud.next_goal.text.contains("Regular enclosure contract"),"a small window keeps it folded, with the promise on the line: "+game.hud.next_goal.text)
	for locale in ["en","es"]:
		TranslationServer.set_locale(locale)
		game.refresh()
		game.layout_floor_toolbar()
		var trust: Button=game.hud.campaign_button
		check(trust.visible and is_equal_approx(game.play_button.position.y,trust.position.y) and trust.get_rect().end.x<=game.play_button.position.x,"%s: trust and Run share the top row of a small window: %s %s" % [locale,trust.get_rect(),game.play_button.get_rect()])
	TranslationServer.set_locale("en")
	root.size=Vector2i(1440,900)
	await process_frame
	await process_frame
	game.start_workplace_case(FileAccess.get_file_as_string("res://Training/rush-order.json"))
	game.shell.enter_session()
	game.refresh()
	await process_frame
	check(game.hud.ticket_open,"a case opens the ticket with its objective")

func the_report() -> void:
	game.shell.launch(1,false)
	game.model=closed(6,false)
	game.model.s.business.project=2
	game.ghost=game.model.copy_model()
	game.show_report()
	await process_frame
	check(game.report_text.text.contains("Customer trust falls from 2 to 1 of 6: Regular enclosure contract was not delivered on time."),"the report names the order that cost the trust")
	check(game.report_text.text.contains("this shift does not count toward the Electrical assembly expansion. Shifts still needed: 2."),"and says the shift does not count")
	game.model=closed(5,true)
	game.model.s.business.project=2
	game.ghost=game.model.copy_model()
	game.show_report()
	await process_frame
	check(game.report_text.text.contains("Customer trust rises from 2 to 3 of 6") and game.report_text.text.contains("Shifts still needed: 1."),"a kept shift says what it earned")

## G-061: the next step, three chapter cards and the open checks; the rest one press away.
func the_board() -> void:
	game.shell.launch(1,false)
	Progress.show_board(game)
	await process_frame
	var text: String=game.report_text.text
	check(text.contains("NEXT STEP\n"+Progress.next_step(game.model)),"the board gives the next step: "+text.left(200))
	for part in ["FINALE CONDITIONS","AVAILABLE CAPABILITIES","CHAPTER RESPONSIBILITY"]: check(not text.contains(part),"the first page leaves out: "+part)
	var cards: Array=game.session_panels.briefing.find_children("*","Label",true,false).map(func(label): return label.text)
	for part in ["You are here","Opens with customer trust 2","After Electrical assembly"]: check(cards.any(func(card): return card.contains(part)),"a chapter card says: %s in %s" % [part,cards])
	Progress.show_board(game,true)
	await process_frame
	check(game.report_text.text.length()>text.length() and game.report_text.text.contains("FINALE CONDITIONS") and game.report_text.text.contains("AVAILABLE CAPABILITIES"),"the rest opens in full")

## G-067: the notice of a new order goes once that order is read, and stays gone after a load.
func the_new_order() -> void:
	game.shell.launch(1,false)
	var business: Dictionary=game.model.s.business
	business.shift=2
	business.chapters.current.shift=2 # the chapter belongs to the shift, or no save accepts the state
	business.expansion_record={"cost":1,"funded_shift":1,"target_sector":1,"baseline_on_time":0,"baseline_cash":0,"accepted_shift":1}
	var order: int=Model.Chapters.brief(game.model).primary_id
	check(Progress.milestone(game.model).contains("Read the new order"),"a new sector asks to read its order")
	game.inspect_order((order+1)%game.model.s.jobs.size())
	check(Progress.milestone(game.model).contains("Read the new order"),"another order does not count")
	game.inspect_order(order)
	await process_frame
	check(not Progress.milestone(game.model).contains("Read the new order"),"reading it clears the notice")
	var Save=load("res://game/sim/save_validation.gd")
	var saved: Dictionary=JSON.parse_string(JSON.stringify(game.model.s))
	check(Save.check_state(saved) and saved.business.expansion_record.read,"the mark is kept in a save: "+Save.problem(saved))
	saved.business.expansion_record.read="yes"
	check(not Save.check_state(saved),"a damaged mark is refused")

## G-066: what an ambition brings and costs stands beside its name before it is chosen.
func the_ambitions() -> void:
	game.shell.launch(1,false)
	Progress.show_ambitions(game)
	await process_frame
	var cells: Array=game.session_panels.briefing.get_node("Ambitions").get_children().map(func(cell): return cell.text)
	for id in Model.Hoshin.AMBITIONS:
		check(Model.Hoshin.AMBITIONS[id].drawback in cells and Progress.AMBITION_REWARDS[id] in cells,"%s shows both sides: %s" % [id,cells])
	for title in Progress.MEASURE_NAMES.values(): check(not preload("res://game/ui/localization.gd").spanish_entry(title).is_empty(),"the measure has a Spanish name: "+title)
	# The reward must be what the offers then do: the first one listed fits the ambition.
	for id in Model.Hoshin.AMBITIONS:
		Model.Hoshin.choose_ambition(game.model,id)
		check(Model.Hoshin.offer_fits(id,Model.BID_CUSTOMERS[Model.Hoshin.offer_order(game.model)[0]]),"the first offer fits "+id)

## G-064: the funding question and the evening report name what the next sector still needs.
func the_checks() -> void:
	game.shell.launch(1,false)
	game.model=closed(5,true)
	game.ghost=game.model.copy_model()
	var needs: Array=game.model.commissioning_readiness()
	check(needs.size()>1 and needs.any(func(need): return not need.ready),"the case has an open check: %s" % [needs])
	Progress.confirm_funding(game,"Electrical assembly")
	await process_frame
	var asked: String="\n".join(root.find_children("*","ConfirmationDialog",true,false).filter(func(dialog): return dialog.title.begins_with("Fund ")).map(func(dialog): return "\n".join(dialog.find_children("*","Label",true,false).map(func(label): return label.text))))
	for need in needs: check(asked.contains(need.evidence),"the question names: "+need.evidence)
	for dialog in root.find_children("*","ConfirmationDialog",true,false): if dialog.title.begins_with("Fund "): dialog.canceled.emit()
	L.select_locale("es")
	Progress.confirm_funding(game,"Electrical assembly")
	await process_frame
	var spanish: Array=root.find_children("*","ConfirmationDialog",true,false).filter(func(dialog): return dialog.title=="Financiar Montaje eléctrico")
	check(spanish.size()==1 and spanish[0].ok_button_text=="Financiar la ampliación","the question is asked in Spanish")
	for dialog in spanish:
		var body: String="\n".join(dialog.find_children("*","Label",true,false).map(func(label): return label.text))
		for word in ["Commit","available","ready","qualified","Ready","Open"]: check(not body.contains(word),"no English in the question: "+body)
		dialog.canceled.emit()
	var fresh=Model.new()
	fresh.start_business(1,1,true)
	var evening=game.model
	game.model=fresh
	Progress.upgrade_equipment(game,0)
	var upgrade: Array=root.find_children("*","ConfirmationDialog",true,false).filter(func(dialog): return dialog.ok_button_text=="Empezar la mejora")
	check(upgrade.size()==1 and upgrade[0].title.begins_with("Mejorar a Mk 2"),"the upgrade question is asked in Spanish: %s" % [upgrade.map(func(dialog): return dialog.title)])
	for dialog in upgrade: dialog.canceled.emit()
	game.model=evening
	L.select_locale("en")
	game.model.s.business.project=2
	game.show_report()
	await process_frame
	var text: String=game.report_text.text
	check(text.contains("BEFORE ELECTRICAL ASSEMBLY CAN OPEN"),"the report heads the open checks")
	for need in needs: check(text.contains(need.evidence)!=need.ready,"the report names only what is open: "+need.evidence)
	check(game.report_links.get_children().any(func(link): return link is Button and link.text==Progress.readiness_page(game)[0]),"with a link to the page that settles it")

## G-067: a material needed for the first time says why.
func early_materials() -> void:
	var model: Model=closed(5,true)
	model.s.business.project=1
	model.s.business.check_commissioning=false
	model.s.supply.stock=[0,0,0]
	model.s.supply.incoming=[]
	var warning: String=load("res://game/ui/report_insights.gd").before_next_shift(model)
	check(warning.contains("Electrical assembly opens next shift, and its orders use them."),"the new material is explained: "+warning)
	model.s.business.project=0
	check(not load("res://game/ui/report_insights.gd").before_next_shift(model).contains("opens next shift"),"and only when the sector opens")

## G-073: the Turnaround opens with trouble that is really there, and the player can put it right at once.
func the_turnaround() -> void:
	game.shell.launch(2,false)
	await process_frame
	var model=game.model
	var down: Array=range(model.s.stations.size()).filter(func(at): return model.s.stations[at].get("broken",false))
	check(down.size()==1 and int(model.s.supply.get("spares",0))==1 and model.state_problem().is_empty(),"one machine is down and its part is on the shelf")
	var text: String=game.report_text.text
	for part in ["WHAT YOU TOOK OVER",L.money(int(model.s.cash)),"%d orders" % model.open_orders(),"YOUR GOAL"]: check(text.contains(part),"the brief says: "+part)
	game.report_back.pressed.emit()
	model.service_station(down[0])
	for minute in Model.REPAIR_TIME+30: model.tick()
	check(not model.s.stations[down[0]].get("broken",false),"the machine runs again after the repair")
	check(Progress.taken_over(model)=="","and the brief no longer calls it broken")
	game.shell.launch(1,false)
	await process_frame
	check(not game.report_text.text.contains("WHAT YOU TOOK OVER") and not game.model.s.stations.any(func(station): return station.get("broken",false)),"the working shop opens without it")

## G-074: an ordinary shift opens with its date, what is announced, one person and the promise.
func the_morning() -> void:
	game.shell.launch(1,false)
	game.report_back.pressed.emit()
	game.model=closed(5,true)
	game.business_action("next_business_shift")
	await process_frame
	var model=game.model
	check(int(model.s.business.shift)==2 and game.report_panel.visible,"the second shift opens with a page")
	var head: Label=game.session_panels.briefing.get_node("Morning")
	check(head.text.contains("Shift 2") and head.text.contains(model.clock_at(int(model.s.minute))) and head.text.contains(model.calendar_snapshot().weekday),"it gives the day and the time: "+head.text)
	var text: String=game.report_text.text
	for part in ["TODAY","ON THE FLOOR","THIS SHIFT","Regular enclosure contract"]: check(text.contains(part),"the page says: "+part)
	var first: int=Progress.somebody(model)
	check(text.contains(str(model.s.workers[first].name)),"somebody is named")
	model.s.business.shift=3
	check(Progress.somebody(model)!=first,"another person on another day")
	model.s.workers[0].wellbeing.notice={"minute":0,"shift":2,"leave_shift":4,"cause":"long shift"}
	check(Progress.somebody(model)==0,"whoever is leaving comes first")
	game.report_back.pressed.emit()
	await process_frame
	check(not game.report_panel.visible,"one button leads to the floor")

## G-085: once a chapter the evening offers a dilemma, on a floor of its own.
func the_dilemma() -> void:
	game.shell.launch(1,false)
	game.model=closed(5,true)
	game.ghost=game.model.copy_model()
	game.show_report()
	await process_frame
	var offered: Callable=func() -> Array: return game.report_links.get_children().filter(func(link): return link is Button and not link.is_queued_for_deletion() and link.text.begins_with("Listen: "))
	check(game.report_text.text.contains("SOMEBODY WANTS A WORD") and offered.call().size()==1,"the evening offers it")
	var floor_before: String=JSON.stringify(game.model.s.jobs)+str(game.model.s.cash)
	offered.call()[0].pressed.emit()
	await process_frame
	check(game.report_text.text.contains("This dilemma is a draft"),"it opens, marked as a draft")
	check(JSON.stringify(game.model.s.jobs)+str(game.model.s.cash)==floor_before,"the shop is left alone")
	game.report_back.pressed.emit()
	await process_frame
	check(game.session_panels.report_header.text=="SHIFT REPORT" and offered.call().is_empty(),"it leads back to the report, which does not offer it twice: "+game.session_panels.report_header.text)
	var Save=load("res://game/sim/save_validation.gd")
	var saved: Dictionary=JSON.parse_string(JSON.stringify(game.model.s))
	check(Save.check_state(saved) and saved.business.chapters.heard==["fabrication"],"the save remembers it")
	saved.business.chapters.heard=["nonsense"]
	check(not Save.check_state(saved),"a damaged list is refused")
	for kind in Model.Chapters.DILEMMAS: check(load("res://game/sim/role_day.gd").dilemmas().has(Model.Chapters.DILEMMAS[kind]),"the dilemma exists: "+kind)

func spanish() -> void:
	TranslationServer.set_locale("es")
	game.shell.launch(1,false)
	await process_frame
	check(game.report_text.text.contains("TU OBJETIVO") and not game.report_text.text.contains("customer trust"),"the brief reads in Spanish: "+game.report_text.text.left(80))
	check(not Progress.trust_line(game.model).contains("trust"),"the ticket line reads in Spanish")
	TranslationServer.set_locale("en")
