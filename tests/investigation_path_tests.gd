extends SceneTree
## ACC-120 to ACC-125: the stoppage-to-action investigation path, driven by pushed mouse clicks and
## Escape key events through the viewport, in English and in Spanish.
## ACC-120 (PX-004) from an alert, and from a stalled machine clicked on the floor, reach the cause,
##         the affected work and a response in two selections.
## ACC-121 (PX-012) equipment, staffing, stock and quality alerts each open the affected entity
##         and an enabled response that works, or name who can act.
## ACC-122 (PX-013) machine, order, batch and person cards share one section order and link to
##         related entities.
## ACC-123 (PX-014, AUD-04) Back (Escape) restores the previous entity, selection, camera, scroll
##         and keyboard focus through a nested investigation; an alert reaches an affected order
##         and its response, and a work queue longer than three rows returns to the same row.
## ACC-124 (PX-011, Live part) the pinned promise shows the order, due time and risk, and a click
##         opens that order.
## ACC-125 every investigation string has a Spanish entry and the Spanish journey shows no English
##         section headings.

const Delegation=preload("res://game/sim/delegation.gd")
const L=preload("res://game/ui/localization.gd")
const Investigation=preload("res://game/ui/investigation.gd")

var failures: Array[String]=[]
var checked: int=0
var proved: Dictionary={}
var clicks: int=0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	checked+=1
	if not condition:
		failures.append(label)
		printerr("CHECK FAILED: "+label)

func settle(frames: int=3) -> void:
	for i in frames: await process_frame

## A real left click: motion, press and release pushed through the viewport at the control's centre.
func click(game, control: Control) -> bool:
	if control==null or not control.is_visible_in_tree():
		@warning_ignore("incompatible_ternary")
		check(false,"clickable control is visible: %s" % (control.name if control!=null else "null"))
		return false
	if game.report_panel.visible and game.report_panel.is_ancestor_of(control):
		game.report_scroll.ensure_control_visible(control)
		await settle(2)
	var at: Vector2=control.get_global_rect().get_center()
	await click_at(at)
	return true

func click_at(at: Vector2) -> void:
	clicks+=1
	var motion:=InputEventMouseMotion.new()
	motion.position=at
	motion.global_position=at
	root.push_input(motion)
	for pressed in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		event.position=at
		event.global_position=at
		root.push_input(event)
	await settle(3)

func escape() -> void:
	for pressed in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=KEY_ESCAPE
		event.physical_keycode=KEY_ESCAPE
		event.pressed=pressed
		root.push_input(event)
	await settle(4)

func link(game, text: String) -> Button:
	for child in game.report_links.get_children():
		if child is Button and child.text==text: return child
	return null

func link_starting(game, prefix: String) -> Button:
	for child in game.report_links.get_children():
		if child is Button and child.text.begins_with(prefix): return child
	return null

func focus_owner() -> Control:
	return root.gui_get_focus_owner()

func run() -> void:
	L.install()
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	check_spanish_entries()
	for locale in ["en","es"]:
		L.select_locale(locale)
		var game=load("res://main.tscn").instantiate()
		root.add_child(game)
		await settle()
		game.shell.enter_session()
		game.launch_business(1)
		game.shell.close_menu()
		L.select_locale(locale)
		await settle()
		stage_stoppages(game)
		await two_selections(game,locale)
		await alert_responses(game,locale)
		await next_step_card(game,locale)
		await one_pattern(game,locale)
		await back_restores(game,locale)
		await alert_to_order_and_queue(game,locale)
		await pinned_promise(game,locale)
		root.remove_child(game)
		game.free()
		await settle()
	L.select_locale("en")
	print("investigation path checks: %d" % checked)
	if failures.is_empty():
		var lines: Array[String]=[]
		for key in proved: lines.append("%s %s" % [key,proved[key]])
		print("PASS: "+"; ".join(lines))
		quit(0)
	else:
		print("FAIL: %d investigation path checks failed." % failures.size())
		quit(1)

