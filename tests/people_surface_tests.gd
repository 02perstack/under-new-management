extends SceneTree
## People, delegation and handling surface proofs in the real game (main.tscn), driven by pushed
## mouse clicks and pushed key events on the PEOPLE DESK clipboard.
##
## ACC-280 PX-043 PX-044 HC-05  the delegation editor sets a qualified holder, a different qualified backup and a
##                     spending limit; the holder acts within it; during a simulated absence the backup acts on the
##                     same running spend and is refused beyond the limit and outside the scope; the owner overrides
##                     a lead's stop-work; the audit trail shows who acted, when, the authority and what changed.
## ACC-281 HF-29      site cases scripted from the page for the floor, quality and dock roles fire, respond or
##                     escalate to the general manager, resume on their condition and are verified by link; the
##                     latest two are compared with escalation, sequence, response time and prevention.
## ACC-282 PX-042 PX-046  the roster board forecasts the next shift's qualified gap with its minutes, causes and the
##                     eligible replacement; a sign-off window is booked with an assessor conflict warning, rebooked
##                     and completed in the window, recorded in the roster and the shift history.
## ACC-283 MF-037     standard and surge labour plans stay within qualified coverage and hours; applied surge
##                     overtime two shifts running is shown as a consequence and the shift after starts tired.
## ACC-284 PX-049     a floor walk at a working machine returns the operator's explanation, a late-order
##                     observation and a fatigue concern, each tied to a choice; morale rises once a shift; the
##                     evidence opens the order; relationship notes keep the walk.
## ACC-285 PX-008     each worker's advice cites the real waiting order, skill gap or machine condition, in a voice
##                     that stays theirs; the evidence opens from the advice by mouse.
## ACC-286 HF-13 HF-15 HF-16 HF-17  at a placed machine: a light awkward box needs a cart and the cart plan passes
##                     with the push assessed separately; the same tote repeated from the floor changes the plan; the
##                     site profile changes the limit; a team lift needs a reviewed method; two 900 kg loads have
##                     different truck options; a counterbalance truck within capacity cannot turn into the bay; the
##                     crane cannot reach a bay outside its runway; a clearance conflict names the object, segment
##                     and load and the load re-routes, then pauses when both doors are narrow; a person on the
##                     route makes the truck wait; moving the machine changes the bay and the journey; buy, lease,
##                     dock slot and route are compared by capacity, labour and cash; a leased unit is retained.
## ACC-287 HC-05      an overnight shift on the live clock with the owner away: appointed leads respond to the
##                     night's cases, the handover lists lead actions, the owner's override, cases awaiting
##                     follow-up, what each person is doing (a break as the floor marker shows it), fatigue and the
##                     safety controls; next shift the follow-up is verified and the list clears.
## ACC-289            the Game menu's People desk entry and the crew panel's People desk button open the desk by
##                     keyboard and mouse with tooltips in English and Spanish; every desk page fits 640 × 360 and
##                     800 × 600 in English and Spanish; every desk literal and model message has Spanish; an open
##                     desk page adds no measurable per-frame cost.

const Model=preload("res://game/sim/simulation.gd")
const People=preload("res://game/sim/people.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Handling=preload("res://game/sim/handling.gd")
const Equipment=preload("res://game/sim/equipment_profiles.gd")
const Practice=preload("res://game/sim/supervised_practice.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Surface=preload("res://game/ui/people_surface.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const L=preload("res://game/ui/localization.gd")
const Save=preload("res://game/sim/save_validation.gd")
const FIT_WINDOWS=[Vector2i(640,360),Vector2i(800,600)]

var failures: Array[String]=[]
var reported: Dictionary={}
var proved: Array[String]=[]
var checks: int=0
var dynamic: Array[String]=[]  ## English model text shown on the desk, checked for Spanish coverage
var fitted: int=0
var cost: Dictionary={}

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		if not reported.has(message):
			reported[message]=true
			printerr("CHECK FAILED: "+message)

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.launch_business(1)
	await settle()
	check(game.model.s.has("business") and game.model.s.workers.size()==4,"a functioning-shop business opens with its four-person crew")
	await delegation(game)
	await cases(game)
	await roster(game)
	await walk(game)
	await advice(game)
	await labour(game)
	await overnight(game)
	await handling(game)
	await menu(game)
	await fit_pages(game)
	await frame_cost(game)
	await spanish(game)
	await licensing(game)
	await midnight(game)
	await imported_case(game)
	game.queue_free()
	await settle()
	finish()

## A campaign crew starts without licences: a bought forklift only moves once someone is certified
## from the handling page.
func licensing(game) -> void:
	L.select_locale("en")
	game.launch_business(1)
	await settle()
	var model=game.model
	var placed: bool=false
	for y in range(1,model.site_height()-1):
		for x in range(1,model.site_width()-1):
			if not placed and Placement.place(model,"h03",Vector2i(x,y)).begins_with("Placed"): placed=true
	check(placed,"a counterbalance forklift can be bought in a campaign")
	var unit: Dictionary=model.s.fleet.units.back() if placed else {}
	check(placed and not Vehicles.find_operator(model,unit),"nobody in a new campaign crew can drive it")
	game.open_people(0)
	await settle()
	game.people_surface.show_handling(0)
	await settle()
	check(page(game).contains("LICENCES · 0 forklift driver(s)"),"the handling page shows no licensed drivers")
	await click_link(game,"Certify ")
	await settle()
	check(page(game).contains("LICENCES · 1 forklift driver(s)"),"certifying adds a driver")
	check(placed and Vehicles.find_operator(model,unit),"the forklift finds its certified driver")

## ACC-1011 (#28): one continuous run across midnight with delegation keeps assignment, cash and custody, and
## a saved-and-resumed run reads the same morning report.
func midnight(game) -> void:
	L.select_locale("en")
	var night: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/night-shift-fabrication.json"))
	night.workers[0].weekly_availability=[[480,700]]   # the cut finishes, so Ren is welding at midnight
	check(game.start_workplace_case(JSON.stringify(night))=="","the night shift case loads")
	await settle()
	var model=game.model
	while int(model.s.minute)<955: model.tick()
	var quote: int=model.material_quote(0,0)
	check(Delegation.appoint(model,"dock",2,3,quote*3).contains("backup"),"Ren runs the dock for the night")
	check(Delegation.appoint(model,"floor",2,3,500).contains("backup"),"Ren runs the floor for the night")
	check(Delegation.script_case(model,{"kind":"breakdown","minute":957,"owner":"floor","station":2}).contains("scheduled"),"a breakdown just before midnight")
	while int(model.s.minute)<958: model.tick()
	check(Delegation.act(model,"dock","purchase",0).ok,"a delegated purchase two minutes before midnight")
	check(Delegation.act(model,"floor","stop_work",0).ok,"the floor lead holds the cutter")
	game.selected_station=0
	game.people_surface.show_delegation()
	await settle()
	check(await click_link(game,"Change override reason to: "),"the owner picks why")
	check(await click_link(game,"Owner override: clear stop-work at "),"the owner overrides")
	check(last_audit(game).reason.ends_with(Surface.OVERRIDE_REASONS[1]),"the override records the chosen reason: "+str(last_audit(game)))
	game.report_panel.hide()
	while int(model.s.minute)<959: model.tick()
	var job: int=int(model.s.workers[2].job)
	var station: int=int(model.s.workers[2].station)
	check(job>=0 and station>=0 and model.calendar_snapshot().day==1,"Ren holds a batch at 23:59")
	var resumed=model.get_script().new()
	resumed.s=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(resumed.s),"the 23:59 save validates")
	for minute in 2:
		model.tick()
		resumed.tick()
	check(model.calendar_snapshot().day==2,"the run is past midnight")
	check(model.s.delegation.cases[0].get("responder","")=="Ren","the delegated floor lead answered the breakdown: "+str(model.s.delegation.cases[0]))
	check(int(model.s.workers[2].job)==job and int(model.s.workers[2].station)==station,"assignment and custody survive midnight")
	check(Delegation.remaining(model,"dock")==quote*2,"the charge and the shift allowance carry over midnight")
	game.refresh() # the shop runs through the game, which knows the day; these ticks went around it
	game.people_surface.show_overnight()
	await settle()
	var report: String=page(game)
	check(report.contains("Day 2 · 00:01") and report.contains("CASH ") and report.contains("STOCK · ") and report.contains("UNFINISHED ORDERS · "),"morning report: time, cash, stock and orders: "+report)
	check(report.contains("held by Ren"),"morning report: load custody")
	check(report.contains("purchase") and report.contains("OWNER OVERRIDES · 1") and report.contains(Surface.OVERRIDE_REASONS[1]),"morning report: delegated decisions and the override reason")
	game.model=resumed
	game.people_surface.show_overnight()
	await settle()
	check(page(game)==report and int(resumed.s.cash)==int(model.s.cash),"the resumed run reads the same report")
	game.report_panel.hide()
	proved.append("ACC-1011 continuous midnight run keeps assignment, cash and custody; the morning report matches after reload")

## ACC-1012 (#29): an imported case from brief through disruption and recovery to recorded outcomes.
func imported_case(game) -> void:
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.name="Trainer case"
	data.brief="Mara is away for 30 minutes and the assembly bench fails. Keep the orders moving."
	data.run_minutes=600
	data.site_roles=[{"role":"floor","holder":"Jules","backup":"Ren","limit":500}]
	data.site_cases=[{"kind":"absence","minute":15,"owner":"floor","worker":"Mara","duration":30},{"kind":"breakdown","minute":20,"owner":"floor","station":1}]
	check(game.start_workplace_case(JSON.stringify(data))=="","the trainer's case file loads")
	await settle()
	var model=game.model
	game.people_surface.show_cases()
	await settle()
	check(page(game).contains("CASE BRIEF") and page(game).contains(data.brief),"the brief is readable before anything happens")
	game.report_panel.hide()
	check(model.buy_spare().begins_with("Spare part ordered"),"the player orders a spare")
	var cases: Array=model.s.delegation.cases
	while int(model.s.minute)<200 and cases.any(func(record): return record.state!="resumed"):
		if cases[1].state=="responded" and model.s.stations[1].get("broken",false) and int(model.s.stations[1].get("service_left",0))==0:
			model.service_station(1)
		model.tick()
	check(cases.all(func(record): return record.state=="resumed"),"both disruptions are recovered: "+str(cases))
	game.people_surface.show_cases()
	await settle()
	for record in cases: check(await click_link(game,"Verify %s as " % record.id),"%s is verified by mouse" % record.id)
	check(cases.all(func(record): return record.state=="verified") and page(game).contains("COMPARE THE LATEST TWO"),"outcomes are recorded on the page")
	var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(restored) and restored.delegation.cases.size()==2 and restored.workplace.brief==data.brief,"brief and outcomes survive save and reload")
	proved.append("ACC-1012 imported case: brief, disruption, recovery, verified outcomes")

