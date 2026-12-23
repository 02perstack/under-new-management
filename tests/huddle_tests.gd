extends "res://tests/test_case.gd"
## ACC-360 (#108): the start-of-shift huddle. A pure board, a commit that costs real person-minutes off the
## floor, clarity only from accurate shared items, willingness to speak only when someone listens, one open
## action per problem, and an overlong huddle that costs production without helping.
## Fixture: Business 1 (4 workers, 3 stations); Inspection (station 2) broken => one board item,
## "breakdown|station:2", owner Ren. Agenda of 1 item + listening needs 1*1+2 = 3 minutes; 3 workers x 5 min = 15 person-minutes.

const Model=preload("res://game/sim/simulation.gd")
const Huddle=preload("res://game/sim/huddle.gd")
const Daily=preload("res://game/sim/daily_management.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const ITEM="breakdown|station:2"

func fixture(paused: bool=true) -> Model:
	var model=Model.new()
	model.start_business(1)
	model.s.release_paused=paused
	model.s.stations[2].broken=true
	return model

func snapshot(model) -> String:
	return JSON.stringify(model.s)

func produced(model, minutes: int) -> int:
	for m in minutes: model.tick()
	return model.s.stations.reduce(func(sum, st): return sum+int(st.worked),0)

func run() -> void:
	accessible_briefing()
	var model=fixture()
	# The board is a pure read: opening it any number of times adds no record and changes no state.
	var before: String=snapshot(model)
	var today: Dictionary=Huddle.board(model)
	Huddle.board(model)
	check(today.items.size()==1 and today.items[0].key==ITEM and today.items[0].owner=="Ren" and snapshot(model)==before,"the board shows the one real problem and opening it changes nothing")
	check(model.s.business.get("daily_actions",[]).is_empty(),"no action record exists until a huddle is committed")
	# Refusals change nothing.
	for bad in [[[],[ITEM],5,true],[[9],[ITEM],5,true],[[0,0],[ITEM],5,true],[[0],["safety|station:0"],5,true],[[0],[ITEM],2,true],[[0],[ITEM],0,false],[[0],[ITEM],31,true]]:
		check(not Huddle.hold(model,bad[0],bad[1],bad[2],bad[3]).ok and snapshot(model)==before,"refused with no change: %s" % str(bad))
	# Commit H1: 5 min x 3 workers = 15 person-minutes, one action with an owner and a due minute.
	var made: Dictionary=Huddle.hold(model,[0,1,2],[ITEM],5,true)
	var rec: Dictionary=made.record
	var actions: Array=model.s.business.daily_actions
	check(made.ok and rec.person_minutes==15 and rec.minutes==5 and rec.needed==3,"five elapsed minutes with three workers is 15 person-minutes")
	check(actions.size()==1 and actions[0].owner=="Ren" and int(actions[0].due)==26 and actions[0].state=="open" and actions[0].huddles==[1],"exactly one open action with owner and due minute")
	check(Huddle.wasted_person_minutes(rec)==6,"the two spare minutes cost 2 x 3 = 6 person-minutes")
	var windows: int=model.s.workers[0].incident_absences.size()
	# The same command again (double click) is one huddle, one action, one cost.
	var again: Dictionary=Huddle.hold(model,[2,1,0],[ITEM],5,true)
	check(again.get("repeat",false) and Huddle.section(model).records.size()==1 and actions.size()==1 and model.s.workers[0].incident_absences.size()==windows,"repeating the commit adds no action and no time cost")
	# H2 later while the shortage persists: same action, one more observation, no second record of the problem.
	for m in 6: model.tick()
	check(Huddle.hold(model,[0],[ITEM],3,true).ok and actions.size()==1 and actions[0].huddles==[1,2],"a second huddle carries the same open action")
	# A different problem is a distinct action.
	for m in 4: model.tick()
	model.s.stations[1].broken=true
	check(Huddle.hold(model,[0,1],Huddle.keys(Huddle.board(model)),5,true).ok and actions.size()==2 and actions[1].ref=="station:1","a different machine's problem is its own action")
	# Resolved: the existing review closes it once; a new episode is a new action and the old closure stays.
	model.s.stations[2].broken=false
	Daily.review_actions(model)
	var closed_at: int=int(actions[0].closed_at)
	check(actions[0].state=="closed" and actions[1].state=="open","a cleared condition closes only its own action")
	for m in 6: model.tick()
	model.s.stations[2].broken=true
	Huddle.hold(model,[0],[ITEM],3,true)
	check(actions.size()==3 and actions[2].id=="DA-003" and int(actions[0].closed_at)==closed_at and actions[0].state=="closed","a new episode is a new action and the earlier closure is untouched")
	# Huddle alone does nothing to the problem: nothing is bought, repaired or paid.
	var quiet=fixture()
	var cash: float=float(quiet.s.cash)
	Huddle.hold(quiet,[0,1,2],[ITEM],5,true)
	check(quiet.s.stations[2].broken and float(quiet.s.cash)==cash and int(quiet.s.supply.get("spares",0))==int(fixture().s.supply.get("spares",0)),"the huddle repairs, buys and pays for nothing")

	# ACC-1120: a huddle's assigned shortage action changes the shift only when its owner carries it out (paired runs).
	var base_run=short_run()
	var talked=short_run()
	var worked_on=short_run()
	check(not Huddle.board(talked).items.is_empty() and Huddle.board(talked).items[0].kind=="material","the shortage is on the board: %s" % str(Huddle.board(talked).items))
	for run_model in [talked,worked_on]: Huddle.hold(run_model,[0,1,2],Huddle.keys(Huddle.board(run_model)),5,true)
	var owned: String=worked_on.s.business.daily_actions[0].id
	Daily.carry_out(worked_on,owned)
	check(worked_on.s.business.daily_actions[0].has("done_at") and worked_on.s.supply.incoming.size()==talked.s.supply.incoming.size()+1,"carrying it out places the real purchase")
	check(Daily.carry_out(worked_on,owned).contains("nothing left") and worked_on.s.supply.incoming.size()==talked.s.supply.incoming.size()+1,"it cannot be bought twice")
	var made_base: int=produced(base_run,120)
	var made_talk: int=produced(talked,120)
	var made_done: int=produced(worked_on,120)
	check(made_done>made_base and made_done>made_talk,"worked station-minutes over 120: no huddle %d, huddle only %d, action carried out %d" % [made_base,made_talk,made_done])

	# Information: clarity only from shared accurate items; voice only when someone listens.
	var info=fixture()
	Huddle.hold(info,[0],[ITEM],3,true)
	Huddle.hold(info,[1],[],2,true)
	Huddle.hold(info,[2],[ITEM],1,false)
	var shared: Dictionary=Talk.state_for(info,0)
	var silent: Dictionary=Talk.state_for(info,1)
	var talked_at: Dictionary=Talk.state_for(info,2)
	check(shared.clarity==Huddle.CLARITY_PER_ITEM and silent.clarity==0 and talked_at.clarity==Huddle.CLARITY_PER_ITEM,"clarity rises only for items shared")
	check(silent.voice==60 and Talk.will_raise_problem(info,0),"listening raises willingness to raise problems")
	check(shared.voice==60 and talked_at.voice==47 and Talk.state_for(info,3).voice==50,"voice 50 -> 60 listened, 47 talked at, 50 not present")
	check(not Huddle.hold(info,[0],["breakdown|station:1"],5,true).ok,"inaccurate or stale items cannot be shared")

	# Production: the huddle costs what the simulator loses, never a granted number. Station minutes worked over 40 minutes.
	var base: int=produced(fixture(false),40)
	var short: int=produced(huddle_run(5),40)
	var long: int=produced(huddle_run(25),40)
	check(base==26 and short==19 and long<short and base-short<=15,"worked station-minutes over 40: no huddle 26, 5-minute huddle 19 (7 lost, within 15 person-minutes), 25-minute huddle %d" % long)
	var longer: Dictionary=Huddle.hold(fixture(),[0,1,2],[ITEM],25,true)
	check(Huddle.wasted_person_minutes(longer.record)==66,"an overlong huddle shows (25-3) x 3 = 66 wasted person-minutes")

	# Saves.
	var saved=fixture()
	Huddle.hold(saved,[0,1,2],[ITEM],5,true)
	var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(saved.s)))
	check(Save.check_state(restored) and JSON.stringify(restored.huddle)==JSON.stringify(saved.s.huddle),"a saved huddle reloads identically")
	check(Save.check_state(Save.normalize(JSON.parse_string(JSON.stringify(fixture().s)))),"an old save with no huddle section is valid")
	for edit in [func(s): s.huddle.records[0].person_minutes=99,func(s): s.huddle.records[0].participants=[7],func(s): s.huddle.records[0].minutes=0,func(s): s.huddle.records[0].needed=9,func(s): s.huddle.next=1]:
		var bad: Dictionary=JSON.parse_string(JSON.stringify(saved.s))
		edit.call(bad)
		check(not Save.check_state(Save.normalize(bad)),"a crafted huddle record is rejected")
	if failures.is_empty(): print("PASS: huddle %d checks: ACC-360 pure board, committed huddle with person-minute cost, one open action per problem, information and listening effects, overlong huddle cost." % checks)
	quit(0 if failures.is_empty() else 1)