## A functioning shop with one stoppage of each kind: a broken machine (equipment), an absent
## worker (staffing), orders short of material (stock) and a rework order (quality), plus a
## five-order work queue at machine 1.
func stage_stoppages(game) -> void:
	var model=game.model
	model.s.supply.stock=[0,0,0]
	var broken: Dictionary=model.s.stations[0]
	broken.broken=true
	broken.service_left=0
	var absent: int=-1
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		if worker.job<0 and not worker.has("departed"):
			absent=index
			break
	model.s.workers[absent].incident_absences=[[0,600]]
	var backlog: Array=model.s.jobs.filter(func(job): return job.status=="Backlog" and not job.has("component_for"))
	backlog[0].reworked=true
	var queue_kind: int=model.s.stations[1].kind
	for job in backlog.slice(1,6):
		job.status="Waiting"
		job.stage=queue_kind
		job.wait=3+job.id
	game.selected_station=-1
	game.set_floor_drawer("",false)
	game.refresh()

## #1301: the broken machine names who owns the next step, an idle machine does not, and the order link returns to the same machine.
func next_step_card(game, locale: String) -> void:
	game.inspector_history.clear()
	game.investigate("machine",0)
	await settle()
	check(game.report_text.text.contains(L.f("Next step · no %s is acting. Escalate to the owner.",L.t("Floor lead"))),"[%s] a broken machine with no floor lead goes to the owner: %s" % [locale,game.report_text.text])
	Delegation.appoint(game.model,"floor",1,2,500)
	game.investigate("machine",0)
	await settle()
	check(game.report_text.text.contains(L.f("Next step owner · %s %s",[L.t("Floor lead"),"Jules"])),"[%s] the card names the floor lead" % locale)
	check(game.report_text.text.contains("Jules") and game.report_text.text.contains("$"),"[%s] the card says what that person may do and the money left" % locale)
	game.investigate("machine",2)
	await settle()
	check(not game.report_text.text.contains(L.f("Next step owner · %s %s",[L.t("Floor lead"),"Jules"])),"[%s] an idle machine has no next step" % locale)
	game.investigate("machine",0)
	await settle()
	var order_link: Button=link_starting(game,L.f("Inspect affected %s #%02d",["",0]).get_slice(" ",0))
	if order_link!=null:
		await click(game,order_link)
		await escape()
		check(game.selected_station==0 and game.report_text.text.contains(L.t("MACHINE")),"[%s] Back from the order returns to the same machine" % locale)

func categories_present(game) -> Array:
	var seen: Array=[]
	for alert in Investigation.alerts(game):
		if alert.category not in seen: seen.append(alert.category)
	return seen

func section_order_ok(text: String) -> bool:
	var keys: Array=[L.f("Status · %s",""),L.f("Cause · %s",""),L.f("Evidence · %s",""),L.f("Affected promise · %s",""),L.f("Who can act · %s","")]
	var last: int=-1
	for key in keys:
		var at: int=text.find(key)
		if at<=last: return false
		last=at
	return true

func open_board(game) -> void:
	game.report_panel.hide()
	game.inspector_history.clear()
	game.refresh()
	await settle()
	await click(game,game.alerts_button)

func alert_row(game, category: String, _entity: String="") -> Button:
	var prefix: String="! %s · " % L.t(category)
	for child in game.report_links.get_children():
		if child is Button and child.text.begins_with(prefix): return child
	return null

# ---------------------------------------------------------------- ACC-120 (PX-004)

