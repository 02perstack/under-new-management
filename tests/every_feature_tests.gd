extends "res://tests/site_market_tests.gd"
## ACC-6850 to ACC-6855: the faults that second readers found again and again, tried on every feature at once: a state key that nobody
## decided about, a save in the middle, an older save, a second site, people who are ill, have the day off or have left, and a class market.
##
## A new feature registers itself in two places, and fails here with a sentence until it does:
## 1. its key in one table below, or in FLOOR_KEYS of site_market.gd when each site has its own;
## 2. one line in features(): the person it names, what brings it into play, and whom it still waits for.

const Routine=preload("res://game/sim/economy_balance.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Signs=preload("res://game/sim/tired_signs.gd")
const Spoke=preload("res://game/sim/spoke_up.gd")
const Thanks=preload("res://game/sim/recognition.gd")
const Visits=preload("res://game/sim/floor_visits.gd")
const Desk=preload("res://game/sim/message_desk.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const Market=preload("res://game/sim/market.gd")
const Manual=preload("res://game/sim/manual_work.gd")
const Pay=preload("res://game/sim/pay_plan.gd")
const FIRST_SAVE="res://fixtures/baseline-2026-11-18-campaign-save.json"
const START=4 ## the shift the features are tried in: the chapters, the lapses and the announced problems run by then

## One record for the whole business: it goes on whichever site is in view, and holds no place in a crew, no machine and no tile.
const COMPANY=["minute","cash","earned","travel","completed","late","released","cap","policy","jobs","events","training","stage_count","save_format","mode",
	"business","finance","ledger","supply","event_history","flow_observation","environment","performance_trend","completed_before_shift","culture","harm","live_exercise","evenings","sites",
	"activity_pools","appraisals","board_targets","budget_book","changed_rule","demand_plan","department_measure","factory_finish","financing","friday","gemba_walk","guidance","hoshin",
	"improvements","industry_circuit","interventions","inventory_ledger","item_dock_sequence","item_inventory","labour_draft","learner_attempt","method_cases","method_modules","name_after_cases",
	"organisation","player_campaign","production_definition","projects","quality_costs","quality_review_due","quality_standard","rca_evidence","regional_network","release_paused",
	"release_rule","responsibility","rework","risk_register","safety_recovery","scheduling_rules","scrap_trail","shift_change_minutes","shift_track","site_full_warned","site_stock","small_bets",
	"standard_costs","timeline","turnaround","workplace","goal_met_at"]
## Gone by the next shift, or never saved.
const SHORT=["quality","replay_objective","hand_send","quality_hold","intent"]
## What a person carries; it goes with them to another site, so it may name a colleague only where take_last_worker drops that.
const WORKER=["name","skills","cell","previous","path","job","station","task","remaining","training","train_kind","worked","note","department","appearance","wellbeing","processing_total",
	"direct_paid","direct_job","direct_work_order","duty","break_until","departed","incident_absences","personal_leave","thanks","practice","practice_learner","reserved_work","development_goals",
	"sign_off_window","sign_off_history","heavy","licences","overtime_log","restricted_duties","shift_change_until","trial_absence_until","night_off",
	"role","temporary","manual_shift","chances","share","wage","availability","wellbeing.fatigue","wellbeing.morale","wellbeing.ambition","wellbeing.served","wellbeing.unserved_shifts","wellbeing.career","wellbeing.last_review","wellbeing.request","wellbeing.notice",
	"departed.minute","departed.shift","departed.cause"]
## What a machine carries; it goes with the machine.
const MACHINE=["sensor"]
## The stories of a crew that somebody leads (crew_lives_on in simulation.gd). A firm of a class market never gets one.
const STORIES=["standards","spoke_up","learned","wellbeing.signs","wellbeing.slipped","departed.gap"]
## No line in features() brings these into play yet, so parts 2 to 5 say nothing about them. A new key does not belong here.
const NOT_PLAYED=["activity_pools","appraisals","board_targets","budget_book","changed_rule","demand_plan","department_measure","factory_finish","financing","friday","gemba_walk","guidance",
	"hoshin","improvements","industry_circuit","interventions","inventory_ledger","item_dock_sequence","item_inventory","labour_draft","learner_attempt","method_cases","method_modules",
	"name_after_cases","organisation","player_campaign","production_definition","projects","quality_costs","quality_review_due","quality_standard","rca_evidence","regional_network",
	"release_paused","release_rule","responsibility","rework","risk_register","safety_recovery","scheduling_rules","scrap_trail","shift_change_minutes","shift_track","site_full_warned","site_stock",
	"small_bets","standard_costs","timeline","turnaround","workplace","replay_objective","hand_send","quality_hold","intent",
	"continuity","crew_plan","five_s","floor_walks","hazards","inherited","item_store_cell","kaizen_event","links","neighbours","outbound","packaging","passed_on","poka_yoke",
	"public_crisis","roles","room_works","safety_authority","safety_ergonomics","safety_psychosocial","shipping","site_base","site_item_next","site_items","utility_interruption","weekly_review",
	"direct_work_order","heavy","overtime_log","restricted_duties","shift_change_until","trial_absence_until","night_off","goal_met_at"]
## The patterns read these where the name is no member of the crew: a place in a drawing, a person in a day plan, a copied model.
const NOT_OF_A_WORKER=["at","crane","busy","s"]
const PERSON="\\b(?:worker|learner|mentor|person|other|member|pupil|operator|colleague|teacher|workers\\[[^\\[\\]]*\\])"
## A place in a crew, a machine or a tile in a record of the whole business, and why it harms nobody.
const POSITIONS={"jobs/last_operator":"every order has its site, and take_last_worker drops it","jobs/cell":"every order has its site","sites/parked":"each floor set aside is its own",
	"business/large_order/told":"a minute, not a person","live_exercise/faults/target":"the site cannot be left while the fault is to come",
	"business/shift_problem/next":"drawn at the end of a shift, when no site can be opened or left","business/shift_problem/now":"over once the shift runs, and it keeps the names"}
## Older saves: what came into the game together is taken away together, and what the first public version already wrote is left.
const TOGETHER={"worker.licences":["fleet"],"maintenance":["station.holds"],"worker.availability":["worker.temporary"],"worker.practice":["worker.practice_learner"],"worker.practice_learner":["worker.practice"],"process_audit":["station.instruction"]}
const ALWAYS_THERE=["mode","completed_before_shift","wellbeing.fatigue","wellbeing.morale","wellbeing.ambition","wellbeing.served","departed.minute","departed.shift","departed.cause"]
## These still need somebody, so the site says so and cannot be opened: see drop_finished_records in site_market.gd.
const NEEDS_THEM=["a planned absence"]
## Faults that are known and repaired somewhere else. A line that is no longer needed fails, so that the check counts from then on.
const STILL_OPEN={}

var base ## a campaign as its fourth shift opens; every case works on a copy
var ears: Ears
var seen: Dictionary={} ## "key", "worker.key" ... -> a state that has it


class Ears extends Logger:
	var heard: Array[String]=[]
	func _log_error(function: String,file: String,line: int,code: String,rationale: String,_notify: bool,type: int,_backtraces: Array) -> void:
		if type==ERROR_TYPE_SCRIPT: heard.append("%s:%d %s %s %s" % [file.get_file(),line,function,code,rationale])


## {name: [the person it names or -1, what brings it into play, whom it still waits for, how somebody else can take their place]}
## The third entry is a function that gives the crew numbers of the people it waits for, and it must give the named person while they are
## there, so that the check after they have left can fail. Where a name may stay, the reason stands there in words.
## The fourth is only for what keeps the name until somebody else is named: it does that, and says whether it worked.
func features() -> Dictionary:
	var all: Dictionary={
		"a sign of tiredness":[1,func(m):
			m.s.workers[1].wellbeing.fatigue=900
			Signs.follow(m,m.s.workers[1]),func(m): return Wellbeing.exhausted(m).map(func(w): return m.s.workers.find(w))],
		"a promise":[1,func(m): Talk.hold(m,1,"attendance","listen_first"),func(m): return trusted(m,func(rec): return int(rec.get("commitment",{}).get("kept",0))==-1)],
		"a broken promise":[1,func(m):
			Talk.hold(m,1,"attendance","listen_first")
			Talk.follow_through(m,1,false),"It is settled: trust has fallen, and nothing is owed any more."],
		"somebody who spoke up":[1,func(m):
			Safety.report(m,1,0,"Noise","It is too loud here.","concern",false)
			Spoke.advance(m),func(m): return [] if Spoke.followed(m)<0 else [Spoke.followed(m),Spoke.waiting(m.s.workers[Spoke.followed(m)][Spoke.KEY])]],
		"a notice":[1,func(m): m.s.workers[1].wellbeing.notice={"given_shift":START-1,"leave_shift":START+1,"cause":"finished exhausted"},
			func(m): return Wellbeing.leavers(m).map(func(w): return m.s.workers.find(w))],
		"a gap somebody left":[2,func(m): Wellbeing.depart(m,1),"The gap names who left and the step. Nobody has to fill it."],
		"thanks":[1,func(m):
			Safety.report(m,1,0,"Noise","It is too loud here.","concern",false)
			Thanks.say(m,1,Thanks.deeds(m,1)[0],"better","public"),"It was said. Nothing follows from it."],
		"practice":[1,func(m): m.mentor_worker(0),func(m): return whose(m,func(w): return w.has("practice_learner") or w.has("practice") and int(w.practice.remaining)>0)],
		"a lesson":[0,func(m): Teaching.begin(m,0),func(m): return whose(m,func(w): return w.has("practice_learner") or w.has("practice") and int(w.practice.remaining)>0)],
		"a course":[1,func(m): m.train(1),func(m): return whose(m,func(w): return int(w.training)>0)],
		"crew standards":[1,func(m):
			Standards.agree(m)
			m.s.crew_standards.slip={"minute":int(m.s.minute),"rule":0,"who":str(m.s.workers[2].name),"by":str(m.s.workers[1].name)},func(m): return [] if Standards.book(m).slip.is_empty() else whose(m,func(w): return w.name==Standards.speaker(m))],
		"a week of promises":[1,func(m): Week.start(m),func(m): return Week.running(m).get("promises",[]).map(func(each): return int(each.who))],
		"a failure imagined":[1,func(m):
			Prep.ask(m)
			Prep.choose(m,0),func(m): return m.s.get("preparation",{}).get("failures",[]).filter(func(each): return not each.judged).reduce(func(found,each): return found+each.reasons.map(func(reason): return int(reason.who)),[])],
		"a stop signal":[1,func(m): Prep.set_signal(m,"floor","cash",0,1,true),func(m): return Prep.read(m).get("signals",[]).filter(func(each): return each.state=="open" and int(each.shift)==Prep.shift(m)).map(func(each): return int(each.holder))],
		"a plan said back":[1,func(m): Prep.repeat_plan(m,[0,1]),"It was said and corrected on the spot."],
		"a huddle":[1,func(m): Huddle.hold(m,[0,1],[],5,true),"It was held. Its record only says who was there."],
		"a handover":[1,func(m):
			m.buy_material(0)
			m.buy_material(0)
			Handover.create(m,2,[])
			Handover.take_over(m,1,1),"It was taken over. Its record only says by whom."],
		"a role":[1,func(m): Delegation.appoint(m,"floor",1,2,80),func(m): return [] if Delegation.acting(m,"floor").is_empty() else [int(Delegation.acting(m,"floor").index)]],
		"a visit to the floor":[-1,func(m): Visits.start(m,"crew",true),"It names nobody of the crew."],
		"four reports of one danger":[1,func(m):
			for who in [1,2,1,2]: Safety.report(m,who,0,"Noise","It is too loud here.","concern",false)
			play(m,40),"A report waits for the owner, and not for the person who wrote it."],
		"a vehicle":[1,func(m):
			var tile: Array=[]
			for at in 80: if tile.is_empty() and Vehicles.open_tile(m,Vector2i(at%10,at/10)): tile=[at%10,at/10]
			check(Vehicles.configure(m,{"units":[{"type":"h03","cell":tile}]})=="","the floor has a cart")
			Vehicles.grant_licence(m,1,"forklift")
			Equipment.add_unit(m,"counterbalance_2t5",true)
			check(m.Vehicles.request_move(m,{"kind":"receiving"},{"kind":"station","index":0},400)=="","a load waits for the cart")
			for minute in 30: if drivers(m).is_empty(): m.tick(),drivers],
		"a quiet message desk":[-1,func(m): Desk.set_level(m,"crew","none"),"It names nobody of the crew."],
		"the first minute of a drill":[1,func(m): preload("res://game/sim/first_minute.gd").start(m),"It keeps names as words, and the exercise goes on without them."],
		"a head count outside":[1,func(m): preload("res://game/sim/headcount.gd").start(m),"It keeps names as words, and the exercise goes on without them."],
		"a return after the alarm":[1,func(m): preload("res://game/sim/safe_return.gd").start(m),"It keeps names as words, and the exercise goes on without them."],
		"the week after an accident":[1,func(m): preload("res://game/sim/week_after.gd").start(m),"It keeps names as words, and the exercise goes on without them."],
		"practice of the paper way":[1,func(m):
			Manual.arm(m,true)
			for minute in 200:
				if Manual.refusal(m).is_empty(): break
				m.tick()
			check(Manual.practise(m).contains("the paper way"),"somebody practises"),"They come back to the floor by themselves when it ends."],
		"a sensor on a machine":[-1,func(m): m.SensorCheck.fit(m,0),"It names nobody of the crew."],
		"a year of pay with a bonus":[-1,func(m):
			Pay.agree(m,90,"bonus")
			finish_shift(m)
			m.next_business_shift(),"The bonus goes to whoever is at work in the shift."],
		"a year of pay with a share":[1,func(m):
			Pay.agree(m,110,"share")
			finish_shift(m)
			m.next_business_shift()
			finish_shift(m)
			m.next_business_shift(),"Who leaves keeps the part for the shifts they worked."],
		"a safety walk":[-1,func(m): Walk.start(m),"It names nobody of the crew."],
		"a claim walk":[-1,func(m): preload("res://game/sim/claim_walk.gd").start(m),"It names nobody of the crew."],
		"an energy walk":[-1,func(m): preload("res://game/sim/energy_walk.gd").start(m),"It names nobody of the crew."],
		"a fire warden":[1,func(m): Drills.assign(m,"wardens",1),func(m): return m.s.get("safety_drills",{}).get("wardens",[]).map(func(at): return int(at))],
		"a planned absence":[1,func(m): Live.plan(m,"away",1,300,60),func(m): return m.s.get(Live.KEY,{}).get("faults",[]).filter(func(fault): return int(fault.fired)<0).map(func(fault): return int(fault.target)),
			func(m): # the instructor sees it in the list and takes it back
				Live.withdraw(m,0)
				return m.s[Live.KEY].faults.is_empty()],
		"a work order":[1,func(m):
			Maintenance.configure(m,{"restart_checks":["Guards refitted"],"policy":"breakdown","threshold":100})
			m.s.workers[1].role="maintenance"
			Maintenance.open_order(m,0,"planned")
			for minute in 60: if repairers(m).is_empty(): m.tick(),repairers],
		"an installation":[1,func(m):
			var project: Dictionary=Capital.plan_project(m,"buy",str(m.s.workers[1].name))
			Capital.book_installer(m,str(project.id),1,int(m.s.minute)+5),func(m): return m.s.get("capital",{}).get("projects",[]).filter(func(project): return Capital.install_open(project)).map(func(project): return int(project.install.worker)),
			func(m): return Capital.book_installer(m,str(m.s.capital.projects[0].id),qualified(m,int(m.s.capital.projects[0].kind)),int(m.s.minute)+5).contains(" reserved ")],
		"a goal to learn":[1,func(m): People.start_development_goal(m,1,0),"It is their own goal and goes with them."],
		"an open safety report":[1,func(m):
			Safety.report(m,1,0,"Guard fault","The guard is loose")
			Safety.investigate(m,int(Safety.reports(m.s).back().id),1,"Look at the guard"),func(m): return Safety.reports(m.s).filter(func(report): return report.has("investigation") and not report.has("restart")).map(func(report): return int(report.investigation.owner)),
			func(m): return Safety.investigate(m,int(Safety.reports(m.s).back().id),here(m,func(w): return m.within_worker_calendar(w))[0],"Look again").contains("owned by")],
		"a floor lead":[1,func(m): m.s.business.lead=1,func(m): return [int(m.s.business.lead)]],
		"somebody away at the start of the shift":[1,func(m): 
			finish_shift(m)
			m.s.business.get_or_add(Problems.KEY,{"seed":0}).next={"kind":"away","worker":1,"step":0,"pupil":2,"name":m.s.workers[1].name,"from":0,"minutes":30,"shift":START+1,"answer":""}
			m.next_business_shift(),func(m): return m.s.business[Problems.KEY].values().filter(func(each): return each is Dictionary and each.get("kind","")=="away").map(func(each): return int(each.worker))],
		"a declined request":[1,func(m):
			m.s.workers[1].wellbeing.request={"shift":START,"text":"a dentist appointment","start":int(m.s.minute)+150,"end":int(m.s.minute)+200,"status":"pending"}
			Wellbeing.respond_request(m,1,false),"It was answered. Nothing follows from it."],
		"an audit":[1,func(m):
			m.s.business.lead=1
			ProcessAudit.approve(m,0,1),"It was approved. The instruction only says by whom."],
		"a sign-off":[1,func(m):
			var kind: int=m.s.workers[1].skills[0]
			m.s.workers[2].skills.erase(kind)
			m.s.workers[2].practice={"kind":kind,"mentor":1,"remaining":0}
			for minute in 60:
				if m.Practice.sign_off(m,2,1).contains("signed off"): break
				m.tick()
			check(m.s.workers[2].has("learned") or not m.crew_lives_on(),"somebody is signed off and remembers who taught them"),"It is done. The name only says who taught them."],
		"a temporary worker":[base.s.workers.size(),func(m): check(People.hire_temporary(m,"handlers").contains("joined"),"somebody comes for one shift"),"They go by themselves when their shift has closed."],
	}
	var finished: Dictionary=finished_records()
	for name in finished: if not all.has(name): all[name]=[3,finished[name],"It is finished. Its record only holds the name."]
	return all


func whose(model, wanted: Callable) -> Array: return range(model.s.workers.size()).filter(func(at): return wanted.call(model.s.workers[at]))
func here(model, wanted: Callable) -> Array: return whose(model,func(worker): return not worker.has("departed") and wanted.call(worker))
func drivers(model) -> Array: return model.s.get("fleet",{}).get("units",[]).map(func(unit): return int(unit.operator)).filter(func(at): return at>=0)
func repairers(model) -> Array: return model.s.get(Maintenance.KEY,{}).get("orders",[]).filter(func(order): return order.state=="repair").map(func(order): return int(order.technician))
func qualified(model, kind: int) -> int: return here(model,func(worker): return kind in worker.skills)[0]
func waits(feature: Array, model) -> Array: return feature[2].call(model) if feature[2] is Callable else []
func trusted(model, wanted: Callable) -> Array: return model.s.get("leadership",{}).get("trust",{}).keys().filter(func(key): return wanted.call(model.s.leadership.trust[key])).map(func(key): return int(key))


## The save in the middle and the absent people run in every_feature_people_tests.gd, the older saves and the class market in
## every_feature_market_tests.gd, so that no suite is long.
func parts() -> Array: return [every_record_comes_into_play,a_second_site,every_key_has_a_home]


func run() -> void:
	L.install()
	L.select_locale("en")
	ears=Ears.new()
	OS.add_logger(ears)
	Routine.run_campaign(1,1,"sensible",false,func(m): if int(m.s.business.shift)==START: base=m.copy_model(),Callable(),START,1)
	for worker in base.s.workers: worker.wellbeing.morale=80 # nobody gives notice by themselves
	for part in parts():
		var start: int=Time.get_ticks_msec()
		part.call()
		quiet(str(part.get_method()))
		print("%s: %d ms" % [part.get_method(),Time.get_ticks_msec()-start])
	if failures.is_empty(): print("PASS: every feature: %d checks of %s." % [checks,", ".join(parts().map(func(part): return str(part.get_method()).replace("_"," ")))])
	quit(0 if failures.is_empty() else 1)


## A script error stops only the function it happened in, so it is counted here with the case it belongs to.
func quiet(label: String) -> void:
	check(ears.heard.is_empty(),label+" runs without an error: "+str(ears.heard.slice(0,3)))
	ears.heard.clear()


func with(name: String, warm: int=0) -> Model:
	var model=base.copy_model()
	features()[name][1].call(model)
	play(model,warm)
	return model


func sound(model, label: String) -> void:
	var said: String=model.state_problem()
	check(said=="",label+": "+said)
	quiet(label)


## The same input every time: the clock, and the next shift as soon as one has ended.
func play(model, minutes: int) -> void:
	for minute in minutes:
		if model.shift_ended(): model.next_business_shift()
		model.tick()


func finish_shift(model) -> void:
	while not model.shift_ended(): model.tick()


func loaded(model) -> Model:
	var copy=Model.new()
	copy.s=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	Model.migrate_state(copy.s)
	return copy


## Where two states differ: ["workers/1/task: a | b", ...]
func differences(a, b, path: String="") -> Array:
	if a is Dictionary and b is Dictionary:
		var found: Array=[]
		for key in a: found.append_array(differences(a[key],b[key],path+"/"+str(key)) if b.has(key) else [path+"/"+str(key)+": only in the first"])
		for key in b: if not a.has(key): found.append(path+"/"+str(key)+": only in the second")
		return found
	if a is Array and b is Array:
		if a.size()!=b.size(): return ["%s: %d | %d entries" % [path,a.size(),b.size()]]
		var found: Array=[]
		for at in a.size(): found.append_array(differences(a[at],b[at],path+"/"+str(at)))
		return found
	return [] if JSON.stringify(a)==JSON.stringify(b) else ["%s: %s | %s" % [path,str(a).left(60),str(b).left(60)]]


func plain(state) : return Save.normalize(JSON.parse_string(JSON.stringify(state)))


func note_seen(model) -> void:
	var add: Callable=func(prefix: String, record: Dictionary): for key in record: if not seen.has(prefix+str(key)): seen[prefix+str(key)]=model
	add.call("",model.s)
	for key in model.s: if key not in Sites.FLOOR_KEYS and key not in ["ledger","event_history"]: positions(model.s[key],key)
	add.call("business.",model.s.get("business",{}))
	for station in model.s.stations: for key in MACHINE: if station.has(key): add.call("station.",{key:true})
	for worker in model.s.workers:
		add.call("worker.",worker)
		add.call("wellbeing.",worker.get("wellbeing",{}))
		add.call("departed.",worker.get("departed",{}))


func every_record_comes_into_play() -> void:
	note_seen(base)
	var all: Dictionary=features()
	for name in all:
		var model=with(name)
		check(JSON.stringify(model.s)!=JSON.stringify(base.copy_model().s),name+" comes into play")
		check(save_problem(model)=="",name+" can be saved: "+save_problem(model))
		if all[name][2] is Callable: check(all[name][0] in waits(all[name],model),"%s: whom it waits for is found while they are there: %s" % [name,waits(all[name],model)])
		else: check(all[name][2] is String and all[name][2].length()>20,name+" says why nothing waits for anybody")
		sound(model,name)
		note_seen(model)
		var later=model.copy_model()
		play(later,30)
		note_seen(later)
		finish_shift(later)
		note_seen(later)


## Every key of the state or of a person that the files of the game write: {key: file}.
func keys_written() -> Dictionary:
	var texts: Dictionary={}
	for file in DirAccess.get_files_at("res://game/sim"): if file.ends_with(".gd"): texts[file]=FileAccess.get_file_as_string("res://game/sim/"+file)
	var named: Dictionary={} # a constant -> the keys it stands for
	for file in texts: for found in RegEx.create_from_string("(?m)^const (\\w+)=\"(\\w+)\"").search_all(texts[file]): named.get_or_add(found.get_string(1),{})[found.get_string(2)]=file
	var written: Dictionary={}
	for name in named: if "KEY" in name: written.merge(named[name])
	for file in texts:
		for pattern in ["(?:\\bmodel\\.s|\\bsim\\.s|(?<![\\w.])s)\\.(\\w+)\\s*=(?!=)","(?:\\bmodel\\.s|(?<![\\w.])s)\\.get_or_add\\(\"(\\w+)\"",PERSON+"\\.(\\w+)\\s*=(?!=)",PERSON+"\\.get_or_add\\(\"(\\w+)\""]:
			for found in RegEx.create_from_string(pattern).search_all(texts[file]): written[found.get_string(1)]=file
		for found in RegEx.create_from_string("(?:\\bmodel\\.s|(?<![\\w.])s|"+PERSON+")(?:\\[|\\.get_or_add\\()(?:\\w+\\.)?([A-Z][A-Z_]+)\\b").search_all(texts[file]): written.merge(named.get(found.get_string(1),{}))
		for start in RegEx.create_from_string("\\{\"name\":").search_all(texts[file]): # somebody new, written as one dictionary
			var depth: int=0
			var flat: String=""
			for at in range(start.get_start(),texts[file].length()):
				var letter: String=texts[file][at]
				if letter in "}])": depth-=1
				if depth==1: flat+=letter
				if letter in "{[(": depth+=1
				if depth==0: break
			if flat.contains("\"skills\":") and flat.contains("\"path\":"): for key in RegEx.create_from_string("\"(\\w+)\":").search_all(flat): written[key.get_string(1)]=file
	return written


## Every key the game writes, and every key it was seen with, stands in one table and comes into play.
func every_key_has_a_home() -> void:
	var written: Dictionary=keys_written()
	check(written.size()>150,"the game's own files were read: %d keys" % written.size())
	var played: Dictionary={}
	for path in seen:
		if path.begins_with("business."): continue
		var key: String=path.trim_prefix("worker.")
		played[key.get_slice(".",1) if "." in key else key]=true
		if path.begins_with("station."): continue
		if path.begins_with("worker.") or "." in path: check(key in WORKER or key in STORIES,"A person has a new record, \"%s\". Decide: put it in STORIES when only a crew that somebody leads gets it, else in WORKER, and say in take_last_worker (site_market.gd) what becomes of a colleague it names." % key)
		else: check(key in Sites.FLOOR_KEYS or key in COMPANY or key in SHORT,"The state has a new key, \"%s\". Decide: FLOOR_KEYS in site_market.gd when each site has its own, COMPANY here when the business has one, SHORT when it is gone by the next shift." % key)
	var nested: Array=(WORKER+STORIES+MACHINE).map(func(key): return key.get_slice(".",1) if "." in key else key)
	for key in written:
		if key in NOT_OF_A_WORKER: continue
		check(key in Sites.FLOOR_KEYS or key in COMPANY or key in SHORT or key in nested or key=="shift_problem","%s writes a new key, \"%s\". Decide: FLOOR_KEYS in site_market.gd when each site has its own, COMPANY, SHORT, WORKER, MACHINE or STORIES in this suite otherwise." % [written[key],key])
		check(played.has(key) or key in NOT_PLAYED or key=="shift_problem","Nothing brings \"%s\" (%s) into play. Add one line to features() in this suite." % [key,written[key]])
	for key in COMPANY+SHORT: check(key not in Sites.FLOOR_KEYS and (key not in COMPANY or key not in SHORT),"\"%s\" stands in two tables." % key)
	for path in hits: check(POSITIONS.keys().any(func(known): return path.begins_with(known)),"%s names a person, a machine or a tile of one floor (%s), but the business has one record for all its sites. Put its key in FLOOR_KEYS in site_market.gd." % [path,hits[path]])
	var later=with("a promise",230)
	for key in SHORT: check(not later.s.has(key) or key=="quality","\"%s\" is gone by the next shift" % key)


const PLACES=["target","absent","worker","who","holder","backup","by","mentor","learner","author","technician","reviewer","assessor","station","crew","operator","last_operator","handler","pupil","owner","wardens","team","told","participants","people","cell","tile"]
var hits: Dictionary={} ## places in records of the whole business: path -> an example


func positions(value, path: String) -> void:
	if value is Dictionary:
		for key in value:
			var here_it_is=value[key]
			if str(key) in PLACES and (here_it_is is int and here_it_is>=0 or here_it_is is Array and not here_it_is.is_empty() and here_it_is[0] is int): hits[path+"/"+str(key)]=str(here_it_is).left(20)
			if str(key).count(",")==1 and str(key).replace(",","").is_valid_int(): hits[path+"/tile"]=str(key)
			positions(here_it_is,path+"/"+("#" if str(key).is_valid_int() else str(key)))
	elif value is Array: for each in value: positions(each,path)


func a_save_in_the_middle() -> void:
	var all: Dictionary=features()
	for name in all:
		compare_after_load(with(name),name,240 if all[name][0]<3 else 30)
	# Counts that run ahead of the clock show only while the business is young.
	var grown=base
	base=Model.new()
	base.start_business(1)
	base.tick()
	for name in ["four reports of one danger","somebody who spoke up","practice","crew standards","a week of promises","a huddle","a role"]: compare_after_load(with(name),name+" on the first day",170)
	base=grown
	for minutes in [30,110,218,219,221]: compare_after_load(with("a promise",minutes),"a shift saved at minute %d" % minutes,120)


func compare_after_load(model, label: String, minutes: int) -> void:
	check(save_problem(model)=="",label+" can be saved: "+save_problem(model))
	var copy=loaded(model)
	play(model,minutes)
	play(copy,minutes)
	check(save_problem(model)=="",label+" can be saved %d minutes later: %s" % [minutes,save_problem(model)])
	var found: Array=differences(plain(model.s),plain(copy.s))
	check(found.is_empty(),label+": the loaded game goes another way: "+str(found.slice(0,4)))
	quiet(label)


func an_older_save() -> void:
	var first: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(FIRST_SAVE)).current
	for path in seen:
		var place: String=path.get_slice(".",0) if "." in path else ""
		var key: String=path.get_slice(".",1) if "." in path else path
		var known: Dictionary={"":first,"business":first.business,"worker":first.workers[0]}.get(place,{})
		if known.has(key) or path in ALWAYS_THERE: continue
		var model=loaded(seen[path])
		for gone in [path]+TOGETHER.get(path,[]): take_away(model,gone)
		model=loaded(model)
		check(save_problem(model)=="","a save without %s loads: %s" % [path,save_problem(model)])
		play(model,240)
		sound(model,"a save without %s goes on" % path)


func take_away(model, path: String) -> void:
	var key: String=path.get_slice(".",1) if "." in path else path
	match path.get_slice(".",0) if "." in path else "":
		"":
			model.s.erase(key)
			if key=="fleet": for worker in model.s.workers: if worker.task==Vehicles.DUTY: worker.task="Available" # nobody drove what was not there
		"business": model.s.business.erase(key)
		"station": for station in model.s.stations: station.erase(key)
		"worker": for worker in model.s.workers: worker.erase(key)
		var part: for worker in model.s.workers: worker.get(part,{}).erase(key)


func a_second_site() -> void:
	var all: Dictionary=features()
	for name in all:
		if all[name][0]==3: continue # site_market_tests opens, enters and leaves a site with each of its finished records
		var model=with(name)
		set_cash(model,90000)
		var guard: int=0
		while Sites.crew_to_send(model)<0 and guard<200:
			model.tick()
			guard+=1
		var said: String=Sites.open_site(model,"canal")
		if name in NEEDS_THEM:
			check(said==L.t(Sites.NAMED_HERE) and Sites.count(model.s)==1,name+": the refusal says what to do first: "+said)
			continue
		check(said.contains("Opened"),name+": a site opens: "+said)
		if not said.contains("Opened"): continue
		guard=0
		while not Sites.switch_blocker(model,"canal").is_empty() and guard<200:
			model.tick()
			guard+=1
		var twin=model.copy_model()
		var home: Dictionary=plain(model.s)
		said=Sites.switch(model,"canal")
		check(said.contains("Now running"),name+": it can be entered: "+said)
		if not said.contains("Now running"): continue
		check(save_problem(model)=="",name+": and saved there: "+save_problem(model))
		for key in home: if key not in COMPANY and key not in SHORT and key not in ["site","stations"] and model.s.has(key): check(JSON.stringify(plain(model.s[key]))!=JSON.stringify(home[key]),"%s: %s of the main site is not at the other one as well" % [name,key])
		var older=model.copy_model() # as it was saved when these were shared and stood with the site in view
		for key in ONCE_SHARED:
			if older.s.sites.parked.hq.floor.has(key): older.s[key]=older.s.sites.parked.hq.floor[key]
			older.s.sites.parked.hq.floor.erase(key)
		older.s.sites.erase("apart")
		if not drivers(older).is_empty(): # the older game let nobody change the site while somebody drove to a machine
			preload("res://game/sim/site_split.gd").park(older.s.fleet.units)
			older.s.fleet.moves=[]
			for worker in older.s.sites.parked.hq.floor.workers: if worker.task==Vehicles.DUTY: worker.task="Available"
		check(save_problem(older)=="" or name in ["a week of promises","a failure imagined","a stop signal","a plan said back","an installation"],name+" with both sites is what the older game could write: "+save_problem(older)) # those named more people than work at the other site
		older=loaded(older)
		said=Sites.switch(older,"hq")
		check(said.contains("Now running") and save_problem(older)=="",name+": in an older save with both sites the main one can be entered: "+said+save_problem(older))
		for key in ONCE_SHARED: if key!="footfall": check(older.s.has(key)==home.has(key),"%s: in an older save with both sites %s is still at the main one" % [name,key])
		Sites.switch(model,"hq")
		var back: Dictionary=plain(model.s)
		for state in [home,back]: for key in ["events","event_history","sites"]: state.erase(key)
		check(differences(home,back).is_empty(),name+": there and back changes nothing: "+str(differences(home,back).slice(0,4)))
		Sites.switch(model,"canal")
		for copy in [model,twin]:
			finish_shift(copy)
			copy.next_business_shift()
			play(copy,1)
			finish_shift(copy)
		Sites.swap(model,"hq")
		check(save_problem(model)=="",name+": two shifts on, it can be saved: "+save_problem(model))
		note_seen(model)
		expect(waits(all[name],model)==waits(all[name],twin),name,"%s: it waits for %s after a shift out of view, and for %s in view" % [name,waits(all[name],model),waits(all[name],twin)])
		for key in Sites.FLOOR_KEYS: if home.has(key): check(model.s.has(key) or not twin.s.has(key),"%s: %s is still there" % [name,key])
		quiet(name+" with a second site")
	# The night is as long at the site out of view.
	var tired: Array=[]
	for viewed in ["hq","canal"]:
		var model=with("a promise")
		set_cash(model,90000)
		while Sites.crew_to_send(model)<0: model.tick()
		Sites.open_site(model,"canal")
		while viewed!="hq" and not Sites.switch(model,viewed).contains("Now running"): model.tick()
		finish_shift(model)
		for worker in model.s.workers if viewed=="hq" else model.s.sites.parked.hq.floor.workers: worker.wellbeing.fatigue=900
		model.next_business_shift()
		tired.append((model.s.workers if viewed=="hq" else model.s.sites.parked.hq.floor.workers).map(func(worker): return int(worker.wellbeing.fatigue)))
	expect(tired[0]==tired[1],"rest","the main crew is as tired after the night in view (%s) as out of view (%s)" % tired)


## As check, for what may stand in STILL_OPEN.
func expect(condition: bool, what: String, label: String) -> void:
	if not STILL_OPEN.has(what): check(condition,label)
	elif condition: check(false,"\"%s\" is repaired: take its line out of STILL_OPEN in this suite" % what)
	else: print("STILL OPEN (%s): %s" % [STILL_OPEN[what],label])


func absent_people() -> void:
	var all: Dictionary=features()
	for name in all:
		var who: int=all[name][0]
		if who<0: continue
		for way in ["ill","off","left"] if who<3 else ["left"]: # the records of site_market_tests are finished: only leaving matters
			var model=with(name)
			var label: String="%s, and that person is %s" % [name,way]
			var worker: Dictionary=model.s.workers[who]
			var gone: Array=[int(model.s.minute),model.shift_limit()]
			match way:
				"ill":
					worker.get_or_add("incident_absences",[]).append(gone)
					worker.wellbeing.request={"shift":START,"text":"Ill","start":gone[0],"end":gone[1],"status":"sick"}
				"off": worker.get_or_add("personal_leave",[]).append(gone)
				"left":
					worker.wellbeing.notice={"given_shift":START-2,"leave_shift":START,"cause":"finished exhausted"}
					worker.wellbeing.leaving=true
			finish_shift(model)
			sound(model,label)
			play(model,250 if way=="left" else 30)
			sound(model,label+", a shift later")
			if way!="left": continue
			check(worker.has("departed"),label+": they really went")
			if all[name].size()>3 and who in waits(all[name],model): check(all[name][3].call(model),label+": and somebody else can take their place")
			check(who not in waits(all[name],model),label+": and nothing waits for them")
			check(who not in model.s.get("crew_plan",[]) and int(model.s.business.lead)!=who,label+": nor are they still on the plan")


## What each feature makes of the same firm of a class market in three shifts: [orders, cash, tiredness of everybody at the end of each].
const MARKET_RESULTS="res://fixtures/market-firm-results.json"
## The results are stored, because a rule that forgets to ask crew_lives_on() works in every firm and shows in no comparison of two of them.
func a_class_market() -> void:
	var stored: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(MARKET_RESULTS)) if FileAccess.file_exists(MARKET_RESULTS) else {}
	var market=Market.new()
	market.add_firm(1)
	var opened=market.firms[0].model
	play(opened,221)
	var all: Dictionary=features()
	all["nothing"]=[-1,func(_m): pass,""]
	var now: Dictionary={}
	for name in all:
		var firm=opened.copy_model()
		all[name][1].call(firm)
		var tired: Array=[]
		for shift in 3:
			if name=="a sign of tiredness" and shift>0: all[name][1].call(firm)
			for kind in Model.MATERIALS.size(): firm.buy_material(kind) # there is work in every shift
			while not firm.shift_ended():
				Routine.maintain(firm)
				firm.tick()
			tired.append(firm.s.workers.reduce(func(sum,worker): return sum+int(worker.wellbeing.fatigue),0))
			play(firm,1)
		note_market(firm)
		now[name]=[int(firm.s.completed_before_shift),roundi(firm.s.cash)]+tired
		check(JSON.stringify(now[name])==JSON.stringify(plain(stored.get(name))),"%s: a firm of a class market had %s (orders, cash, tiredness) and now has %s. A rule about a crew that somebody leads asks model.crew_lives_on() first. A rule that is meant for every firm raises RULES in market.gd, and then the line below goes into %s." % [name,stored.get(name),now[name],MARKET_RESULTS])
		quiet(name+" in a class market")
	check(now.nothing[0]>0 and now.nothing[2]>0,"the firm works: %s" % [now.nothing])
	if JSON.stringify(now)!=JSON.stringify(plain(stored)): print("MARKET RESULTS "+JSON.stringify(now))


func note_market(firm) -> void:
	for key in STORIES:
		var held: Array=[firm.s]+firm.s.workers
		if "." in key: held=firm.s.workers.map(func(worker): return worker.get(key.get_slice(".",0),{}))
		check(not held.any(func(record): return record.has(key.get_slice(".",1) if "." in key else key)),"A firm of a class market got \"%s\", and nobody is there to answer: ask model.crew_lives_on() first." % key)
