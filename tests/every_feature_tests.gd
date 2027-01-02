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
const FIRST_SAVE="res://fixtures/baseline-2026-11-18-campaign-save.json"
const START=4 ## the shift the features are tried in: the chapters, the lapses and the announced problems run by then

## One record for the whole business: it goes on whichever site is in view, and holds no place in a crew, no machine and no tile.
const COMPANY=["minute","cash","earned","travel","completed","late","released","cap","policy","jobs","events","training","stage_count","save_format","mode",
	"business","finance","ledger","supply","event_history","flow_observation","environment","performance_trend","completed_before_shift","culture","harm","live_exercise","evenings","sites",
	"activity_pools","appraisals","board_targets","budget_book","changed_rule","demand_plan","department_measure","factory_finish","financing","friday","gemba_walk","guidance","hoshin",
	"improvements","industry_circuit","interventions","inventory_ledger","item_dock_sequence","item_inventory","labour_draft","learner_attempt","method_cases","method_modules","name_after_cases",
	"organisation","player_campaign","production_definition","projects","quality_costs","quality_review_due","quality_standard","rca_evidence","regional_network","release_paused",
	"release_rule","responsibility","rework","risk_register","safety_recovery","scheduling_rules","scrap_trail","shift_change_minutes","shift_track","site_full_warned","site_stock","small_bets",
	"standard_costs","timeline","turnaround","workplace"]
## Gone by the next shift, or never saved.
const SHORT=["quality","replay_objective","hand_send","quality_hold","intent"]
## What a person carries; it goes with them to another site, so it may name a colleague only where take_last_worker drops that.
const WORKER=["name","skills","cell","previous","path","job","station","task","remaining","training","train_kind","worked","note","department","appearance","wellbeing","processing_total",
	"direct_paid","direct_job","direct_work_order","duty","break_until","departed","incident_absences","personal_leave","thanks","practice","practice_learner","reserved_work","development_goals",
	"sign_off_window","sign_off_history","heavy","licences","overtime_log","restricted_duties","shift_change_until","trial_absence_until","night_off",
	"wellbeing.fatigue","wellbeing.morale","wellbeing.ambition","wellbeing.served","wellbeing.unserved_shifts","wellbeing.career","wellbeing.last_review","wellbeing.request","wellbeing.notice",
	"departed.minute","departed.shift","departed.cause"]
## The stories of a crew that somebody leads (crew_lives_on in simulation.gd). A firm of a class market never gets one.
const STORIES=["standards","spoke_up","wellbeing.signs","wellbeing.slipped","departed.gap"]
## No line in features() brings these into play yet, so parts 2 to 5 say nothing about them. A new key does not belong here.
const NOT_PLAYED=["activity_pools","appraisals","board_targets","budget_book","changed_rule","demand_plan","department_measure","factory_finish","financing","friday","gemba_walk","guidance",
	"hoshin","improvements","industry_circuit","interventions","inventory_ledger","item_dock_sequence","item_inventory","labour_draft","learner_attempt","method_cases","method_modules",
	"name_after_cases","organisation","player_campaign","production_definition","projects","quality_costs","quality_review_due","quality_standard","rca_evidence","regional_network",
	"release_paused","release_rule","responsibility","rework","risk_register","safety_recovery","scheduling_rules","scrap_trail","shift_change_minutes","shift_track","site_full_warned","site_stock",
	"small_bets","standard_costs","timeline","turnaround","workplace","replay_objective","hand_send","quality_hold","intent",
	"continuity","crew_plan","five_s","floor_walks","hazards","inherited","item_store_cell","kaizen_event","links","neighbours","outbound","packaging","passed_on","poka_yoke",
	"public_crisis","roles","room_works","safety_authority","safety_ergonomics","safety_psychosocial","shipping","site_base","site_item_next","site_items","utility_interruption","weekly_review",
	"direct_work_order","heavy","overtime_log","restricted_duties","shift_change_until","trial_absence_until","night_off"]