func finish() -> void:
	L.select_locale("en")
	for id in ["ACC-280","ACC-281","ACC-282","ACC-283","ACC-284","ACC-285","ACC-286","ACC-287","ACC-289","ACC-1011","ACC-1012"]:
		check(proved.any(func(text): return text.begins_with(id)),"%s was proved (the run did not stop early)" % id)
	if failures.is_empty():
		print("PASS: people surface %d checks: %s." % [checks,"; ".join(proved)])
		quit(0)
	else:
		print("FAIL: %d of %d people surface checks failed." % [failures.size(),checks])
		quit(1)

# ---------------------------------------------------------------- helpers

func page(game) -> String:
	return game.report_text.text

func header(game) -> String:
	return game.session_panels.report_header.text

func find_link(game, text: String) -> Button:
	for node in game.report_links.get_children():
		if node is Button and node.visible and node.text.begins_with(text): return node
	return null

## A pushed left click at the centre of a control, scrolled into view first.
func click(_game, control: Control) -> bool:
	if control==null or not control.is_visible_in_tree(): return false
	var parent: Node=control.get_parent()
	while parent!=null and not parent is ScrollContainer: parent=parent.get_parent()
	if parent is ScrollContainer:
		parent.ensure_control_visible(control)
		await settle(2)
	var centre: Vector2=control.get_global_rect().get_center()
	var hit: Control=root.gui_find_control(centre) if root.has_method("gui_find_control") else null
	for pressed in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		event.position=centre
		event.global_position=centre
		root.push_input(event)
	await settle(2)
	return hit==null or hit==control or control.is_ancestor_of(hit)

func click_link(game, text: String) -> bool:
	var button: Button=find_link(game,text)
	check(button!=null,"the \"%s\" link is shown: %s" % [text,str(links(game))])
	if button==null: return false
	return await click(game,button)

func links(game) -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button and node.visible).map(func(node): return node.text)

func key(code: Key, shift: bool=false) -> void:
	for pressed in [true,false]:
		var event=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.shift_pressed=shift
		event.pressed=pressed
		root.push_input(event)

## Keyboard only: Tab until the link has focus, then Enter.
func keyboard_link(game, text: String) -> bool:
	var target: Button=find_link(game,text)
	check(target!=null,"the \"%s\" link is shown for the keyboard: %s" % [text,str(links(game))])
	if target==null: return false
	await settle(1)
	var steps: int=0
	while root.gui_get_focus_owner()!=target and steps<240:
		key(KEY_TAB)
		steps+=1
		await process_frame
	var focused: bool=root.gui_get_focus_owner()==target
	check(focused,"Tab reaches \"%s\" (%d presses)" % [text,steps])
	if focused:
		key(KEY_ENTER)
		await settle(2)
	return focused

func last_audit(game) -> Dictionary:
	var entries: Array=game.model.s.get(Delegation.KEY,{}).get("audit",[])
	return entries.back() if not entries.is_empty() else {}

## Audit fields shown through the Spanish tables (people's names are data and stay as they are).
func collect(entry: Dictionary, names: Array) -> void:
	for field in ["actor","authority","target","before","after","reason"]:
		var value: String=str(entry.get(field,""))
		if not value.is_empty() and value not in names: dynamic.append(value)

func station_name(game, index: int) -> String:
	return game.model.station_name(game.model.s.stations[index])

func history_has(model, text: String) -> bool:
	return model.s.get("event_history",[]).any(func(event): return str(event.text).begins_with(text))

func end_shift(game) -> void:
	while not game.model.shift_ended(): game.model.tick()
	if game.model.campaign_cash_blocker()=="bridge": game.model.request_bridge_funding()
	if game.model.s.cash<0 and game.model.campaign_cash_blocker()=="recovery": game.model.agree_recovery_plan()
	game.business_action("next_business_shift")
	await settle()

# ---------------------------------------------------------------- ACC-280 delegation

