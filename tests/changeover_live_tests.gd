extends "res://tests/test_case.gd"
## ACC-1300/1301/1302 (#270-#272, #116): external changeover preparation on the live factory clock, played on the bundled
## floor through the production workspace. Expected minutes are the independent WIM-SMED-REF-001 schedule.

const Routes=preload("res://game/sim/route_model.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Model=preload("res://game/sim/simulation.gd")

var game
var surface

func run() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	surface=game.production_surface
	var prepared: Dictionary=play([["thick",10,200],["thin",5,75],["thick",10,200]],true)
	var stopped: Dictionary=play([["thick",10,200],["thin",5,75],["thick",10,200]],false)
	var large: Dictionary=play([["thick",20,200],["thin",5,75]],true)
	check(prepared.finishes==[45,61,97] and stopped.finishes==[45,70,115],"ACC-1300 measured finishes match the reference: %s prepared, %s stopped" % [prepared.finishes,stopped.finishes])
	check(prepared.preparer_minutes==18 and prepared.person_minutes==115 and stopped.person_minutes==115,"ACC-1300 the work moves, it does not vanish: 18 external person-minutes, 115 in both runs")
	check(prepared.setup==15+6+6 and stopped.setup==45,"ACC-1300 stopped setup falls from 45 to 27 minutes")
	check(large.finishes==[75,91],"ACC-1301 same demand in one big batch ships the urgent order at 91, past its due minute; split it ships at 61: %s" % [large.finishes])
	refusals()
	interruptions()
	if failures.is_empty(): print("PASS: live changeover preparation, measured evidence, refusals, interruption, save and copy.")
	quit(0 if failures.is_empty() else 1)

func open_floor(batches: Array) -> Array:
	var error: String=game.start_workplace_case(FileAccess.get_file_as_string("res://Training/floors/changeover-floor.json"))
	check(error.is_empty(),"the bundled floor starts: "+error)
	game.running=false
	var ids: Array=[]
	for batch in batches: ids.append(int(surface.release(batch[0],batch[1],batch[2]).id))
	return ids

func start(order_id: int) -> Dictionary:
	var result: Dictionary=surface.reserve(order_id,"cut")
	check(result.has("task"),"reserved WO %d: %s" % [order_id+1,result.get("reason",result.get("error",""))])
	var task: Dictionary=result.get("task",{})
	if not task.is_empty(): check(surface.act(int(task.id),"start").is_empty(),"started WO %d" % (order_id+1))
	return task

func tick(minutes: int) -> void:
	for index in minutes: game.model.tick()

## Runs the batches back to back, each preparing the next one's changeover while it runs.
func play(batches: Array, preparer: bool) -> Dictionary:
	var ids: Array=open_floor(batches)
	var out: Dictionary={"finishes":[],"setup":0,"person_minutes":0,"preparer_minutes":0}
	var opening: int=int(game.model.s.minute)
	for index in ids.size():
		var task: Dictionary=start(ids[index])
		if task.is_empty(): return out
		if preparer and index+1<ids.size():
			var prep: Dictionary=surface.prepare(ids[index+1],"cut")
			check(prep.has("prep") and prep.get("prep",{}).get("person")!=task.person,"a second person prepares WO %d: %s" % [ids[index+1]+1,prep.get("error","")])
		var minutes: int=int(task.required_minutes)
		tick(minutes-1)
		check(not surface.act(int(task.id),"finish").is_empty(),"an early finish is refused")
		tick(1)
		check(surface.act(int(task.id),"finish").is_empty(),"finished WO %d after its working minutes" % (ids[index]+1))
		out.finishes.append(int(task.actual_finish)-opening)
		out.setup+=int(task.setup_minutes)
		out.person_minutes+=int(task.worked_minutes)+int(task.prepared_minutes)
		out.preparer_minutes+=int(task.prepared_minutes)
		var text: String=surface.measured_text(task,surface.orders()[ids[index]])
		check(text.contains("stopped setup %dm" % int(task.setup_minutes)),"ACC-1302 the timeline reports the measured changeover: "+text)
	check(game.model.validate_state(),"the played floor stays valid: "+game.model.state_problem())
	return out

func refusals() -> void:
	var ids: Array=open_floor([["thick",10,200],["thin",5,75],["thick",10,200]])
	check(surface.prepare(ids[1],"cut").get("error","").contains("another batch runs"),"ACC-1301 no preparation before a batch is running")
	var task: Dictionary=start(ids[0])
	game.model.s.workers[1].break_until=int(game.model.s.minute)+500
	check(surface.prepare(ids[1],"cut").has("error") and surface.definition().get("preps",[]).is_empty(),"ACC-1301 no free qualified preparer is a refusal with no record")
	game.model.s.workers[1].erase("break_until")
	var prep: Dictionary=surface.prepare(ids[1],"cut").prep
	check(game.model.routed_worker_reserved(game.model.s.workers[1]),"ACC-1300 the preparer is reserved")
	check(surface.prepare(ids[2],"cut").has("error"),"one preparation per machine")
	check(Routes.take_prep(surface.definition(),ids[2],"cut","saw","thick").is_empty(),"another order's preparation gives no credit")
	check(prep.status=="running","and is left alone")
	tick(int(task.required_minutes))
	surface.act(int(task.id),"finish")
	check(prep.status=="ready" and not game.model.routed_worker_reserved(game.model.s.workers[1]),"ready preparation releases the person")
	prep.family="thick"
	var next: Dictionary=start(ids[1])
	check(int(next.prepared_minutes)==0 and int(next.setup_minutes)==15 and prep.status=="cancelled","ACC-1301 tools for the wrong family are not credited")

func interruptions() -> void:
	var ids: Array=open_floor([["thick",10,200],["thin",5,75]])
	start(ids[0])
	var prep: Dictionary=surface.prepare(ids[1],"cut").prep
	tick(3)
	game.model.s.workers[1].break_until=int(game.model.s.minute)+6
	tick(5)
	check(int(prep.worked_minutes)==3,"ACC-1301 a break earns no preparation minutes: %d" % int(prep.worked_minutes))
	var state: Dictionary=JSON.parse_string(JSON.stringify(game.model.s))
	check(Save.check_state(state),"ACC-1302 a save during preparation is valid")
	var restored=Model.new()
	restored.s=Model.migrate_state(Save.normalize(state))
	var copy=game.model.copy_model()
	for index in 2:
		restored.tick()
		copy.tick()
	check(int(restored.s[Routes.KEY].preps[0].worked_minutes)==5 and restored.s[Routes.KEY].preps==copy.s[Routes.KEY].preps,"ACC-1302 the reloaded and copied floors continue the preparation identically")
	check(int(prep.worked_minutes)==3,"ACC-1302 the copy cannot progress the original")
	var bad: Dictionary=game.model.s.duplicate(true)
	bad[Routes.KEY].preps[0].person="Nobody"
	check(not Save.check_state(bad),"an unknown preparer is rejected")
	# Starting the next batch before the tools are ready: full setup, preparation cancelled.
	tick(100)
	surface.act(0,"finish")
	var ids_again: Array=open_floor([["thick",10,200],["thin",5,75]])
	var first: Dictionary=start(ids_again[0])
	tick(int(first.required_minutes)-2)
	var late_prep: Dictionary=surface.prepare(ids_again[1],"cut").prep
	tick(2)
	surface.act(int(first.id),"finish")
	var second: Dictionary=start(ids_again[1])
	check(int(second.prepared_minutes)==0 and late_prep.status=="cancelled","ACC-1301 an unfinished preparation earns nothing")