## The pattern reads `worker.at=` and `worker.crane=` in two files where `worker` is no member of the crew.
const NOT_OF_A_WORKER=["at","crane"]
## A place in a crew, a machine or a tile in a record of the whole business, and why it harms nobody.
const POSITIONS={"jobs/last_operator":"every order has its site, and take_last_worker drops it","jobs/cell":"every order has its site","sites/parked":"each floor set aside is its own",
	"business/large_order/told":"a minute, not a person","live_exercise/faults/target":"the site cannot be left while the fault is to come",
	"business/shift_problem/next":"drawn at the end of a shift, when no site can be opened or left","business/shift_problem/now":"over once the shift runs, and it keeps the names"}
## Older saves: what came into the game together is taken away together, and what the first public version already wrote is left.
const TOGETHER={"worker.practice":["worker.practice_learner"],"worker.practice_learner":["worker.practice"],"process_audit":["station.instruction"]}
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


## {name: [the person it names or -1, what brings it into play, whom it still waits for]}
func features() -> Dictionary:
	var nobody: Callable=func(_m): return []
	var all: Dictionary={
		"a sign of tiredness":[1,func(m):
			m.s.workers[1].wellbeing.fatigue=900
			Signs.follow(m,m.s.workers[1]),func(m): return here(m,func(w): return int(w.wellbeing.fatigue)>=800)],
		"a promise":[1,func(m): Talk.hold(m,1,"attendance","listen_first"),func(m): return trusted(m,func(rec): return int(rec.get("commitment",{}).get("kept",0))==-1)],
		"a broken promise":[1,func(m):
			Talk.hold(m,1,"attendance","listen_first")
			Talk.follow_through(m,1,false),nobody],
		"somebody who spoke up":[1,func(m):
			Safety.report(m,1,0,"Noise","It is too loud here.","concern",false)
			Spoke.advance(m),func(m): return [] if Spoke.followed(m)<0 else [Spoke.followed(m),Spoke.waiting(m.s.workers[Spoke.followed(m)][Spoke.KEY])]],
		"a notice":[1,func(m): m.s.workers[1].wellbeing.notice={"given_shift":START-1,"leave_shift":START+1,"cause":"finished exhausted"},
			func(m): return here(m,func(w): return w.wellbeing.has("notice") and int(w.wellbeing.notice.leave_shift)<=int(m.s.business.shift))],
		"a gap somebody left":[2,func(m): Wellbeing.depart(m,1),nobody],
		"thanks":[1,func(m):
			Safety.report(m,1,0,"Noise","It is too loud here.","concern",false)
			Thanks.say(m,1,Thanks.deeds(m,1)[0],"better","public"),nobody],
		"practice":[1,func(m): m.mentor_worker(0),func(m): return here(m,func(w): return w.has("practice_learner") or w.has("practice") and int(w.practice.remaining)>0)],
		"a lesson":[0,func(m): Teaching.begin(m,0),func(m): return here(m,func(w): return w.has("practice_learner") or w.has("practice") and int(w.practice.remaining)>0)],
		"a course":[1,func(m): m.train(1),func(m): return here(m,func(w): return int(w.training)>0)],
		"crew standards":[1,func(m): Standards.agree(m),nobody],
		"a week of promises":[1,func(m): Week.start(m),func(m): return Week.running(m).get("promises",[]).map(func(each): return int(each.who))],
		"a failure imagined":[1,func(m):
			Prep.ask(m)
			Prep.choose(m,0),nobody],
		"a stop signal":[1,func(m): Prep.set_signal(m,"floor","cash",0,1,true),func(m): return Prep.read(m).get("signals",[]).filter(func(each): return each.state=="open" and int(each.shift)==Prep.shift(m)).map(func(each): return int(each.holder))],
		"a plan said back":[1,func(m): Prep.repeat_plan(m,[0,1]),nobody],
		"a huddle":[1,func(m): Huddle.hold(m,[0,1],[],5,true),nobody],
		"a handover":[1,func(m):
			m.buy_material(0)
			m.buy_material(0)
			Handover.create(m,2,[])
			Handover.take_over(m,1,1),nobody],
		"a role":[1,func(m): Delegation.appoint(m,"floor",1,2,80),func(m): return [] if Delegation.acting(m,"floor").is_empty() else [int(Delegation.acting(m,"floor").index)]],
		"a visit to the floor":[-1,func(m): Visits.start(m,"crew",true),nobody],
		"four reports of one danger":[1,func(m):
			for who in [1,2,1,2]: Safety.report(m,who,0,"Noise","It is too loud here.","concern",false)
			play(m,40),nobody],
		"a vehicle":[1,func(m):
			var tile: Array=[]
			for at in 80: if tile.is_empty() and Vehicles.open_tile(m,Vector2i(at%10,at/10)): tile=[at%10,at/10]
			check(Vehicles.configure(m,{"units":[{"type":"h03","cell":tile}]})=="","the floor has a cart")
			Vehicles.grant_licence(m,1,"forklift")
			Equipment.add_unit(m,"counterbalance_2t5",true),nobody],
		"a quiet message desk":[-1,func(m): Desk.set_level(m,"crew","none"),nobody],
		"a safety walk":[-1,func(m): Walk.start(m),nobody],
		"a claim walk":[-1,func(m): preload("res://game/sim/claim_walk.gd").start(m),nobody],
		"an energy walk":[-1,func(m): preload("res://game/sim/energy_walk.gd").start(m),nobody],
		"a fire warden":[1,func(m): Drills.assign(m,"wardens",1),nobody],
		"a planned absence":[1,func(m): Live.plan(m,"away",1,5,60),nobody],
		"a work order":[1,func(m):
			Maintenance.configure(m,{"restart_checks":["Guards refitted"],"policy":"breakdown","threshold":100})
			Maintenance.open_order(m,0,"planned"),nobody],
		"an installation":[1,func(m):
			var project: Dictionary=Capital.plan_project(m,"buy",str(m.s.workers[1].name))
			Capital.book_installer(m,str(project.id),1,int(m.s.minute)+5),nobody],
		"a goal to learn":[1,func(m): People.start_development_goal(m,1,0),nobody],
		"an open safety report":[1,func(m):
			Safety.report(m,1,0,"Guard fault","The guard is loose")
			Safety.investigate(m,int(Safety.reports(m.s).back().id),1,"Look at the guard"),nobody],
		"a floor lead":[1,func(m): m.s.business.lead=1,func(m): return [int(m.s.business.lead)]],
		"somebody away at the start of the shift":[1,func(m): 
			finish_shift(m)
			m.s.business[Problems.KEY].next={"kind":"away","worker":1,"step":0,"pupil":2,"name":m.s.workers[1].name,"from":0,"minutes":30,"shift":START+1,"answer":""}
			m.next_business_shift(),nobody],
		"a declined request":[1,func(m):
			m.s.workers[1].wellbeing.request={"shift":START,"text":"a dentist appointment","start":int(m.s.minute)+150,"end":int(m.s.minute)+200,"status":"pending"}
			Wellbeing.respond_request(m,1,false),nobody],
		"an audit":[1,func(m):
			m.s.business.lead=1
			ProcessAudit.approve(m,0,1),nobody],
	}
	var finished: Dictionary=finished_records()
	for name in finished: if not all.has(name): all[name]=[3,finished[name],nobody]
	return all