## people_surface_tests.gd:delegation
func delegation(game) -> void:
	var model=game.model
	game.hud_panels.open_people()
	await settle()
	var desk_button: Button=game.people_panel.find_child("PeopleDesk",true,false)
	check(desk_button!=null and desk_button.is_visible_in_tree() and not desk_button.tooltip_text.is_empty(),"the crew panel shows the People desk button with a tooltip")
	check(await click(game,desk_button),"the People desk button receives the click")
	check(header(game)=="PEOPLE DESK" and page(game).begins_with("PEOPLE DESK · shift 1"),"the click opens the PEOPLE DESK: "+page(game).left(60))
	check(await keyboard_link(game,"Delegation"),"Delegation opens by keyboard")
	check(header(game)=="DELEGATION" and page(game).contains("Floor lead · unassigned"),"the delegation page lists the unassigned roles")
	# The editor only ever offers qualified people: floor needs two processes.
	for attempt in 3:
		check(await click_link(game,"Floor lead holder: "),"the floor holder cycles by mouse")
		var draft: Dictionary=game.people_surface.draft("floor")
		check(Delegation.qualified(model,"floor",int(draft.holder)) and int(draft.holder)!=int(draft.backup),"HC-05 the editor offers only a qualified holder, never the backup: "+str(draft))
	game.people_surface.drafts.erase("floor")
	game.people_surface.show_delegation()
	await settle()
	for step in 4: check(await click_link(game,"Floor lead limit: "),"the floor limit cycles by mouse")
	var floor_draft: Dictionary=game.people_surface.draft("floor")
	var holder: int=int(floor_draft.holder)
	var backup: int=int(floor_draft.backup)
	check(int(floor_draft.limit)==250 and holder==1 and backup==2,"the draft is Jules, backup Ren, $250: "+str(floor_draft))
	check(await click_link(game,"Appoint Floor lead"),"the floor lead is appointed by mouse")
	var role: Dictionary=model.s.delegation.roles.get("floor",{})
	check(int(role.get("holder",-1))==holder and int(role.get("backup",-1))==backup and int(role.get("limit",-1))==250,"PX-043 a qualified holder, a different backup and a limit: "+str(role))
	check(page(game).contains("Floor lead · holder Jules · backup Ren · limit $250, $250 left · acting now: Jules (holder)"),"the role line shows the holder acting: "+page(game).left(400))
	game.selected_station=0
	game.people_surface.show_delegation()
	await settle()
	check(await click_link(game,"Floor lead: service "+station_name(game,0)),"the holder services a machine by mouse")
	var first: Dictionary=last_audit(game)
	check(first.result=="done" and first.actor=="Jules" and first.authority=="holder" and int(first.amount)==Model.SERVICE_COST,"PX-044 the holder's action is audited with actor, authority and amount: "+str(first))
	check(page(game).contains("$%d left" % (250-Model.SERVICE_COST)),"the running spend is shown")
	# #1288: the succession plan opens from here; naming someone and a named absence change what it shows.
	check(await click_link(game,"Succession plan") and page(game).contains("Floor lead · holder Jules · backup Ren") and page(game).contains("No successor named."),"the succession plan lists the duty: "+page(game).left(300))
	check(await click_link(game,"Floor lead successor: ") and page(game).contains("Successor Mara: "),"a successor is named by mouse: "+page(game).left(400))
	for attempt in 2: check(await click_link(game,"Away next shift: "),"the absent person cycles by mouse")
	check(page(game).contains("NEXT SHIFT IF Jules IS AWAY") and page(game).contains("Floor lead: covered ") and page(game).contains("(Ren "),"Jules away shows Ren's covered minutes: "+page(game).right(400))
	L.select_locale("es")
	game.people_surface.show_delegation()
	await settle()
	check(await click_link(game,L.t("Succession plan")) and page(game).contains("PLAN DE SUCESIÓN") and not page(game).contains("covered") and not page(game).contains("Successor"),"the plan reads in Spanish: "+page(game))
	L.select_locale("en")
	model.s.delegation.roles.floor.erase("successor")
	game.people_surface.show_delegation()
	await settle()
	check(await click_link(game,"Simulate Jules's absence (1h 0m)"),"the holder's absence is simulated by mouse")
	check(page(game).contains("acting now: Ren (backup for Jules)"),"the backup acts while the holder is away")
	game.selected_station=1
	game.people_surface.show_delegation()
	await settle()
	check(await click_link(game,"Floor lead: service "+station_name(game,1)),"the backup services a machine by mouse")
	var second: Dictionary=last_audit(game)
	check(second.result=="done" and second.actor=="Ren" and second.authority=="backup for Jules" and second.after.contains("budget $%d left" % (250-2*Model.SERVICE_COST)),"PX-043 the backup acts on the same running spend: "+str(second))
	game.selected_station=2
	game.people_surface.show_delegation()
	await settle()
	check(await click_link(game,"Floor lead: service "+station_name(game,2)),"a third service is attempted by mouse")
	var refused: Dictionary=last_audit(game)
	check(refused.result=="refused" and refused.actor=="Ren" and refused.reason.contains("would exceed the floor lead limit: $%d spent of $250" % (2*Model.SERVICE_COST)),"PX-043 the backup is refused beyond the same limit: "+str(refused))
	check(page(game).contains("refused: "),"the refusal shows in the audit trail")
	var outside: Dictionary=Delegation.act(model,"floor","purchase",0)
	check(not outside.ok and outside.record.reason.contains("outside the floor lead's authority"),"PX-043 the backup is refused outside the scope")
	game.people_surface.show_delegation()
	await settle()
	check(await click_link(game,"Floor lead: stop work at "+station_name(game,2)),"the backup stops work by mouse")
	var stop: Dictionary=last_audit(game)
	check(stop.result=="done" and model.s.stations[2].get("stop_work",false),"the lead's stop-work holds the machine")
	check(page(game).contains("OWNER OVERRIDE") and page(game).contains("Ren stopped work at %s (#%d, Floor lead)" % [station_name(game,2),int(stop.id)]),"HC-05 the owner sees the lead's decision to override")
	check(await click_link(game,"Owner override: clear stop-work at "+station_name(game,2)),"the owner overrides by mouse")
	var override: Dictionary=last_audit(game)
	check(not model.s.stations[2].get("stop_work",false) and override.actor=="Owner" and override.authority=="owner override" and override.reason=="overrides decision #%d: %s" % [int(stop.id),Surface.OVERRIDE_REASONS[0]],"HC-05 the override reverses the decision and is audited against it: "+str(override))
	check(override.before=="stop-work on" and override.after=="stop-work off","the override records what changed")
	check(await keyboard_link(game,"Full audit trail"),"the full audit trail opens by keyboard")
	var text: String=page(game)
	check(header(game)=="AUDIT TRAIL","the AUDIT TRAIL page is open")
	for entry in model.s.delegation.audit:
		check(text.contains("#%d · shift %d · %s · %s (%s) · %s %s" % [int(entry.id),int(entry.shift),L.clock(int(entry.minute)),entry.actor,entry.authority,str(entry.action).replace("_"," "),entry.target]),"PX-044 record #%d shows who, when, authority and target" % int(entry.id))
		check(entry.before.is_empty() or text.contains(entry.before),"PX-044 record #%d shows the state before" % int(entry.id))
		collect(entry,model.s.workers.map(func(worker): return worker.name))
	check(await click_link(game,"Show Dock lead"),"the trail filters by role by mouse")
	check(await click_link(game,"Show Floor lead"),"the next filter is the floor lead")
	check(page(game).begins_with("AUDIT TRAIL · Floor lead") and not page(game).contains("appoint Quality"),"the floor lead's records only")
	proved.append("ACC-280 delegation editor, holder and backup on one limit, refusal by limit and scope, owner override, audit trail by mouse and keyboard")

# ---------------------------------------------------------------- ACC-281 site cases

## people_surface_tests.gd:cases
func cases(game) -> void:
	var model=game.model
	game.people_surface.show_delegation()
	await settle()
	check(await click_link(game,"Appoint Quality lead"),"the quality lead is appointed")
	check(await click_link(game,"Appoint Dock lead"),"the dock lead is appointed")
	check(await click_link(game,"General manager holder: "),"the general manager holder is chosen")
	check(await click_link(game,"Appoint General manager"),"the general manager is appointed")
	var roles: Dictionary=model.s.delegation.roles
	check(roles.size()==4 and int(roles.quality.holder)==2 and int(roles.gm.holder)==2,"four roles: "+str(roles.keys()))
	game.people_surface.open_desk()
	await settle()
	check(await click_link(game,"Site cases"),"site cases open by mouse")
	check(await click_link(game,"Script Sam's absence in 5m (floor lead)"),"an absence case is scripted for the floor lead")
	check(await click_link(game,"Script a quality hold in 5m (quality lead)"),"a quality hold is scripted for the quality lead")
	check(await click_link(game,"Script Mara's absence in 5m (dock lead"),"a case outside the dock lead's recovery authority is scripted")
	var records: Array=model.s.delegation.cases
	check(records.size()==3 and records.all(func(record): return record.state=="scheduled"),"three scheduled cases")
	for minute in 80: model.tick()
	var absence: Dictionary=records[0]
	var hold: Dictionary=records[1]
	var escalated: Dictionary=records[2]
	check(absence.state=="resumed" and absence.responder=="Ren" and absence.authority=="backup for Jules","HF-29 the floor case is answered by the acting backup: "+str([absence.state,absence.get("responder"),absence.get("authority")]))
	check(hold.state=="resumed" and hold.responder=="Ren","HF-29 the quality lead answers the hold and Assembly resumes after review: "+str([hold.state,hold.get("responder")]))
	check(escalated.state=="resumed" and escalated.owner=="gm" and escalated.original_owner=="dock" and escalated.has("escalated_at"),"HF-29 the dock case escalates to the general manager and resumes when Cutting is covered: "+str([escalated.state,escalated.owner]))
	game.people_surface.show_cases()
	await settle()
	var text: String=page(game)
	for record in records:
		check(text.contains(record.id+" · ") and text.contains("fired %s (site)" % L.clock(int(record.fired_at))) and text.contains("responded %s (%s)" % [L.clock(int(record.responded_at)),record.responder]),"%s shows its timed sequence" % record.id)
		dynamic.append(str(record.resume_condition))
		dynamic.append(Delegation.case_subject(model,record).trim_prefix(" · "))
	check(text.contains("owner General manager (was Dock lead)") and text.contains("escalated %s (Dock lead)" % L.clock(int(escalated.escalated_at))),"the escalation shows its original owner")
	check(text.contains("COMPARE THE LATEST TWO") and text.contains("escalated yes") and text.contains("escalated no") and text.contains("Prevention: "+Delegation.PREVENTION.absence),"HF-29 two cases are compared with escalation and prevention")
	check(await click_link(game,"Verify SC-001 as Floor lead"),"the floor case is verified by mouse")
	check(await click_link(game,"Verify SC-002 as Quality lead"),"the quality case is verified by mouse")
	check(await click_link(game,"Verify SC-003 as General manager"),"the escalated case is verified by the general manager by mouse")
	check(records.all(func(record): return record.state=="verified" and record.note=="Checked on the floor: work resumed safely."),"HF-29 every case is verified with a note")
	check(page(game).contains("verified: Checked on the floor"),"the verification shows on the page")
	proved.append("ACC-281 site cases scripted, answered, escalated, resumed, verified and compared from the page")

# ---------------------------------------------------------------- ACC-282 coverage and sign-off windows

