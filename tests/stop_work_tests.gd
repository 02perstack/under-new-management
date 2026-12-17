extends SceneTree
## ACC-300 (#109): a delegated supervisor stops a machine for a stated safety concern. Only the
## named restart conditions clear it; money never does; the reporter is not penalised.

const Model=preload("res://game/sim/simulation.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Daily=preload("res://game/sim/daily_management.gd")
const Save=preload("res://game/sim/save_validation.gd")
var failures: Array[String]=[]
var checks: int=0

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)

func _initialize() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=true
	Delegation.appoint(model,"floor",1,2,80)
	var cash: int=int(model.s.cash)
	# Exploit: no authority.
	var refusal: String=Safety.stop_work(model,3,0,"Guard fault","Guard loose")
	check(refusal.begins_with("Anyone can stop for danger: raise a report") and refusal.contains("formal stop-work hold on the record") and refusal.contains("acting floor lead or general manager") and refusal.contains("restart") and refusal.contains("override"),"#1244 ACC-2604 the refusal says anyone can stop for danger and names what needs authority: "+refusal)
	var L=load("res://game/ui/localization.gd")
	L.install()
	L.select_locale("es")
	var es: String=L.t(refusal)
	check(es.begins_with("Cualquiera puede parar ante un peligro:") and es.contains("rearranque") and es.contains("anulación"),"#1244 ACC-2604 the refusal is in Spanish: "+es)
	L.select_locale("en")
	check(not model.s.stations[0].has("holds") and Safety.reports(model.s).is_empty(),"a refused stop changes nothing")
	check(Safety.stop_work(model,1,0,"Not a hazard","x").begins_with("Choose"),"a stop needs a valid hazard")
	# The acting supervisor stops one machine.
	var wage: float=float(model.s.workers[1].get("wage",0.5))
	var text: String=Safety.stop_work(model,1,0,"Guard fault","Guard loose at the saw")
	check(text.contains("Work stopped") and model.s.stations[0].holds.has("report") and not model.s.stations[1].has("holds"),"one machine is held, the other keeps running")
	check(float(model.s.workers[1].get("wage",0.5))==wage and int(model.s.cash)==cash,"stopping costs the reporter and the business nothing")
	var ind: Dictionary=Safety.indicators(model.s)
	check(ind.concerns_raised==1 and ind.open_stops==1 and ind.incidents==0,"the concern is a leading indicator, not an incident: "+str(ind))
	var id: int=int(Safety.reports(model.s)[0].id)
	# Exploits: money, early restart.
	model.s.cash=int(model.s.cash)+1000000
	model.service_station(0)
	check(Safety.authorise_restart(model,id,1).begins_with("The stop stays"),"restart is refused while the concern is unresolved")
	check(model.s.stations[0].holds.has("report"),"spending cash never clears the hold")
	check(Safety.authorise_restart(model,id,3).begins_with("The stop stays") or Safety.authorise_restart(model,id,3).begins_with("Restart needs"),"an unauthorised restart is refused")
	check(model.s.stations[0].holds.has("report"),"the hold survives every refusal")
	# Escalation to the general manager through the existing ladder.
	for i in 12: model.s.minute=int(model.s.minute)+1; Safety.advance_reports(model)
	check(int(Safety.reports(model.s)[0].level)>=1,"an unresolved stop escalates")
	check(Daily.meeting(model).items.any(func(i): return i.kind=="safety" and i.requires_gm),"the stop reaches the general manager's meeting")
	# Named restart conditions clear it.
	check(Safety.investigate(model,id,1,"Guard fitted and tested").contains("owned"),"investigation named")
	check(Safety.correct(model,id,"Replace the guard").begins_with("Corrective"),"correction recorded")
	check(Safety.record_evidence(model,id,1,"Guard test passed").begins_with("Evidence"),"evidence recorded")
	check(Safety.authorise_restart(model,id,1).contains("authorised restart") and not model.s.stations[0].has("holds"),"restart clears only after the conditions")
	check(Save.check_state(Save.normalize(JSON.parse_string(JSON.stringify(model.s)))),"the state survives save and reload")
	print("Stop work: %d checks, %d failures." % [checks,failures.size()])
	compare_stop_with_continue()
	if failures.is_empty(): print("PASS: stop work %d checks: ACC-300 supervisor stop-work, no financial restart, no reporting penalty; ACC-1385 stopping and continuing trace different exposure and output." % checks)
	quit(0 if failures.is_empty() else 1)

## ACC-1385 (#109 criteria 2 and 3): the same shift, one choice apart.
func compare_stop_with_continue() -> void:
	var base=Model.new()
	base.start_business(1)
	for minute in 12: base.tick()
	var machine: int=0
	var stopped=base.copy_model()
	var running=base.copy_model()
	Safety.report(stopped,1,machine,"Guard fault","Guard loose","concern",true)
	Safety.report(running,1,machine,"Guard fault","Guard loose","concern",false)
	for minute in 30:
		stopped.tick()
		running.tick()
	var held: Dictionary=Safety.reports(stopped.s)[0]
	var open: Dictionary=Safety.reports(running.s)[0]
	check(int(held.get("exposed",0))==0 and int(open.get("exposed",0))>0,"only continuing puts anyone at the hazard: %s / %s" % [str(held),str(open)])
	check(int(held.get("held",0))==30 and int(held.get("lost",0))>0 and int(open.get("held",0))==0,"only stopping holds the machine with work waiting: "+str(held))
	check(int(stopped.s.stations[machine].worked)<int(running.s.stations[machine].worked),"the stop costs output")
	check(stopped.state_problem()=="" and running.state_problem()=="","both runs stay valid")