func here(model, wanted: Callable) -> Array: return range(model.s.workers.size()).filter(func(at): return not model.s.workers[at].has("departed") and wanted.call(model.s.workers[at]))
func trusted(model, wanted: Callable) -> Array: return model.s.get("leadership",{}).get("trust",{}).keys().filter(func(key): return wanted.call(model.s.leadership.trust[key])).map(func(key): return int(key))


## The save in the middle and the absent people run in every_feature_people_tests.gd, so that neither suite is long.
func parts() -> Array: return [every_record_comes_into_play,an_older_save,a_second_site,a_class_market,every_key_has_a_home]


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
		sound(model,name)
		note_seen(model)
		var later=model.copy_model()
		play(later,30)
		note_seen(later)
		finish_shift(later)
		note_seen(later)


## Every key the game writes, and every key it was seen with, stands in one table and comes into play.
func every_key_has_a_home() -> void:
	var written: Dictionary={}
	for pattern in ["(?m)^const \\w*KEY\\w*=\"(\\w+)\"","(?:\\bmodel\\.s|\\bsim\\.s|(?<![\\w.])s)\\.(\\w+)\\s*=(?!=)","(?:\\bmodel\\.s|(?<![\\w.])s)\\.get_or_add\\(\"(\\w+)\"",
			"\\bworker\\.(\\w+)\\s*=(?!=)","\\bworker\\.get_or_add\\(\"(\\w+)\""]:
		var expression:=RegEx.create_from_string(pattern)
		for file in DirAccess.get_files_at("res://game/sim"):
			if file.ends_with(".gd"): for found in expression.search_all(FileAccess.get_file_as_string("res://game/sim/"+file)): written[found.get_string(1)]=file
	check(written.size()>150,"the game's own files were read: %d keys" % written.size())
	var played: Dictionary={}
	for path in seen:
		if path.begins_with("business."): continue
		var key: String=path.trim_prefix("worker.")
		played[key.get_slice(".",1) if "." in key else key]=true
		if path.begins_with("worker.") or "." in path: check(key in WORKER or key in STORIES,"A person has a new record, \"%s\". Decide: put it in STORIES when only a crew that somebody leads gets it, else in WORKER, and say in take_last_worker (site_market.gd) what becomes of a colleague it names." % key)
		else: check(key in Sites.FLOOR_KEYS or key in COMPANY or key in SHORT,"The state has a new key, \"%s\". Decide: FLOOR_KEYS in site_market.gd when each site has its own, COMPANY here when the business has one, SHORT when it is gone by the next shift." % key)
	var nested: Array=(WORKER+STORIES).map(func(key): return key.get_slice(".",1) if "." in key else key)
	for key in written:
		if key in NOT_OF_A_WORKER: continue
		check(key in Sites.FLOOR_KEYS or key in COMPANY or key in SHORT or key in nested or key=="shift_problem","%s writes a new key, \"%s\". Decide: FLOOR_KEYS in site_market.gd when each site has its own, COMPANY, SHORT, WORKER or STORIES in this suite otherwise." % [written[key],key])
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
		"": model.s.erase(key)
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
		expect(all[name][2].call(model)==all[name][2].call(twin),name,"%s: it waits for %s after a shift out of view, and for %s in view" % [name,all[name][2].call(model),all[name][2].call(twin)])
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
			check(who not in all[name][2].call(model),label+": and nothing waits for them")
			check(who not in model.s.get("crew_plan",[]) and int(model.s.business.lead)!=who,label+": nor are they still on the plan")