## people_surface_tests.gd:roster
func roster(game) -> void:
	var model=game.model
	model.s.workers[2].personal_leave=[[230,320]]
	check(People.reserve_work(model,3,250,290,"supplier audit").contains("reserved"),"Sam's time is reserved next shift")
	game.people_surface.open_desk()
	await settle()
	check(await keyboard_link(game,"Roster board"),"the roster board opens by keyboard")
	var gaps: Array=People.next_shift_coverage(model)
	var inspection: Array=gaps.filter(func(gap): return gap.stage=="Inspection")
	check(not inspection.is_empty() and int(inspection[0].start)==250 and int(inspection[0].end)==290,"the model forecasts the Inspection gap: "+str(gaps))
	var text: String=page(game)
	check(text.contains("Inspection uncovered 12:10–12:50 · Ren: approved time off; Sam: reserved: supplier audit · eligible: Sam (release supplier audit)"),"PX-042 the gap's minutes, causes and eligible replacement are shown: "+text)
	for gap in gaps:
		for cause in gap.causes: dynamic.append(cause)
		for entry in gap.eligible: dynamic.append(entry.action)
	# A learner in supervised practice, started from the crew panel and booked through the roster board.
	var learner_index: int=-1
	for index in model.s.workers.size():
		game.hud_panels.open_people(index)
		await settle()
		if game.practice_button.disabled: continue
		check(await click(game,game.practice_button),"supervised practice starts from the crew panel by mouse")
		if model.s.workers[index].has("practice"):
			learner_index=index
			break
	check(learner_index>=0,"someone starts supervised practice: "+game.status.text)
	if learner_index<0: return
	var learner: Dictionary=model.s.workers[learner_index]
	var kind: int=int(learner.practice.kind)
	var stage: String=Model.TYPES[kind]
	var assessors: Array=range(model.s.workers.size()).filter(func(index): return index!=learner_index and kind in model.s.workers[index].skills)
	check(assessors.size()>=2,"two people can assess %s: %s" % [stage,str(assessors)])
	if assessors.size()<2: return
	var busy: Dictionary=model.s.workers[assessors[0]]
	var free: Dictionary=model.s.workers[assessors[1]]
	var start: int=int(model.s.minute)+int(learner.practice.remaining)
	People.reserve_work(model,int(assessors[0]),start,start+30,"tool audit")
	game.people_surface.show_roster()
	await settle()
	check(page(game).contains("%s learning %s · practice ends at %s" % [learner.name,stage,L.clock(start)]),"the learner and the practice end are shown")
	check(await click_link(game,"Book %s's %s sign-off with %s at %s" % [learner.name,stage,busy.name,L.clock(start)]),"a window with %s is booked by mouse" % busy.name)
	check(int(learner.sign_off_window.assessor)==int(assessors[0]) and game.status.text.contains("Conflicts: %s (assessor) reserved: tool audit at %s" % [busy.name,L.clock(start)]),"PX-046 the assessor's conflict is warned: "+game.status.text)
	dynamic.append(str(model.s.events[0]).substr(6))
	check(await click_link(game,"Book %s's %s sign-off with %s at %s" % [learner.name,stage,free.name,L.clock(start)]),"the window is rebooked with %s by mouse" % free.name)
	check(int(learner.sign_off_window.assessor)==int(assessors[1]) and not game.status.text.contains("Conflicts"),"the new booking replaces the old one with no conflict: "+game.status.text)
	check(page(game).contains("sign-off %s–%s with %s" % [L.clock(start),L.clock(start+Practice.SIGN_OFF_MINUTES),free.name]),"PX-046 the booked window shows in the roster")
	# The booked learner may be pulled onto a batch when practice ends: the sign-off is rebooked for when
	# both are free, which the roster board shows as the learner's next window.
	var start_planned: int=start
	var free_planned: String=free.name
	# The player pauses order release so the crew finishes current batches and the learner comes free.
	if not model.s.get("release_paused",false): model.toggle_release_pause()
	var guard: int=0
	var signer: int=-1
	while guard<200 and not model.shift_ended():
		var signers: Array=Practice.eligible_signers(model,learner_index)
		if Practice.ready(learner) and Practice.available(model,learner) and not signers.is_empty():
			signer=signers[0]
			break
		model.tick()
		guard+=1
	check(signer>=0,"the learner and an assessor are free for the sign-off")
	if signer<0: return
	free=model.s.workers[signer]
	game.people_surface.show_roster()
	await settle()
	check(await click_link(game,"Book %s's %s sign-off with %s at %s" % [learner.name,stage,free.name,L.clock(int(model.s.minute))]),"the window is booked for now with %s by mouse" % free.name)
	start=int(model.s.minute)
	check(await click_link(game,"Sign off %s with %s now" % [learner.name,free.name]),"the sign-off is recorded in the window by mouse")
	if model.s.get("release_paused",false): model.toggle_release_pause()
	var history: Array=learner.get("sign_off_history",[])
	var missed: Array=history.filter(func(entry): return entry.result=="missed")
	check(history.size()==2 and missed.size()==1 and int(missed[0].start)==start_planned and history_has(model,"%s missed the %s sign-off window %dm–%dm with %s. Book another window." % [learner.name,stage,start_planned,start_planned+Practice.SIGN_OFF_MINUTES,free_planned]),"PX-046 the first window passed while the learner was busy and is recorded as missed: "+str(history))
	history=history.filter(func(entry): return entry.result=="completed")
	check(history.size()==1 and history[0].result=="completed" and history[0].in_window and kind in learner.skills,"PX-046 completion in the window is recorded: %s · %s · ready %s · minute %d" % [str(history),game.status.text,str(Practice.ready(learner)),int(model.s.minute)])
	if history.is_empty(): return
	check(page(game).contains("%s sign-off %s–%s with %s: completed at %s (in the window)" % [stage,L.clock(start),L.clock(start+Practice.SIGN_OFF_MINUTES),free.name,L.clock(int(history[0].minute))]),"the roster shows the sign-off history")
	check(page(game).contains("%s sign-off %s–%s with %s: missed at %s (outside the window)" % [stage,L.clock(start_planned),L.clock(start_planned+Practice.SIGN_OFF_MINUTES),free_planned,L.clock(start_planned+Practice.SIGN_OFF_MINUTES)]),"the roster shows the missed window")
	check(history_has(model,"%s completed %s sign-off with %s in the booked window." % [learner.name,stage,free.name]),"the shift history records the completion")
	proved.append("ACC-282 next-shift gap with time, causes and replacement; sign-off booked with a conflict warning, rebooked, completed in the window and recorded")

# ---------------------------------------------------------------- ACC-283 labour planning

## people_surface_tests.gd:labour
func labour(game) -> void:
	var model=game.model
	model.s.workers[2].erase("personal_leave")
	game.people_surface.demand=0
	game.people_surface.show_roster()
	await settle()
	var first: int=int(model.s.business.shift)
	var standard: Dictionary=People.labour_plan(model,game.people_surface.labour_demand())
	check(standard.within_coverage and page(game).contains("LABOUR PLAN · Standard shift · shift %d · within qualified coverage" % (first+1)),"MF-037 the standard plan stays inside qualified coverage: "+str(standard.rows))
	check(await click_link(game,"Switch plan to: Surge"),"the surge plan is chosen by mouse")
	var surge: Dictionary=People.labour_plan(model,game.people_surface.labour_demand())
	check(surge.within_coverage and not surge.overtime.is_empty(),"MF-037 the surge plan stays within qualified coverage and hours using overtime: "+str(surge.rows))
	var text: String=page(game)
	for row in surge.rows:
		check(text.contains("%s: %s needed · %s regular · %s overtime · %s short" % ([row.role]+[row.needed,row.regular,row.overtime,row.gap].map(func(minutes): return L.duration(int(minutes))))),"the %s row is shown" % row.role)
	check(text.contains("PEAK · OVERTIME, A TEMPORARY WORKER OR DECLINING WORK") and text.contains("Overtime: wage cost") and text.contains("Temporary worker: wage cost") and text.contains("Decline work: wage cost"),"#1289 the labour plan page compares overtime, a temporary worker and declining work")
	# #1302: the draft survives a page change and a save and load, goes stale when availability changes, and a stale one is refused.
	check(People.draft(model).demand==1 and not People.draft(model).stale,"the chosen plan is kept as a current draft")
	game.people_surface.demand=0
	game.people_surface.show_skills()
	await settle()
	game.people_surface.show_roster()
	await settle()
	check(game.people_surface.demand==1 and page(game).contains("DRAFT kept at ") and page(game).contains("still current"),"the draft comes back as it was left after a page change")
	var reloaded=model.copy_model()
	reloaded.s=load("res://game/sim/save_validation.gd").normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(People.draft(reloaded).demand==1 and not People.draft(reloaded).stale and People.valid_draft(reloaded.s),"the draft survives save and load and still validates")
	var absent: Dictionary=model.s.workers[1]
	absent.incident_absences=[[model.s.minute,People.next_shift_window(model)[1]]]
	check(People.draft(model).stale,"an absence next shift marks the draft stale")
	game.people_surface.show_roster()
	await settle()
	check(page(game).contains("STALE: availability changed"),"the page marks the stale draft")
	var overtime_before: int=model.s.workers.map(func(worker): return People.overtime_minutes(worker,first+1)).reduce(func(a,b): return a+b,0)
	check(People.apply_draft(model,People.labour_plan(model,game.people_surface.labour_demand())).begins_with("The draft is stale") and model.s.workers.map(func(worker): return People.overtime_minutes(worker,first+1)).reduce(func(a,b): return a+b,0)==overtime_before and not People.draft(model).is_empty(),"a stale draft is refused, books nothing and stays")
	check(await click_link(game,"Discard the draft") and People.draft(model).is_empty(),"discard removes the draft")
	absent.erase("incident_absences")
	People.keep_draft(model,1)
	game.people_surface.show_roster()
	await settle()
	check(await click_link(game,"Apply this labour plan"),"the surge plan is applied by mouse")
	var planned: Array=surge.overtime.keys()
	check(planned.all(func(index): return People.overtime_minutes(model.s.workers[index],first+1)>0),"overtime is approved for the next shift")
	await end_shift(game)
	game.people_surface.show_roster()
	await settle()
	var again: Dictionary=People.labour_plan(model,game.people_surface.labour_demand())
	var repeated: Array=again.consequences.filter(func(line): return line.contains("overtime for 2 shifts running"))
	check(not repeated.is_empty() and page(game).contains("! "+repeated[0]),"MF-037 the next shift sees the repeated-overtime consequence before applying: "+str(again.consequences))
	dynamic.append_array(again.consequences)
	check(await click_link(game,"Apply this labour plan"),"the second surge is applied by mouse")
	await end_shift(game)
	await end_shift(game)
	var tired: Array=planned.filter(func(index): return People.overtime_streak(model.s.workers[index],first+2)>=2)
	check(not tired.is_empty(),"someone worked overtime on two shifts running: "+str(planned))
	for index in tired:
		var name: String=model.s.workers[index].name
		check(history_has(model,"%s starts shift %d tired after 2 shifts of overtime" % [name,first+3]),"MF-037 %s starts shift %d tired, in the shift history" % [name,first+3])
	game.people_surface.show_roster()
	await settle()
	var restricted: String=model.s.workers[3].name
	check(await click_link(game,"Restrict %s's duties: no handling for 2 shifts" % restricted),"restricted duties are set by mouse")
	check(page(game).contains("%s · " % restricted) and page(game).contains("restricted: no handlers"),"MF-037 restricted duties show on the roster")
	# #1290: a worker's idea from a recorded delay is raised, funded and shown with its protected time.
	var asker: String=model.s.workers[0].name
	model.log_event("%s waited 9m for a pallet at the brake" % asker)
	game.people_surface.show_roster()
	await settle()
	check(page(game).contains("IMPROVEMENT IDEAS") and page(game).contains("Recorded: ") and await click_link(game,"Ask %s for an idea" % asker),"#1290 the roster offers an idea from a recorded delay")
	check(page(game).contains("%s proposes: Remove the cause of this delay" % asker) and page(game).contains("waiting for your answer"),"#1290 the proposal names the worker and its delay")
	model.s.completed=maxi(int(model.s.completed),1) # a baseline needs something delivered
	check(await click_link(game,"Fund %s's idea now" % asker) and page(game).contains("trial running, 1h 0m protected"),"#1290 funding protects the time and starts the trial")
	proved.append("ACC-283 standard and surge plans within qualified coverage; repeated overtime visible the next shift and the shift after starts tired")