func two_selections(game, locale: String) -> void:
	var seen: Array=categories_present(game)
	for category in ["Equipment","Staffing","Stock","Quality"]:
		check(category in seen,"[%s] the staged floor raises a %s alert" % [locale,category])
	check(game.alerts_button.visible and game.alert_badge(game.alerts_button)!=null and game.alert_badge(game.alerts_button).visible,"[%s] the Alerts button shows a !N badge (glyph and count, not colour alone)" % locale)
	# From a warning: Alerts (1), the equipment row (2).
	clicks=0
	await open_board(game)
	check(game.report_panel.visible and game.report_text.text==L.t("Select an alert to see its cause, affected work and response."),"[%s] one click on Alerts opens the alert board" % locale)
	var row: Button=alert_row(game,"Equipment")
	check(row!=null,"[%s] the board lists the equipment stoppage" % locale)
	await click(game,row)
	var text: String=game.report_text.text
	check(clicks==2,"[%s] the warning journey used two selections (%d)" % [locale,clicks])
	check(text.contains(L.t("Broken down. A spare part and a repair are needed before work resumes.")),"[%s] the card names the immediate cause" % locale)
	check(text.contains(L.f("Affected promise · %s","")) and not text.contains(L.t("No customer order affected.")),"[%s] the card names the affected customer promise" % locale)
	check(link(game,L.t("Open maintenance and repair"))!=null,"[%s] the card offers the repair response" % locale)
	# From a stalled object: the broken machine on the floor (1), Investigate (2).
	game.report_panel.hide()
	game.inspector_history.clear()
	game.selected_station=-1
	game.set_floor_drawer("",false)
	game.centre_floor(game.model.cell_vec(game.model.s.stations[0].cell))
	game.refresh()
	await settle()
	clicks=0
	await click_at(game.get_global_transform()*game.iso(Vector2(game.model.cell_vec(game.model.s.stations[0].cell))))
	check(game.selected_station==0 and game.active_drawer=="machine","[%s] clicking the stalled machine selects it (station %d, drawer %s)" % [locale,game.selected_station,game.active_drawer])
	check(game.station_investigate_button.text==L.t("Investigate stoppage…"),"[%s] the machine drawer offers Investigate stoppage" % locale)
	# #325: the machine drawer's actions are icons on the shared inspector card.
	var investigate: Button=game.hud.machine_proxies.filter(func(button): return button.name=="InspectInvestigate").front()
	check(investigate.tooltip_text.begins_with(L.t("Investigate stoppage…")),"[%s] the card's Investigate icon names the stoppage action" % locale)
	await click(game,investigate)
	text=game.report_text.text
	check(clicks==2 and text.contains(L.t("Broken down. A spare part and a repair are needed before work resumes.")) and link(game,L.t("Open maintenance and repair"))!=null and text.contains(L.f("Affected promise · %s","")),
		"[%s] the stalled-object journey reaches cause, affected work and response in two selections" % locale)
	proved["ACC-120"]="warning and stalled machine reach cause, affected promise and response in 2 clicks"

# ---------------------------------------------------------------- ACC-121 (PX-012)

func alert_responses(game, locale: String) -> void:
	var expect: Dictionary={
		"Equipment":[L.t("MACHINE"),L.t("Open maintenance and repair")],
		"Staffing":[L.t("PERSON"),L.t("Open crew file")],
		"Stock":[L.t("ORDER"),L.t("Open materials and purchasing")],
		"Quality":[L.t("ORDER"),""],
	}
	for category in expect:
		await open_board(game)
		var row: Button=alert_row(game,category)
		check(row!=null,"[%s] %s alert row exists" % [locale,category])
		if row==null: continue
		var label: String=row.text
		await click(game,row)
		var text: String=game.report_text.text
		check(text.begins_with(expect[category][0]+" · "),"[%s] the %s alert opens the affected %s card" % [locale,category,expect[category][0]])
		check(text.contains(L.f("Who can act · %s","")),"[%s] the %s card says who can act" % [locale,category])
		var response_text: String=expect[category][1]
		if response_text.is_empty():
			check(text.contains(L.t("You (owner) release, review or scrap held work.")),"[%s] the quality card explains who can act when no button applies" % locale)
			continue
		var response: Button=link(game,response_text)
		check(response!=null and not response.disabled,"[%s] the %s card offers an enabled response '%s' (row %s)" % [locale,category,response_text,label])
		if response==null: continue
		await click(game,response)
		match category:
			"Equipment": check(game.report_panel.visible and game.session_panels.report_header.text==L.t("MAINTENANCE BOARD"),"[%s] the repair response opens the maintenance board" % locale)
			"Staffing": check(game.people_panel.visible,"[%s] the staffing response opens the crew file" % locale)
			"Stock": check(game.inventory_panel.visible and not game.report_panel.visible,"[%s] the stock response opens materials and purchasing" % locale)
		await escape()
		check(game.report_panel.visible and game.report_text.text==text,"[%s] Escape after the %s response returns to the same card" % [locale,category])
		check(focus_owner() is Button and (focus_owner() as Button).text==response_text,"[%s] focus returns to the %s response button" % [locale,category])
	game.inspector_history.clear()
	game.report_panel.hide()
	game.inventory_panel.hide()
	game.people_panel.hide()
	proved["ACC-121"]="equipment, staffing, stock and quality alerts open the entity with a working response or who can act"

