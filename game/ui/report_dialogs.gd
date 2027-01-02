extends RefCounted

## Reports and dialogs: the report panel and its links, alert board and investigations, order,
## lot, warehouse, receiving, shipping and safety dialogs, shift and campaign result reports.
## Split out of main.gd as a pure refactor: `main` is the floor scene (main.gd); every
## main.gd member is reached through it. Callers outside keep using main.gd, which forwards.

const OrderPath=preload("res://game/ui/order_path.gd")
const SessionDebrief=preload("res://game/ui/session_debrief.gd")
const DecisionFilmUi=preload("res://game/ui/decision_film_ui.gd")
const LiveExercise=preload("res://game/sim/live_exercise.gd")
const Model = preload("res://game/sim/simulation.gd")
const Explain=preload("res://game/ui/explain.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const FirstHourWords=preload("res://game/ui/first_hour_words.gd")
const ShiftSummary=preload("res://game/ui/shift_summary.gd")
const ReplayQuestion=preload("res://game/ui/replay_question.gd")
const ShiftProblemCard=preload("res://game/ui/shift_problem_card.gd")
const ConceptIndex=preload("res://game/ui/concept_index.gd")
const L = preload("res://game/ui/localization.gd")
const FileVersion=preload("res://game/sim/file_version.gd")
const Farewell=preload("res://game/ui/farewell.gd")
const EveningUi=preload("res://game/ui/evening_ui.gd")
const HarmLines=preload("res://game/ui/harm_lines.gd")
const NaturalStop=preload("res://game/ui/natural_stop.gd")
const ScenarioStarsUi=preload("res://game/ui/scenario_stars_ui.gd")
const CampaignProgressUI = preload("res://game/ui/campaign_progress_ui.gd")
const GhostPromiseReview = preload("res://game/ui/ghost_promise_review.gd")
const RcaEvidence = preload("res://game/sim/rca_evidence.gd")
const ProjectRecord = preload("res://game/sim/project_record.gd")
const Investigation = preload("res://game/ui/investigation.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const DocumentExchange=preload("res://game/ui/document_exchange.gd")
const Leadership=preload("res://game/sim/leadership_cases.gd")
const Guide=preload("res://game/ui/workshop_guide.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")
const SafetyBasis=preload("res://game/sim/safety_incidents.gd")
const LEADERSHIP_CASE="rush-order.json"
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const GuidanceLadder=preload("res://game/sim/guidance_ladder.gd")
const RunRubric=preload("res://game/sim/run_rubric.gd")
const Scorm=preload("res://game/ui/scorm.gd")
const HazardReportUi=preload("res://game/ui/hazard_report_ui.gd")
const HazardResults=preload("res://game/sim/hazard_results.gd")
const Curriculum=preload("res://game/sim/curriculum_catalogue.gd")
const CohortView=preload("res://game/sim/cohort_view.gd")
const TrialUi=preload("res://game/ui/trial_ui.gd")
const ClassFolderUi=preload("res://game/ui/class_folder_ui.gd")
const TrainerTools=preload("res://game/ui/trainer_tools.gd")
const OralExamUi=preload("res://game/ui/oral_exam_ui.gd")
const CalibrationFit=preload("res://game/sim/calibration_fit.gd")
const TeachingNotes=preload("res://game/sim/teaching_notes.gd")
const SandboxReplay=preload("res://game/sim/sandbox_replay.gd")
const Nodes=preload("res://game/ui/nodes.gd")
const Reflection=preload("res://game/sim/reflection.gd")
const ReflectionPrompt=preload("res://game/ui/reflection_prompt.gd")
const ItemInventory=preload("res://game/sim/item_inventory.gd")
const RegionalNetwork=preload("res://game/sim/regional_network.gd")
const SeededChallenge=preload("res://game/sim/seeded_challenge.gd")
const CrewRaceUi=preload("res://game/ui/crew_race_ui.gd")
const WeeklyUi=preload("res://game/ui/weekly_challenge_ui.gd")
const IndustryCampaign=preload("res://game/sim/industry_campaign.gd")
const PlayerCampaignUi=preload("res://game/ui/player_campaign_ui.gd")
const ChangeRuleUi=preload("res://game/ui/change_rule_ui.gd")
const ItemInventoryUI=preload("res://game/ui/item_inventory_ui.gd")
const RegionalNetworkUI=preload("res://game/ui/regional_network_ui.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")

var main
var recorded_attempt: String="" # learner record attempt of the finished run on screen (#141)
var rubric_levels: Dictionary={} # criterion -> 0..2; absent = not assessed (#142)


func _init(host) -> void:
	main=host


func clear_report_links() -> void:
	if main.session_panels!=null: main.session_panels.set_report_style("WORK CLIPBOARD")
	main.report_back.text=back_caption()
	main.warehouse_report_open=false
	main.report_replay.hide()
	Nodes.clear_children(main.report_links)


func report_link(label: String, action: Callable) -> Button:
	var link=Button.new()
	link.text=L.show(label)
	link.pressed.connect(func(): main.session_panels.show_result("")) # the last answer belongs to the last action
	link.pressed.connect(action)
	if action.is_standard(): link.set_meta("navigates",true) # a named page opener; what changes the floor is a lambda
	main.report_links.add_child(link)
	return link


## What a page needs besides the model, so it can be shown without the main scene (#80).
func links() -> Node: return main.report_links
func say_report(text: String) -> void: main.report_text.text=text


func report_navigation_link(label: String, reopen: Callable, action: Callable) -> void:
	var link=Button.new()
	link.text=L.show(label)
	link.pressed.connect(func():
		main.inspector_history.push(main,reopen,link)
		action.call()
	)
	link.set_meta("navigates",true)
	main.report_links.add_child(link)


## Investigation path (ACC-120 to ACC-124). The alert board lists every stoppage and risk; each row
## opens the shared inspector card, so a warning reaches its cause, affected work and a response in
## two selections. Cards render into the report panel, so Back restores context through inspector_history.
func open_alert_board() -> void:
	if not main.report_panel.visible: main.inspector_history.clear()
	if not main.inspector_history.has_entries(main): main.inspector_history.push(main,Callable(),main.alerts_button)
	show_alert_board()


func show_alert_board() -> void:
	clear_report_links()
	main.session_panels.set_report_style("ALERT BOARD")
	var found: Array[Dictionary]=Investigation.alerts(main)
	main.report_text.text=L.t("Select an alert to see its cause, affected work and response.") if not found.is_empty() else L.t(Investigation.no_alerts(main.model))
	report_link(L.f("Alert inbox · %d kept",main.alert_inbox.kept()),main.alert_inbox.show_inbox).name="AlertInboxLink"
	if not main.hud.claims.walking() and not main.model.ClaimWalk.waiting(main.model).is_empty(): # T-017: beside the late orders it is about
		report_link(L.t("Check a claim: somebody says why an order waits"),func(): main.operations_desk.check_claim()).name="ClaimLink"
	for alert in found:
		var entity: String=alert.entity
		var index: int=alert.index
		report_navigation_link(Investigation.alert_label(alert),show_alert_board,func(): investigate(entity,index))
	open_detail_report()


func investigate_selected_station() -> void:
	if main.selected_station<0 or main.selected_station>=main.model.s.stations.size(): return
	main.inspector_history.push(main,Callable(),main.station_investigate_button)
	investigate("machine",main.selected_station)


func open_pinned_promise() -> void:
	var promise: int=Investigation.pinned_promise(main)
	if promise<0: return
	if is_rush_workshop():
		inspect_order(promise)
		return
	main.inspector_history.clear()
	main.inspector_history.push(main,Callable(),main.rush_promise_button)
	investigate(Investigation.entity_for_job(main.model.s.jobs[promise]),promise)


func investigate(entity: String, index: int) -> void:
	if entity=="queue":
		main.hud_panels.inspect_queue(index)
		return
	if entity=="crisis":
		main.operations_desk.crisis.open_alert(index)
		return
	if entity=="traveler":
		inspect_order(index)
		return
	if entity=="request": # #1589: the page of intent says "Ask me first"
		main.open_inventory()
		return
	if entity=="standard": # #1636
		preload("res://game/ui/standards_ui.gd").open(main)
		return
	if entity=="project":
		main.finance_surface.show_capital()
		return
	var limit: int=main.model.s.stations.size() if entity=="machine" else (main.model.s.workers.size() if entity=="person" else main.model.s.jobs.size())
	if index<0 or index>=limit: return
	var card: Dictionary=Investigation.card(main,entity,index)
	clear_report_links()
	main.session_panels.set_report_style("INVESTIGATION")
	if entity=="machine": main.selected_station=index
	main.report_text.text=Investigation.card_text(card)
	var reopen=func(): investigate(entity,index)
	for response in card.responses:
		if response.navigate: report_navigation_link(response.label,reopen,response.action)
		else: report_link(response.label,response.action)
	for item in card.related:
		var target_entity: String=item.entity
		var target: int=item.index
		report_navigation_link(item.label,reopen,func(): investigate(target_entity,target))
	question_links(entity,index,reopen)
	var centre: Vector2i=card.centre
	report_navigation_link(L.t("Centre camera"),reopen,func():
		main.floor_camera.centre_floor(centre)
		main.report_panel.hide()
		main.set_status(L.t("Escape returns to the investigation."))
		main.queue_redraw()
	)
	open_detail_report()


func back_caption() -> String:
	if not main.inspector_history.has_entries(main): return "Back to floor"
	return main.inspector_history.entries.back().get("caption","Back to previous view")


## #71: a short answer first, the full card one step deeper; Back returns to where the question was asked.
func ask(entity: String, index: int, question: String) -> void:
	clear_report_links()
	main.session_panels.set_report_style(Explain.QUESTIONS[question].to_upper())
	main.report_text.text=Explain.answer(main,entity,index,question)
	var reopen=func(): ask(entity,index,question)
	question_links(entity,index,reopen,question)
	if question=="do":
		for response in Investigation.card(main,entity,index).responses:
			if response.navigate: report_navigation_link(response.label,reopen,response.action)
			else: report_link(response.label,response.action)
	report_navigation_link(L.t("More detail"),reopen,func(): investigate(entity,index))
	open_detail_report()


func question_links(entity: String, index: int, reopen: Callable, asked: String="") -> void:
	for question in Explain.QUESTIONS:
		if question!=asked: report_navigation_link(L.t(Explain.QUESTIONS[question]),reopen,func(): ask(entity,index,question))


func ask_figure(figure: String, question: String) -> void:
	clear_report_links()
	main.session_panels.set_report_style(Explain.QUESTIONS[question].to_upper())
	var reopen=func(): ask_figure(figure,question)
	var orders: Array=Explain.figure_orders(main.model,figure)
	# The first line is the one compact layouts show without opening Details.
	var text: String=Insights.figures(main.model,main.ghost)[figure].replace(L.t(figure)+"\n  ",L.t(figure)+": ")
	if question!="what": text=L.t(figure)+": "+L.t(Explain.FIGURES[figure][0 if question=="why" else 1])
	text+="\n\n"+L.t("Orders and events behind it:")+"\n"
	text+="\n".join(orders.slice(0,8).map(Explain.source_event)) if not orders.is_empty() else L.t("No order is behind it yet.")
	if orders.size()>8: text+="\n"+L.f("%d more orders are not listed.",orders.size()-8)
	main.report_text.text=text
	for other in Explain.QUESTIONS:
		if other!=question: report_navigation_link(L.t(Explain.QUESTIONS[other]),reopen,func(): ask_figure(figure,other))
	for job in orders.slice(0,8):
		var id: int=int(job.id)
		report_navigation_link("#%02d %s" % [id+1,L.job(str(job.name))],reopen,func(): inspect_order(id))
	if figure=="Cash" and main.model.s.has("finance"): report_navigation_link(L.t("Trace money on the finance desk"),reopen,main.finance_surface.open_desk)
	open_detail_report()


func open_detail_report() -> void:
	if main.keyboard_floor: main.floor_camera.set_keyboard_floor(false,false)
	main.running=false
	for panel in [main.help_panel,main.business_panel,main.inventory_panel,main.experiment_panel,main.people_panel,main.product_panel]: panel.hide()
	main.session_panels.open_report()
	main.refresh()


## Per-order receipts. A dispatched job and a paid invoice are separate milestones.
static func order_settlement(job: Dictionary) -> String:
	if job.has("component_for"): return ""
	if job.has("returned_at"):
		return L.t("Payment refunded") if job.has("paid_at") else L.t("Invoice cancelled")
	var shipments: Array=job.get("shipments",[])
	if not shipments.is_empty():
		var collected:=0
		var due:=0
		for bill in shipments:
			if bill.has("paid_at"): collected+=int(bill.amount)
			else: due+=int(bill.amount)
		return L.f("Shipment payments %s · outstanding %s",[Model.dollars(collected),Model.dollars(due)])
	if job.has("paid_at"): return L.f("Customer paid %s",Model.dollars(int(job.price)))
	if job.has("payment_due"): return L.f("Invoice outstanding %s",Model.dollars(int(job.price)))
	return ""


func inspect_order(id: int, queue_kind: int=-1):
	if id<0 or id>=main.model.s.jobs.size(): return
	CampaignProgressUI.mark_order_read(main.model,id)
	clear_report_links()
	main.inspected_order=id
	var job: Dictionary=main.model.s.jobs[id]
	main.session_panels.set_report_style("COMPONENT TRAVELER" if job.has("component_for") else "ORDER TRAVELER")
	main.running=false
	main.business_panel.hide()
	main.help_panel.hide()
	var history: Array=job.get("trace",[])
	var heading: String="COMPONENT" if job.has("component_for") else "ORDER"
	main.report_text.text=L.f("%s %02d  /  %s\n\n%s\n%s waiting before assignment\n\n%s",[heading,id+1,L.job(job.name),L.dynamic(main.model.reason(job)),L.duration(int(job.wait)),L.dynamic("\n".join(history.slice(-9))) if not history.is_empty() else L.t("No production events recorded yet.")])
	var path: String=OrderPath.text(main.model,job)
	if not path.is_empty(): main.report_text.text=path+"\n\n"+main.report_text.text
	if job.has("workpiece"): main.report_text.text+=L.f("\nWorkpiece · %d kg · %d cm",[job.workpiece.kg,job.workpiece.cm])
	var trace: String=main.model.material_trace_summary(job)
	if job.has("recipe_snapshot"):
		var recipe: Dictionary=job.recipe_snapshot
		main.report_text.text+=L.f("\nRecipe %s · Revision %d\nReference components: %s",[recipe.id,recipe.revision,", ".join(recipe.items)])
	if not trace.is_empty(): main.report_text.text+="\n\n"+trace
	var from_order=func(): inspect_order(id,queue_kind)
	if queue_kind>=0:
		report_link(L.f("Back to %s queue",[L.t(Model.TYPES[queue_kind])]),func():
			if not main.inspector_history.back(main): main.hud_panels.inspect_queue(queue_kind)
		)
	if job.status=="Backlog" and main.model.s.has("supply") and not main.model.ClaimWalk.hides(main.model,job) and not main.model.material_ready(job):
		if main.model.s.supply.has("receiving"): report_navigation_link("Check receiving dock",from_order,show_receiving)
		if main.model.s.supply.has("warehouse"):
			report_navigation_link("Check warehouse and putaway",from_order,show_warehouse)
		report_navigation_link("Open materials and purchasing",from_order,main.hud_panels.open_inventory)
	# #669: where a player asks why an order is late. The walk itself is on the floor (claim_hunt.gd).
	if not main.hud.claims.walking() and main.model.ClaimWalk.waiting(main.model).any(func(row): return int(row.id)==id):
		report_link(L.t("Go and check a claim about this order"),func(): main.operations_desk.check_claim(id))
	if main.model.s.has("shipping") and OrderStatus.is_outbound(job):
		report_navigation_link("Inspect packing and shipping",from_order,func(): show_shipping(id))
	if job.has("component_for"):
		var parent_id: int=job.component_for
		report_navigation_link(L.f("Inspect customer order %02d",[parent_id+1]),from_order,func(): inspect_order(parent_id))
	for child in job.get("components",[]):
		var component_id: int=child
		var component: Dictionary=main.model.s.jobs[component_id]
		report_navigation_link("%s · %s" % [L.job(str(component.name)),L.t(component.status)],from_order,func(): inspect_order(component_id))
	var shown_lots: Array[int]=[]
	for allocation in job.get("material_lots",[]):
		var lot_id: int=allocation.id
		if lot_id in shown_lots: continue
		shown_lots.append(lot_id)
		report_navigation_link(L.f("Review lot %d",[lot_id+1]),from_order,func(): inspect_material_lot(lot_id,id,queue_kind))
	if main.model.s.has("finance") and job.status=="Delivered" and job.has("payment_due") and not job.has("returned_at") and not job.has("replaced_by"):
		report_link("Accept customer return…",func(): confirm_customer_return(id,queue_kind))
	if OrderStatus.is_resting(job) and not main.model.held_material_lots(job).is_empty():
		report_link("Scrap batch and remake…",func(): confirm_batch_remake(id,queue_kind))
	if (is_rush_workshop() and main.session_ended() or main.workshop_guide.has_debrief()) and queue_kind<0: report_link("Back to shift results",show_report)
	if job.status=="Waiting" and main.model.s.get("safety_incidents",[]).any(func(incident):
		return incident.minute<=main.model.s.minute and not incident.has("controlled_at") and main.model.s.stations[incident.station].kind==job.stage
	):
		report_navigation_link("Review safety stops for this process",from_order,show_safety_incidents)
	var later: Dictionary=main.model.later_date(id)
	if not later.has("error"):
		report_link(L.f("Ask %s for %s instead · %s less",[later.customer,main.model.clock_at(int(later.due)),L.money(int(later.discount))]),func():
			main.set_status(main.model.ask_later_date(id))
			main.refresh()
			inspect_order(id,queue_kind))
	main.finance_surface.date_talks().offer_link(id,later,from_order)
	if job.status=="Blocked output":
		for index in main.model.s.stations.size():
			if main.model.s.stations[index].get("blocked_job",-1)==id:
				report_navigation_link("Inspect blocked machine",from_order,func(): main.hud_panels.focus_station(index))
				break
	for index in main.model.s.workers.size():
		var worker: Dictionary=main.model.s.workers[index]
		if worker.job!=id: continue
		if worker.station>=0:
			var station: int=worker.station
			report_navigation_link("Inspect assigned machine",from_order,func(): main.hud_panels.focus_station(station))
			if not main.model.active_safety_hold(main.model.s.stations[station]).is_empty():
				report_navigation_link("Review safety stop at assigned machine",from_order,func(): show_safety_incidents(station))
		report_navigation_link(L.f("Talk to %s",[worker.name]),from_order,func(): main.hud_panels.talk_to_worker(index))
		break
	var hand: int=int(main.model.s.get("hand_send",-1))
	if hand==id and job.status=="Ready to dispatch":
		report_link(L.f("Send Order %02d to the customer",id+1),func():
			main.set_status(main.model.send_order_myself(id))
			main.refresh()
			inspect_order(id,queue_kind)
		)
	elif hand<0 and not main.model.s.has("finance") and not path.is_empty() and job.status in ["Backlog","Waiting","Assigned"]:
		report_link(L.t("Send this order myself when it is finished"),func():
			main.model.choose_hand_send(id)
			main.tracked_order=id
			main.set_status(L.f("The clock will stop when Order %02d is ready to send.",id+1))
			inspect_order(id,queue_kind)
		)
	report_link("Stop following batch" if main.tracked_order==id else "Follow this batch",func():
		main.tracked_order=-1 if main.tracked_order==id else id
		main.report_panel.hide()
		main.set_status("Following order %02d. Open the order again to stop." % (id+1) if main.tracked_order>=0 else "Batch follow cleared.")
		main.queue_redraw()
	)
	report_navigation_link("Centre camera on batch",from_order,func():
		var point: Vector2i=main.model.cell_vec(job.cell)
		for worker in main.model.s.workers:
			if worker.job==id and worker.task=="Carrying":
				point=main.model.cell_vec(worker.cell)
				break
		main.floor_camera.centre_floor(point)
		main.report_panel.hide()
		main.queue_redraw()
	)
	report_navigation_link(L.t("Investigate cause and response"),from_order,func(): investigate(Investigation.entity_for_job(job),id))
	question_links(Investigation.entity_for_job(job),id,from_order)
	open_detail_report()


func confirm_customer_return(id: int, queue_kind: int):
	var job: Dictionary=main.model.s.jobs[id]
	var dialog=ConfirmationDialog.new()
	dialog.title=L.t("Accept customer return")
	dialog.dialog_text=L.f("Refund the customer %s. The batch is written off and its material trace is retained." if job.has("paid_at") else "Cancel the unpaid invoice for %s. The batch is written off and its material trace is retained.",L.money(int(job.price)))
	dialog.ok_button_text=L.t("Accept return")
	dialog.confirmed.connect(func():
		main.set_status(main.model.accept_customer_return(id))
		inspect_order(id,queue_kind)
		dialog.queue_free()
	)
	Dialogs.present(main,dialog,Vector2i(520,145))


func confirm_batch_remake(id: int, queue_kind: int) -> void:
	var dialog=ConfirmationDialog.new()
	dialog.title="Scrap this batch?"
	dialog.dialog_text="The original issue stays in the lot history. The replacement needs a fresh material issue and keeps the same due time."
	dialog.ok_button_text="Scrap and remake"
	dialog.confirmed.connect(func():
		main.set_status(main.model.remake_held_batch(id))
		inspect_order(id,queue_kind)
		dialog.queue_free()
	)
	Dialogs.present(main,dialog,Vector2i(530,150))


func show_material_lots() -> void:
	clear_report_links()
	main.session_panels.set_report_style("STOCK TERMINAL")
	main.inventory_panel.hide()
	main.report_text.text="Material lots\nSelect stock or a lot already issued to orders."
	var lots: Array=main.model.s.get("supply",{}).get("lots",[])
	if lots.is_empty(): main.report_text.text+=L.t("\nNo receipts or material issues have been recorded yet.")
	for lot in lots:
		var id: int=lot.id
		report_link(L.f("Lot %d · %s · %s",[id+1,L.t(Model.MATERIALS[lot.kind]),L.t("On hold" if lot.get("held",false) else "Available")]),func(): inspect_material_lot(id,-1,-1))
	if main.model.s.supply.has("warehouse"): report_link("Warehouse and stock moves",func(): show_warehouse(-1,show_material_lots))
	report_link("Back to inventory",func():
		main.hud_panels.open_inventory()
	)
	open_detail_report()


func refresh_warehouse_button() -> void:
	var supply: Dictionary=main.model.s.get("supply",{})
	var warehouse: Dictionary=supply.get("warehouse",{})
	main.warehouse_button.visible=not warehouse.is_empty() and not main.build_mode
	if warehouse.is_empty(): return
	var intake: int=main.model.warehouse_load(-1)
	var move: Dictionary=warehouse.move
	var waiting: bool=supply.get("lots",[]).any(func(lot):
		return lot.get("location",-1)==-1 and lot.remaining>0 and not lot.get("held",false)
	)
	var blocked: bool=intake>=main.model.warehouse_capacity(-1)
	main.warehouse_button.text=L.t("Warehouse")+("  !" if move.is_empty() and (waiting or blocked) else "")
	if not move.is_empty():
		main.warehouse_button.tooltip_text=L.f("Stock transfer completes at minute %d.",move.ready_at)
	elif waiting:
		main.warehouse_button.tooltip_text=L.t("Cleared stock awaits putaway before it can be issued.")
	elif blocked:
		main.warehouse_button.tooltip_text=L.t("Receiving is full. Free intake space for the next shipment.")
	else:
		main.warehouse_button.tooltip_text=L.t("Stock locations, capacity and lot moves")


func show_warehouse(location: int=-1, back: Callable=Callable()) -> void:
	var supply: Dictionary=main.model.s.get("supply",{})
	var warehouse: Dictionary=supply.get("warehouse",{})
	if warehouse.is_empty(): return
	if location<-1 or location>=warehouse.locations.size(): location=-1
	main.running=false
	for panel in [main.inventory_panel,main.business_panel,main.help_panel,main.people_panel,main.experiment_panel,main.product_panel]: panel.hide()
	clear_report_links()
	main.session_panels.set_report_style("STOCK TERMINAL")
	main.warehouse_report_open=true
	var lines: Array[String]=["WAREHOUSE · "+main.model.warehouse_location_name(location)]
	var move: Dictionary=warehouse.move
	if not move.is_empty():
		lines.append("Moving lot %d · %d units · %s → %s · completes at minute %d. Run the shift to finish the move." % [
			move.lot+1,move.units,main.model.warehouse_location_name(move.from),main.model.warehouse_location_name(move.to),move.ready_at])
	for index in range(-1,warehouse.locations.size()):
		var name: String=main.model.warehouse_location_name(index)
		var stored: int=main.model.warehouse_load(index)
		var capacity: int=main.model.warehouse_capacity(index)
		var reserved: int=capacity-stored-main.model.warehouse_free_space(index)
		lines.append("%s%s · %d/%d units%s" % [name," (viewing)" if location==index else "",stored,capacity,
			" · %d incoming units reserved" % reserved if reserved>0 else ""])
		if location!=index:
			report_link(L.f("View %s",[L.site_name(name)]),func(): show_warehouse(index,back))
	var stock: Array=supply.get("lots",[]).filter(func(lot):
		return lot.get("location",-1)==location and lot.remaining>0
	)
	lines.append("No unissued lots at this location." if stock.is_empty() else "Unissued lots at "+main.model.warehouse_location_name(location))
	for lot in stock:
		var state="Moving" if move.get("lot",-1)==lot.id else (
			"On hold" if main.model.held_lot_ancestor(lot)>=0 else ("Awaiting putaway" if location==-1 else "Available"))
		var caption=L.f("Lot %d · %d %s · %s",[lot.id+1,lot.remaining,L.t(Model.MATERIALS[lot.kind]),L.t(state)])
		lines.append(caption)
		var id: int=lot.id
		report_link(L.f("Review %s",[caption]),func(): inspect_material_lot(id,-1,-1,func(): show_warehouse(location,back)))
		if move.is_empty() and not main.model.shift_ended():
			report_link(L.f("Move lot %d…",[id+1]),func(): open_warehouse_move(id,location,back))
	if back.is_valid(): report_link("Back to previous view",back)
	elif supply.has("receiving"): report_link("Check receiving dock",show_receiving)
	report_link("Materials and purchasing",main.hud_panels.open_inventory)
	if main.inventory_surface.has_ledger(): report_link(L.t("Inventory ledger"),main.inventory_surface.show_ledger)
	main.report_text.text="\n\n".join(lines)
	open_detail_report()
	main.report_scroll.scroll_vertical=0
	main.refresh()


func open_warehouse_move(id: int, location: int, back: Callable) -> void:
	var supply: Dictionary=main.model.s.get("supply",{})
	var warehouse: Dictionary=supply.get("warehouse",{})
	var lots: Array=supply.get("lots",[])
	if warehouse.is_empty() or id<0 or id>=lots.size(): return
	var lot: Dictionary=lots[id]
	var source: int=lot.get("location",-1)
	var current_model=main.model
	var dialog=ConfirmationDialog.new()
	dialog.title=L.f("Move lot %d",[id+1])
	dialog.ok_button_text="Start move"
	dialog.dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var summary=Label.new()
	summary.text=L.f("%d unissued units · %s\n%dm handling plus walking",[
		lot.remaining,L.site_name(main.model.warehouse_location_name(source)),warehouse.transfer_minutes])
	body.add_child(summary)
	var picker=OptionButton.new()
	for destination in range(-1,warehouse.locations.size()):
		if destination==source: continue
		var free: int=main.model.warehouse_free_space(destination)
		picker.add_item(L.f("%s · %d units free",[L.site_name(main.model.warehouse_location_name(destination)),free]))
		picker.set_item_metadata(picker.item_count-1,destination)
	body.add_child(picker)
	var quantity=SpinBox.new()
	quantity.min_value=1
	quantity.max_value=lot.remaining
	quantity.value=lot.remaining
	quantity.editable=main.model.held_lot_ancestor(lot)<0
	add_dialog_quantity(body,"Units to move",quantity)
	var feedback=Label.new()
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	feedback.text="A partial move creates a linked lot at the destination." if quantity.editable else "Held stock must move as one lot."
	body.add_child(feedback)
	main.session_panels.format_work_dialog(dialog,body,feedback)
	dialog.confirmed.connect(func():
		if current_model!=main.model or picker.selected<0: return
		var destination: int=picker.get_selected_metadata()
		var message: String=main.model.move_stock_lot(id,destination,int(quantity.value))
		if not message.begins_with("Moving lot "):
			feedback.text=message
			return
		dialog.hide()
		dialog.queue_free()
		main.set_status(message)
		show_warehouse(location,back)
	)
	var opener=main.get_viewport().gui_get_focus_owner()
	var cancel=func():
		dialog.hide()
		dialog.queue_free()
		if is_instance_valid(opener): opener.grab_focus.call_deferred()
	dialog.canceled.connect(cancel)
	dialog.close_requested.connect(cancel)
	main.add_child(dialog)
	dialog.popup_centered()


func show_receiving() -> void:
	var supply: Dictionary=main.model.s.get("supply",{})
	if not supply.has("receiving"): return
	main.running=false
	main.business_panel.hide()
	main.inventory_panel.hide()
	clear_report_links()
	main.session_panels.set_report_style("DOCK TERMINAL")
	var receiving: Dictionary=supply.receiving
	var delivery: Dictionary=receiving.dock
	var lines: Array[String]=["RECEIVING DOCK · One load · %d units capacity" % receiving.capacity]
	if delivery.is_empty():
		lines.append("Dock available.")
	else:
		lines.append("%s · %d of %d expected %s" % [delivery.supplier,delivery.units,delivery.get("expected_units",delivery.units),delivery.get("sku",Model.MATERIALS[delivery.kind])])
		if delivery.get("unload_left",0)>0:
			var handler: String=main.model.s.workers[receiving.handler].name if receiving.has("handler") else "Waiting for qualified crew"
			lines.append("%s · %dm unloading remaining" % [handler,delivery.unload_left])
		else: lines.append("Unloading · ready at minute %d" % delivery.unloaded_at if delivery.unloaded_at>main.model.s.minute else "Unloaded · check quantities and condition.")
		if delivery.get("requires_inspection",false): lines.append("Incoming inspection required before material can be issued.")
		if Model.Receiving.ready(delivery,main.model.s.minute):
			main.session_panels.pin_report_action(report_link("Check in unloaded shipment…",open_receipt_check))
	if delivery.has("sku"): lines.append("Parts order %d / %s" % [delivery.sku_order,delivery.sku])
	if not supply.incoming.is_empty():
		var next: Dictionary=supply.incoming[0]
		var waiting: Array=supply.incoming.filter(func(shipment): return shipment.arrival<=main.model.s.minute)
		lines.append("%d waiting outside · %d still expected\nNext for dock: %s %s" % [
			waiting.size(),supply.incoming.size()-waiting.size(),next.supplier,
			"has arrived" if next.arrival<=main.model.s.minute else "due at minute %d" % next.arrival])
	for receipt in receiving.receipts.slice(maxi(0,receiving.receipts.size()-5)):
		lines.append("%dm · %s · received %d of %d expected · %d rejected\n%d min waiting for dock · %d min awaiting check-in" % [
			receipt.checked_at,receipt.supplier,receipt.units,receipt.get("expected_units",receipt.units),receipt.rejected,
			receipt.unloaded_at-receiving.unload_minutes-receipt.arrival,receipt.checked_at-receipt.unloaded_at])
		if receipt.has("sku"):
			lines.append("Parts order %d / %s" % [receipt.sku_order,receipt.sku])
			report_link(L.f("Review %s stock lots",[receipt.sku]),func(): ItemInventoryUI.open_lot_controls(func(): return main.model,main.set_status,main,receipt.sku))
			continue
		for id in [receipt.available_lot,receipt.held_lot]:
			if id<0: continue
			var lot: Dictionary=supply.lots[id]
			report_navigation_link(L.f("Lot %d · %s · %s",[id+1,L.t(Model.MATERIALS[lot.kind]),L.t("On hold" if lot.get("held",false) else "Released")]),
				show_receiving,func(): inspect_material_lot(id,-1,-1,show_receiving))
		# HF-09: a short receipt lists the unreleased orders it moves; each link opens the order.
		for id in receipt.get("schedule_impact",[]):
			var moved: Dictionary=main.model.s.jobs[int(id)]
			report_navigation_link(L.f("Shortfall moves #%02d %s · due %dm",[int(id)+1,L.job(moved.get("name","order")),int(moved.due)]),
				show_receiving,func(): inspect_order(int(id)))
	if supply.has("warehouse"):
		lines.append("Intake space: %d of %d units in use. Put cleared lots away at a rack before production can issue them." % [
			main.model.warehouse_load(-1),main.model.warehouse_capacity(-1)])
		report_link("Put away stock in warehouse",func(): show_warehouse(-1,show_receiving))
	report_link("Materials and purchasing",main.hud_panels.open_inventory)
	if main.inventory_surface.has_ledger(): report_link(L.t("Dock appointments"),main.inventory_surface.show_dock)
	RegionalNetworkUI.add_controls(func(): return main.model,lines,report_link,main.set_status,show_receiving,main)
	main.report_text.text="\n\n".join(lines)
	open_detail_report()
	main.report_scroll.scroll_vertical=0
	main.refresh()


func show_shipping(order: int=-1) -> void:
	var config: Dictionary=main.model.s.get("shipping",{})
	if config.is_empty(): return
	main.running=false
	main.set_floor_drawer("",false)
	clear_report_links()
	main.session_panels.set_report_style("SHIPPING TERMINAL")
	var next_minute: int=Model.Shipping.next_pickup(config,main.model.s.minute+1)
	var lines: Array[String]=["Staging %d/%d slots · next carrier minute %d · %d slots" % [
			Model.Shipping.staging_used(main.model),config.staging_slots,
			next_minute,Model.Shipping.pickup_slots(config,next_minute)]]
	lines.append("Inspect > pack > stage > load > deliver")
	var fleet: Array=config.get("outbound_fleet",[])
	for index in fleet.size():
		var unit: Dictionary=fleet[index]
		var assigned: int=main.model.s.jobs.find_custom(func(job): return job.get("outbound_unit",-1)==index)
		var cell: Array=config.fleet_positions[index].cart_cell
		var activity: String="Available" if assigned<0 else "Assigned to "+str(main.model.s.jobs[assigned].name)
		var operator_index: int=config.fleet_positions[index].get("operator",-1)
		if operator_index>=0: activity+=" | Operator "+str(main.model.s.workers[operator_index].name)
		lines.append("%s %d | %d kg capacity | tile %d, %d | %s" % [unit.kind,index+1,unit.capacity_kg,cell[0],cell[1],activity])
	if config.has("carrier"):
		var vehicle: Dictionary=config.carrier
		lines.append("Vehicle payload %d kg · deck %d cm · door %d × %d cm" % [
			vehicle.payload_kg,vehicle.deck_length_cm,vehicle.door_width_cm,vehicle.door_height_cm])
	var extra: Dictionary=config.get("extra_pickup",{})
	if not extra.is_empty():
		lines.append(L.f("Extra collection booked at minute %d · %d slots · %s paid" if extra.minute>main.model.s.minute else "Extra collection departed at minute %d · %d slots · %s paid",[extra.minute,extra.slots,L.money(int(extra.cost))]))
	var quote: Dictionary=Model.Shipping.extra_pickup_quote(main.model)
	if not quote.is_empty():
		report_link(L.f("Book extra collection · %s…",L.money(int(quote.cost))),func(): confirm_extra_collection(order,quote))
	for station in config.stations:
		lines.append("%s · up to %d kg and %d cm · %dm packing" % [station.format,station.max_kg,station.max_cm,station.minutes])
	var outbound: Array=main.model.s.jobs.filter(func(job):
		return OrderStatus.is_outbound(job) or (job.status=="Delivered" and job.finished>=main.model.shift_start())
	)
	outbound.sort_custom(func(a,b):
		if (a.id==order)!=(b.id==order): return a.id==order
		var a_risk: bool=main.hud_panels.shipping_needs_attention(a)
		var b_risk: bool=main.hud_panels.shipping_needs_attention(b)
		if a_risk!=b_risk: return a_risk
		if (a.status=="Delivered")!=(b.status=="Delivered"): return a.status!="Delivered"
		return a.due<b.due if a.due!=b.due else a.id<b.id
	)
	for job in outbound:
		var id: int=job.id
		var prefix: String="! " if main.hud_panels.shipping_needs_attention(job) else ""
		lines.append("%s#%02d %s · Due at minute %d\n%s" % [prefix,id+1,L.job(job.name),job.due,main.model.reason(job)])
		report_navigation_link("%s#%02d %s · %s" % [prefix,id+1,L.job(job.name),L.t(job.status)],func(): show_shipping(order),func(): inspect_order(id))
	if outbound.is_empty(): lines.append("No batches in outbound flow this shift.")
	report_navigation_link("Locate outbound staging",func(): show_shipping(order),func():
		main.report_panel.hide()
		main.floor_camera.centre_floor(main.model.dispatch_cell())
		main.set_status("Outbound staging. Escape returns to Shipping.")
	)
	if main.freight_surface.has_desk(): report_link(L.t("Outbound desk: loads, carriers, deliveries and returns"),main.freight_surface.show_desk)
	main.report_text.text="\n\n".join(lines)
	open_detail_report()


func confirm_extra_collection(order: int, quote: Dictionary) -> void:
	var dialog=ConfirmationDialog.new()
	dialog.title=L.t("Book extra collection")
	dialog.ok_button_text=L.t("Book collection")
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var details=Label.new()
	details.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	details.text=L.f("Pay %s for %d carrier slots at minute %d. Loads still need to be packed and staged before pickup.",[L.money(int(quote.cost)),quote.slots,quote.minute])
	body.add_child(details)
	main.session_panels.format_work_dialog(dialog,body,details)
	var opener=main.get_viewport().gui_get_focus_owner()
	var close=func(): close_work_dialog(dialog,opener)
	dialog.canceled.connect(close)
	dialog.close_requested.connect(close)
	dialog.confirmed.connect(func():
		dialog.hide()
		dialog.queue_free()
		main.set_status(Model.Shipping.book_extra_pickup(main.model))
		show_shipping(order)
	)
	main.add_child(dialog)
	dialog.popup_centered()


func show_safety_incidents(station_filter: int=-1) -> void:
	if not main.model.s.has("safety_incidents"): return
	main.running=false
	main.set_floor_drawer("",false)
	clear_report_links()
	main.session_panels.set_report_style("SAFETY CLIPBOARD")
	var lines: Array[String]=["Stop work > review the cause > verify controls > resume",L.t(SafetyBasis.BASIS)]
	var visible_incidents: Array[int]=[]
	for index in main.model.s.safety_incidents.size():
		var incident: Dictionary=main.model.s.safety_incidents[index]
		if incident.minute>main.model.s.minute: break
		if station_filter<0 or incident.station==station_filter: visible_incidents.append(index)
	visible_incidents.sort_custom(func(a,b):
		var a_open: bool=not main.model.s.safety_incidents[a].has("controlled_at")
		var b_open: bool=not main.model.s.safety_incidents[b].has("controlled_at")
		return a_open if a_open!=b_open else a>b
	)
	var from_safety=func(): show_safety_incidents(station_filter)
	for index in visible_incidents:
		var incident: Dictionary=main.model.s.safety_incidents[index]
		var station: int=incident.station
		var machine: String=main.model.station_name(main.model.s.stations[station])
		lines.append("Minute %d · %s at %s" % [incident.minute,incident.hazard,machine])
		if incident.has("controlled_at"):
			lines.append("Verified by %s at minute %d · %s" % [
				main.model.s.workers[incident.reviewer].name if int(incident.reviewer)>=0 else L.t(main.model.SafetyIncidents.ELSEWHERE),incident.controlled_at,incident.evidence])
		else:
			var ready: int=incident.minute+incident.control_minutes
			lines.append("Work stopped · earliest verification at minute %d" % ready)
			if not incident.get("zone",[]).is_empty(): lines.append("%d floor tiles temporarily closed." % incident.zone.size())
			if main.model.s.minute>=ready and not main.session_ended():
				report_link(L.f("Record verified controls at %s…",[L.t(machine)]),func(): open_safety_review(index,station_filter))
		report_navigation_link(L.f("Locate %s",[L.t(machine)]),from_safety,func(): main.hud_panels.focus_station(station))
	if visible_incidents.is_empty(): lines.append("No incidents reported in this view.")
	if station_filter>=0: report_navigation_link("Review all safety incidents",from_safety,show_safety_incidents)
	report_link(L.t("Safety and quality desk"),func(): main.operations_desk.open_desk())
	main.report_text.text="\n\n".join(lines)
	open_detail_report()


func open_safety_review(index: int, station_filter: int=-1) -> void:
	var dialog=ConfirmationDialog.new()
	dialog.title="Verify controls"
	dialog.ok_button_text="Record verification"
	dialog.dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var evidence=LineEdit.new()
	evidence.max_length=160
	evidence.placeholder_text="Record the control checked in this exercise"
	body.add_child(evidence)
	var feedback=Label.new()
	feedback.text="A qualified worker must verify before work can restart."
	body.add_child(feedback)
	dialog.confirmed.connect(func():
		var result: String=main.model.close_safety_incident(index,evidence.text)
		if not main.model.s.safety_incidents[index].has("controlled_at"):
			feedback.text=result
			return
		dialog.queue_free()
		main.set_status(result)
		show_safety_incidents(station_filter)
	)
	Dialogs.present(main,dialog,Vector2i(550,125))
	evidence.grab_focus()


func open_receipt_check() -> void:
	var delivery: Dictionary=main.model.s.supply.receiving.dock
	if not Model.Receiving.ready(delivery,main.model.s.minute): return
	var dialog=ConfirmationDialog.new()
	dialog.title="Check in shipment"
	dialog.ok_button_text="Record receipt"
	dialog.dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var held=SpinBox.new()
	held.max_value=delivery.units
	held.value=delivery.units if delivery.get("requires_inspection",false) else 0
	add_dialog_quantity(body,"Hold for inspection",held)
	var rejected=SpinBox.new()
	rejected.max_value=delivery.units
	add_dialog_quantity(body,"Reject",rejected)
	var feedback=Label.new()
	feedback.text="Units left after hold and rejection go to available stock."
	if delivery.has("sku"): feedback.text=L.f("Accepted %s units wait for putaway in receiving.",[delivery.sku])
	if delivery.get("requires_inspection",false):
		feedback.text="Hold or reject every unit. This load requires inspection."
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(feedback)
	main.session_panels.format_work_dialog(dialog,body,feedback)
	dialog.confirmed.connect(func():
		var result: String=main.model.check_in_delivery(int(held.value),int(rejected.value))
		if not result.begins_with("Checked in"):
			feedback.text=result
			return
		dialog.queue_free()
		main.set_status(result)
		show_receiving()
	)
	popup_work_dialog(dialog)
	held.get_line_edit().grab_focus()


## Shows a work dialog that, when cancelled or closed, returns focus to whatever had it before.
func popup_work_dialog(dialog: ConfirmationDialog) -> void:
	var opener=main.get_viewport().gui_get_focus_owner()
	var close=func(): close_work_dialog(dialog,opener)
	dialog.canceled.connect(close)
	dialog.close_requested.connect(close)
	main.add_child(dialog)
	dialog.popup_centered()

func close_work_dialog(dialog: ConfirmationDialog, opener: Control) -> void:
	dialog.hide()
	dialog.queue_free()
	if main.inspector_history.focusable(opener): opener.grab_focus.call_deferred()


func add_dialog_quantity(body: VBoxContainer, name: String, field: SpinBox) -> void:
	var row=HBoxContainer.new()
	body.add_child(row)
	var caption=Label.new()
	caption.text=name
	caption.custom_minimum_size.x=360
	row.add_child(caption)
	field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	field.get_line_edit().tooltip_text=name
	row.add_child(field)


func inspect_material_lot(id: int, order_id: int, queue_kind: int, return_action: Callable=Callable()):
	clear_report_links()
	main.session_panels.set_report_style("LOT INSPECTION")
	var lot: Dictionary=main.model.s.supply.lots[id]
	var held: bool=lot.get("held",false)
	var parent_hold: int=main.model.held_lot_ancestor(lot) if not held else -1
	var review: Dictionary=lot.get("sample_review",{})
	var inspection_pending: bool=held and lot.get("inspection_required",false) and review.is_empty()
	main.report_text.text=L.f("LOT %d · %s\n%s · %d of %d units in stock\n%s\n\nA hold prevents new issues, new assignments and dispatch. Work already underway can reach its next stopping point. Shipments already in transit continue.",[
		id+1,L.t(Model.MATERIALS[lot.kind]),lot.supplier,lot.remaining,lot.received,
		L.t("Incoming inspection required" if inspection_pending else ("On hold" if held or parent_hold>=0 else "Available"))])
	if main.model.s.supply.has("warehouse") and lot.remaining>0:
		main.report_text.text+=L.f("\nCurrent storage: %s",[L.site_name(main.model.warehouse_location_name(lot.get("location",-1)))])
	if lot.has("split_from"):
		var parent: int=lot.split_from
		main.report_text.text+=L.f("\nSplit from lot %d at minute %d.",[parent+1,lot.split_at])
		report_navigation_link(L.f("Review source lot %d",[parent+1]),
			func(): inspect_material_lot(id,order_id,queue_kind,return_action),
			func(): inspect_material_lot(parent,-1,-1))
	if lot.get("split_out",0)>0:
		main.report_text.text+=L.f("\n%d units moved into linked lots.",[lot.split_out])
		for child in main.model.s.supply.lots:
			if child.get("split_from",-1)!=id: continue
			var child_id: int=child.id
			report_navigation_link(L.f("Review split lot %d",[child_id+1]),
				func(): inspect_material_lot(id,order_id,queue_kind,return_action),
				func(): inspect_material_lot(child_id,-1,-1))
	if parent_hold>=0:
		main.report_text.text+=L.f("\nHeld by source lot %d. Review that lot before release.",[parent_hold+1])
	elif not inspection_pending:
		report_link("Release reviewed lot" if held else "Hold this lot",func():
			main.set_status(main.model.set_material_lot_hold(id,not held))
			main.refresh()
			inspect_material_lot(id,order_id,queue_kind,return_action)
		)
	if not review.is_empty():
		main.report_text.text+=L.f("\n\nRecorded sample at minute %d: %d of %d failed.\n%s",[review.minute,review.failures,review.checked,review.evidence])
	if held and lot.received>lot.get("scrapped",0):
		var sample=report_link("Record sample result…",func(): open_lot_sample(id,order_id,queue_kind,return_action))
		if inspection_pending: main.session_panels.pin_report_action(sample)
	var corrective: Dictionary=lot.get("corrective_action",{})
	if not corrective.is_empty():
		var state: Dictionary=Model.LotCorrectiveAction.summary(lot)
		main.report_text.text+=L.f("\n\nCorrective action: %s",[corrective.action])
		main.report_text.text+=L.f("\nOwner: %s · Measure: %s",[corrective.get("owner",L.t("not named")),corrective.get("measure",L.t("not set"))])
		if state.state in ["awaiting_review","reopened"]:
			main.report_text.text+=L.f("\nReview opens at minute %d.",[corrective.review_from])
		for check in corrective.reviews:
			main.report_text.text+="\n%dm · %s · %s" % [check.minute,L.t("Verified" if check.effective else "Needs further work"),check.evidence]
		for entry in corrective.get("reopened",[]):
			main.report_text.text+=L.f("\n%dm · Reopened · %s",[int(entry.minute),entry.evidence])
		if state.state!="verified":
			report_link("Change owner and measure…",func(): open_corrective_action(id,order_id,queue_kind,"assign"))
			if main.model.s.minute>=corrective.review_from:
				report_link("Review corrective action…",func(): open_corrective_action(id,order_id,queue_kind,"review"))
		else:
			report_link("Reopen corrective action…",func(): open_corrective_action(id,order_id,queue_kind,"reopen"))
	elif main.model.supports_lot_follow_up() and (lot.get("simulated_sample_failed",false) or review.get("failures",0)>0):
		report_link("Record corrective action…",func(): open_corrective_action(id,order_id,queue_kind,"start"))
	var scrapped: int=lot.get("scrapped",0)
	if scrapped>0:
		main.report_text.text+=L.f("\n\nScrapped stock: %d units · %s standard material value.",[scrapped,L.money(int(scrapped*Model.MATERIAL_PRICES[lot.kind]))])
	if lot.get("returned",0)>0:
		main.report_text.text+=L.f("\n\nSupplier return: %d units at minute %d · %s credited.",[lot.returned,lot.returned_at,L.money(int(lot.credited))])
	var return_credit: int=main.model.supplier_return_quote(id)
	if return_credit>=0 and not main.model.shift_ended():
		report_link(L.f("Return stock to supplier · %s credit…",L.money(return_credit)),func():
			var dialog=ConfirmationDialog.new()
			dialog.title=L.t("Return held stock")
			dialog.dialog_text=L.f("Return %d unissued units to %s for a %s credit?\nIssued material remains on hold.",[lot.remaining,L.t(str(lot.supplier)),L.money(return_credit)])
			dialog.ok_button_text=L.t("Return stock")
			var opener=main.get_viewport().gui_get_focus_owner()
			var close=func(): close_work_dialog(dialog,opener)
			dialog.confirmed.connect(func():
				var result: String=main.model.return_held_stock(id)
				close.call()
				main.set_status(result)
				inspect_material_lot(id,order_id,queue_kind,return_action)
			)
			dialog.canceled.connect(close)
			dialog.close_requested.connect(close)
			main.add_child(dialog)
			dialog.popup_centered()
		)
	if held and lot.has("inspection_seed") and lot.remaining>lot.get("sample_cursor",0):
		report_link("Sample next unit (simulated)",func():
			main.set_status(main.model.simulate_lot_sample(id,1))
			inspect_material_lot(id,order_id,queue_kind,return_action)
		)
	if held and lot.remaining>0:
		report_link("Scrap remaining stock…",func():
			var dialog=ConfirmationDialog.new()
			dialog.title="Scrap quarantined stock"
			dialog.dialog_text=L.f("Discard %d unissued units? Issued batches stay on hold.",[lot.remaining])
			dialog.ok_button_text="Scrap stock"
			dialog.confirmed.connect(func():
				main.set_status(main.model.scrap_held_stock(id))
				main.refresh()
				inspect_material_lot(id,order_id,queue_kind,return_action)
				dialog.queue_free()
			)
			Dialogs.present(main,dialog)
		)
	if held or parent_hold>=0 or lot.has("notices"):
		var customers: Array=[]
		main.inventory_surface.recall_customers(customers,"lot",id,func():
			main.refresh()
			inspect_material_lot(id,order_id,queue_kind,return_action))
		main.report_text.text+="\n\n"+"\n".join(customers)
	if main.inspector_history.has_entries(main):
		report_link("Back to previous view",func(): main.inspector_history.back(main))
	elif return_action.is_valid(): report_link("Back to previous view",return_action)
	elif order_id<0: report_link("Back to material lots",show_material_lots)
	else: report_link(L.f("Back to order %02d",[order_id+1]),func(): inspect_order(order_id,queue_kind))
	for affected in main.model.orders_for_material_lot(id):
		if affected==order_id: continue
		report_navigation_link(L.f("Order %02d · %s",[affected+1,L.job(str(main.model.s.jobs[affected].name))]),func(): inspect_material_lot(id,order_id,queue_kind,return_action),func(): inspect_order(affected))


## `mode`: "start" opens an action, "review" checks it, "assign" changes owner and measure, "reopen" records new evidence.
## MF-034: each supplier against Standard on the same demand, from what was actually delivered.
const SUPPLIER_DEMAND=24
## #1269: the proposals offered at the purchasing desk, as points off the list price for a weekly minimum of lots.
const PROPOSAL_DISCOUNTS=[5,10,25]
const PROPOSAL_LOTS=4

func supplier_agreement_lines(requested: Dictionary={}, result: Dictionary={}) -> Array[String]:
	var lines: Array[String]=[]
	if not result.is_empty():
		var name: String=L.t(Model.SUPPLIERS[int(requested.supplier)].name)
		lines.append(L.f("NEGOTIATION · %s",name))
		lines.append("  "+L.f("Requested: %d%% of list price · lead %dm · minimum %d lots a week",[int(result.asked.percent),int(result.asked.lead),int(result.asked.min_lots)]))
		match str(result.outcome):
			"accept": lines.append("  "+L.f("Accepted: %d%% of list price · lead %dm · minimum %d lots a week. New orders use these terms; orders already placed keep theirs.",[int(result.terms.percent),int(result.terms.lead),int(result.terms.min_lots)]))
			"counter": lines.append("  "+L.f("Countered: %d%% of list price · lead %dm · minimum %d lots a week. %s",[int(result.terms.percent),int(result.terms.lead),int(result.terms.min_lots),L.t("The price is below what that minimum earns." if result.reason=="price" else "The lead time is shorter than that minimum earns.")]))
			_: lines.append("  "+L.f("Declined: %s",L.t("The price is more than 20% below the list price." if result.reason=="price" else "The lead time is less than half the list lead time.")))
		lines.append("")
	var agreements: Dictionary=main.model.s.get("supply",{}).get("agreements",{})
	for index in Model.SUPPLIERS.size():
		var agreed: Dictionary=agreements.get(Model.SUPPLIERS[index].name,{})
		if agreed.is_empty(): continue
		lines.append(L.f("Agreement with %s: %d%% of list price · lead %dm · minimum %d lots a week · %d bought this week · $%d for each lot short",[L.t(Model.SUPPLIERS[index].name),int(agreed.percent),int(agreed.lead),int(agreed.min_lots),int(agreed.lots),Model.SupplierPerformance.SHORTFALL_PER_LOT]))
	if not lines.is_empty() and result.is_empty(): lines.append("")
	return lines

func show_supplier_comparison(kind: int, requested: Dictionary={}, result: Dictionary={}) -> void:
	clear_report_links()
	main.session_panels.set_report_style("PURCHASING")
	var lines: Array[String]=supplier_agreement_lines(requested,result)
	lines.append_array(["SUPPLIERS · quoted price against what was delivered",""])
	for other in range(1,Model.SUPPLIERS.size()):
		lines.append_array(Model.SupplierPerformance.lines(main.model,Model.SupplierPerformance.compare(main.model,0,other,kind,SUPPLIER_DEMAND)))
		lines.append("")
	lines.append("Safety stock covers the observed lead-time spread at this demand. Cost per good unit counts short and rejected units.")
	lines.append(L.f("Next %s order goes to %s.",[L.t(Model.MATERIALS[kind]),L.t(Model.SUPPLIERS[main.hud_panels.order_supplier(kind)].name)]))
	for index in Model.SUPPLIERS.size():
		report_link(L.f("Use %s for %s",[L.t(Model.SUPPLIERS[index].name),L.t(Model.MATERIALS[kind])]),func():
			main.report_action(main.model.choose_supplier.bind(kind,index))
			main.hud_panels.refresh_inventory()
			show_supplier_comparison(kind))
	for index in Model.SUPPLIERS.size():
		var supplier: int=index
		for discount in PROPOSAL_DISCOUNTS:
			var percent: int=int(Model.SUPPLIERS[supplier].percent)-discount
			report_link(L.f("Propose %d points off to %s for a minimum of %d lots",[discount,L.t(Model.SUPPLIERS[supplier].name),PROPOSAL_LOTS]),func(): propose_supplier_terms(kind,supplier,percent,int(Model.SUPPLIERS[supplier].lead),PROPOSAL_LOTS))
	if result.get("outcome","")=="counter":
		var supplier: int=int(requested.supplier)
		report_link(L.f("Accept the counter from %s",L.t(Model.SUPPLIERS[supplier].name)),func(): propose_supplier_terms(kind,supplier,int(result.terms.percent),int(result.terms.lead),int(result.terms.min_lots)))
	for index in Model.MATERIALS.size():
		if index!=kind: report_link(L.f("Compare for %s",[L.t(Model.MATERIALS[index])]),func(): show_supplier_comparison(index))
	main.report_text.text="\n".join(lines)
	open_detail_report()


func propose_supplier_terms(kind: int, supplier: int, percent: int, lead: int, min_lots: int) -> void:
	var result: Dictionary=Model.SupplierPerformance.negotiate(main.model,supplier,percent,lead,min_lots)
	if result.has("error"):
		main.refuse(result.error)
		return
	main.hud_panels.refresh_inventory()
	show_supplier_comparison(kind,{"supplier":supplier},result)

func open_corrective_action(id: int, order_id: int, queue_kind: int, mode: String) -> void:
	var dialog=ConfirmationDialog.new()
	dialog.name="CorrectiveAction"
	dialog.title={"start":"Record corrective action","review":"Review corrective action","assign":"Owner and measure","reopen":"Reopen corrective action"}[mode]
	dialog.dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var current: Dictionary=main.model.s.supply.lots[id].get("corrective_action",{})
	var note=LineEdit.new()
	note.name="Note"
	note.max_length=160
	note.placeholder_text={"start":"What will you change before the next shift?","review":"What did you verify?","reopen":"What new evidence shows it is not holding?"}.get(mode,"")
	note.visible=mode!="assign"
	body.add_child(note)
	var owner=LineEdit.new()
	owner.name="Owner"
	owner.max_length=160
	owner.placeholder_text="Who owns the action?"
	owner.text=current.get("owner","")
	owner.visible=mode in ["start","assign"]
	body.add_child(owner)
	var measure=LineEdit.new()
	measure.name="Measure"
	measure.max_length=160
	measure.placeholder_text="How will you measure that it worked?"
	measure.text=current.get("measure","")
	measure.visible=mode in ["start","assign"]
	body.add_child(measure)
	var effective=CheckBox.new()
	effective.name="Effective"
	effective.text="Evidence shows the change is holding"
	effective.visible=mode=="review"
	body.add_child(effective)
	var feedback=Label.new()
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	feedback.custom_minimum_size=Vector2(450,40)
	body.add_child(feedback)
	dialog.confirmed.connect(func():
		var message: String
		match mode:
			"assign": message=main.model.assign_lot_corrective_action(id,owner.text,measure.text)
			"reopen": message=main.model.reopen_lot_corrective_action(id,note.text)
			_: message=main.model.record_lot_corrective_action(id,note.text,mode=="review",effective.button_pressed,owner.text,measure.text)
		if not (message.begins_with("Corrective action opened") or message.begins_with("Lot ")):
			feedback.text=message
			return
		main.set_status(message)
		inspect_material_lot(id,order_id,queue_kind)
		dialog.queue_free()
	)
	Dialogs.present(main,dialog,Vector2i(530,230))


func open_lot_sample(id: int, order_id: int, queue_kind: int, return_action: Callable=Callable()) -> void:
	var lot: Dictionary=main.model.s.supply.lots[id]
	var dialog=ConfirmationDialog.new()
	dialog.title="Record lot sample"
	dialog.ok_button_text="Record result"
	dialog.dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var checked=SpinBox.new()
	checked.min_value=1
	checked.max_value=lot.received-lot.get("scrapped",0)
	checked.value=1
	add_dialog_quantity(body,"Units checked",checked)
	var failures=SpinBox.new()
	failures.max_value=1
	checked.value_changed.connect(func(value: float): failures.max_value=value)
	add_dialog_quantity(body,"Units failed",failures)
	var evidence=LineEdit.new()
	evidence.max_length=160
	evidence.placeholder_text="What was checked?"
	body.add_child(evidence)
	var feedback=Label.new()
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	feedback.text="Enter observations from the exercise. A failed sample keeps the lot on hold."
	body.add_child(feedback)
	main.session_panels.format_work_dialog(dialog,body,feedback)
	dialog.confirmed.connect(func():
		var message: String=main.model.record_lot_sample(id,int(checked.value),int(failures.value),evidence.text)
		if not message.begins_with("Lot "):
			feedback.text=message
			return
		main.set_status(message)
		inspect_material_lot(id,order_id,queue_kind,return_action)
		dialog.queue_free()
	)
	popup_work_dialog(dialog)
	checked.get_line_edit().grab_focus()


func is_rush_workshop() -> bool:
	return main.model.s.get("workplace",{}).get("name","")=="The Rush Order" and main.model.s.jobs.size()>4


func rush_result(order: Dictionary) -> String:
	if order.finished<0: return L.t("open at close")
	return "%s (%s)" % [L.clock(int(order.finished)),L.t("on time" if order.finished<=order.due else "late")]


func append_rush_debrief(lines: Array[String]) -> void:
	var rush: Dictionary=main.model.s.jobs[0]
	var guard: Dictionary=main.model.s.jobs[4]
	var on_time: bool=rush.finished>=0 and rush.finished<=rush.due
	var mastery: bool=on_time and guard.finished>=0 and guard.finished<=guard.due
	var summary: String=L.f("THE RUSH ORDER · %s",[L.t("Both promises kept" if mastery else ("Rush promise kept" if on_time else "Rush promise missed"))])
	for row in [["Control module",rush],["Guard batch",guard]]: summary+="\n"+L.f("%s: %s · due %s",[L.t(row[0]),rush_result(row[1]),L.clock(int(row[1].due))])
	var previous: Array=main.shell.campaign_progress.get_value("rush_order","previous",[])
	if previous.size()==2:
		summary+=L.f("\nYour earlier run: control module %s · guard batch %s",[rush_result({"finished":int(previous[0]),"due":rush.due}),rush_result({"finished":int(previous[1]),"due":guard.due})])
	if main.ghost!=null and main.ghost.s.jobs.size()>4:
		summary+=L.f("\nGhost: rush %s · guard %s · cash difference %s",[
			rush_result(main.ghost.s.jobs[0]),rush_result(main.ghost.s.jobs[4]),L.signed_money(int(main.model.s.cash-main.ghost.s.cash))])
	lines.push_front(summary)
	if not main.opening_shift.is_empty():
		main.report_replay.show()
		report_link("Replay with Sam away 10m longer",replay_rush_with_absence)
	report_link("Review rush order history",func(): inspect_order(0))
	report_link("Compare leadership routes: coach, delegate or intervene",show_leadership_debrief)
	main.workshop_guide.activate_rush()


## PX-050: the three leadership routes, each run from the same start under the same policy, with what
## each one bought and what it cost.
func show_leadership_debrief() -> void:
	clear_report_links()
	main.session_panels.set_report_style("LEADERSHIP")
	var entry: Dictionary=Leadership.cases().get(LEADERSHIP_CASE,{})
	var lines: Array[String]=[L.t("LEADERSHIP · three routes from the same start"),""]
	lines.append_array(Guide.leadership_debrief_lines(entry,Leadership.run_case(LEADERSHIP_CASE)))
	for route in entry.get("routes",[]): lines.append("\n%s\n%s" % [route.label,route.debrief])
	report_link("Back to shift results",show_report)
	main.report_text.text="\n".join(lines)
	open_detail_report()


## #141: a finished run writes one attempt to the learner record, once per run however often the report is reopened.
func record_finished_run() -> void:
	if main.model.s.has("changed_rule"): # #1706: a result under other rules proves nothing
		recorded_attempt=""
		return
	var orders: int=main.model.s.jobs.filter(func(j): return not j.has("component_for")).size()
	var outcome=RunRubric.score({"outcome":{"on_time":main.model.on_time(),"orders":orders}}).outcome.score
	# #145: sent on every call, so a report the platform refused goes again when the shift report reopens.
	var sent: String=Scorm.report(main.model,outcome)
	if not sent.is_empty(): main.set_status(sent)
	# The marker lives in the saved state: one attempt per shift, also after a reload.
	var shift: int=int(main.model.s.get("business",{}).get("shift",0))
	var done=main.model.s.get("learner_attempt")
	if done is Dictionary and str(done.get("shift"))==str(shift):
		if recorded_attempt!=str(done.get("id")): rubric_levels={}
		recorded_attempt=str(done.get("id"))
		return
	var scenario: String=str(main.model.s.workplace.name) if main.model.is_workplace() else main.model.mode()
	var record=LearnerRecord.new()
	record.load_record()
	recorded_attempt=record.record_run(scenario,outcome,main.run_started,GuidanceLadder.hints_used(main.model.s))
	if not recorded_attempt.is_empty():
		# #436: the exported learner record says which game and case files the attempt ran.
		record.update_attempt(recorded_attempt,{"game_version":str(ProjectSettings.get_setting("application/config/version")),"case_version":SessionDebrief.case_version(scenario)})
		main.model.mark_learner_attempt(shift,recorded_attempt)
	rubric_levels={}

## What an assessor sees at each level of a criterion (T-100): its name, then 0, 1 and 2. 1 is partly shown and 2 is shown
## (docs/PASS_MARKS.md). The wording is a draft that no trainer has tried.
const LEVEL_WORDS={
	"problem_identification":["Problem identification","Acts without naming a problem.","Names a symptom, such as late orders.","Names the order or process, and since when."],
	"evidence_collection":["Evidence collection","Looks at nothing before deciding.","Looks at one place or one figure.","Compares two or more sources before deciding."],
	"interpretation":["Interpretation","Gives no cause.","Gives a cause without evidence.","Links the cause to what was seen, and rules out another."],
	"risk_awareness":["Risk awareness","Names nothing that could go wrong.","Names a risk in general.","Names who or what is at risk, and how to notice it early."],
	"decision_justification":["Decision justification","Gives no reason.","Gives the benefit only.","Gives the benefit, the cost and the option that was turned down."],
	"execution":["Execution","Does not carry out the decision.","Carries out part of it, or late.","Carries it out in time and tells the people it touches."],
	"measurement":["Measurement","Names no measure.","Names a measure after the result.","Names the measure and the expected figure before the run."],
	"follow_up":["Follow-up","Stops at the result.","Plans to look again, without a date.","Says who checks what, and when."],
	"reflection":["Reflection","Repeats what happened.","Says what went well or badly.","Says what to do differently next time, and why."]}

## #142: the assessor rates the nine criteria (tap to cycle not assessed, 0, 1, 2) and saves; process and outcome stay apart.
## shortcut: levels only, no evidence text per criterion; add a text field when assessors need to cite evidence on screen.
func show_run_scoring() -> void:
	# After New learner on this computer, the run on screen may belong to the learner before.
	var record=LearnerRecord.holding(recorded_attempt)
	if record==null:
		main.refuse("The learner record with this run is not on this computer, so the run cannot be scored.")
		return
	var earlier: bool=record.path!=LearnerRecord.new().path
	clear_report_links()
	main.session_panels.set_report_style("RUN SCORING")
	var run: Dictionary={"process":{},"outcome":{}}
	for c in rubric_levels: run.process[c]={"level":rubric_levels[c],"evidence":""}
	for a in record.data.attempts:
		if a.attempt_id==recorded_attempt and a.outcome_score!=null: run.outcome={"on_time":a.outcome_score,"orders":100}
	var result: Dictionary=RunRubric.score(run)
	var lines: Array[String]=[L.t("Rate how the learner reasoned, from evidence you saw. The game outcome below is separate and is never mixed in."),L.t("Press a criterion to go from not scored to 0, 1 and 2.")]
	if earlier: lines.push_front(L.f("This run belongs to an earlier learner on this computer: %s. The scores go to that record.",[record.data.display_name if not record.data.display_name.is_empty() else str(record.data.learner_id).left(6)]))
	for c in RunRubric.CRITERIA:
		var criterion: String=c
		var words: Array=LEVEL_WORDS[c]
		var level: String=L.f("%d of 2",[int(rubric_levels[c])])+"\n"+L.t(words[1+int(rubric_levels[c])]) if rubric_levels.has(c) else L.t("not scored")
		lines.append("%s\n%s" % [L.t(words[0]),"\n".join(range(3).map(func(step): return "  %d  %s" % [step,L.t(words[1+step])]))])
		report_link("%s: %s" % [L.t(words[0]),level],func():
			var next: int=int(rubric_levels[criterion])+1 if rubric_levels.has(criterion) else 0
			if next>RunRubric.MAX_LEVEL: rubric_levels.erase(criterion)
			else: rubric_levels[criterion]=next
			show_run_scoring())
	var process: Dictionary=result.process
	lines.append(L.f("Process score: %s",L.t("pending (not every criterion assessed)") if process.pending else "%d/100" % int(process.total)))
	lines.append(L.f("Game outcome: %s",L.t("not recorded") if result.outcome.score==null else "%d/100" % int(result.outcome.score)))
	lines.append(L.t("Neither is a certificate or a verified competency."))
	# #33: only the assessor marks transfer; the mark is saved at once and listed apart on the completion record.
	var kind: String="practice"
	for a in record.data.attempts: if a.attempt_id==recorded_attempt: kind=a.get("evidence","practice")
	report_link(L.t("Attempt type: independent transfer (unfamiliar case, no help)") if kind=="transfer" else L.t("Attempt type: practice"),func():
		var problem: String=record.update_attempt(recorded_attempt,{"evidence":"practice" if kind=="transfer" else "transfer"})
		if not problem.is_empty(): main.refuse(problem)
		show_run_scoring())
	for a in record.data.attempts:
		if a.attempt_id!=recorded_attempt: continue
		var run_now: Dictionary=a
		report_link(L.t("Follow-up attempt: no") if a.get("follow_up")==null else L.f("Follow-up attempt: %s, %s",[a.follow_up.date,a.follow_up.purpose]),func(): TrialUi.mark_follow_up(main,record,run_now,show_run_scoring))
	var open: int=RunRubric.CRITERIA.size()-rubric_levels.size()
	var save: Callable=func():
		var problem: String=record.set_assessment(recorded_attempt,rubric_levels,result)
		main.answer(problem,L.t("Assessment saved."))
		if earlier: show_cohort_view()
		else: show_learner_record()
	report_link(L.t("Save this assessment to the learner record")+("" if open==0 else "\n"+L.f("%d not scored",[open])),func():
		if open==0: save.call()
		else: main.shell.confirm_discard(L.t("Save this assessment?"),save,L.f("%d of %d criteria are not scored. Without them there is no process score. You can come back and finish it.",[open,RunRubric.CRITERIA.size()])))
	report_link("Back to shift results",show_report)
	main.report_text.text="
".join(lines)
	open_detail_report()


## #141/#147: the learner's local record and the facilitator notes. Read-only; scores, game results and verified
## competency are shown apart.
func show_learner_record() -> void:
	clear_report_links()
	main.session_panels.set_report_style("LEARNER RECORD")
	main.report_text.set_meta("story",true) # the record is the page, so a small window never folds it away
	var record=LearnerRecord.new()
	var lines: Array[String]=["LEARNER RECORD · stored only on this device",""]
	var note: String=record.load_record()
	if not note.is_empty(): lines.append(note)
	lines.append("Name: %s" % (record.data.display_name if not record.data.display_name.is_empty() else "(not set)"))
	if record.data.attempts.is_empty(): lines.append("No attempts recorded yet.")
	for a in record.data.attempts:
		if a.has("hazard"):
			lines.append("%s: %s. %s" % [a.hazard.title,a.hazard.label,HazardResults.verdict(a.hazard)])
			continue
		if a.has("lesson"):
			lines.append("%s (%s): %s, %s" % [a.lesson.title,LearnerRecord.LESSON_KINDS[a.lesson.kind],a.lesson.result,str(a.get("finished","")).left(10)])
			lines.append_array(OralExamUi.record_lines(a))
			continue
		var process: String="not assessed" if a.get("process_score")==null else "%d/100" % int(a.process_score)
		var outcome: String="not recorded" if a.get("outcome_score")==null else "%d/100" % int(a.outcome_score)
		lines.append("%s (%s): game outcome %s | process score %s | hints %d | competency %s" % [a.scenario,a.status,outcome,process,int(a.get("hints_used",0)),"verified by "+str(a.competency.verified_by) if a.competency.verified else "not verified"])
		lines.append_array(OralExamUi.record_lines(a))
	lines.append("\nA process score rates the reasoning; the game outcome rates the simulation, including luck. Neither is a certificate.")
	lines.append("\nTEACHING NOTES")
	for f in TeachingNotes.case_files():
		var n: Dictionary=TeachingNotes.load_notes(f)
		if not TeachingNotes.problem(f,n).is_empty(): continue
		lines.append("\n%s\n%s\n%s\n%s" % [L.t(n.title),L.f("Objectives: %s","; ".join(n.learning_objectives.map(func(text): return L.t(text)))),L.f("Prerequisite: %s",L.t(n.prerequisite)),L.f("Cannot claim: %s",L.t(n.assessment_cannot_claim))])
	report_link(L.t("Set learner name"),edit_learner_name)
	report_link(L.t("New learner on this computer"),start_next_learner)
	report_link(L.t("Questions about you (optional)"),func(): TrialUi.edit_about(main,show_learner_record))
	report_link(L.t("Export learner record"),export_learner_record)
	report_link(L.t("Take part in a study (optional)"),func(): TrialUi.open_study(main))
	report_link(L.t("Completion record"),func(): show_completion_record(record.data,show_learner_record))
	report_link(L.t("My next cases"),func(): main.inspector_history.step(main,"LEARNER RECORD",show_learner_record,func(): preload("res://game/ui/next_cases_ui.gd").show(main)))
	report_link(L.t("My practice journal"),func(): preload("res://game/ui/practice_journal_ui.gd").open(main))
	report_link(L.t("Cohort and course view (instructor)"),show_cohort_view)
	report_link(L.t("Curriculum tracks"),show_curriculum)
	report_link(L.t("Calibration fit report"),show_calibration)
	if main.model.shift_ended(): report_link("Back to shift results",show_report)
	main.report_text.text="\n".join(lines)
	open_detail_report()


func edit_learner_name() -> void:
	var record=LearnerRecord.new()
	record.load_record()
	var dialog=ConfirmationDialog.new()
	dialog.name="LearnerName"
	dialog.title=L.t("Set learner name")
	var field=LineEdit.new()
	field.name="Name"
	field.max_length=LearnerRecord.NAME_MAX
	field.text=record.data.display_name
	field.placeholder_text=L.t("Learner name")
	field.accessibility_name=L.t("Learner name")
	dialog.add_child(field)
	dialog.register_text_enter(field)
	dialog.confirmed.connect(func():
		record.set_display_name(field.text)
		if not record.save_record(): main.refuse("Could not save the learner record.")
		dialog.queue_free()
		show_learner_record())
	popup_work_dialog(dialog)


## True when a criterion was rated on the scoring page after the last saved assessment of that run.
func unsaved_scores() -> bool:
	var saved: Dictionary={}
	var record=LearnerRecord.holding(recorded_attempt)
	for attempt in record.data.attempts if record!=null else []:
		if attempt.attempt_id==recorded_attempt and not attempt.get("assessments",[]).is_empty(): saved=attempt.assessments[-1].levels
	return not rubric_levels.is_empty() and (rubric_levels.size()!=saved.size() or rubric_levels.keys().any(func(c): return int(saved.get(c,-1))!=int(rubric_levels[c])))


## ACC-6406: every learner on a shared computer has a record and an id of their own.
func start_next_learner() -> void:
	main.shell.confirm_discard(L.t("Start a record for a new learner?"),func():
		var record=LearnerRecord.new()
		record.load_record()
		var before: String=record.data.learner_id
		if not record.start_next_learner():
			main.refuse("Could not save the learner record.")
			return
		preload("res://game/sim/lesson_place.gd").set_aside(before)
		recorded_attempt=""
		rubric_levels={}
		show_learner_record()
		edit_learner_name(),(L.t("The scores on the scoring page are not saved and would be lost. Cancel and save them first if you need them.")+"\n\n" if unsaved_scores() else "")+L.t("The record shown now is kept in the cohort view on this computer, and nothing is deleted. The new learner starts with an empty one. Saved games and the practice journal stay as they are, so start a new game for the new learner."))


func export_learner_record() -> void:
	var record=LearnerRecord.new()
	record.load_record()
	# Saved first, so the exported learner id is the one this device keeps.
	if not record.save_record():
		main.refuse("Could not save the learner record.")
		return
	DocumentExchange.save_json(main,"learner_record_%s.json" % record.data.learner_id.left(6).validate_filename(),record.export_text(),func(outcome: Dictionary):
		main.answer(outcome.get("error",""),L.t("Learner record exported.")))


func import_cohort_record() -> void:
	DocumentExchange.open_json(main,4194304,func(result: Dictionary):
		if result.has("error"): main.refuse(result.error)
		elif LearnerRecord.add_to_cohort(result.text): main.set_status(L.t("Learner record added to the cohort."))
		else:
			var wrong_version: String=FileVersion.unmarked(LearnerRecord.quiet_parse(result.text))
			main.refuse("That file is not a valid learner record." if wrong_version.is_empty() else wrong_version)
		show_cohort_view())


## #143/#144: the instructor's cohort. Reads this learner's record plus any exported records dropped in user://cohort/.
## Which attempt counts (latest, best, first) is chosen on screen and always shown; the course rule is a proposal.
var cohort_policy: String="latest"
const COHORT_PAGE=50 ## learners shown at a time: a thousand took seconds to lay out, and their buttons could not be walked by keyboard
var cohort_from: int=0

## This learner's record first, then every valid record in user://cohort/.
func cohort_records() -> Array:
	var own=LearnerRecord.new()
	own.load_record()
	var records: Array=[own.data]
	DirAccess.make_dir_recursive_absolute("user://cohort")
	for f in DirAccess.get_files_at("user://cohort"):
		var parsed=LearnerRecord.quiet_parse(FileAccess.get_file_as_string("user://cohort/"+f))
		if parsed is Dictionary and LearnerRecord.validate(parsed).is_empty(): records.append(parsed)
	return records

func show_cohort_view() -> void:
	clear_report_links()
	main.session_panels.set_report_style("COHORT VIEW")
	var records: Array=cohort_records()
	var view: Dictionary=CohortView.cohort(records,cohort_policy)
	var rule: Dictionary=CohortView.load_rule()
	var lines: Array[String]=[L.t("Instructor view. Import each learner's exported record below."),
		L.f("Counting the %s assessed attempt per learner and case; unassessed attempts are shown but never counted as zero.",L.t(cohort_policy)),""]
	# A large class is shown by name, a part at a time. What is said of the whole class still counts everybody.
	var by_id:={} # one link per learner, however many times their file is read
	for r in records: if not r.attempts.is_empty() or not by_id.has(r.learner_id): by_id[r.learner_id]=r
	var people: Array=by_id.values()
	if cohort_from>=people.size(): cohort_from=0
	var parts: Array=[]
	if people.size()>COHORT_PAGE:
		people.sort_custom(func(a,b): return (a.display_name+a.learner_id).naturalnocasecmp_to(b.display_name+b.learner_id)<0)
		var part_name=func(start: int) -> String: return L.f("Learners %d to %d of %d",[start+1,mini(start+COHORT_PAGE,by_id.size()),by_id.size()])
		lines.append(part_name.call(cohort_from))
		for start in [cohort_from-COHORT_PAGE,cohort_from+COHORT_PAGE]: if start>=0 and start<people.size(): parts.append([part_name.call(start),start])
		people=people.slice(cohort_from,cohort_from+COHORT_PAGE)
	var on_page:={}
	for r in people: on_page[r.learner_id]=true
	for row in view.rows:
		if not on_page.has(row.learner_id): continue
		var shown: Array=[row.first,row.latest,row.best].map(func(v): return L.t("not assessed") if v==null else "%d/100" % int(v))
		lines.append(L.f("%s · %s: %s (first %s, latest %s, best %s; %d attempts)",[row.name if not row.name.is_empty() else row.learner_id.left(6),row.case,
			L.t("not assessed") if row.score==null else "%d/100" % int(row.score),shown[0],shown[1],shown[2],row.attempts]))
	for c in view.by_case:
		var s: Dictionary=view.by_case[c]
		lines.append(L.f("%s: mean %s, coverage %d of %d learners",[c,"-" if s.mean==null else "%.1f" % s.mean,s.assessed,s.learners]))
	for period in CohortView.by_period(view): lines.append(L.f("%s: mean %.1f over %d scored cases",[period,CohortView.by_period(view)[period].mean,CohortView.by_period(view)[period].n]))
	lines.append("\n"+L.t("DRAFT pass levels: each learner's best attempt counts. The mean of a level's cases must reach the mark, no case may be below the case floor, and each case must be completed and assessed."))
	var passed: Array=[] # [record, level] for every certificate on offer
	var offered:={}
	for level in rule.get("levels",{}):
		var needed: Dictionary=CohortView.level_rule(rule,level)
		lines.append(L.f("%s: at least %d/100 on average, no case below %d, on %s",[L.t(str(level).capitalize()),int(needed.min_score),int(needed.case_floor),", ".join(needed.mandatory_cases.map(func(name): return L.t(name)))]))
		for r in records:
			if not on_page.has(r.learner_id): continue
			var verdict: Dictionary=CohortView.evaluate(r,needed)
			var who: String=r.display_name if not r.display_name.is_empty() else r.learner_id.left(6)
			lines.append("  %s: %s %s" % [who,L.t("passes") if verdict.passes else L.t("does not pass"),"; ".join(verdict.reasons.map(func(reason): return L.dynamic(reason)))])
			if verdict.passes and not offered.has(r.learner_id+level):
				offered[r.learner_id+level]=true
				passed.append([r,level,verdict.mean,who])
	lines.append(L.t("A certificate here is provisional and is not an accreditation; the pass marks need course-owner agreement."))
	for p in CohortView.POLICIES:
		var policy: String=p
		report_link(L.f("Count the %s attempt",L.t(policy)),func():
			cohort_policy=policy
			show_cohort_view())
	report_link(L.t("Import a learner record"),import_cohort_record)
	report_link(L.t("Read a folder of learner records"),func(): ClassFolderUi.choose(main,cohort_policy,show_cohort_view))
	report_link(L.t("Follow-up some weeks later"),func(): TrialUi.show_follow_up(main,records,show_cohort_view))
	report_link(L.t("Results by group"),func(): TrialUi.show_groups(main,records,cohort_policy,TrialUi.QUESTIONS[0][0],show_cohort_view))
	report_link(L.t("Wrong ideas that learners share"),func(): TrainerTools.show_ideas(main,records,show_cohort_view))
	report_link(L.t("Team results (class comparison)"),show_team_results)
	report_link(L.t("Hazard training report"),func(): HazardReportUi.show(main,records,show_cohort_view))
	for part in parts:
		var start: int=part[1]
		report_link(part[0],func():
			cohort_from=start
			show_cohort_view())
	for row in passed:
		var entry: Array=row
		report_link(L.f("Certificate for %s: %s",[entry[3],L.t(str(entry[1]).capitalize())]),func(): show_certificate(entry[0],entry[1],entry[2]))
	for r in people:
		if r.attempts.is_empty(): continue
		var learner: Dictionary=r
		report_link(L.f("Completion record for %s",r.display_name if not r.display_name.is_empty() else r.learner_id.left(6)),func(): show_completion_record(learner,show_cohort_view))
	if main.model.shift_ended(): report_link("Back to shift results",show_report)
	main.report_text.text="
".join(lines)
	open_detail_report()


## #144: the provisional certificate for a level a learner passed, shown as text and saved as a printable page.
func show_certificate(record: Dictionary, level: String, mean: float) -> void:
	clear_report_links()
	main.session_panels.set_report_style("CERTIFICATE")
	var page: Dictionary=LearnerRecord.certificate(record,level.capitalize(),mean,CohortView.level_rule(CohortView.load_rule(),level))
	report_link(L.t("Save printable page"),func():
		DocumentExchange.save_text(main,"certificate_%s_%s.html" % [level,str(record.learner_id).left(6).validate_filename()],page.html,func(outcome: Dictionary):
			main.set_status(outcome.get("error",L.t("Certificate saved. Open it in a browser to print.")))))
	report_link(L.t("Back"),show_cohort_view)
	main.report_text.text=page.text
	open_detail_report()


## #77: the one-page completion record, shown as text and saved as a printable page.
func show_completion_record(record: Dictionary, back: Callable) -> void:
	clear_report_links()
	main.session_panels.set_report_style("COMPLETION RECORD")
	var page: Dictionary=LearnerRecord.completion_record(record)
	report_link(L.t("Save printable page"),func():
		DocumentExchange.save_text(main,"completion_record_%s.html" % str(record.learner_id).left(6).validate_filename(),page.html,func(outcome: Dictionary):
			main.set_status(outcome.get("error",L.t("Completion record saved. Open it in a browser to print.")))))
	report_link(L.t("Back"),back)
	main.report_text.text=page.text
	open_detail_report()


## #66: the class comparison. Each file is a team's own comparison export, kept with the name the trainer typed.
const TEAM_DIR="user://class_results"
var teams_ranked: bool=false

func team_results() -> Array:
	var results: Array=[]
	DirAccess.make_dir_recursive_absolute(TEAM_DIR)
	for f in DirAccess.get_files_at(TEAM_DIR):
		var stored=LearnerRecord.quiet_parse(FileAccess.get_file_as_string(TEAM_DIR+"/"+f))
		if not stored is Dictionary or not stored.get("team") is String or not stored.get("export") is String: continue
		var result: Dictionary=CohortView.team_result(stored.export)
		if result.has("error"): continue
		result.merge({"team":stored.team,"file":f})
		results.append(result)
	return results

## #1750: the results the trainer imported for the case that is open, at the same minute.
func teams_of_case() -> Array:
	return team_results().filter(func(row): return main.model.is_workplace() and row.case==str(main.model.s.workplace.name) and row.horizon==[main.model.shift_start(),int(main.model.s.minute)])

## "" when stored, else why the file was refused.
func add_team_result(team: String, text: String) -> String:
	if team.strip_edges().is_empty(): return "Type a team name."
	var result: Dictionary=CohortView.team_result(text)
	if result.has("error"): return result.error
	result.team=team.strip_edges()
	var problem: String=CohortView.team_problem(team_results(),result)
	if not problem.is_empty(): return problem
	return DocumentExchange.write_text(TEAM_DIR+"/"+result.team.sha256_text()+".json",JSON.stringify({"team":result.team,"export":text})).get("error","")

func import_team_result() -> void:
	DocumentExchange.open_json(main,CohortView.GhostVariants.MAX_BYTES,func(file: Dictionary):
		if file.has("error"):
			main.set_status(file.error)
			return
		var dialog=ConfirmationDialog.new()
		dialog.name="TeamName"
		dialog.title=L.t("Team name")
		var field=LineEdit.new()
		field.name="Name"
		field.max_length=LearnerRecord.NAME_MAX
		field.accessibility_name=L.t("Team name")
		dialog.add_child(field)
		dialog.register_text_enter(field)
		dialog.confirmed.connect(func():
			var problem: String=add_team_result(field.text,file.text)
			main.answer(problem,L.t("Team result added."))
			dialog.queue_free()
			show_team_results())
		popup_work_dialog(dialog))

func show_team_results() -> void:
	clear_report_links()
	main.session_panels.set_report_style("TEAM RESULTS")
	var rows: Array=CohortView.team_table(team_results(),teams_ranked)
	var lines: Array[String]=[L.t("Import each team's result file from the same case at the same minute."),
		L.t("Ranked by on-time orders. Safety, quality and cash are not part of the rank.") if teams_ranked else L.t("Teams are listed by name, not ranked.")]
	if not rows.is_empty(): lines.append(L.f("%s, minute %d to %d",[rows[0].case,rows[0].horizon[0],rows[0].horizon[1]]))
	for row in rows:
		lines.append("")
		lines.append(("%d. " % row.rank if teams_ranked else "")+row.team)
		lines.append(L.f("On time: %d of %d due (%s) · %d delivered · cash %s",[row.on_time,row.due,"-" if row.attainment==null else "%d%%" % roundi(row.attainment),row.delivered,L.money(row.cash)]))
		lines.append(L.f("Safety incidents: %d · first-pass quality: %d of %d",[row.safety,row.first_passes,row.first_checks]))
		lines.append(L.f("Changed from Ghost: %s","; ".join(row.decisions) if not row.decisions.is_empty() else L.t("nothing")))
	report_link(L.t("Import a team result"),import_team_result)
	if rows.size()>1: report_link(L.t("Three moments to talk about"),func(): main.debrief_board.open_class(rows,show_team_results))
	report_link(L.t("Show names only, no ranking") if teams_ranked else L.t("Rank by on-time orders"),func():
		teams_ranked=not teams_ranked
		show_team_results())
	for row in rows:
		var file: String=row.file
		report_link(L.f("Remove %s",row.team),func():
			DirAccess.remove_absolute(TEAM_DIR+"/"+file)
			show_team_results())
	report_link(L.t("Back"),show_cohort_view)
	main.report_text.text="\n".join(lines)
	open_detail_report()


## #146: the four tracks over existing cases, in prerequisite order. A case in several tracks is listed in each but is one case.
func show_curriculum(track: String="") -> void:
	clear_report_links()
	main.session_panels.set_report_style("CURRICULUM TRACKS")
	var cat: Dictionary=Curriculum.load_catalogue()
	var problem: String=Curriculum.problem(cat)
	var lines: Array[String]=[L.t("Proposed pathways through existing cases. Objectives are things you can see in a run; none is a certified competency.")]
	if not problem.is_empty(): lines.append(problem)
	else:
		for t in cat.tracks:
			var name: String=t
			report_link(L.f("Show %s track",L.t(name.capitalize())),func(): show_curriculum(name))
		for t in cat.tracks:
			if not track.is_empty() and t!=track: continue
			lines.append("\n"+L.t(str(t).capitalize()))
			for c in Curriculum.track_cases(cat,t):
				lines.append("%s (v%d%s)" % [L.t(Curriculum.case_name(c.scenario)),int(c.version),"" if c.primary_track==t else ", "+L.f("primary in %s",L.t(str(c.primary_track).capitalize()))])
				for o in c.objectives: lines.append("  - "+L.t(o))
	report_link("Back to shift results",show_report)
	main.report_text.text="\n".join(lines)
	open_detail_report()


## #149: fit and holdout error, shown apart. Uses the learner's own user://calibration.json when present, otherwise the
## synthetic reference fixture, which says so. No tolerance is applied: acceptance is the client's decision.
func show_calibration() -> void:
	clear_report_links()
	main.session_panels.set_report_style("CALIBRATION FIT")
	var own: bool=FileAccess.file_exists("user://calibration.json")
	var parsed=LearnerRecord.quiet_parse(FileAccess.get_file_as_string("user://calibration.json")) if own else CalibrationFit.load_reference()
	var result: Dictionary=CalibrationFit.report(parsed if parsed is Dictionary else {})
	var lines: Array[String]=[L.t("Output fit against measured observations of equal windows. Error is simulation minus observation.")]
	lines.append(L.t("Your measured data (user data calibration file)") if own else L.t("Synthetic reference fixture, not factory measurements"))
	if result.has("error"): lines.append(result.error)
	else:
		for s in CalibrationFit.SPLITS:
			var st=result[s]
			lines.append(L.f("%s: no observations",s) if st==null else L.f("%s: n %d, mean absolute error %.2f, bias %.2f, RMSE %.2f, missing %d",[s,st.n,st.mae,st.bias,st.rmse,st.missing]))
		if not result.independent: lines.append(L.t("Fit and holdout share an observation window: the holdout is not independent."))
		lines.append(L.t("Zero bias does not establish accuracy. Tolerance is a client decision, so none is applied."))
	report_link("Back to shift results",show_report)
	main.report_text.text="
".join(lines)
	open_detail_report()


## #147: facilitator notes one case at a time: objective, what to watch for, discussion questions and a worked answer.
func show_teaching_notes() -> void:
	clear_report_links()
	main.session_panels.set_report_style("TEACHING NOTES")
	var lines: Array[String]=[L.t("Facilitator notes for each case. They guide a debrief; they are not scores.")]
	for f in TeachingNotes.case_files():
		var notes: Dictionary=TeachingNotes.load_notes(f)
		if not TeachingNotes.problem(f,notes).is_empty() or not TeachingNotes.case_problem(f,notes).is_empty(): continue
		lines.append("
"+L.t(notes.title))
		for key in TeachingNotes.case_keys(f):
			var entry: Dictionary=notes.cases[key]
			lines.append("
"+L.t(key.trim_suffix(".json").capitalize()))
			lines.append(L.f("Objective: %s",L.t(entry.objective)))
			lines.append(L.f("Watch for: %s",L.t(entry.watch_for)))
			for question in entry.questions: lines.append("· "+L.t(question))
			lines.append(L.t("Example answer: %s") % L.t(entry.example_answer)) # a case counts its own minutes
	report_link("Learner record and teaching notes",show_learner_record)
	report_link("Back to shift results",show_report)
	main.report_text.text="
".join(lines)
	open_detail_report()


## HF-32: what a Sandbox comparison assumes, and the settings this run started from.
func show_sandbox_assumptions() -> void:
	clear_report_links()
	main.session_panels.set_report_style("ASSUMPTIONS")
	var lines: Array[String]=["ASSUMPTIONS · what every comparison here takes as given",""]
	for line in SandboxReplay.assumptions(main.model): lines.append("· "+L.t(line))
	lines.append("")
	lines.append(L.t("This run started from"))
	for line in SandboxReplay.settings(main.opening_shift): lines.append("· "+L.dynamic(line))
	report_link("Replay from the opening with one decision changed",show_sandbox_decisions)
	report_link("Back to shift results",show_report)
	main.report_text.text="\n".join(lines)
	open_detail_report()

## HF-32: choose one decision to change, then replay the opening with and without it.
func show_sandbox_decisions() -> void:
	clear_report_links()
	main.session_panels.set_report_style("REPLAY")
	var minutes: int=maxi(SandboxReplay.MIN_MINUTES,int(main.model.s.minute)-int(main.opening_shift.get("minute",0)))
	main.report_text.text=L.f("Change one decision and replay the opening for %dm. Everything else stays as it started.",minutes)
	for decision in SandboxReplay.decisions(main.opening_shift):
		report_link(L.dynamic(decision.label),func():
			clear_report_links()
			main.report_text.text="\n".join(SandboxReplay.lines(SandboxReplay.compare(main.opening_shift,decision,minutes)))
			report_link("Change a different decision",show_sandbox_decisions)
			report_link("Assumptions behind this trade-off",show_sandbox_assumptions)
			report_link("Back to shift results",show_report))
	report_link("Back to shift results",show_report)
	open_detail_report()


func replay_rush_with_absence() -> void:
	var source=JSON.parse_string(FileAccess.get_file_as_string("res://Training/rush-order.json"))
	source.workers[3].incident_absences[0][1]+=10
	var error=main.start_workplace_case(JSON.stringify(source))
	if error.is_empty(): main.set_status("Replay: Sam is away until 09:40, ten minutes longer. Both plans use this absence.")
	else: main.refuse(error)


func append_campaign_results(lines: Array[String]) -> void:
	var business: Dictionary=main.model.s.business
	var complete: bool=main.model.business_goal_met()
	var chapter: String=Model.SECTORS[business.sector]
	lines.push_front(L.f("%s · Shift %d\nCustomer promise: %d orders on time this shift · target %d",[
		L.t(chapter),business.shift,main.model.on_time(),main.model.delivery_target()]))
	var brief=Model.Chapters.brief(main.model)
	if not brief.is_empty():
		var result=Model.Chapters.result(main.model)
		lines.append("%s · %s\n%s\nOptional: %s" % [
			brief.title,"Mastered" if result.mastered else ("Complete" if result.complete else "Commitment missed"),
			brief.commitment,brief.mastery])
		if not result.mastery_evidence.is_empty(): lines.append(result.mastery_evidence)
		if result.complete and not result.responsibility_met:
			lines.append(L.t(Model.Chapters.UNEVIDENCED)+"\n"+L.dynamic(str(result.responsibility_evidence)))
		for row in Model.Chapters.programme(main.model):
			if row.shown==main.model.s.business.shift: lines.append(L.f("Programme: %s is now shown.",L.t(row.title)))
			elif row.current: lines.append(L.f("Programme: %s is not shown yet. Review campaign progress for what is missing.",L.t(row.title)))
		report_link("Review chapter order",func(): inspect_order(brief.primary_id))
	var recovery: String=main.model.campaign_cash_blocker()
	if not recovery.is_empty():
		append_campaign_cash_recovery(lines,recovery)
		return
	if complete:
		var clean: bool=Model.HarmCheck.paid(main.model).is_empty()
		if clean: main.session_panels.district_award()
		lines.push_front(L.t("The district contract is kept. The factory can continue taking orders.") if not clean else "DISTRICT CONTRACT FULFILLED\nYour crew delivered the industrial equipment commitment. The factory can continue taking orders.")
		var history: Array=business.get("history",[])
		for prior in history:
			lines.append(L.f("Shift %d · %s · %d on time · %s closing cash",[
				prior.shift,L.t(Model.SECTORS[prior.sector]),prior.on_time,L.money(int(prior.cash))]))
		preload("res://game/ui/programme_ui.gd").final_link(main)
		CampaignProgressUI.next_site_link(main)
		report_link("See how the campaign ended",func(): CampaignProgressUI.show_ending(main))
		report_link("Return to title",main.shell.open_title)
	elif business.project>0:
		var blocker: String=main.model.commissioning_blocker()
		lines.append("Expansion · %d qualifying shifts left. %s" % [
			business.project,"Commissioning checks ready." if blocker.is_empty() else blocker])
	elif business.sector<Model.SECTORS.size()-1:
		lines.append("Next sector: "+Model.SECTORS[business.sector+1]+". Fund expansion from Business when trust and cash allow.")
	lines.append_array(CampaignProgressUI.ambition_lines(main.model))
	var proceed=report_link("Continue to next shift",func(): start_next_shift(true))
	next_shift_link=proceed
	report_navigation_link("Review campaign progress",show_report,func(): CampaignProgressUI.show_board(main))


const IDLE_CASH=15000 ## above every opening balance (START_CASH plus the easiest cushion)

## G-102: a shift that cannot start one order is asked about first. `from_report`: the report comes back when nothing starts.
func start_next_shift(from_report: bool=false) -> void:
	var go=func():
		main.report_panel.hide()
		main.business_action("next_business_shift")
		if from_report and main.model.shift_ended(): main.report_panel.show()
	var none: Array=Insights.shortages(main.model).get("none",[])
	if none.is_empty():
		go.call()
		return
	var dialog=ConfirmationDialog.new()
	dialog.name="StartWithoutStock"
	dialog.title=L.t("Start without material?")
	dialog.dialog_text=L.f("You have no %s, and none is on its way. The orders that need it cannot start, and your crew is paid to wait.",", ".join(none))
	dialog.dialog_autowrap=true
	dialog.ok_button_text=L.t("Order it now")
	dialog.cancel_button_text=L.t("Start anyway")
	main.add_child(dialog)
	dialog.confirmed.connect(func():
		dialog.queue_free()
		main.inspector_history.push(main,show_report,null)
		main.hud_panels.open_inventory())
	# Closing the window is no answer; only the button starts the shift.
	dialog.get_cancel_button().pressed.connect(func():
		dialog.hide() # the new shift may open a window of its own, such as a goodbye
		go.call())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(520,220))


func append_campaign_cash_recovery(lines: Array[String], recovery: String) -> void:
	if recovery=="closed":
		lines.push_front(L.t("THE BUSINESS HAS FAILED")+"\n"+L.f("The shift ended with cash %s below zero, and on %s nobody lends you more. This campaign cannot go on from here.",[L.money_cents(absf(main.model.s.cash)),L.t(Model.DIFFICULTIES[2])])
			+"\n"+L.t("Replay this shift with another plan, load an earlier save, or start a new campaign."))
	else: lines.push_front(L.f("CASH SHORTFALL / %s below zero",L.money_cents(absf(main.model.s.cash))))
	if recovery=="bridge":
		lines.insert(1,L.f("Request the one-time %s bridge. Surplus cash repays it on later shift advances.",L.money(Model.BRIDGE_AMOUNT)))
		main.session_panels.pin_report_action(report_link("Request emergency bridge",func():
			main.business_action("request_bridge_funding")
			main.save_game(3)
			show_report()
		))
	elif recovery=="recovery":
		# HC-06: Supported and Standard stay recoverable after the bridge; the plan is offered here.
		lines.insert(1,L.t("The one-time bridge is used. Agree a recovery plan to cover the deficit, or replay or load an earlier save."))
		for option in main.model.solvency().options: lines.insert(2,L.dynamic(option))
		var plan_link: Button=report_link(L.t("Agree a recovery plan"),func():
			main.business_action("agree_recovery_plan")
			main.save_game(3)
			show_report()
		)
		plan_link.tooltip_text=L.t("The lender covers the deficit plus a reserve, repaid from surplus cash at shift close. Customer trust drops by 1.")
		main.session_panels.pin_report_action(plan_link)
	if not main.opening_shift.is_empty():
		var again: Button=report_link("Replay from shift opening",func(): main.workshop_guide.confirm_launch("Replay the same starting conditions?",main.restart))
		if recovery=="closed": main.session_panels.pin_report_action(again)
	report_link("Load an earlier save",func(): main.open_save_panel(false))
	if recovery=="closed": report_link("Start a new campaign",main.shell.open_campaign)
	report_link("Return to title",main.shell.open_title)


## Records, exports and reference pages: useful, but not what a player needs first, so they fold away together.
const ALL_FIGURES="All figures of this shift"
const REPORT_TOOLS=[ALL_FIGURES,"Improvement projects","Debrief board","Compare material routes","Save team result file","Save one-page debrief","Record layout debrief",
	"Review chapter order","Review campaign progress","Learner record and teaching notes","Open shift event log","How these numbers are worked out"]
var report_tools_open: bool=false

## G-200: a finished shift with a main button folds everything else, except links marked "lead": the ways on.
func fold_tools() -> void:
	var led: bool=main.session_ended() and (main.session_panels.primary_action.visible or main.report_replay.visible) and main.model.campaign_cash_blocker().is_empty()
	var tools: Array=main.report_links.get_children().filter(func(link): return link is Button and not link.has_meta("lead") and \
		(led and link.visible or REPORT_TOOLS.any(func(name): return link.text in [name,L.t(name)])))
	if tools.size()<2: return
	var toggle: Button=report_link(L.f("More (%d)",[tools.size()]),func(): pass)
	toggle.name="MoreTools"
	toggle.set_meta("navigates",true)
	var show_tools=func():
		for tool in tools: tool.visible=report_tools_open
		toggle.text=L.t("Show less") if report_tools_open else L.f("More (%d)",[tools.size()])
	toggle.pressed.connect(func():
		report_tools_open=not report_tools_open
		show_tools.call()
		main.session_panels.layout_report_links())
	for tool in tools:
		main.report_links.move_child(tool,-1)
		tool.pressed.connect(func(): report_tools_open=true) # so Back returns to a tool that is still on the page
	show_tools.call()

## Where a finished teaching shift leads: First Shift, The Rush Order, then the player's own shop. {} when there is no next step.
## `earned` is true once the shift's own goal is met, so a missed goal still puts Replay first.
func onward() -> Dictionary:
	if not main.session_ended() or main.has_node("WorkshopSession"): return {}
	if is_rush_workshop():
		var rush: Dictionary=main.model.s.jobs[0]
		return {"label":"Next: run your own shop","earned":rush.finished>=0 and rush.finished<=rush.due,"go":func():
			main.shell.campaign_selection=1
			main.shell.open_campaign()}
	if main.model.s.get("workshop_guide",{}).get("kind","")!="first_shift" or main.model.s.has("business"): return {}
	# Who took the extra order has earned it with as many promises kept as the shift began with.
	return {"label":"Next: The Rush Order","earned":main.model.on_time()>0 and int(Insights.attempt(main.model).late)<=main.shell.extra_orders() and main.model.open_orders()==0,"go":func():
		main.shell.confirm_discard(L.t("Start The Rush Order?"),func():
			main.shell.campaign_selection=3
			main.shell.launch_campaign_selection(),
			L.t(main.shell.RUSH_BRIEF)+"\n\n"+L.t("It replaces the shift on screen. This result stays in your learner record."))}

## "Continue to next shift" on the report being built, or null when the campaign cannot go on.
var next_shift_link: Button

func show_report() -> void:
	clear_report_links()
	next_shift_link=null
	if main.session_ended() and not main.has_node("WorkshopSession"): LiveExercise.show_team(main.model.s) # #1569: a saved exercise opened without its session is reviewed here
	main.session_panels.set_report_style("SHIFT REPORT")
	main.session_panels.set_report_totals(main.model.on_time(),main.model.s.late,main.model.open_orders())
	main.product_panel.hide()
	main.experiment_panel.hide()
	main.running=false
	main.help_panel.hide()
	main.business_panel.hide()
	main.inventory_panel.hide()
	var friday: bool=main.model.s.get("friday",false)
	var title=Model.SECTORS[main.model.s.business.sector] if main.model.s.has("business") else ("FRIDAY RUSH" if friday else "FIRST SHIFT")
	if main.model.is_workplace(): title=L.t(main.model.s.workplace.name)
	var outcome="Progress"
	var harm: Array=Model.HarmCheck.paid(main.model) if main.session_ended() else []
	if main.model.shift_ended():
		var met: bool=friday and main.model.rush_met() and main.model.on_time()>=Model.FRIDAY_ON_TIME_TARGET and main.model.s.cash>=Model.FRIDAY_CASH_TARGET
		outcome=("Targets met" if met else "Targets missed") if friday else "Shift complete"
		if main.model.business_goal_met(): outcome="Campaign goal reached"
		if not harm.is_empty() and outcome in ["Targets met","Campaign goal reached"]: outcome="Targets met, but not a win" # #1633
	var lines: Array[String]=[
		"%s  /  %s  /  %dm" % [title,outcome,main.model.s.minute],
		L.f("%s cash   •   %d tiles walked",[L.money(int(main.model.s.cash)),main.model.s.travel]),
		L.f("%s · %s",[L.date_label(main.model.calendar_snapshot()),L.clock_time(int(main.model.calendar_snapshot().hour),int(main.model.calendar_snapshot().minute))])
	]
	if main.model.s.get("workplace",{}).has("seeded_challenge") and main.model.shift_ended():
		var result: Dictionary=SeededChallenge.record(main.model)
		lines.append(result.get("error","Seed %d result recorded in local rankings." % main.model.s.workplace.seeded_challenge.seed))
	var weekly: bool=main.model.shift_ended() and WeeklyUi.Weekly.of_state(main.model.s)>0
	if weekly: lines.append(WeeklyUi.finish(main))
	var raced: bool=main.model.shift_ended() and not weekly and not CrewRaceUi.Race.mark(main.model.s).is_empty()
	if raced: lines.append(CrewRaceUi.finish(main))
	main.inventory_surface.sync()
	lines.append_array(main.inventory_surface.pick_result_lines())
	lines.append_array(main.inventory_surface.reorder_result_lines())
	if main.model.s.has("shipping"):
		lines.append("Outbound staging: %d of %d slots" % [Model.Shipping.staging_used(main.model),main.model.s.shipping.staging_slots])
		report_navigation_link("Inspect packing and shipping",show_report,show_shipping)
	if main.model.s.has("safety_incidents"): report_navigation_link("Review safety incidents",show_report,show_safety_incidents)
	# Prioritise open customer commitments, then the most delayed delivered job.
	var focus: Dictionary={}
	for job in main.model.s.jobs:
		if job.has("component_for"): continue
		if job.status!="Delivered":
			if focus.is_empty() or focus.status=="Delivered" or job.due<focus.due: focus=job
		elif job.finished>job.due and (focus.is_empty() or (focus.status=="Delivered" and job.finished-job.due>focus.finished-focus.due)):
			focus=job
	if not focus.is_empty():
		var id: int=focus.id
		var remaining: int=int(focus.due)-int(main.model.s.minute)
		var caption=L.f("Due in %s",L.duration(remaining)) if remaining>=0 else L.f("Overdue by %s",L.duration(-remaining))
		if focus.status=="Delivered": caption=L.t("Late")+"  +"+L.duration(int(focus.finished-focus.due))
		report_navigation_link("#%02d   "%(id+1)+L.job(focus.name)+"   /   "+caption,show_report,func(): inspect_order(id))
		main.report_links.get_child(-1).theme_type_variation="AccentButton"
	report_navigation_link("Improvement projects",show_report,func(): ProjectPanel.show(self,func(): return main.model))
	if main.ghost!=null and main.ghost.s.minute==main.model.s.minute:
		report_navigation_link("Debrief board",show_report,func(): main.debrief_board.open())
		report_navigation_link("Compare material routes",show_report,func(): main.layout_routes.open())
		report_link(L.t("Save team result file"),func():
			DocumentExchange.save_json(main,"team_result.json",CohortView.team_export(main.model,main.ghost),func(outcome: Dictionary):
				main.set_status(outcome.get("error",L.t("Team result file saved.")))))
	report_link(L.t("Save one-page debrief"),func(): main.debrief_board.export_page())
	var opening: String=lines[0]
	var chapter=Model.Chapters.brief(main.model)
	if not chapter.is_empty() and not main.model.shift_ended():
		lines.append("%s\n%s\n%s\nOptional mastery · %s" % [chapter.title,chapter.description,chapter.commitment,chapter.mastery])
	lines.append(Model.FlowMetrics.describe(main.model))
	if ScenarioStarsUi.Stars.finished(main.model): lines.append(ScenarioStarsUi.summary(main.model))
	var adoption: Dictionary=main.model.s.get("plan_adoption",{})
	if not adoption.is_empty():
		lines.append("Adopted plan %s at minute %d · review at minute %d" % [adoption.name,adoption.minute,adoption.review_at])
		if adoption.has("observed_on_time"):
			lines.append(L.f("Follow-up: %d on time and %s cash. Trial forecast: %d on time and %s cash.",[
				adoption.observed_on_time,L.money(int(adoption.observed_cash)),adoption.expected_on_time,L.money(int(adoption.expected_cash))]))
	if friday:
		var rush=main.model.s.jobs[Model.RUSH_ORDER]
		var result: String="Open" if rush.finished<0 else "%dm (%s)" % [rush.finished,"on time" if main.model.rush_met() else "late"]
		lines.append(L.f("Rush: %s   •   %d sent to rework   •   %s spent on changes",[result,main.model.s.rework,L.money(int(main.model.s.interventions))]))
	for station in main.model.s.stations:
		var improvement: String=main.model.quick_setup_summary(station)
		if not improvement.is_empty(): lines.append(main.model.station_name(station)+" tooling review\n"+improvement)
	if main.model.s.has("business"):
		lines.append("%d batches sent to rework.%s" % [main.model.s.business.defects," Open Business to advance." if not main.model.is_workplace() else ""])
	if main.model.has_method("finance_summary"):
		var finance: String=main.model.call("finance_summary")
		if not finance.is_empty(): lines.append(finance)
	var customer_results: String=main.model.customer_delivery_summary()
	if not customer_results.is_empty(): lines.append(L.t("Customer delivery history")+"\n"+L.dynamic(customer_results))
	var quality: Dictionary=main.model.quality_metrics()
	if quality.first_checks>0:
		lines.append("First-pass quality: %d/%d   •   Rework processing: %s" % [quality.first_passes,quality.first_checks,L.duration(int(quality.rework_minutes))])
	if main.model.s.has("business"):
		if main.model.s.has("supply"):
			lines.append(L.f("Stock: %s   •   %s total purchasing",[" / ".join(main.model.s.supply.stock.map(func(units): return str(units))),L.money(int(main.model.s.supply.spend))]))
			if main.model.s.supply.has("receiving"):
				var receiving: Dictionary=main.model.s.supply.receiving
				var queued: Array=main.model.s.supply.incoming.filter(func(delivery): return delivery.arrival<=main.model.s.minute)
				lines.append("Receiving · %d checked in · %d at dock · %d waiting outside" % [
					receiving.receipts.size(),int(not receiving.dock.is_empty()),queued.size()])
				report_link("Inspect receiving activity",show_receiving)
		var sold: Array=Model.SlowChange.report_counts(main.model) # #1604: the ordinary line that carries the weak sign, without a word about it
		if not sold.is_empty(): lines.append(L.f("Orders this shift: %s",[", ".join(sold.map(func(row): return "%d × %s" % [row[1],L.job(row[0])]))]))
		var history: Array=main.model.s.business.get("history",[])
		if not history.is_empty():
			var last: Dictionary=history[0]
			lines.append(L.f("Previous shift: %d on time, %d shipped, %s cash.",[last.on_time,last.shipped,L.money(int(last.cash))]))
	if main.ghost!=null and main.ghost.s.minute==main.model.s.minute and not main.ghost.s.stations.is_empty():
		var baseline_quality: Dictionary=main.ghost.quality_metrics()
		if baseline_quality.first_checks>0:
			lines.append("Ghost quality: %d/%d first pass   •   %s rework" % [baseline_quality.first_passes,baseline_quality.first_checks,L.duration(int(baseline_quality.rework_minutes))])
		lines.append(L.f("Against Ghost at %dm: %+d on time, %+d tiles, %s cash",[main.model.s.minute,main.model.on_time()-main.ghost.on_time(),main.model.s.travel-main.ghost.s.travel,L.signed_money(int(main.model.s.cash-main.ghost.s.cash))]))
		if main.model.s.has("business"):
			lines.append("Rework: %d batches vs %d" % [main.model.s.business.defects,main.ghost.s.business.defects])
		if friday:
			lines.append(L.f("Rush on time: %s vs %s   •   Changes: %s vs %s",[L.t("yes") if main.model.rush_met() else L.t("no"),L.t("yes") if main.ghost.rush_met() else L.t("no"),L.money(int(main.model.s.interventions)),L.money(int(main.ghost.s.interventions))]))
	if is_rush_workshop() and main.session_ended(): append_rush_debrief(lines)
	elif main.session_ended() and main.model.is_campaign():
		append_campaign_results(lines)
	if main.model.is_sandbox() and not main.opening_shift.is_empty():
		report_link("Assumptions behind this trade-off",show_sandbox_assumptions)
		report_link("Replay from the opening with one decision changed",show_sandbox_decisions)
	main.shell.record_ghost_review()
	# #1223: the reflection switch, run scoring and teaching notes are for trainers: Settings > Trainer controls, or a running workshop session.
	var trainer: bool=main.shell.settings.get_value("gameplay","trainer_controls",false) or main.has_node("WorkshopSession")
	if trainer and main.model.s.has("workshop_guide") and not main.model.is_sandbox():
		var on: bool=main.model.s.workshop_guide.get("reflection_on",false)
		report_link(L.t("Trainer: reflection prompt is on (turn off)") if on else L.t("Trainer: reflection prompt is off (turn on)"),func():
			Reflection.set_enabled(main.model,not on)
			show_report())
	if Reflection.offered(main.model): report_link(L.t("Write a reflection (optional)"),func(): ReflectionPrompt.open(main.model,main,main.save_game.bind(3),main.set_status,main.workshop_audio.feedback.bind("refuse")))
	if main.model.shift_ended() and main.model.s.has("reflection"): lines.append(L.f("Reflection (minute %d): %s",[int(main.model.s.reflection.minute),main.model.s.reflection.text]))
	main.workshop_guide.append_debrief(lines)
	if main.session_ended():
		record_finished_run()
		if trainer and not recorded_attempt.is_empty(): report_link(L.t("Score this run (process rubric)"),show_run_scoring)
		if trainer and main.model.s.has("supply") and not main.opening_shift.is_empty(): report_navigation_link(L.t("Question the learner aloud"),show_report,func(): OralExamUi.of_shift(main,recorded_attempt))
	report_link("Learner record and teaching notes",show_learner_record)
	if trainer:
		report_link(L.t("Teaching notes by case"),show_teaching_notes)
		SessionDebrief.add_link(main)
	IndustryCampaign.append_report(main,lines)
	PlayerCampaignUi.append_report(main,lines)
	if not ChangeRuleUi.note(main.model).is_empty(): lines.insert(1,ChangeRuleUi.note(main.model)+" "+L.t("This shift is not kept in the learner record."))
	if main.session_ended():
		var changes: Array[Dictionary]=GhostPromiseReview.changed_promises(main.model,main.ghost)
		if not changes.is_empty():
			var count: int=changes.size()
			var first: Dictionary=changes[0]
			lines.insert(1,"%d delivery %s compared with Ghost. Start with %s." % [count,"promise changed" if count==1 else "promises changed",first.name])
			report_navigation_link(L.f("Compare changed delivery promises (%d)",[count]),show_report,func(): GhostPromiseReview.show_review(main))
	if not main.model.s.get("event_history",[]).is_empty(): report_navigation_link("Open shift event log",show_report,show_shift_event_log)
	DecisionFilmUi.add_link(main)
	if Model.ShiftIntent.of_shift(main.model): report_navigation_link("What came of my intent",show_report,func(): main.IntentUi.show(main))
	var practised: Array=ConceptIndex.for_session(main.model)
	if main.session_ended() and not practised.is_empty(): lines.append(L.f("Concepts practised: %s",", ".join(practised)))
	report_navigation_link(L.t("How these numbers are worked out"),show_report,show_arithmetic)
	if not FirstHourWords.kind(main).is_empty(): report_link(ALL_FIGURES,func(): main.report_text.text=main.report_text.get_meta("whole"))
	if main.session_ended() and main.model.is_campaign(): report_navigation_link(L.t("What the desk never saw"),show_report,func(): main.operations_desk.go_and_see.open_evening())
	var head: Array[String]=[Insights.headline(main.model)]
	if main.session_ended() and main.model.is_campaign() and main.model.campaign_cash_blocker().is_empty():
		head.append("\n".join([CampaignProgressUI.trust_line(main.model),CampaignProgressUI.qualifying_line(main.model),CampaignProgressUI.crisis_line(main.model),CampaignProgressUI.finale_line(main.model)]).strip_edges())
		CampaignProgressUI.report_projects(main,head)
		var done: Array=Model.DailyManagement.done_this_shift(main.model)
		if not done.is_empty(): head.append(L.t("DONE FOR YOU")+"\n"+"\n".join(done.map(func(action): return L.f("%s: %s, at %s.",[action.owner,L.dynamic(action.action),main.model.clock_at(int(action.done_at))]))))
		CampaignProgressUI.offer_dilemma(main,head)
	var failed: bool=main.session_ended() and main.model.campaign_cash_blocker()=="closed" # G-104: nothing may point at a next shift
	if main.session_ended() and main.model.is_campaign() and not failed and main.model.s.cash>=IDLE_CASH: # G-091: money that waits is pointed at its uses
		head.append(L.f("You have %s, more than two shifts cost. It can buy a second machine for the slowest step, skills for the crew, or the next project.",L.money(int(main.model.s.cash))))
		report_navigation_link("Open the Capital plan",show_report,main.finance_surface.show_capital)
	var warning: String="" if failed else Insights.before_next_shift(main.model)
	var order_link: Button=null
	if not warning.is_empty():
		head.append(warning)
		report_navigation_link("Order what the next shift needs",show_report,main.hud_panels.open_inventory)
		order_link=main.report_links.get_child(-1)
		order_link.set_meta("lead",true)
	if main.session_ended():
		var prepared: Array=load("res://game/ui/preparation_page.gd").summary(main.model)
		if not prepared.is_empty(): head.append(L.t("PREPARED BEFORE THE SHIFT")+"\n"+"\n".join(prepared))
		head.append(Insights.promises(Insights.attempt(main.model)))
		main.report_replay.visible=not main.model.s.has("business") or not main.opening_shift.is_empty()
	if main.session_ended():
		if harm.is_empty(): head.append(L.t(HarmLines.NOBODY))
		head.append(Insights.lateness(main.model,main.ghost,main.shell.previous_attempt(main.model)))
		head.append("\n".join(ShiftSummary.build(main.model,main.ghost,main.ghost_taken_at)))
		var better: String=Insights.turned_round(main.model)
		if not better.is_empty(): head.push_front(better)
		var recovery: String=Insights.recovery(main.model,main.report_replay.visible,main.opening_shift)
		if not recovery.is_empty(): head.append(recovery)
		if harm.is_empty(): offer_celebration()
	head.append(Insights.comparison(main.model,main.ghost))
	var traded: String=Insights.trade_off(main.model,main.ghost,main.shell.previous_attempt(main.model))
	if not traded.is_empty(): head.append(traded)
	if not main.session_ended(): head.append(Insights.suggestion(main.model))
	load("res://game/ui/lesson_list.gd").add_report_link(main)
	ReplayQuestion.add_link(main)
	# A next shift without materials ships nothing on time, so then ordering is the big button and Continue the first link.
	if next_shift_link!=null: next_shift_link.set_meta("lead",true)
	if next_shift_link!=null and order_link!=null: main.report_links.move_child(next_shift_link,0)
	var build_link: Button=null
	if next_shift_link!=null and not main.missing_stations().is_empty():
		# A finished shift takes no changes to the layout, so the next one opens first.
		build_link=report_link("Next shift: place the missing machines",func():
			main.report_panel.hide()
			main.business_action("next_business_shift")
			if main.model.shift_ended(): main.report_panel.show()
			else: main.open_build_catalogue())
	if next_shift_link!=null: main.session_panels.pin_report_action(build_link if build_link!=null else (order_link if order_link!=null else next_shift_link))
	var step: Dictionary=onward()
	if not step.is_empty() and not main.session_panels.primary_action.visible:
		var step_link: Button=report_link(step.label,step.go)
		step_link.set_meta("lead",true)
		main.report_links.move_child(step_link,0)
		if step.earned: main.session_panels.pin_report_action(step_link)
	if raced: CrewRaceUi.pin_board(main)
	if main.session_ended():
		var ending: Array=PlayerCampaignUi.ending(main)
		if not ending.is_empty(): main.session_panels.shift_verdict(ending[0],ending[1]+"\n"+Insights.verdict(main.model,main.ghost))
		else: main.session_panels.shift_verdict(L.t("THE BUSINESS HAS FAILED") if failed else Insights.verdict(main.model,main.ghost),"" if failed else Insights.cause(main.model))
		var call: String=main.shell.hut_call() # #1714
		if not call.is_empty():
			var heard: Label=main.session_panels.note(main.session_panels.comparison,call,main.UiTheme.BUTTER_TINT)
			heard.name="HutCall"
			main.session_panels.comparison.move_child(heard,0)
		if not failed: ShiftProblemCard.show(main)
		Farewell.report(main)
		preload("res://game/ui/spoke_up_ui.gd").report(main)
		EveningUi.report(main)
		preload("res://game/ui/chances_ui.gd").report(main)
		preload("res://game/ui/pay_ui.gd").report(main)
		HarmLines.report(main)
		if not failed: NaturalStop.report(main)
	fold_tools()
	var not_offered: String=ReplayQuestion.why_not(main)
	if not not_offered.is_empty(): lines.append(not_offered)
	head=ReplayQuestion.report_lines(main)+head
	head.append(L.t("DETAILS"))
	# A special lead (cash shortfall, workshop debrief) stays first; the figures follow it.
	var lead: int=0 if lines[0]==opening else 1
	main.report_text.text="\n\n".join(lines.slice(0,lead)+head+lines.slice(lead))
	if not FirstHourWords.kind(main).is_empty(): # #1711: a new player reads the result first, and the rest on request
		main.report_text.set_meta("whole",main.report_text.text)
		main.report_text.text=FirstHourWords.report(main,lines[0] if lead==1 else "")
		if lead==1 and not main.session_ended() and main.model.s.completed==0: # #1705: a page of zeros above the one line that matters
			main.session_panels.comparison.hide()
			main.session_panels.report_totals.hide()
	main.refresh()
	main.session_panels.open_report()


## #430: the first fulfilled promise gets one short banner. It is text first (so muted and reduced-motion play read the
## same), ends on its own after a few seconds and on any press, and is shown once per player.
func offer_celebration() -> void:
	var settings=main.shell.settings
	if not ShiftSummary.first_promise(main.model,bool(settings.get_value("player","first_promise_seen",false))): return
	settings.set_value("player","first_promise_seen",true)
	settings.save(main.shell.SETTINGS_PATH)
	var banner=report_link(ShiftSummary.celebration_text()+" "+L.t("(press to dismiss)"),func(): pass)
	banner.name="Celebration"
	banner.set_meta("lead",true)
	banner.theme_type_variation="AccentButton"
	banner.icon=main.hud.hud_icon("OnTime",30)
	main.report_links.move_child(banner,0)
	banner.pressed.connect(banner.queue_free)
	# A timer child dies with the banner, so a report rebuilt first leaves no stale callback behind.
	var timer:=Timer.new()
	timer.one_shot=true
	timer.wait_time=5.0
	timer.autostart=true
	timer.timeout.connect(banner.queue_free)
	banner.add_child(timer)
	main.workshop_audio.feedback("confirm")


func show_arithmetic() -> void:
	clear_report_links()
	main.session_panels.set_report_style("HOW THE NUMBERS WORK")
	main.report_text.text=Insights.arithmetic(main.model,main.ghost)
	var shown: Dictionary=Insights.figures(main.model,main.ghost)
	for figure in Explain.FIGURES:
		if shown.has(figure): report_navigation_link(L.f("Ask about: %s",L.t(figure)),show_arithmetic,func(): ask_figure(figure,"what"))
	open_detail_report()


func show_happening() -> void:
	var reading: Dictionary=Insights.happening(main.model)
	clear_report_links()
	main.session_panels.set_report_style("WHAT IS HAPPENING")
	main.report_text.text=reading.text
	var measured: Dictionary=main.inventory_surface.diagnosis()
	if not reading.has("over") and not measured.is_empty() and measured.constraint.cause=="travel": main.report_text.text+="\n"+L.dynamic(measured.constraint.text)
	var signs: Array[Dictionary]=Explain.warnings(main.model)
	if not signs.is_empty():
		main.report_text.text+="\n\n"+L.t("EARLY SIGNS")+"\n"+"\n".join(signs.map(func(found): return found.text))
	var station: int=reading.station
	if station>=0:
		main.selected_station=station
		report_navigation_link(L.f("Inspect %s",L.dynamic(main.model.station_name(main.model.s.stations[station]))),show_happening,func(): investigate("machine",station))
	var job: int=reading.job
	if reading.has("over"): report_navigation_link(L.t("Shift report"),show_happening,main.show_report)
	if job>=0: report_navigation_link(L.t("Inspect the late order" if reading.has("over") else "Inspect the first waiting order"),show_happening,func(): inspect_order(job))
	for found in signs:
		if found.entity.is_empty(): continue
		var entity: String=found.entity
		var index: int=found.index
		report_navigation_link(L.f("Look into: %s",found.text.get_slice(" · ",1)),show_happening,func(): investigate(entity,index))
	open_detail_report()


func show_shift_event_log() -> void:
	clear_report_links()
	main.session_panels.set_report_style("SHIFT EVENT LOG")
	var entries: Array=main.model.s.get("event_history",[]).slice(-45)
	entries.reverse()
	var lines: Array[String]=["Latest recorded activity"]
	var order_links: Array[int]=[]
	var pins: Array=main.model.s.get(RcaEvidence.KEY,[])
	if not pins.is_empty(): report_navigation_link(L.f("Root-cause evidence (%d pinned)",[pins.size()]),show_shift_event_log,show_rca_evidence)
	for entry in entries:
		var id: int=entry.get("order",-1)
		var order_label: String=" · #%02d" % (id+1) if id>=0 else ""
		lines.append("Minute %d%s · %s" % [entry.minute,order_label,entry.text])
		if entry.has("id"):
			var event_id: int=int(entry.id)
			link_pin(entry,event_id)
		if id<0 or id>=main.model.s.jobs.size() or id in order_links: continue
		order_links.append(id)
		report_navigation_link("#%02d %s" % [id+1,L.job(main.model.s.jobs[id].name)],show_shift_event_log,func(): inspect_order(id))
	main.report_text.text="\n".join(lines)
	open_detail_report()


func link_pin(entry: Dictionary, event_id: int) -> void:
	report_link(L.f("Pin as evidence: minute %d, %s",[int(entry.minute),L.dynamic(str(entry.text)).left(40)]),func():
		var order: int=int(entry.get("order",-1))
		var error: String=RcaEvidence.pin(main.model,event_id,"This event explains the delay",order)
		main.answer(error,L.t("Pinned. A hypothesis is a claim; the evidence stays with it even after the log rotates."))
		show_shift_event_log())

## Pinned root-cause evidence, readable after the original log row has rotated away (#115).
func show_rca_evidence() -> void:
	clear_report_links()
	main.session_panels.set_report_style("ROOT-CAUSE EVIDENCE")
	var lines: Array[String]=[L.t("ROOT-CAUSE EVIDENCE · each pin is a hypothesis with the exact event behind it. It is not a proven cause.")]
	var pins: Array=main.model.s.get(RcaEvidence.KEY,[])
	for index in pins.size():
		var row: Dictionary=pins[index]
		var state: Dictionary=RcaEvidence.status(main.model,row)
		lines.append("")
		lines.append(L.f("Hypothesis: %s",[L.dynamic(str(row.hypothesis))]))
		lines.append(L.f("Evidence #%d at minute %d: %s",[int(row.event_id),int(row.minute),L.dynamic(str(row.text))]))
		lines.append(L.t("The original log row is still in the log.") if state.live else L.t("The original log row has rotated out; this is the saved snapshot."))
		if int(row.order)>=0: lines.append(L.f("About order #%02d %s: %s",[int(row.order)+1,L.job(str(row.order_name)),L.t("still on the books") if state.order_exists else L.t("that order no longer exists, so there is nothing to open")]))
		var at: int=index
		if state.order_exists:
			var order: int=int(row.order)
			report_navigation_link(L.f("Open order #%02d",[order+1]),show_rca_evidence,func(): inspect_order(order))
		var ref: String="e%d minute %d: %s" % [int(row.event_id),int(row.minute),str(row.text)]
		var projects: Array=main.model.s.get(ProjectRecord.KEY,[])
		for id in projects.size():
			var project: Dictionary=projects[id]
			if project.method!="a3" or project.closed or project.evidence.any(func(e): return e.ref==ref.left(160).strip_edges()): continue
			report_link(L.f("Add evidence #%d to A3 %d",[int(row.event_id),id+1]),func():
				var error: String=ProjectRecord.link(main.model,id,"event",ref.left(160))
				main.answer(error,L.t("Added to the A3. Its current condition page now lists this event."))
				show_rca_evidence())
		report_link(L.f("Remove pin #%d",[int(row.event_id)]),func():
			RcaEvidence.remove(main.model,at)
			show_rca_evidence())
	if not pins.is_empty() and not main.model.s.get(ProjectRecord.KEY,[]).any(func(p): return p.method=="a3" and not p.closed):
		report_link(L.t("Start an A3 for this evidence"),func():
			main.set_status(L.dynamic(ProjectPanel.start(main.model,"a3")))
			show_rca_evidence())
	if pins.is_empty(): lines.append(L.t("Nothing pinned. Open the shift event log and pin the event behind a hypothesis."))
	main.report_text.text="
".join(lines)
	open_detail_report()