# ---------------------------------------------------------------- ACC-284 floor walk

func working_station(model) -> int:
	for index in model.s.stations.size():
		var busy: int=int(model.s.stations[index].busy)
		if busy>=0 and int(model.s.workers[busy].job)>=0 and int(model.s.workers[busy].remaining)>2: return index
	return -1

## people_surface_tests.gd:walk
func walk(game) -> void:
	var model=game.model
	var index: int=working_station(model)
	var guard: int=0
	while index<0 and guard<200 and not model.shift_ended():
		model.tick()
		guard+=1
		index=working_station(model)
	check(index>=0,"a machine is working")
	if index<0: return
	var operator: int=int(model.s.stations[index].busy)
	var worker: Dictionary=model.s.workers[operator]
	var job: Dictionary=model.s.jobs[int(worker.job)]
	job.due=int(model.s.minute)-1
	worker.wellbeing.fatigue=Wellbeing.TIRED+100
	var morale: int=int(worker.wellbeing.morale)
	game.people_surface.open_desk()
	await settle()
	check(await click_link(game,"Floor walk"),"the floor walk opens by mouse")
	check(await click_link(game,"Walk to "+station_name(game,index)),"the owner walks to the working machine by mouse")
	var text: String=page(game)
	check(text.contains("[explanation] %s at %s: order %02d" % [worker.name,station_name(game,index),int(job.id)+1]) and text.contains("choice: keep or re-sequence this batch"),"PX-049 the operator explains the batch: "+text.left(400))
	check(text.contains("[observation] Order %02d is due at %s and will finish late" % [int(job.id)+1,L.clock(int(job.due))]) and text.contains("choice: expedite or warn the customer"),"PX-049 a timely observation tied to a choice: "+text)
	check(text.contains("[concern] %s: I'm tired" % worker.name) and text.contains("choice: schedule a break after this batch"),"PX-049 the crew concern tied to a choice")
	check(int(worker.wellbeing.morale)==morale+1 and text.contains("You spoke with %s. Morale %d." % [worker.name,morale+1]),"the conversation lifts morale")
	for finding in People.floor_walk(model,index).findings: dynamic.append(finding.text)
	game.people_surface.show_walk()
	await settle()
	check(int(worker.wellbeing.morale)==morale+1,"a second talk the same shift does not lift morale again")
	check(await click_link(game,"Walk to "+station_name(game,index)),"walk again")
	check(page(game).contains("RELATIONSHIP NOTES") and page(game).contains("%s · spoken with 3 time(s)" % worker.name),"relationship notes count the conversations")
	check(await click_link(game,"Evidence · Order %02d" % (int(job.id)+1)),"the finding's evidence opens by mouse")
	check(header(game)=="ORDER TRAVELER","the order traveler opens from the walk: "+header(game))
	worker.wellbeing.fatigue=0
	proved.append("ACC-284 walk at a working machine: explanation, late observation and fatigue concern tied to choices; morale once a shift; evidence opens; notes kept")

# ---------------------------------------------------------------- ACC-285 crew advice

## people_surface_tests.gd:advice
func advice(game) -> void:
	var model=game.model
	var voices: Dictionary={}
	for worker in model.s.workers: voices[worker.name]=Surface.voice(worker)
	check(voices.values().has("careful") and (voices.values().has("upbeat") or voices.values().has("direct")),"the crew speaks in more than one voice: "+str(voices))
	game.people_surface.open_desk()
	await settle()
	check(await keyboard_link(game,"Crew advice"),"crew advice opens by keyboard")
	var text: String=page(game)
	var rows: Array=Surface.advice(model)
	check(rows.size()==model.s.workers.filter(func(worker): return not worker.has("departed")).size(),"one piece of advice per person")
	for row in rows:
		var line: String=game.people_surface.advice_text(row)
		check(text.contains(line),"%s's advice is on the page" % row.name)
		match row.voice:
			"direct": check(line.begins_with(row.name+": ") and line.contains(" Do this: "),"%s speaks directly" % row.name)
			"careful": check(line.contains("I've been keeping an eye on this.") and line.contains("If it were me, I'd"),"%s speaks carefully" % row.name)
			"upbeat": check(line.contains("Good news, this one's fixable.") and line.ends_with("!"),"%s speaks upbeat" % row.name)
		match row.evidence:
			"order":
				var job: Dictionary=model.s.jobs[int(row.id)]
				check(job.status=="Waiting" and int(job.stage) in model.s.workers[int(row.worker)].skills and line.contains("Order %02d is waiting for %s" % [int(row.id)+1,Model.TYPES[int(job.stage)]]),"PX-008 %s cites a real waiting order in their process" % row.name)
			"late": check(int(model.s.jobs[int(row.id)].due)<int(model.s.minute),"PX-008 %s cites a real late order" % row.name)
			"skill": check(model.s.workers.filter(func(other): return int(row.stage) in other.skills and not other.has("departed")).size()==1,"PX-008 %s cites a real single-person process" % row.name)
			"learn": check(int(row.stage) not in model.s.workers[int(row.worker)].skills,"PX-008 %s cites a real skill gap" % row.name)
			"wear": check(int(model.s.stations[int(row.station)].wear)>=Model.SERVICE_INTERVAL,"PX-008 %s cites real wear" % row.name)
			"fatigue": check(int(model.s.workers[int(row.worker)].wellbeing.fatigue)>=Wellbeing.TIRED,"PX-008 %s cites real fatigue" % row.name)
		check(row.evidence!="steady","%s points to evidence, not a generic remark" % row.name)
	await end_shift(game)
	for worker in model.s.workers: check(Surface.voice(worker)==voices[worker.name],"%s keeps their voice next shift" % worker.name)
	for minute in 12: model.tick()
	var rows_now: Array=Surface.advice(model)
	var cited: Array=rows_now.filter(func(row): return row.evidence in ["order","late","rework"])
	game.people_surface.show_advice()
	await settle()
	check(not cited.is_empty(),"someone cites an order: "+str(rows_now.map(func(row): return row.evidence)))
	if not cited.is_empty():
		check(await click_link(game,"Evidence · %s · Order %02d" % [cited[0].name,int(cited[0].id)+1]),"the cited order opens by mouse")
		check(header(game)=="ORDER TRAVELER" and page(game).contains("%02d" % (int(cited[0].id)+1)),"PX-008 the player inspects the order behind the advice")
	game.people_surface.show_advice()
	await settle()
	var gap: Array=rows_now.filter(func(row): return row.evidence in ["skill","learn"])
	if not gap.is_empty():
		check(await click_link(game,"Evidence · %s" % gap[0].name),"the skill evidence opens by mouse")
		check(header(game)=="CREW CLIPBOARD","the worker's clipboard shows their skills")
	proved.append("ACC-285 advice in a voice that stays each worker's, citing real waiting orders, skill gaps or machine condition; evidence opens by mouse")