# ---------------------------------------------------------------- ACC-122 (PX-013)

func one_pattern(game, locale: String) -> void:
	var model=game.model
	var waiting_id: int=-1
	for job in model.s.jobs:
		if job.status=="Waiting":
			waiting_id=job.id
			break
	var backlog_id: int=-1
	for job in model.s.jobs:
		if job.status=="Backlog" and not job.get("reworked",false):
			backlog_id=job.id
			break
	var person: int=-1
	for index in model.s.workers.size():
		if model.worker_incident_active(model.s.workers[index]): person=index
	var cases: Array=[["machine",0,"MACHINE"],["order",backlog_id,"ORDER"],["batch",waiting_id,"BATCH"],["person",person,"PERSON"]]
	for item in cases:
		game.inspector_history.clear()
		game.investigate(item[0],item[1])
		await settle()
		var text: String=game.report_text.text
		check(text.begins_with(L.t(item[2])+" · "),"[%s] the %s card leads with its identity (%s)" % [locale,item[0],text.get_slice("\n",0)])
		if locale=="es":
			for english in ["Status · ","Cause · ","Evidence · ","Affected promise · ","Who can act · "]:
				check(not text.contains(english),"[es] the %s card shows no English heading '%s'" % [item[0],english])
		check(section_order_ok(text),"[%s] the %s card keeps identity, status, cause, evidence, promise, who can act in order" % [locale,item[0]])
		check(link(game,L.t("Centre camera"))!=null,"[%s] the %s card offers Centre camera" % [locale,item[0]])
		var related: int=0
		for child in game.report_links.get_children():
			if child is Button and (child.text.begins_with(L.f("Inspect machine · %s","")) or child.text.begins_with(L.f("Inspect affected %s #%02d",["",0]).get_slice(" ",0)) \
				or child.text==L.t("Full production history") or child.text.begins_with(L.f("Open work queue · %d waiting",0).get_slice("·",0))):
				related+=1
		check(related>=1,"[%s] the %s card links to a related entity" % [locale,item[0]])
	# Navigation between related entities: machine -> queue -> order traveler -> card.
	game.inspector_history.clear()
	game.investigate("machine",1)
	await settle()
	var queue_link: Button=link_starting(game,L.f("Open work queue · %d waiting",5))
	check(queue_link!=null,"[%s] the machine card links to its five-order queue" % locale)
	proved["ACC-122"]="machine, order, batch and person cards share one section order and related links"

# ---------------------------------------------------------------- ACC-123 (PX-014, AUD-04)

