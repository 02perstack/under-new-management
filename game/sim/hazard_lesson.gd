extends RefCounted
## #497-#531: plays each response of a hazard lesson on its own fresh model and counts what happened, minute by minute.
## The case file gives the timed steps; every step calls a system the game already has. The timings are the lesson's own.
## Nothing here touches the player's business. A lesson without steps is not played and shows no numbers.
## PR11: a method lesson may ask for a trial in the same shape (method_module.gd, "trial"), so there is one way to play a choice.

const Model=preload("res://game/sim/simulation.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Drills=preload("res://game/sim/safety_drills.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const Pressure=preload("res://game/sim/safety_psychosocial.gd")
const Authority=preload("res://game/sim/safety_authority.gd")
const Practice=preload("res://game/sim/supervised_practice.gd")
const People=preload("res://game/sim/people.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Flow=preload("res://game/sim/flow_metrics.gd")

## What can be counted, and how the lesson screen names it.
const FACTS={
	"exposed":"Minutes worked beside the uncontrolled hazard",
	"held":"Minutes the work was stopped",
	"output":"Minutes of production work done",
	"away":"Working minutes people spent off the floor",
	"tired":"Minutes worked while tired",
	"peak_fatigue":"Highest fatigue in the crew, in percent",
	"wages":"Wages paid",
	"empty":"Minutes before anyone could start",
	"alone":"Minutes with only one person on site",
	"response":"First-aid drill response, in seconds",
	"evacuation":"Fire drill time, in seconds",
	"inside":"Minutes people spent inside after the alarm, added together",
	"watched":"Minutes this person kept working",
	"starter_alone":"Minutes the starter ran the press without supervision",
	"supervised":"Minutes of supervised practice",
	"together":"Minutes the people who complained worked beside the person named",
	"pressure":"Team work pressure after three more shifts, 0 to 100",
	"waited":"Minutes the contractor waited before the motor work",
	"unauthorised":"Minutes of motor work without an authorisation",
	"wip":"Orders in the line, on average",
	"queue":"Of these, waiting in a queue",
	"delivered":"Orders delivered in the shift",
	"lead":"Minutes from release to delivery, delivered orders",
}
## The flow facts are the game's own flow report, read at the end.
const FLOW={"wip":"average_wip","queue":"average_queue","delivered":"deliveries","lead":"release_to_delivery_mean"}
## The first eight lessons share three patterns, timed by their file's `run`.
const PATTERNS={"stop_fix":"restart_at_fix","stop_redesign":"restart_at_redesign","keep_running":""}
const PRESSURE_START=50
## The minute of the working day a lesson starts at changes which machine is busy, so a result is the average of three.
const STARTS=[12,36,60]
const CONTRACTOR={"type":"contractor","index":0}

static func steps(entry: Dictionary, response: Dictionary) -> Array:
	if response.has("sim"): return entry.sim.get("setup",[])+response.sim
	var pattern: String=str(response.get("pattern",""))
	if entry.get("sim_hazard")==null or not PATTERNS.has(pattern): return []
	return [[entry.run.report_at,"report",pattern!="keep_running",entry.run.get(PATTERNS[pattern],0)]]

static func playable(entry: Dictionary) -> bool:
	return entry.has("sim") or entry.responses.all(func(r): return not steps(entry,r).is_empty())

## The facts this lesson shows, in order.
static func shown(entry: Dictionary) -> Array:
	return entry.get("sim",{}).get("facts",["exposed","held","output"])

## What the player sees: every shown fact for each response, averaged over the starts.
static func results(entry: Dictionary) -> Array:
	var played: Dictionary=job(entry)
	while not work(played,1000000): pass
	return means(played)

## The nine runs behind results(), cut into simulated minutes, so a page can play them between frames.
static func job(entry: Dictionary) -> Dictionary:
	var runs: Array=[]
	for response in entry.responses:
		for start in STARTS: runs.append({"response":response,"start":start})
	return {"entry":entry,"runs":runs,"now":0}

## Plays on for about this many microseconds; true once every run is finished.
static func work(played: Dictionary, budget: int) -> bool:
	var until: int=Time.get_ticks_usec()+budget
	while played.now<played.runs.size():
		var run: Dictionary=played.runs[played.now]
		if not run.has("out"): run.out=begin(played.entry,run.start)
		elif not minute(played.entry,run.response,run.out):
			run.out.erase("model") # only the counts are needed now
			played.now+=1
		if Time.get_ticks_usec()>=until: break
	return played.now>=played.runs.size()

static func means(played: Dictionary) -> Array:
	return range(played.entry.responses.size()).map(func(index):
		var own: Array=played.runs.slice(index*STARTS.size(),(index+1)*STARTS.size())
		var mean: Dictionary={}
		for fact in shown(played.entry): mean[fact]=roundi(own.reduce(func(sum,run): return sum+int(run.out[fact]),0)/float(STARTS.size()))
		return mean)

static func play(entry: Dictionary, response: Dictionary, start: int=-1) -> Dictionary:
	var out: Dictionary=begin(entry,start)
	while minute(entry,response,out): pass
	return out

## A fresh floor; `step` is below zero while it warms up to the minute the lesson starts at.
static func begin(entry: Dictionary, start: int) -> Dictionary:
	var model=Model.new()
	model.start_business(1)
	Delegation.appoint(model,"floor",1,2,500)
	Delegation.appoint(model,"gm",3,0,2000)
	var out: Dictionary={"model":model,"refused":[],"refused_early":false,"restarted":false,"step":-(start if start>=0 else int(entry.run.floor_ticks))}
	for fact in FACTS: out[fact]=0
	return out

## One minute of a run; false once it has ended and its totals are made up.
static func minute(entry: Dictionary, response: Dictionary, out: Dictionary) -> bool:
	var model=out.model
	var step: int=out.step
	out.step+=1
	if step<0:
		model.tick()
		return true
	if step<=int(entry.get("sim",{}).get("run_to",entry.run.run_to)):
		for action in steps(entry,response):
			if str(action[1])=="report": report_step(model,entry,action,step,out)
			elif int(action[0])==step: act(model,action,out)
		model.tick()
		hand_over(model)
		count(model,entry,step,out)
		return true
	for record in Safety.reports(model.s):
		out.exposed+=int(record.get("exposed",0))
		out.held+=int(record.get("held",0))
	out.peak_fatigue=ceili(out.peak_fatigue/10.0)
	out.wages=roundi(out.wages)
	var flow: Dictionary=Flow.capture(model)
	for fact in FLOW:
		if flow[FLOW[fact]]!=null: out[fact]=flow[FLOW[fact]]
	if "pressure" in shown(entry): out.pressure=int(Pressure.projection(model,3,[],PRESSURE_START).back().current)
	return false

## [minute, "report", stop the work?, minute it is put right (0 = never)]: the report book's own steps, in its own order.
static func report_step(model, entry: Dictionary, action: Array, step: int, out: Dictionary) -> void:
	var at: int=int(action[0])
	var fixed: int=int(action[3])
	if step==at: need(out,Safety.report(model,0,int(entry.station),str(entry.sim_hazard),str(entry.evidence_trail[0]).left(150),"concern",bool(action[2])),"reported")
	if fixed==0: return
	if step==at+1: out.refused_early=Safety.authorise_restart(model,1,1).contains("stays in place")
	if step==at+2: need(out,Safety.investigate(model,1,1,"Check "+str(entry.evidence_trail[1]).left(120)),"owned by")
	if step==at+3: need(out,Safety.correct(model,1,str(entry.title).left(100)),"recorded")
	if step==at+4: need(out,Safety.record_evidence(model,1,1,"Reviewed the evidence trail"),"recorded")
	if step==fixed: out.restarted=Safety.authorise_restart(model,1,1).contains("authorised restart")

## A step the game turned down is kept, so a lesson never shows a result for something that did not happen.
static func need(out: Dictionary, answer: String, expected: String) -> void:
	if not answer.contains(expected): out.refused.append(answer)

## Off the floor from the next minute, for that many minutes.
static func away(model, who: Array, minutes: int) -> void:
	var from: int=int(model.s.minute)+1
	for index in who:
		var windows: Array=model.s.workers[int(index)].get("incident_absences",[])
		windows.append([from,from+minutes])
		model.s.workers[int(index)].incident_absences=windows

## Someone qualified takes over a machine whose operator has left, as soon as one is free.
static func hand_over(model) -> void:
	for index in model.s.stations.size():
		var station: Dictionary=model.s.stations[index]
		if int(station.busy)>=0 and not station.has("holds") and not Safety.present(model,int(station.busy)): model.handover_incident(index)

static func act(model, action: Array, out: Dictionary) -> void:
	var s: Dictionary=model.s
	match str(action[1]):
		"away": away(model,action[2],int(action[3])) # people, minutes
		"tired":
			Wellbeing.ensure(model)
			for index in action[2]: s.workers[int(index)].wellbeing.fatigue=int(action[3])
		"temp": # booked the day before, so the cover is for this shift
			need(out,People.hire_temporary(model,"operators")," joined ")
			s.workers.back().temporary.until_shift=People.current_shift(model)
			s.workers.back().availability=[[int(s.minute),model.shift_start()+model.SHIFT_LENGTH]]
		"control": need(out,Pressure.put_in_place(model,str(action[2])),"is in place")
		"ready": Drills.prepare(model,str(action[2]),true)
		"name": need(out,Drills.assign(model,str(action[2]),int(action[3])),"named")
		"route": need(out,Hazards.mark_egress(model,route(model)),"over 1 tiles")
		"drill": need(out,Drills.run(model,str(action[2])),"Drill run")
		"evacuate": # minutes people then stay outside; an earlier "alarm" step means they waited first
			if not out.has("alarm"): out.alarm=int(s.minute)
			need(out,Drills.run(model,"fire"),"Drill run")
			out.leave=int(s.minute)+ceili(Drills.data(model).runs.back().seconds/60.0)
			out.outside=int(action[2])
		"alarm": out.alarm=int(s.minute)
		"all_clear": out.erase("alarm") # somebody stayed inside until it was safe
		"contractor":
			need(out,Authority.add_contractor(model,"Contractor","Motor service",[0]),"added")
			need(out,Authority.sign(model,0,true),"signed in")
			need(out,Authority.start_work(model,CONTRACTOR,0,"stored_energy"),"blocked")
		"authorise": need(out,Authority.authorise(model,CONTRACTOR,0,"stored_energy",1),"is authorised")
		"starter":
			need(out,People.hire(model),"joined")
			s.workers.back().skills=[]
		"practice": # the bench, never the press: the press skill hides the press from the choice
			s.workers.back().skills=[0]
			need(out,Practice.start(model,s.workers.size()-1),"practice")
			s.workers.back().skills=[]
		"limit": model.set_wip_cap(int(action[2])) # most orders on the floor at once
		"faster": s.stations[int(action[2])].process_minutes=int(action[3]) # station, minutes an order there (LE12)
		"press": s.workers.back().skills=[0] # let onto the press with no practice and no sign-off

## An emergency route that is clear on this floor: the first tile that raises no warning.
static func route(model) -> Array:
	for y in model.site_height():
		for x in model.site_width():
			var cell: Vector2i=Vector2i(x,y)
			if not model.floor_has(cell) or model.blocked(cell): continue
			Hazards.mark_egress(model,[[x,y]])
			if Drills.route_clear(model): return [[x,y]]
	return []

static func count(model, entry: Dictionary, step: int, out: Dictionary) -> void:
	var s: Dictionary=model.s
	var minute: int=int(s.minute)
	var sim: Dictionary=entry.get("sim",{})
	var here: Array=range(s.workers.size()).filter(func(i): return Safety.present(model,i))
	var working: Array=here.filter(func(i): return s.workers[i].task=="Processing" and not s.stations[int(s.workers[i].station)].has("holds"))
	out.output+=working.size()
	out.away+=s.workers.filter(func(w): return not w.has("departed")).size()-here.size()
	out.wages+=model.wage_per_minute(minute-1)
	if here.is_empty(): out.empty+=1
	if here.size()==1: out.alone+=1
	for index in here:
		var fatigue: int=int(s.workers[index].get("wellbeing",{}).get("fatigue",0))
		out.peak_fatigue=maxi(out.peak_fatigue,fatigue)
		if index in working and fatigue>=Wellbeing.TIRED: out.tired+=1
	if out.has("alarm"):
		out.inside+=here.size()
		if here.is_empty(): out.erase("alarm")
	if out.has("leave") and minute>=int(out.leave):
		away(model,range(s.workers.size()),int(out.outside))
		out.erase("leave")
	if step>=int(sim.get("from",0)):
		if sim.has("watch") and int(sim.watch) in here and s.workers[int(sim.watch)].job>=0: out.watched+=1
		if sim.has("together") and sim.together.all(func(i): return int(i) in here): out.together+=1
	var starter: Dictionary=s.workers.back()
	if starter.has("onboarding") and s.workers.size()-1 in working: out.starter_alone+=1
	if starter.has("practice"): out.supervised=Practice.PRACTICE_MINUTES-int(starter.practice.remaining)
	if s.has(Drills.KEY) and not s[Drills.KEY].runs.is_empty():
		var last: Dictionary=s[Drills.KEY].runs.back()
		out["response" if last.scenario=="first_aid" else "evacuation"]=int(last.seconds)
	if s.has(Authority.KEY) and not s[Authority.KEY].contractors.is_empty():
		var open: Array=Safety.reports(s).filter(func(r): return not r.has("restart"))
		if Safety.reports(s).is_empty(): out.waited+=1
		elif not open.is_empty() and Authority.permit_index(model,CONTRACTOR,0,"stored_energy")<0: out.unauthorised+=1