# ---------------------------------------------------------------- ACC-287 overnight handover

## people_surface_tests.gd:overnight
func overnight(game) -> void:
	var model=game.model
	var shift: int=int(model.s.business.shift)
	check(model.s.delegation.roles.size()==4,"the leads carry over to the new shift")
	game.selected_station=1
	game.people_surface.show_cases()
	await settle()
	check(await click_link(game,"Script a quality hold in "),"a night quality hold is scripted by mouse")
	check(await click_link(game,"Script Sam's absence in "),"a night absence is scripted by mouse")
	var scripted: Array=model.s.delegation.cases.slice(model.s.delegation.cases.size()-2)
	game.people_surface.show_delegation()
	await settle()
	check(await click_link(game,"Floor lead: stop work at "+station_name(game,1)),"the floor lead stops work before the owner leaves")
	check(await click_link(game,"Owner override: clear stop-work at "+station_name(game,1)),"the owner overrides before leaving")
	game.report_panel.hide()
	check(People.start_break(model,0).contains("break"),"Mara takes a break")
	await settle()
	var marker: String=game.floor_painter.crew_status_marker(model.s.workers[0])
	game.people_surface.show_overnight()
	await settle()
	check(marker=="BREAK" and page(game).contains("Mara · on a break"),"HC-05 the handover shows the break the floor marker shows: "+marker)
	game.report_panel.hide()
	# The owner leaves: the shift runs on the live clock at the fastest speed.
	game.speed_picker.select(3)
	game.speed_picker.item_selected.emit(3)
	if not game.running: game.play_button.pressed.emit()
	for frame in 900:
		# G-102: an empty shelf stops the clock once a shift; this crew carries on without the material.
		if not game.running and not model.shift_ended() and game.status.text.begins_with("Paused: no order can start without"): game.toggle_run()
		if not game.running: break
		game._process(game.SECONDS_PER_TICK)
	await settle()
	check(model.shift_ended(),"the night shift runs to its end on the live clock: minute %d, %s" % [int(model.s.minute),game.status.text])
	check(scripted.all(func(record): return record.state in ["resumed","verified"] and record.has("responder")),"HC-05 the leads answered the night's cases: "+str(scripted.map(func(record): return [record.state,record.get("responder")])))
	game.people_surface.open_desk()
	await settle()
	check(await click_link(game,"Overnight handover"),"the handover opens by mouse")
	var text: String=page(game)
	check(text.begins_with("OVERNIGHT HANDOVER · shift %d" % shift) and text.contains("Floor lead: ") and text.contains("General manager: "),"who leads")
	for record in scripted:
		var responded: Array=model.s.delegation.audit.filter(func(entry): return entry.action=="respond" and entry.target==record.id)
		check(not responded.is_empty() and text.contains("respond %s" % record.id),"HC-05 the lead's response to %s is listed" % record.id)
	check(text.contains("OWNER OVERRIDES · 1") and text.contains("Owner (owner override) · stop work"),"the owner's override is listed")
	var waiting: Array=scripted.filter(func(record): return record.state!="verified")
	check(waiting.size()==2 and text.contains("FOLLOW-UP · %d case(s) not yet verified" % (model.s.delegation.cases.filter(func(record): return record.state!="verified").size())),"cases awaiting follow-up are listed")
	for worker in model.s.workers:
		check(text.contains("%s · %s" % [worker.name,game.people_surface.duty(worker)]),"%s's duty is shown" % worker.name)
		dynamic.append(game.people_surface.duty(worker))
	check(text.contains("SAFETY CONTROLS"),"the safety controls are listed")
	await end_shift(game)
	game.people_surface.show_cases()
	await settle()
	for record in scripted:
		check(await click_link(game,"Verify %s as " % record.id),"%s is verified next shift by mouse" % record.id)
	game.people_surface.show_overnight()
	await settle()
	check(page(game).contains("FOLLOW-UP · 0 case(s) not yet verified"),"the follow-up list clears once verified")
	proved.append("ACC-287 overnight on the live clock: leads answered the night's cases; handover lists leads, actions, override, follow-up, duties and controls; verified next shift")

# ---------------------------------------------------------------- ACC-286 handling and equipment

func site_scenario() -> Dictionary:
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.name="Handling bays"
	var mask: Array=[]
	for y in 10:
		var row: String=""
		for x in 12: row+="#" if x==4 and y not in [0,1,5] else "."
		mask.append(row)
	data.site={"width":12,"height":10,"receiving":[0,5],"mask":mask}
	data.stations=[{"kind":0,"x":1,"y":7},{"kind":1,"x":8,"y":2},{"kind":2,"x":8,"y":5}]
	data.workers=[{"name":"Mara","skills":[0],"x":1,"y":9,"hourly_wage":30},{"name":"Jules","skills":[0,1],"x":2,"y":9,"hourly_wage":30,"licences":["forklift"]},
		{"name":"Ren","skills":[1,2],"x":3,"y":9,"hourly_wage":30,"licences":["crane"]},{"name":"Sam","skills":[2],"x":5,"y":9,"hourly_wage":30}]
	data.overhead_cranes=[{"name":"Bay crane","bounds":[6,0,6,4],"capacity_kg":5000,"hook_cm":600}]
	return data

func truck(report: Dictionary, load_index: int, id: String) -> Dictionary:
	for row in report.plans[load_index].trucks:
		if row.id==id: return row
	return {}