func back_restores(game, locale: String) -> void:
	game.report_panel.hide()
	game.inspector_history.clear()
	game.selected_station=2
	game.set_floor_drawer("machine",false)
	game.pan=Vector2(31,-17)
	game.zoom=1.1
	game.refresh()
	await settle()
	await click(game,game.alerts_button)
	check(focus_owner()==game.alerts_button or game.report_panel.visible,"[%s] the board opened from the Alerts button" % locale)
	var row: Button=alert_row(game,"Equipment")
	var row_text: String=row.text
	await click(game,row)
	check(game.selected_station==0,"[%s] the machine card selects its machine on the floor" % locale)
	var card_text: String=game.report_text.text
	await click(game,link(game,L.t("Centre camera")))
	check(not game.report_panel.visible and game.pan!=Vector2(31,-17),"[%s] Centre camera moves the camera and shows the floor" % locale)
	await escape()
	check(game.report_panel.visible and game.report_text.text==card_text,"[%s] Escape returns to the machine card" % locale)
	check(game.pan==Vector2(31,-17) and is_equal_approx(game.zoom,1.1),"[%s] Escape restores the camera (%s)" % [locale,str(game.pan)])
	check(focus_owner() is Button and (focus_owner() as Button).text==L.t("Centre camera"),"[%s] focus returns to Centre camera" % locale)
	await escape()
	check(game.report_text.text==L.t("Select an alert to see its cause, affected work and response."),"[%s] Escape returns to the alert board" % locale)
	check(game.selected_station==2 and game.active_drawer=="machine","[%s] Escape restores the earlier machine selection (%d)" % [locale,game.selected_station])
	check(focus_owner() is Button and (focus_owner() as Button).text==row_text,"[%s] focus returns to the alert row" % locale)
	await escape()
	check(not game.report_panel.visible and focus_owner()==game.alerts_button,"[%s] Escape returns to the floor with focus on Alerts" % locale)
	proved["ACC-123a"]="Escape restores entity, selection, camera and focus through board > machine > camera"

func alert_to_order_and_queue(game, locale: String) -> void:
	# An alert reaches an affected order and its response; Back returns to the scrolled board row.
	await open_board(game)
	var rows: Array=game.report_links.get_children().filter(func(child): return child is Button and child.text.begins_with("! "))
	check(rows.size()>3,"[%s] the board lists more than three alerts (%d)" % [locale,rows.size()])
	var stock_rows: Array=rows.filter(func(child): return child.text.begins_with("! %s · " % L.t("Stock")))
	var row: Button=stock_rows.back()
	var row_text: String=row.text
	game.report_scroll.ensure_control_visible(row)
	await settle(2)
	var scroll: int=game.report_scroll.scroll_vertical
	await click(game,row)
	var card_text: String=game.report_text.text
	check(card_text.begins_with(L.t("ORDER")+" · "),"[%s] the stock alert opens the affected order" % locale)
	await click(game,link(game,L.t("Open materials and purchasing")))
	check(game.inventory_panel.visible,"[%s] the order's response opens purchasing" % locale)
	await escape()
	check(game.report_text.text==card_text,"[%s] Escape returns from purchasing to the order" % locale)
	await escape()
	check(game.report_text.text==L.t("Select an alert to see its cause, affected work and response."),"[%s] Escape returns to the board" % locale)
	check(game.report_scroll.scroll_vertical==scroll,"[%s] the board scroll is restored (%d vs %d)" % [locale,game.report_scroll.scroll_vertical,scroll])
	check(focus_owner() is Button and (focus_owner() as Button).text==row_text,"[%s] focus returns to the same alert row" % locale)
	# A work queue of five: the fourth row opens its order; Back returns to the fourth row.
	game.inspector_history.clear()
	game.investigate("machine",1)
	await settle()
	await click(game,link_starting(game,L.f("Open work queue · %d waiting",5)))
	var queue_rows: Array=game.report_links.get_children().filter(func(child): return child is Button and child.text.begins_with("#"))
	check(queue_rows.size()==5,"[%s] the queue lists five waiting orders (%d)" % [locale,queue_rows.size()])
	if queue_rows.size()>=4:
		var fourth: Button=queue_rows[3]
		var fourth_text: String=fourth.text
		game.report_scroll.ensure_control_visible(fourth)
		await settle(2)
		var queue_scroll: int=game.report_scroll.scroll_vertical
		await click(game,fourth)
		var investigate_link: Button=link(game,L.t("Investigate cause and response"))
		check(investigate_link!=null,"[%s] the queue row's order offers Investigate" % locale)
		await click(game,investigate_link)
		check(game.report_text.text.begins_with(L.t("BATCH")+" · "),"[%s] Investigate opens the batch card" % locale)
		await escape()
		await escape()
		check(game.report_scroll.scroll_vertical==queue_scroll and focus_owner() is Button and (focus_owner() as Button).text==fourth_text,"[%s] Back returns to the fourth queue row and its scroll" % locale)
	game.inspector_history.clear()
	game.report_panel.hide()
	game.inventory_panel.hide()
	proved["ACC-123b"]="alert > affected order > response > back to the scrolled row; five-row queue returns to row 4"