## Business 1 with every raw material gone, so orders wait on stock.
func short_run() -> Model:
	var model=Model.new()
	model.start_business(1)
	for kind in model.s.supply.stock.size(): model.s.supply.stock[kind]=0
	model.s.supply.incoming.clear()
	for m in 30: model.tick()   # orders release and then wait on stock
	return model

func huddle_run(minutes: int) -> Model:
	var model=fixture(false)
	Huddle.hold(model,[0,1,2],[ITEM],minutes,true)
	return model


## #543: an authored mixed-language group selects individual communication support and
## demonstrates the actual current action. No proficiency or language is inferred from identity.
func accessible_briefing() -> void:
	var model=fixture()
	var before: String=snapshot(model)
	var current: Dictionary=Huddle.board(model)
	var action: String=current.items[0].action
	var responses: Array=[
		{"worker":0,"method":"demonstration","answers":{ITEM:action}},
		{"worker":1,"method":"interpreter","answers":{ITEM:action}},
		{"worker":2,"method":"translated_materials","answers":{ITEM:action}}]
	check(not Huddle.accessible_hold(model,[0,1,2],[ITEM],6,responses.slice(0,2)).ok and snapshot(model)==before,"missing participant response cannot be treated as understanding")
	var wrong: Array=responses.duplicate(true)
	wrong[1].answers[ITEM]="Restart without checking"
	check(not Huddle.accessible_hold(model,[0,1,2],[ITEM],6,wrong).ok and snapshot(model)==before,"incorrect teach-back requires clarification without committing")
	check(not Huddle.accessible_hold(model,[0,1,2],[ITEM],5,responses).ok and snapshot(model)==before,"individual checks take real time")
	var made: Dictionary=Huddle.accessible_hold(model,[0,1,2],[ITEM],6,responses)
	check(made.ok,"all three individual support and teach-back responses permit the briefing")
	if not made.ok: return
	check(made.record.access.size()==3 and made.record.needed==6 and made.record.person_minutes==18,"individual evidence and person-minute cost recorded")
	var plain=fixture()
	check(Huddle.hold(plain,[0,1,2],[ITEM],6,true).ok,"an ordinary huddle on the same item")
	for person in 3: check(Talk.extra_minutes(model,person,20)==-1 and Talk.extra_minutes(plain,person,20)==0,"what was said back makes the next batches quicker; the ordinary huddle with one item does not")
	check(model.s.stations[2].broken,"briefing is not permission to repair or restart")
	check(model.validate_state() and Save.check_state(Save.normalize(JSON.parse_string(JSON.stringify(model.s)))),"access evidence survives save validation")
	var damaged: Dictionary=model.s.duplicate(true)
	damaged.huddle.records[0].access[1].worker=0
	check(not Huddle.valid_state(damaged),"duplicate worker response cannot validate")
	var committed: String=snapshot(model)
	check(not Huddle.accessible_hold(model,[0,1,2],[ITEM],6,responses).ok and snapshot(model)==committed,"duplicate briefing cannot add a second cost")
