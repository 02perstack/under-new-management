extends SceneTree
## ACC-250 (PX-043, PX-044) delegation with limits, a named backup and an audit trail;
## ACC-251 (HF-29) site roles with recovery authority and scripted cases.

const L=preload("res://game/ui/localization.gd")
const Model=preload("res://game/sim/simulation.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const ScenarioIO=preload("res://game/sim/scenario_io.gd")
var failures: Array[String]=[]
var checks: int=0

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)

func _initialize() -> void:
	delegation_with_backup()
	past_the_limit()
	next_step()
	responsibility()
	audit_trail()
	recovery_cases()
	scenario_cases()
	cover_must_be_free()
	case_files()
	succession()
	succession_page_state()
	print("Delegation build 16A: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty():
		print("PASS: delegation %d checks: ACC-250 limits, named backup and audit trail; ACC-251 site roles, scripted cases, escalation, resume and verification." % checks)
	quit(0 if failures.is_empty() else 1)

## #1591: a limit is passed only with a reason; the record then says how far, why, who was told and when.
func past_the_limit() -> void:
	var model=business()
	Delegation.appoint(model,"dock",1,2,600)
	var cash: float=model.s.cash
	model.choose_supplier(0,1)
	var refused: Dictionary=Delegation.act(model,"dock","purchase",0,0,"  ")
	check(not refused.ok and model.s.cash==cash and not refused.record.has("beyond"),"without a reason the limit holds")
	var done: Dictionary=Delegation.act(model,"dock","purchase",0,0,"Twenty-two people have one way down")
	check(done.ok and model.s.cash==cash-800 and done.record.beyond==200 and done.record.why.begins_with("Twenty-two") and Delegation.untold(model).size()==1,"with a reason it is done and recorded: "+str(done))
	check(model.validate_state() and Delegation.valid_state(model.s),"the record is a valid save before anybody is told")
	check(not Delegation.act(model,"dock","purchase",0).ok,"the next purchase needs its own reason")
	for minute in 9: model.tick()
	check(Delegation.tell(model,"Mara") and done.record.told.who=="Mara" and int(done.record.told.minute)==int(done.record.minute)+9 and not Delegation.tell(model,"Ren"),"who was told, and when, is written once: "+str(done.record))
	var loaded: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	check(Delegation.valid_state(loaded),"and survives a save")
	for broken in [{"beyond":0},{"why":""},{"told":{"who":"Mara","minute":99999}}]:
		var copy: Dictionary=loaded.duplicate(true)
		copy[Delegation.KEY].audit.filter(func(entry): return entry.has("beyond"))[0].merge(broken,true)
		check(not Delegation.valid_state(copy),"a damaged record is refused: "+str(broken))

## #1288: a successor's readiness comes from practice and a handover that costs both people working minutes, and
## a named absence shows covered and uncovered minutes with one stand-in counted for one duty.
func succession() -> void:
	var model=business()
	var workers: Array=model.s.workers
	check(Delegation.name_successor(model,"quality",0).begins_with("Appoint") and Delegation.successor_state(model,"quality")=="","an unheld duty has no successor")
	workers[2].skills=[0,2]
	workers[3].skills=[2]
	workers[0].skills=[0]
	Delegation.appoint(model,"quality",2,3,100)
	check(Delegation.name_successor(model,"quality",2).begins_with("Choose someone else"),"the holder cannot succeed themselves")
	Delegation.name_successor(model,"quality",0)
	check(Delegation.successor_state(model,"quality")=="untrained","a successor without Inspection is untrained")
	workers[0].practice={"kind":1,"mentor":2,"remaining":0}
	check(Delegation.successor_state(model,"quality")=="untrained","practice on another process is no evidence for the quality duty")
	workers[0].practice={"kind":2,"mentor":2,"remaining":5}
	check(Delegation.successor_state(model,"quality")=="in practice","running Inspection practice shows")
	workers[0].practice.remaining=0
	check(Delegation.successor_state(model,"quality")=="awaiting sign-off","finished practice waits for sign-off")
	check(Delegation.start_handover(model,"quality").begins_with("Name a successor"),"no handover before the skill is signed off")
	workers[0].erase("practice")
	workers[0].skills.append(2)
	check(Delegation.successor_state(model,"quality")=="needs handover","a signed-off skill still needs the handover")
	workers[3].incident_absences=[[int(model.s.minute),int(model.s.minute)+500]]
	workers[2].incident_absences=[[int(model.s.minute)+100,int(model.s.minute)+500]]
	check(Delegation.start_handover(model,"quality").contains("handing over") and int(workers[2].training)==Delegation.HANDOVER_MINUTES and int(workers[0].training)==Delegation.HANDOVER_MINUTES,"the handover takes both people's working time")
	check(not model.available_for_assignment(workers[2],2) and round_trip(model),"neither can take a batch meanwhile, and it saves")
	check(Delegation.name_successor(model,"quality",1).begins_with("Let the handover"),"a running handover is not cut short")
	for minute in Delegation.HANDOVER_MINUTES+2: model.tick()
	check(Delegation.successor_state(model,"quality")=="ready" and int(workers[2].training)==0,"after the minutes are worked the successor is ready")
	while int(model.s.minute)<105: model.tick()
	workers[0].training=0
	workers[0].task="Available"
	workers[0].job=-1
	check(Delegation.acting(model,"quality").get("authority","")=="successor to "+str(workers[2].name),"with holder and backup away the ready successor acts: "+str(Delegation.acting(model,"quality")))
	Delegation.appoint(model,"quality",3,2,100)
	check(Delegation.successor_state(model,"quality")=="needs handover","a new holder has not handed anything over")
	workers[0].departed=1
	check(Delegation.successor_state(model,"quality")=="left the company","a successor who left is not cover")

func succession_page_state() -> void:
	var model=business()
	var workers: Array=model.s.workers
	Delegation.appoint(model,"dock",0,3,100)
	Delegation.appoint(model,"gm",1,3,100)
	var usual: Array=Delegation.duty_cover(model)
	var length: int=int(usual[0].covered)+int(usual[0].uncovered)
	check(usual.size()==2 and length==model.SHIFT_LENGTH,"every held duty is counted over the whole shift: "+str(usual))
	var one: Array=Delegation.duty_cover(model,[0])
	check(one[0].covered>0 and one[0].by.keys()==[3],"one absence is covered by the backup: "+str(one))
	var both: Array=Delegation.duty_cover(model,[0,1])
	var stood: int=int(both[0].covered)+int(both[1].covered)
	check(stood==int(one[0].covered) and int(both[0].uncovered)+int(both[1].uncovered)==2*length-stood,"one backup for two duties at once counts once: "+str(both))
	Delegation.name_successor(model,"dock",2)
	check(Delegation.duty_cover(model,[0,1])==both,"an unprepared successor covers nothing")
	model.s.delegation.roles.dock.successor.handover="done"
	var prepared: Array=Delegation.duty_cover(model,[0,1])
	check(prepared[0].covered>0 and prepared[1].covered>0 and prepared[0].by.keys()==[2] and prepared[1].by.keys()==[3],"a prepared successor frees the backup for the other duty: "+str(prepared))
	model.s.delegation.roles.dock.successor.handover="later"
	check(not Delegation.valid_state(model.s),"an unknown handover state is refused on load")

func round_trip(model) -> bool:
	var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	return Save.check_state(restored) and Delegation.valid_state(restored) and model.validate_state()

func business():
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=true
	return model

## #1301: the owner of the next step at a stopped machine and the one action they may take.
func next_step() -> void:
	var model=business()
	model.s.stations[0].broken=true
	check(Delegation.next_step(model,0,"").is_empty() and Delegation.next_step(model,0,"Repair needed").who=="","an idle machine has no next step and a stopped one with nobody acting goes to the owner")
	Delegation.appoint(model,"floor",1,2,model.SERVICE_COST*2)
	var blocked: Dictionary=Delegation.next_step(model,0,"Output blocked")
	check(blocked.who=="Jules" and blocked.action=="" and not blocked.allowed,"a blocked output names its owner and has no delegated action")
	var repair: Dictionary=Delegation.next_step(model,0,"Repair needed")
	check(repair.allowed and repair.action=="service" and repair.left==model.SERVICE_COST*2,"the floor lead may service a broken machine within the limit: "+str(repair))
	model.s.stations[0].broken=false
	check(Delegation.next_step(model,0,"Stopped by lead").action=="stop_work" and Delegation.next_step(model,0,"Stopped by lead").allowed,"a lead stop can be resumed by the floor lead")
	var refused: Dictionary=Delegation.act(model,"dock","service",0)
	check(not refused.ok and Delegation.next_step(model,0,"Stopped by lead").allowed,"next_step reads the rules and changes nothing: another role is still refused")

## #1299: switching responsibility changes the view only; every refusal before is a refusal after, and escalation names who can act.
func responsibility() -> void:
	var model=business()
	Delegation.appoint(model,"dock",0,1,1000)
	Delegation.appoint(model,"floor",1,2,model.SERVICE_COST*2)
	var attempts: Array=[["dock","service",0],["dock","stop_work",0],["floor","purchase",0],["floor","quality_hold",0],["gm","service",99]]
	var before: Array=attempts.map(func(a): return Delegation.act(model.copy_model(),a[0],a[1],a[2]).ok)
	var roles_before: String=JSON.stringify(model.s.delegation.roles)
	var cash: int=model.s.cash
	check(Delegation.choose_responsibility(model,"nobody").begins_with("Choose") and Delegation.responsibility(model)=="","an unknown responsibility is refused")
	var views: Array=[]
	for id in Delegation.RESPONSIBILITIES:
		check(Delegation.choose_responsibility(model,id).contains("not what anyone may do"),"%s: the switch says it grants nothing" % id)
		views.append(Delegation.RESPONSIBILITIES[id].desk)
		check(attempts.map(func(a): return Delegation.act(model.copy_model(),a[0],a[1],a[2]).ok)==before,"%s: every action keeps its answer after switching" % id)
	check(JSON.stringify(model.s.delegation.roles)==roles_before and model.s.cash==cash and not before.all(func(ok): return ok),"switching leaves roles and cash alone and some actions stay refused")
	check(views[0]!=views[1] and views[1]!=views[2],"each responsibility orders the desk differently")
	Delegation.choose_responsibility(model,"supervisor")
	check(Delegation.escalation(model,"purchase")=="Dock lead Mara" and Delegation.escalation(model,"service")=="","a supervisor escalates a purchase to the dock lead and may take a service")
	Delegation.choose_responsibility(model,"maintenance")
	check(Delegation.escalation(model,"quality_hold").contains("nobody acting"),"an action whose role nobody holds says so: "+Delegation.escalation(model,"quality_hold"))
	check(Delegation.valid_state(JSON.parse_string(JSON.stringify(model.s))) and not Delegation.valid_state({"responsibility":"king"}),"the setting survives a save and a crafted one is rejected")

## PX-043: a qualified delegate, a spending limit and a fallback; the backup observes the same rules.
func delegation_with_backup() -> void:
	var model=business()
	var quote: int=model.material_quote(0,0)
	check(Delegation.appoint(model,"quality",0,3,500).begins_with("Choose a qualified"),"Mara (Cutting only) cannot hold the quality role")
	check(Delegation.appoint(model,"dock",0,0,500).begins_with("Name a different"),"the backup must be a different person")
	check(Delegation.appoint(model,"dock",0,1,Delegation.MAX_LIMIT+1).contains("limits run"),"limits are bounded")
	check(Delegation.appoint(model,"dock",0,1,quote*2+quote/2).contains("backup Jules"),"dock lead Mara with backup Jules")
	var first: Dictionary=Delegation.act(model,"dock","purchase",0)
	check(first.ok and first.record.actor=="Mara" and first.record.authority=="holder" and first.record.amount==quote,"the holder buys within the limit: "+str(first.record))
	model.s.workers[0].incident_absences=[[model.s.minute,model.s.minute+40]]
	check(Delegation.acting(model,"dock").get("index",-1)==1,"Mara's absence makes Jules the acting dock lead")
	var second: Dictionary=Delegation.act(model,"dock","purchase",0)
	check(second.ok and second.record.actor=="Jules" and second.record.authority=="backup for Mara","the backup acts during the absence: "+str(second.record))
	var third: Dictionary=Delegation.act(model,"dock","purchase",0)
	check(not third.ok and third.record.actor=="Jules" and third.record.reason.contains("exceed"),"the backup observes the same running limit: "+third.text)
	check(Delegation.remaining(model,"dock")==quote/2,"the limit is shared by holder and backup")
	var scope: Dictionary=Delegation.act(model,"dock","stop_work",0)
	check(not scope.ok and scope.record.reason.contains("outside"),"the backup has the holder's scope, no more")
	model.s.workers[1].incident_absences=[[model.s.minute,model.s.minute+40]]
	var nobody: Dictionary=Delegation.act(model,"dock","purchase",1)
	check(not nobody.ok and nobody.record.reason.begins_with("Neither"),"with both away nobody acts")
	check(round_trip(model),"delegation state survives save and reload")
	# A new shift resets the per-shift spend.
	model.s.minute=model.shift_limit()
	check(model.next_business_shift().begins_with("New shift"),"the shift advances")
	check(Delegation.remaining(model,"dock")==quote*2+quote/2,"the spending limit resets each shift")
	# The floor lead's overtime approvals use the same budget rules.
	var floor_model=business()
	check(Delegation.appoint(floor_model,"floor",1,2,80).contains("Floor lead"),"floor lead Jules with backup Ren")
	var overtime: Dictionary=Delegation.act(floor_model,"floor","overtime",3,60)
	check(overtime.ok and overtime.record.amount==45 and floor_model.s.workers[3].overtime_log.size()==1,"60m of overtime commits $45 of the budget: "+str(overtime.record))
	check(not Delegation.act(floor_model,"floor","overtime",3,60).ok,"a second 60m would exceed the $80 limit")
	var stop: Dictionary=Delegation.act(floor_model,"floor","stop_work",0)
	check(stop.ok and floor_model.s.stations[0].stop_work and stop.record.before=="stop-work off · budget $35 left" and stop.record.after.begins_with("stop-work on"),"stop-work is a delegated decision: "+str(stop.record))
	check(round_trip(floor_model),"floor delegation round trip")

## PX-044: who acted, when, the authority and what changed, for every delegated action.
func audit_trail() -> void:
	var model=business()
	var quote: int=model.material_quote(1,0)
	Delegation.appoint(model,"dock",0,1,quote)
	for minute in range(3): model.tick()
	var done: Dictionary=Delegation.act(model,"dock","purchase",1)
	var record: Dictionary=done.record
	check(record.minute==3 and record.shift==1 and record.role=="dock" and record.action=="purchase" and record.target=="Electrical kits","when and what: "+str(record))
	check(record.before.contains("0 Electrical kits incoming") and record.after.contains("8 Electrical kits incoming"),"the order change is recorded")
	check(record.before.contains("budget %s left" % Model.dollars(quote)) and record.after.contains("budget $0 left"),"the budget change is recorded")
	var refused: Dictionary=Delegation.act(model,"dock","purchase",1)
	check(refused.record.result=="refused" and refused.record.amount==0,"refusals are audited too")
	var trail: Array=model.s.delegation.audit
	check(trail.size()==3 and trail[0].action=="appoint" and trail[0].authority=="owner","the appointment opens the trail")
	check(trail.map(func(entry): return int(entry.id))==[1,2,3],"audit ids are sequential")
	var lines: Array=Delegation.audit_lines(model,"dock")
	check(lines.size()==3 and lines[1].contains("Mara (holder)") and lines[2].contains("refused"),"the trail reads as lines: "+str(lines))
	# ACC-4021: every action reads as words, and the whole trail in Spanish.
	Delegation.appoint(model,"floor",1,2,500)
	Delegation.appoint(model,"quality",3,2,500)
	for step in [["floor","stop_work",0],["floor","service",0],["floor","overtime",0],["floor","purchase",1],["quality","quality_hold",-1]]: Delegation.act(model,step[0],step[1],step[2],10)
	lines=Delegation.audit_lines(model)
	check(lines.any(func(line): return line.contains(" · stop work: ")) and not lines.any(func(line): return line.contains("_")),"no raw action name shows: "+str(lines))
	for line in lines: check(L.untranslated_parts(line).filter(func(part): return not part in model.s.workers.map(func(worker): return worker.name)).is_empty(),"%s | %s" % [line,L.untranslated_parts(line)])
	L.install()
	L.select_locale("es")
	check(L.dynamic(lines[5])=="#6 · 08:03 · Jules (titular) · detener el trabajo: Corte · parada desactivada · quedan 500 $ de presupuesto → parada activada · quedan 500 $ de presupuesto","a stop reads in Spanish: "+L.dynamic(lines[5]))
	check(L.dynamic(lines[6]).contains("Corte desgaste 0 → Corte fuera de servicio 0 min · rechazado: "),"and so does a refusal: "+L.dynamic(lines[6]))
	L.select_locale("en")
	check(round_trip(model),"the audit trail survives save and reload")
	for crafted in [["actor_index",9],["result","maybe"],["id",0],["minute",99],["actor",7],["amount",-1]]:
		var bad: Dictionary=JSON.parse_string(JSON.stringify(model.s))
		bad.delegation.audit[1][crafted[0]]=crafted[1]
		check(not Save.check_state(Save.normalize(bad)),"a crafted audit %s is rejected" % crafted[0])
	var swapped: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	swapped.delegation.roles.dock.backup=0
	check(not Save.check_state(Save.normalize(swapped)),"a role whose backup is its holder is rejected")
	var unknown: Dictionary=JSON.parse_string(JSON.stringify(model.s))
	unknown.delegation.roles["owner"]=unknown.delegation.roles.dock
	check(not Save.check_state(Save.normalize(unknown)),"an unknown role is rejected")

func roles(model) -> void:
	model.s.supply.spares=3
	Delegation.appoint(model,"floor",1,2,500)
	Delegation.appoint(model,"gm",2,3,2000)
	Delegation.appoint(model,"dock",0,3,1000)
	Delegation.appoint(model,"quality",3,2,0)

func run_until(model, record: Dictionary, state: String, limit: int=80) -> void:
	for minute in range(limit):
		if record.state==state: return
		model.tick()

## HF-29: role scope and recovery authority; scripted absence, injury, breakdown, supplier delay and
## quality hold with ownership, timed response, resume conditions and verification.
func recovery_cases() -> void:
	var floor_model=business()
	roles(floor_model)
	check(Delegation.script_case(floor_model,{"kind":"breakdown","minute":2,"owner":"floor","station":1}).contains("scheduled"),"a breakdown is scripted for the floor")
	check(Delegation.script_case(floor_model,{"kind":"breakdown","minute":2,"owner":"floor"}).begins_with("Choose the machine"),"a breakdown needs a machine")
	check(Delegation.script_case(floor_model,{"kind":"fire","minute":2,"owner":"floor"}).begins_with("Cases are"),"unknown kinds are refused")
	var dock=floor_model.copy_model()
	dock.s.delegation.cases[0].owner="dock"
	dock.s.delegation.cases[0].original_owner="dock"
	var late=floor_model.copy_model()
	late.s.workers[1].incident_absences=[[0,60]]
	late.s.workers[2].incident_absences=[[0,60]]
	var a: Dictionary=floor_model.s.delegation.cases[0]
	var b: Dictionary=dock.s.delegation.cases[0]
	var c: Dictionary=late.s.delegation.cases[0]
	for minute in range(3):
		floor_model.tick()
		dock.tick()
		late.tick()
	check(floor_model.s.stations[1].get("broken",false) or int(floor_model.s.stations[1].get("service_left",0))>0,"the breakdown fired")
	check(a.state=="responded" and a.responder=="Jules" and a.authority=="holder" and int(floor_model.s.stations[1].service_left)>0,"the floor lead responds at once and starts the repair: "+str(a))
	check(b.state=="responded" and b.owner=="gm" and b.has("escalated_at") and b.responder=="Ren","the dock lead has no breakdown authority: it escalates to the GM: "+str(b))
	check(c.state=="active" and not c.has("escalated_at"),"with the floor lead and backup away the case waits")
	for minute in range(Delegation.RESPONSE_MINUTES): late.tick()
	check(c.has("escalated_at") and int(c.escalated_at)-int(c.fired_at)==Delegation.RESPONSE_MINUTES and c.responder=="Sam" and c.authority=="backup for Ren","no response in 10m escalates to the GM, whose backup acts: "+str(c))
	check(Delegation.verify(floor_model,a.id,"floor","Repaired and test run").begins_with("Verify a case after"),"verification waits for the resumption")
	run_until(floor_model,a,"resumed")
	check(a.state=="resumed" and not floor_model.s.stations[1].broken and a.resume_condition.contains("repaired"),"the case resumes once the machine is repaired")
	check(Delegation.verify(floor_model,a.id,"dock","Looks fine").begins_with("Only a role"),"verification needs recovery authority")
	check(Delegation.verify(floor_model,a.id,"floor","").begins_with("Record"),"verification needs a note")
	check(Delegation.verify(floor_model,a.id,"floor","Repaired and test run").contains("verified by Jules"),"the floor lead verifies")
	check(a.sequence.map(func(entry): return entry.step)==["fired","responded","resumed","verified"],"the sequence is stored: "+str(a.sequence))
	run_until(dock,b,"resumed")
	run_until(late,c,"resumed")
	var compared: Dictionary=Delegation.compare(a,b)
	check(not compared.rows[0].escalated and compared.rows[1].escalated and compared.rows[1].sequence==["fired","escalated","responded","resumed"],"comparison shows escalation and sequencing: "+str(compared.lines))
	check(compared.rows[0].prevention.contains("spare") and compared.lines.size()==2,"comparison names the prevention")
	var timed: Dictionary=Delegation.compare(a,c)
	check(int(timed.rows[1].response_minutes)==Delegation.RESPONSE_MINUTES and int(timed.rows[0].response_minutes)==0,"equivalent breakdowns differ by response time")
	check(round_trip(floor_model) and round_trip(dock) and round_trip(late),"cases survive save and reload")
	# The other interruptions.
	var site=business()
	roles(site)
	site.buy_material(1)
	var arrival: int=int(site.s.supply.incoming[0].arrival)
	Delegation.script_case(site,{"kind":"absence","minute":1,"owner":"floor","worker":0,"duration":30})
	Delegation.script_case(site,{"kind":"injury","minute":1,"owner":"floor","worker":3,"station":2,"duration":40})
	Delegation.script_case(site,{"kind":"supplier_delay","minute":1,"owner":"dock","duration":15})
	Delegation.script_case(site,{"kind":"quality_hold","minute":1,"owner":"quality"})
	var cases: Array=site.s.delegation.cases
	site.tick()
	check(not site.within_worker_calendar(site.s.workers[0]) and site.s.stations[2].stop_work and site.s.get("quality_hold",false),"absence, injury and quality hold take effect")
	check(int(site.s.supply.incoming[0].arrival)==arrival+15 and int(cases[2].delayed_until)==arrival+15,"the supplier delay moves the delivery")
	check(cases[0].responder=="Jules" and cases[1].responder=="Jules","the floor lead responds to the absence and the injury")
	check(cases[2].state=="active","the dock lead is absent and the dock backup is injured: the delay waits")
	check(cases[3].owner=="quality" and cases[3].responder=="Ren" and cases[3].authority=="backup for Sam","the quality lead is the injured person: the quality backup responds")
	site.tick()
	check(cases[0].state=="resumed" and cases[0].resume_condition.contains("covered"),"Jules covers Mara's Cutting: the absence case resumes")
	check(cases[1].state=="responded" and site.s.stations[2].stop_work,"the injured station stays stopped until the area is safe")
	for minute in range(Delegation.SAFE_MINUTES): site.tick()
	check(cases[1].state=="resumed" and not site.s.stations[2].stop_work,"stop-work clears after the safety interval")
	run_until(site,cases[3],"resumed",30)
	check(cases[3].state=="resumed" and not site.s.quality_hold,"the quality hold lifts after the setup review")
	run_until(site,cases[2],"resumed",60)
	check(cases[2].state=="resumed" and int(cases[2].resumed_at)>=arrival+15,"the delay case resumes when the delivery is due")
	check(cases[2].owner=="gm" and cases[2].responder=="Ren" and int(cases[2].escalated_at)-int(cases[2].fired_at)==Delegation.RESPONSE_MINUTES,"unanswered for 10m, the delay escalates to the GM: "+str(cases[2]))
	check(round_trip(site),"all cases survive save and reload")
	var history: Array=site.s.get("event_history",[]).map(func(event): return event.text)
	check(history.any(func(text): return text.contains("SC-002") and text.contains("first aid")),"responses enter the shift history")
	for crafted in [["state","verified"],["owner","nobody"],["worker",-1],["sequence",[{"step":"teleport","minute":0,"by":"x"}]]]:
		var bad: Dictionary=JSON.parse_string(JSON.stringify(site.s))
		bad.delegation.cases[1][crafted[0]]=crafted[1]
		check(not Save.check_state(Save.normalize(bad)),"a crafted case %s is rejected" % crafted[0])
	var regressed: Dictionary=JSON.parse_string(JSON.stringify(site.s))
	regressed.delegation.cases[2].owner="dock"
	check(not Save.check_state(Save.normalize(regressed)),"an escalated case must be owned by the GM")

func scenario_cases() -> void:
	var data: Dictionary=JSON.parse_string(ScenarioIO.template())
	data.site_roles=[{"role":"floor","holder":"Jules","backup":"Ren","limit":300},{"role":"gm","holder":"Ren","backup":"Sam","limit":1000}]
	data.site_cases=[{"kind":"absence","minute":5,"owner":"floor","worker":"Mara","duration":20},{"kind":"breakdown","minute":9,"owner":"floor","station":0}]
	var result: Dictionary=ScenarioIO.parse(JSON.stringify(data))
	check(result.has("model"),"a scenario carries roles and cases: "+str(result.get("error","")))
	if result.has("model"):
		var model=result.model
		check(model.s.delegation.roles.floor.holder==1 and model.s.delegation.cases.size()==2 and model.s.delegation.cases[0].worker==0,"scenario roles and cases load by name")
		check(round_trip(model),"the scenario state is valid")
	data.site_cases=[{"kind":"absence","minute":5,"owner":"floor","worker":"Nobody"}]
	check(ScenarioIO.parse(JSON.stringify(data)).get("error","").contains("named on the roster"),"unknown case workers are refused")
	data.site_cases=[]
	data.site_roles=[{"role":"quality","holder":"Mara","backup":"Sam","limit":0}]
	check(ScenarioIO.parse(JSON.stringify(data)).get("error","").begins_with("Site role:"),"an unqualified role holder is refused")

## ACC-1012 (#29): an absence is not recovered while the only qualified cover is committed elsewhere.
func cover_must_be_free() -> void:
	var model=business()
	roles(model)
	for index in model.s.workers.size():
		if index>1: model.s.workers[index].skills.erase(0)
	model.s.workers[1].training=20
	Delegation.script_case(model,{"kind":"absence","minute":1,"owner":"gm","worker":0,"duration":90})
	var record: Dictionary=model.s.delegation.cases[0]
	for minute in 5: model.tick()
	check(record.state=="responded","the only Cutting cover is in training: not resumed "+str(record))
	model.s.workers[1].training=0
	model.tick()
	check(record.state=="resumed" and record.resume_condition.contains("covered"),"free cover resumes the case: "+str(record))

## ACC-1012 (#29): the brief is validated, contradictory cases are refused and two imports run identically.
func case_files() -> void:
	var data: Dictionary=JSON.parse_string(ScenarioIO.template())
	data.brief="Mara is away from minute 15 while the cutter fails."
	data.site_roles=[{"role":"floor","holder":"Jules","backup":"Ren","limit":300}]
	data.site_cases=[{"kind":"absence","minute":15,"owner":"floor","worker":"Mara","duration":30},{"kind":"breakdown","minute":20,"owner":"floor","station":0}]
	var first: Dictionary=ScenarioIO.parse(JSON.stringify(data))
	var second: Dictionary=ScenarioIO.parse(JSON.stringify(data,"\t"))
	check(first.has("model") and second.has("model") and first.model.s.workplace.brief==data.brief,"the brief loads: "+str(first.get("error","")))
	if first.has("model") and second.has("model"):
		for minute in 60:
			first.model.tick()
			second.model.tick()
		check(first.model.s.delegation==second.model.s.delegation,"a case and its copy produce identical events and recovery evidence")
	for bad in ["",7,"x".repeat(ScenarioIO.MAX_BRIEF+1)]:
		var crafted: Dictionary=data.duplicate(true)
		crafted.brief=bad
		check(ScenarioIO.parse(JSON.stringify(crafted)).get("error","").begins_with("The case brief"),"a malformed brief is refused")
	for clash in [{"kind":"absence","minute":40,"owner":"floor","worker":"Mara"},{"kind":"breakdown","minute":25,"owner":"floor","station":0}]:
		var crafted: Dictionary=data.duplicate(true)
		crafted.site_cases.append(clash)
		check(ScenarioIO.parse(JSON.stringify(crafted)).get("error","").contains("same time"),"overlapping %s cases are refused" % clash.kind)