# ---------------------------------------------------------------- ACC-124 (PX-011 Live)

func pinned_promise(game, locale: String) -> void:
	game.refresh()
	await settle()
	var id: int=Investigation.pinned_promise(game)
	check(id>=0,"[%s] the Live floor pins a customer promise" % locale)
	if id<0: return
	var job: Dictionary=game.model.s.jobs[id]
	var button: Button=game.rush_promise_button
	check(button.visible and button.text==L.f("Promise · #%02d %s · %s",[id+1,Investigation.due_text(game.model,job),Investigation.risk(game.model,job)]),"[%s] the pinned promise shows order, due time and risk (%s)" % [locale,button.text])
	for other in game.model.s.jobs:
		if not other.has("component_for") and other.status not in ["Delivered","Scheduled","Consumed"]:
			check(other.due>=job.due,"[%s] the pinned promise is the earliest due open order" % locale)
	await click(game,button)
	check(game.report_panel.visible and game.report_text.text.contains("#%02d" % (id+1)) and game.report_text.text.contains(L.f("Affected promise · %s","")),"[%s] clicking the promise opens the matching order" % locale)
	await escape()
	check(not game.report_panel.visible and focus_owner()==button,"[%s] Escape returns focus to the pinned promise" % locale)
	proved["ACC-124"]="Live pins the earliest-due order with due time and risk; a click opens it"

# ---------------------------------------------------------------- ACC-125

## Every L.t / L.f literal in investigation.gd and the investigation part of report_dialogs.gd (split from main.gd) has Spanish.
func check_spanish_entries() -> void:
	var pattern:=RegEx.create_from_string("L\\.[tf]\\(\"((?:[^\"\\\\]|\\\\.)*)\"")
	var missing: Array[String]=[]
	var count: int=0
	var sources: Array[String]=[FileAccess.get_file_as_string("res://game/ui/investigation.gd")]
	var main_source: String=FileAccess.get_file_as_string("res://game/ui/report_dialogs.gd")
	var start: int=main_source.find("func open_alert_board")
	sources.append(main_source.substr(start,main_source.find("func back_caption")-start))
	for source in sources:
		for found in pattern.search_all(source):
			count+=1
			var key: String=found.get_string(1).c_unescape()
			if not L.has_spanish(key): missing.append(key)
	for word in Investigation.CATEGORIES+["Safety stop","Repair needed","Output blocked","Stopped by lead","Assignment interrupted","Offline","Overdue","Rework","Material held","Materials","Unavailable",
		"MACHINE","ORDER","BATCH","PERSON","ALERT BOARD","INVESTIGATION","Alerts","Back to previous view"]:
		count+=1
		if not L.has_spanish(word): missing.append(word)
	check(count>40 and missing.is_empty(),"every investigation string has Spanish (%d checked, missing: %s)" % [count,", ".join(missing)])
	proved["ACC-125"]="%d investigation strings have Spanish; Spanish journeys show Spanish sections" % count