## people_surface_tests.gd:handling
func handling(game) -> void:
	var error: String=game.start_workplace_case(JSON.stringify(site_scenario()))
	check(error.is_empty(),"the handling scenario loads: "+error)
	if not error.is_empty(): return
	if game.shell.is_open(): game.shell.enter_session()
	await settle()
	var model=game.model
	var surface=game.people_surface
	surface.handling_profile="standard"
	surface.handling_aid=""
	surface.bay_lift=0
	game.selected_station=1
	surface.open_desk()
	await settle()
	check(await click_link(game,"Handling and equipment"),"handling opens by mouse at the selected machine")
	var text: String=page(game)
	check(header(game)=="HANDLING AND EQUIPMENT" and text.begins_with("HANDLING AND EQUIPMENT · Assembly"),"the page is for the selected machine: "+text.left(60))
	# HF-13 manual handling.
	var box: Dictionary=Handling.plan(Surface.TASKS[0],"standard","")
	check(box.method=="cart" and text.contains("Panel box (light, awkward) · 9 kg") and text.contains("plan: cart"),"HF-13 the light awkward box needs a cart: "+str(box.method))
	var tote: Dictionary=Handling.plan(Surface.TASKS[1],"standard","")
	var repeated: Dictionary=Handling.plan(Surface.TASKS[2],"standard","")
	check(tote.method=="manual" and repeated.method!="manual" and float(Surface.TASKS[1].mass_kg)==float(Surface.TASKS[2].mass_kg),"HF-13 the same tote repeated from the floor changes the plan: "+repeated.method)
	check(text.contains("Bracket tote · 11 kg · limit %.1f kg" % float(tote.lift.limit_kg)) and text.contains("Bracket tote from the floor, repeated · 11 kg") and text.contains("plan: "+repeated.method),"both totes are shown with their plans")
	check(text.contains("Fixture plate (two-person) · 40 kg · reviewed method required"),"HF-13 a team lift needs a reviewed method")
	for task in Surface.TASKS:
		for reason in Handling.plan(task,"standard","").lift.reasons: dynamic.append(reason)
	check(await click_link(game,"Plan with a platform cart"),"the cart plan is chosen by mouse")
	var carted: Dictionary=Handling.plan(Surface.TASKS[0],"standard","cart")
	text=page(game)
	check(carted.ok and text.contains("plan: "+carted.method) and text.contains("push: starting %d N, keeping it moving %d N · within the site limits" % [int(carted.push.initial_n),int(carted.push.sustained_n)]),"HF-13 the cart plan passes with the push assessed separately")
	dynamic.append(carted.method)
	check(await click_link(game,"Plan without an aid"),"back to no aid")
	check(await click_link(game,"Switch site profile to: Mixed-workforce site"),"the site profile is changed by mouse")
	var cautious: Dictionary=Handling.plan(Surface.TASKS[1],"cautious","")
	check(float(cautious.lift.limit_kg)<float(tote.lift.limit_kg) and page(game).contains("site profile: Mixed-workforce site") and page(game).contains("Bracket tote · 11 kg · limit %.1f kg" % float(cautious.lift.limit_kg)),"HF-13 the limit depends on the selected site profile, not a universal figure")
	check(await click_link(game,"Switch site profile to: Standard site"),"back to the standard profile")
	# HF-15 equipment against the bay and the crane runway.
	var report: Dictionary=surface.handling_report(1)
	check(int(report.bay.aisle_mm)==4000,"the bay in front of Assembly is two tiles deep: "+str(report.bay))
	var counterbalance: Dictionary=truck(report,0,"counterbalance_2t5")
	check(not counterbalance.check.ok and counterbalance.check.failed==["turn"] and counterbalance.check.checks[0].ok,"HF-15 the counterbalance truck is within capacity but cannot turn into the bay: "+str(counterbalance.check.failed))
	text=page(game)
	check(text.contains("Counterbalance truck 2.5 t · cannot do it: turn\n") and text.contains("FAIL turn: loaded turn needs a 4050 mm aisle; the bay has 4000 mm"),"the turn failure is shown with its evidence")
	check(report.plans[0].options!=report.plans[1].options and not report.plans[1].options.is_empty() and int(Surface.LOADS[0].kg)==int(Surface.LOADS[1].kg),"HF-15 two 900 kg loads have different handling options: %s / %s" % [report.plans[0].options,report.plans[1].options])
	check(text.contains("Sheet stock pallet · 900 kg · 1200 × 1000 mm · options: Reach truck 1.6 t, Powered pallet truck 2 t") and text.contains("Long panel crate · 900 kg · 1900 × 2300 mm · options: Powered pallet truck 2 t"),"both loads' options are shown")
	check(report.crane.ok and text.contains("OVERHEAD CRANE · Bay crane · can lift here"),"HF-15 the crane can lift inside its runway with a licensed operator")
	for plan in report.plans:
		for row in plan.trucks:
			for entry in row.check.checks: dynamic.append(entry.evidence)
	game.selected_station=0
	surface.show_handling(0)
	await settle()
	var outside: Dictionary=surface.handling_report(0)
	check(not outside.crane.ok and "runway" in outside.crane.failed and page(game).contains("cannot lift here: runway") and page(game).contains("FAIL runway: bay (1, 7) outside the runway"),"HF-15 a crane cannot reach a bay outside its runway")
	for entry in outside.crane.checks: dynamic.append(entry.evidence)
	# HF-16 route, clearance conflict, re-route, wait and pause.
	surface.show_handling(1)
	await settle()
	var crate: Dictionary=truck(report,1,"pallet_truck_2t")
	check(report.routes.size()==2 and crate.route.feasible and crate.route.action=="reroute" and int(crate.route.route)==1,"HF-16 the wide crate re-routes around the narrow door: "+str([crate.route.action,crate.route.get("route")]))
	var conflict: Dictionary=crate.route.conflicts[0] if not crate.route.conflicts.is_empty() else {}
	check(not conflict.is_empty() and conflict.object=="wall" and conflict.load=="Long panel crate" and str(conflict.segment).begins_with("S"),"HF-16 the clearance conflict names the object, segment and load: "+str(conflict))
	check(page(game).contains("clearance conflict: wall at %s: Long panel crate needs 2600 mm, 2000 mm clear" % conflict.get("segment","")) and page(game).contains("on route 2 · reroute"),"the conflict and the re-route are shown")
	dynamic.append(str(conflict.get("text","")))
	var pallet_route: Dictionary=truck(report,0,"reach_1t6").route
	check(pallet_route.feasible and int(pallet_route.route)==0 and pallet_route.action=="proceed","the pallet takes the short route")
	var before_seconds: float=float(pallet_route.seconds)
	model.s.workers[3].cell=[4,5]
	var held: Dictionary=surface.handling_report(1)
	check(truck(held,0,"reach_1t6").route.action=="wait" and float(truck(held,0,"reach_1t6").route.wait_seconds)>0.0,"HF-16 a person on the route makes the truck wait at the segment entry, not drive through")
	surface.show_handling(1)
	await settle()
	check(page(game).contains("is held by Sam for 45 s"),"the hold is shown")
	model.s.workers[3].cell=[5,9]
	check(model.place(0,Vector2i(4,0),0,0,false).is_empty() or model.s.stations[0].cell==[4,0],"Cutting is moved into the top doorway")
	var paused_report: Dictionary=surface.handling_report(1)
	check(not truck(paused_report,1,"pallet_truck_2t").route.feasible and truck(paused_report,1,"pallet_truck_2t").route.action=="pause","HF-16 with both doors too narrow the crate pauses: "+str(truck(paused_report,1,"pallet_truck_2t").route.action))
	surface.show_handling(1)
	await settle()
	check(page(game).contains("journey: pause"),"the pause is shown")
	# Moving the machine changes the bay and the journey.
	check(model.place(1,Vector2i(10,2),1,0,false).is_empty() or model.s.stations[1].cell==[10,2],"Assembly is relocated")
	var moved: Dictionary=surface.handling_report(1)
	check(int(moved.bay.aisle_mm)==6000 and truck(moved,0,"counterbalance_2t5").check.ok,"HF-15 after the move the counterbalance truck can turn into the bay")
	check(absf(float(truck(moved,0,"reach_1t6").route.seconds)-before_seconds)>0.5,"HF-16 moving the machine changes the journey: %.1f s to %.1f s" % [before_seconds,float(truck(moved,0,"reach_1t6").route.seconds)])
	# HF-17 compare options and a retained unit.
	surface.show_handling(1)
	await settle()
	text=page(game)
	for row in moved.compare:
		check(text.contains("%s · %d moves a shift (%+d)" % [str(row.option).replace("_"," "),int(row.capacity),int(row.capacity_change)]) and text.contains("%d operator minutes, %d driver(s) · cash now %s" % [int(row.operator_minutes),int(row.drivers_needed),L.money(int(row.cash_now))]),"HF-17 %s shows capacity, labour and cash" % row.option)
	var options: Dictionary={}
	for row in moved.compare: options[row.option]=row
	check(int(options.buy.capacity_change)>0 and int(options.buy.cash_now)>int(options.lease.cash_now) and int(options.lease.per_shift)>int(options.buy.per_shift) and int(options.dock_slot.drivers_needed)==1 and int(options.buy.drivers_needed)==2,"HF-17 buying and leasing add capacity and a driver; lease trades cash now for cost per shift; a dock slot adds no labour")
	check(await click_link(game,"Lease a counterbalance truck for the peak"),"a truck is leased by mouse")
	var units: Array=model.s.get(Equipment.KEY,{}).get("units",[])
	check(units.size()==1 and units[0].leased and page(game).contains("EQ-01 Counterbalance truck 2.5 t · leased · since shift 1"),"HF-17 the leased unit is recorded with its condition and hours")
	model.s.equipment.units[0].assigned=true
	for minute in 61: model.tick()
	surface.show_handling(1)
	await settle()
	check(int(units[0].minutes)>=60 and page(game).contains("1h %02dm worked" % (int(units[0].minutes)%60)),"HF-17 hours worked accumulate on the unit")
	check(await click_link(game,"Change bay lift height to 3.0 m"),"the bay height is raised by mouse")
	check(page(game).contains("bay lift 3.0 m") and page(game).contains("FAIL lift_height: 3.0 m bay, 0.2 m maximum lift"),"the pallet truck cannot reach a 3 m bay")
	surface.bay_lift=0
	proved.append("ACC-286 manual tasks against a site profile, trucks and crane against the bay and runway, conflict re-route wait and pause, a move changing the bay and journey, options compared, unit leased and retained")

# ---------------------------------------------------------------- ACC-289 menu, fit, cost, Spanish

## people_surface_tests.gd:menu
func menu(game) -> void:
	game.report_panel.hide()
	await settle()
	var popup: PopupMenu=game.game_menu.get_popup()
	var index: int=popup.get_item_index(15)
	check(index>=0 and popup.get_item_text(index)=="People desk" and not popup.get_item_tooltip(index).is_empty(),"the Game menu lists People desk with a tooltip")
	game.game_menu.grab_focus()
	key(KEY_ENTER)
	await settle(2)
	check(popup.visible,"Enter opens the Game menu")
	var steps: int=0
	while popup.get_focused_item()!=index and steps<40:
		key(KEY_DOWN)
		steps+=1
		await process_frame
	key(KEY_ENTER)
	await settle(2)
	check(header(game)=="PEOPLE DESK" and game.report_panel.visible,"Enter opens the PEOPLE DESK by keyboard: "+header(game))
	L.select_locale("es")
	game.localise_toolbar()
	check(popup.get_item_text(index)!="People desk" and popup.get_item_tooltip(index)!=game.GAME_MENU_TIPS[15],"the entry and its tooltip read in Spanish: "+popup.get_item_text(index))
	game.hud_panels.open_people()
	var desk: Button=game.people_panel.find_child("PeopleDesk",true,false)
	check(desk.text==L.t("People desk") and desk.text!="People desk","the crew panel button reads in Spanish")
	game.people_panel.hide()
	L.select_locale("en")
	game.localise_toolbar()
	proved.append("ACC-289 People desk from the Game menu by keyboard and the crew panel by mouse, tooltips in English and Spanish")

