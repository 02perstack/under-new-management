extends SceneTree
## ACC-303 heijunka: level the release sequence by volume and mix at a fixed pitch instead of batching.
## Hand-computed: 6 A then 6 B, 4 min each, 2 min changeover, initially A, pitch 4.
const Policy=preload("res://game/sim/release_policy.gd")
const Scheduling=preload("res://game/sim/scheduling.gd")
var failures: Array[String]=[]
var checks: int=0

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition: failures.append(message)

func level(pitch: int) -> Dictionary: return {"kind":"heijunka","cards":0,"pitch":pitch}

func _initialize() -> void:
	var push: Dictionary=Policy.simulate(Policy.demo_orders(),Policy.default_policy(),2,"A")
	var run: Dictionary=Policy.simulate(Policy.demo_orders(),level(4),2,"A")
	# Alternating A,B each 4 minutes: every start after the first changes family, so 11 changeovers.
	# Order j (0-based) is released at 4j and finishes at 4+6j (6 min cycle = 4 work + 2 setup): last at 70.
	# Held time per order = 4+2j, total 48+2*66 = 180, mean lead 15.
	var finishes: Array=[]
	for j in 12: finishes.append(4+6*j)
	var by_release: Array=run.finishes.duplicate()
	by_release.sort()
	check(by_release==finishes and run.changeovers==11 and run.makespan==70 and run.wip_minutes==180 and absf(run.lead-15.0)<1e-9,"heijunka fixture: %s" % [run])
	var releases: Array=run.releases.duplicate()
	releases.sort()
	check(releases==[0,4,8,12,16,20,24,28,32,36,40,44],"one order is released per pitch")
	# B1 (input index 6) is made at minute 10 under levelling and 30 under batching: earlier availability for 10 more changeovers and 20 more minutes.
	var first_b: int=int(run.finishes[6])
	var first_b_push: int=int(push.finishes[6])
	check(first_b==10 and first_b_push==30 and push.changeovers==1 and run.makespan-push.makespan==20,"first B earlier, makespan later")
	check(run.wip<push.wip and run.lead<push.lead and run.max_held<push.max_held,"levelled release lowers WIP and lead time against push")
	# Mix is levelled: any prefix of the release sequence differs by at most one between families.
	var ids: Array=[]
	var out: Dictionary={"A":0,"B":0}
	var seen: Array=[]
	var rows: Array=Policy.demo_orders().map(func(o): return o.merged({"status":"backlog","released_at":-1}))
	for step in 12:
		var backlog: Array=rows.filter(func(r): return r.status=="backlog")
		var pick: Array=Scheduling.release(rows,{"kind":"all","limit":0},step*4,{"policy":level(4)})
		check(pick.size()==1,"exactly one release per pitch")
		for r in rows:
			if r.id==pick[0]:
				r.status="queued"
				r.released_at=step*4
				out[r.family]+=1
		check(absi(out.A-out.B)<=1,"prefix %d is levelled" % step)
		check(Scheduling.release(rows,{"kind":"all","limit":0},step*4+3,{"policy":level(4)}).is_empty() or backlog.size()==1,"nothing between pitches")
	# Pitch is a real constraint: pitch 6 matches the 6 min cycle so no queue forms (WIP 1), pitch 1 releases fast and queues more.
	var matched: Dictionary=Policy.simulate(Policy.demo_orders(),level(6),2,"A")
	var fast: Dictionary=Policy.simulate(Policy.demo_orders(),level(1),2,"A")
	check(matched.max_held==1 and matched.makespan==72 and fast.max_held>matched.max_held and fast.wip>matched.wip,"pitch trades queue against responsiveness: %s" % [[matched.max_held,fast.max_held]])
	# #1260: paced release is one order per pitch in arrival order; a pitch under the slowest station blocks the first and starves the last.
	var paced: Dictionary={"kind":"paced","cards":0,"pitch":6}
	var line: Array=[{"name":"Cut","minutes":3},{"name":"Bend","minutes":6},{"name":"Pack","minutes":4}]
	var waiting: Array=Policy.demo_orders().map(func(o): return o.merged({"status":"backlog","released_at":-1}))
	check(Policy.release_ids(waiting,waiting,paced,0)==["A1"] and Policy.release_ids(waiting,waiting.map(func(o): return o.merged({"released_at":10},true)),paced,12).is_empty(),"paced releases the first arrived order, then waits out the pitch")
	check(Policy.policy_issue({"kind":"paced","cards":0,"pitch":0}).contains("pitch") and Policy.policy_issue(paced).is_empty(),"a paced policy needs a pitch")
	var matched_line: Dictionary=Policy.paced_run(line,4,6)
	var rushed: Dictionary=Policy.paced_run(line,4,2)
	check(not matched_line.too_fast and matched_line.head_wait==0 and matched_line.stations.all(func(s): return s.blocked==0),"a pitch equal to the slowest station causes no blocking or queue: %s" % [matched_line])
	check(rushed.too_fast and rushed.stations[0].blocked>0 and rushed.head_wait>0 and rushed.makespan==matched_line.makespan and matched_line.stations[2].starved>0,"a pitch faster than the slowest station blocks the first station and queues orders for no extra output: %s" % [rushed])
	check(Policy.paced_run(line,0,6).has("error") and Policy.paced_run([],4,6).has("error") and Policy.paced_run(line,4,0).has("error"),"a paced run needs stations, orders and a pitch")
	# Exploits: pitch 0 or huge cannot be used to look good.
	for bad in [0,-3,"4",1001,null]:
		var rules: Dictionary=Scheduling.default_rules()
		rules.policy={"kind":"heijunka","cards":0,"pitch":bad}
		check(not Scheduling.rules_issue(rules).is_empty(),"pitch %s refused" % [bad])
	var saved=JSON.parse_string(JSON.stringify({"scheduling_rules":Scheduling.default_rules().merged({"policy":level(4)})}))
	check(Scheduling.valid_state(saved),"a pitch survives a JSON save round trip")
	print("Heijunka: %d checks, %d failures." % [checks,failures.size()])
	for f in failures: printerr(f)
	if failures.is_empty():
		print("PASS: heijunka levels the release mix at a fixed pitch and trades changeovers for earlier availability and lower WIP.")
		quit(0)
	else: quit(1)