## The firm as it was before the stories of the crew.
class Before extends Model:
	func crew_lives_on() -> bool: return false


func a_class_market() -> void:
	var market=Market.new()
	market.add_firm(1)
	var all: Dictionary=features()
	for name in ["a sign of tiredness","a broken promise","somebody who spoke up","a gap somebody left"]:
		var firm=market.firms[0].model.copy_model()
		play(firm,221)
		var before=Before.new()
		before.s=firm.s.duplicate(true)
		for model in [firm,before]:
			for shift in 3:
				if shift==0: all[name][1].call(model)
				if name=="a sign of tiredness": all[name][1].call(model)
				finish_shift(model)
				play(model,1)
		var found: Array=differences(plain(before.s),plain(firm.s))
		check(found.is_empty(),"%s changes nothing for a firm of a class market: %s" % [name,found.slice(0,4)])
		note_market(firm)
		check(firm.s.completed_before_shift>0,"the firm works: %d" % firm.s.completed_before_shift)
		quiet(name+" in a class market")


func note_market(firm) -> void:
	for key in STORIES:
		var held: Array=[firm.s]+firm.s.workers
		if "." in key: held=firm.s.workers.map(func(worker): return worker.get(key.get_slice(".",0),{}))
		check(not held.any(func(record): return record.has(key.get_slice(".",1) if "." in key else key)),"A firm of a class market got \"%s\", and nobody is there to answer: ask model.crew_lives_on() first." % key)