func show_page(game, name: String) -> void:
	var surface=game.people_surface
	match name:
		"desk": surface.open_desk()
		"delegation": surface.show_delegation()
		"audit": surface.show_audit("")
		"cases": surface.show_cases()
		"roster": surface.show_roster()
		"walk": surface.show_walk(People.floor_walk(game.model,1),1)
		"advice": surface.show_advice()
		"handling": surface.show_handling(1)
		"overnight": surface.show_overnight()
	await settle(4)

func cut(button: Button) -> String:
	if button.size.x<button.get_combined_minimum_size().x-0.5: return "%s is narrower than its text" % button.text
	if button.size.y<button.get_combined_minimum_size().y-0.5: return "%s is shorter than its text" % button.text
	if button.text_overrun_behavior!=TextServer.OVERRUN_NO_TRIMMING and button.autowrap_mode==TextServer.AUTOWRAP_OFF:
		var style=button.get_theme_stylebox("normal")
		var width: float=button.get_theme_font("font").get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,button.get_theme_font_size("font_size")).x+style.get_margin(SIDE_LEFT)+style.get_margin(SIDE_RIGHT)
		if width>button.size.x+1: return "%s is truncated" % button.text
	return ""

## people_surface_tests.gd:fit — the inventory_screen_tests.gd measure, through the rendered rects.
func fit(game, label: String) -> void:
	var view: Rect2=game.get_viewport_rect().grow(0.5)
	var panel: Control=game.report_panel
	var scroll: ScrollContainer=game.report_scroll
	var text: Label=game.report_text
	fitted+=1
	check(panel.visible,"%s: the clipboard is open" % label)
	check(view.encloses(panel.get_global_rect()),"%s: the clipboard stays on screen %s in %s" % [label,str(panel.get_global_rect()),str(view)])
	check(panel.get_global_rect().encloses(scroll.get_global_rect().grow(-0.5)),"%s: the page area stays inside the clipboard" % label)
	check(not text.is_visible_in_tree() or text.get_global_rect().end.x<=scroll.get_global_rect().end.x+1,"%s: the page text is not wider than its area" % label)
	check(text.get_visible_line_count()+text.lines_skipped==text.get_line_count() and text.size.y>=text.get_combined_minimum_size().y-0.5,"%s: every line of the page is laid out (%d of %d)" % [label,text.get_visible_line_count(),text.get_line_count()])
	check(text.text.length()>20,"%s: the page has content" % label)
	var title: Label=game.session_panels.report_header
	check(panel.get_global_rect().grow(0.5).encloses(title.get_global_rect()) and title.get_theme_font("font").get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,title.get_theme_font_size("font_size")).x<=title.size.x+1,"%s: the page title %s fits untrimmed" % [label,title.text])
	var area: Rect2=scroll.get_global_rect()
	check(area.size.x>=200 and area.size.y>=60,"%s: the page area is usable (%s)" % [label,str(area.size)])
	var shown: Array=game.report_links.get_children().filter(func(node): return node is Button and node.is_visible_in_tree())
	for button in shown:
		var problem: String=cut(button)
		check(problem.is_empty(),"%s: %s" % [label,problem])
		var rect: Rect2=button.get_global_rect()
		check(rect.position.x>=area.position.x-1 and rect.end.x<=area.end.x+1,"%s: %s stays inside the page area sideways %s in %s" % [label,button.text,str(rect),str(area)])
	if shown.is_empty(): return
	shown.back().grab_focus()
	await settle(3)
	var last: Rect2=shown.back().get_global_rect()
	check(last.position.y>=area.position.y-1 and last.end.y<=area.end.y+1,"%s: the last action is scrolled into view %s in %s" % [label,str(last),str(area)])
	scroll.scroll_vertical=0

## people_surface_tests.gd:fit_pages
func fit_pages(game) -> void:
	for locale in ["en","es"]:
		L.select_locale(locale)
		game.localise_toolbar()
		for window in FIT_WINDOWS:
			root.size=window
			await settle(3)
			for name in ["desk","delegation","audit","cases","roster","walk","advice","handling","overnight"]:
				await show_page(game,name)
				await fit(game,"%s %d×%d %s" % [name,window.x,window.y,locale])
	L.select_locale("en")
	game.localise_toolbar()
	root.size=Vector2i(1440,900)
	await settle(3)
	proved.append("ACC-289 every PEOPLE DESK page fits 640×360 and 800×600 in English and Spanish (%d page checks)" % fitted)

## Frame cost with a desk page open against the floor alone (paused clock, same scene), and the cost of
## building the heaviest page. people_surface_tests.gd:frame_cost
func frame_cost(game) -> void:
	game.running=false
	game.report_panel.hide()
	await settle(3)
	var closed: float=await process_cost(game)
	game.people_surface.show_handling(1)
	await settle(3)
	var open: float=await process_cost(game)
	var started: int=Time.get_ticks_usec()
	game.people_surface.show_handling(1)
	var build: int=Time.get_ticks_usec()-started
	cost={"floor_us":roundi(closed),"page_open_us":roundi(open),"handling_build_us":build}
	print("PEOPLE_DESK_COST "+JSON.stringify(cost))
	check(open<=closed*1.25+300.0,"an open desk page adds no per-frame cost: %.0f us open, %.0f us floor" % [open,closed])
	check(build<250000,"the heaviest page builds once per click in under 250 ms: %d us" % build)
	game.report_panel.hide()
	proved.append("ACC-289 desk pages cost nothing per frame (%s)" % JSON.stringify(cost))

func process_cost(game) -> float:
	var total: int=0
	for frame in 40:
		var started: int=Time.get_ticks_usec()
		game._process(1.0/60.0)
		total+=Time.get_ticks_usec()-started
		await process_frame
	return float(total)/40.0

## people_surface_tests.gd:spanish
func spanish(game) -> void:
	var literal=RegEx.create_from_string("L\\.(?:t|f)\\(\\s*\"((?:[^\"\\\\]|\\\\.)*)\"")
	var source: String=FileAccess.get_file_as_string("res://game/ui/people_surface.gd")
	for found in literal.search_all(source):
		var text: String=found.get_string(1).replace("\\n","\n").replace("\\\"","\"")
		check(L.has_spanish(text),"people_surface.gd: no Spanish for \"%s\"" % text)
	var words: Array=["Dock lead","Floor lead","Quality lead","General manager","purchase","stop_work","service","overtime","quality_hold","appoint","escalate","respond","verify",
		"absence","injury","breakdown","supplier_delay","scheduled","active","responded","resumed","verified","fired","escalated","operators","handlers","quality","maintenance","supervisors",
		"observation","explanation","concern","production event","skill gap","Standard shift","Surge","Standard site","Mixed-workforce site","Platform cart","capacity","load_centre",
		"lift_height","fork_entry","turn","runway","hook_reach","configuration","operator","current","buy","lease","dock_slot","route","proceed","wait","reroute","pause",
		"Counterbalance truck 2.5 t","Reach truck 1.6 t","Powered pallet truck 2 t","completed","missed","onboarding","People desk"]
	for task in Surface.TASKS: words.append(task.name)
	for load_index in Surface.LOADS: words.append(load_index.name)
	for profile in Handling.PROFILES.values(): words.append(profile.source)
	for text in Delegation.PREVENTION.values(): words.append(text)
	for phrase in ["keep or re-sequence this batch","expedite or warn the customer","schedule a break after this batch","repair or re-route the work","schedule service","assign cover or release work","none"]: words.append(phrase)
	for word in words: check(L.has_spanish(word),"no Spanish for "+word)
	var names: Array=["Mara","Jules","Ren","Sam","Avery","Dani","Kit","Noor","Tomas","Lena"]  ## crew names are data
	for text in dynamic:
		if text.is_empty() or text in names: continue
		var misses: Array=L.untranslated_parts(text).filter(func(part): return part not in names)
		check(misses.is_empty(),"model text without Spanish: %s %s" % [text,str(misses)])
	L.select_locale("es")
	game.localise_toolbar()
	for name in ["desk","delegation","cases","roster","advice","handling","overnight"]:
		await show_page(game,name)
		for english in ["PEOPLE DESK","DELEGATION","SITE CASES","ROSTER BOARD","CREW ADVICE","HANDLING AND EQUIPMENT","OVERNIGHT HANDOVER","acting now","LABOUR PLAN","site profile","Evidence:"]:
			check(not page(game).contains(english),"%s reads in Spanish (found \"%s\"): %s" % [name,english,page(game).left(80)])
	L.select_locale("en")
	game.localise_toolbar()
	proved.append("Spanish desk literals, menu entry and model messages")
