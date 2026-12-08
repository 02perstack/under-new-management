extends SceneTree
## ACC-302 kanban: a bounded number of cards per loop; a card returns only when downstream consumes.
## Hand-computed fixtures (minute-stepped, one machine, arrivals at 0, consumption at max(finish, due)).
const Policy=preload("res://game/sim/release_policy.gd")
const Scheduling=preload("res://game/sim/scheduling.gd")
var failures: Array[String]=[]
var checks: int=0

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition: failures.append(message)

func kanban(cards: int) -> Dictionary: return {"kind":"kanban","cards":cards,"pitch":0}

## The kanban promise: held orders never exceed the card count.
func capped(run: Dictionary, cards: int) -> bool: return int(run.max_held)<=cards

func three(due: int) -> Array:
	return [0,1,2].map(func(i): return {"id":"a%d" % i,"family":"A","arrival":0,"work":4,"due":due})

func _initialize() -> void:
	var push: Dictionary=Policy.simulate(Policy.demo_orders(),Policy.default_policy(),2,"A")
	var two: Dictionary=Policy.simulate(Policy.demo_orders(),kanban(2),2,"A")
	# Push: A done at 4..24, one changeover, B at 30..50; all 12 held from minute 0: 4+8+...+24 + 30+...+50 = 84+240 = 324.
	check(push.wip_minutes==324 and push.max_held==12 and push.changeovers==1 and push.makespan==50 and absf(push.lead-27.0)<1e-9,"push fixture: %s" % [push])
	# Two cards: each order is held for 8 minutes except the first (4) and the two orders around the changeover (10): 4+5*8+10+10+4*8 = 96.
	check(two.wip_minutes==96 and two.max_held==2 and two.changeovers==1 and two.makespan==50 and absf(two.lead-8.0)<1e-9,"kanban 2 fixture: %s" % [two])
	check(capped(two,2) and two.wip<=2.0 and two.wip<push.wip,"cards bound WIP physically and lower it against push")
	# Same sequence, so the throughput is unchanged: the difference is only when material is released.
	check(two.finishes==push.finishes,"kanban changes release timing, not the sequence or output")
	# Downstream consumption returns the card: due 10, setup 0. One card: finishes 4,14,18; two: 4,8,14; push: 4,8,12.
	var one_card: Dictionary=Policy.simulate(three(10),kanban(1),0,"A")
	var two_cards: Dictionary=Policy.simulate(three(10),kanban(2),0,"A")
	var free: Dictionary=Policy.simulate(three(10),Policy.default_policy(),0,"A")
	check(one_card.finishes==[4,14,18] and one_card.releases==[0,10,14] and absf(one_card.service-1.0/3.0)<1e-9 and one_card.wip_minutes==18,"one card waits for consumption: %s" % [one_card])
	check(two_cards.finishes==[4,8,14] and two_cards.releases==[0,0,10] and absf(two_cards.service-2.0/3.0)<1e-9,"two cards: %s" % [two_cards])
	check(free.finishes==[4,8,12] and absf(free.service-2.0/3.0)<1e-9,"push on the same book")
	# Little's law on a complete run (empty at both ends, due 0 so consumption = finish): WIP = throughput x lead time.
	for run in [push,two]:
		var lead_sum: int=0
		for i in run.finishes.size(): lead_sum+=int(run.finishes[i])-int(run.releases[i])
		var sampled: float=0.0
		for held in run.trace.slice(0,run.makespan): sampled+=held
		check(absf(sampled/run.makespan-float(run.finishes.size())/run.makespan*float(lead_sum)/run.finishes.size())<1e-9,"Little's law holds on a complete run")
	# Exploits: 0 cards, negative, text, fractions and 1001 cards are refused; 1000 cards works only as push.
	for bad in [0,-1,"2",2.5,1001,null]:
		var rules: Dictionary=Scheduling.default_rules()
		rules.policy={"kind":"kanban","cards":bad,"pitch":0}
		check(not Scheduling.rules_issue(rules).is_empty(),"cards %s refused" % [bad])
	var huge: Dictionary=Policy.simulate(Policy.demo_orders(),kanban(1000),2,"A")
	check(huge.wip_minutes==push.wip_minutes and not capped(huge,2),"a huge card count is just push; it earns no WIP benefit")
	# Removing the card limit must fail the kanban test above.
	check(not (huge.wip_minutes==96 and capped(huge,2)),"without the card limit the kanban fixture fails")
	# Old saves (no policy entry) release everything, as before.
	var orders: Array=[{"id":"x","arrival":0,"status":"backlog"},{"id":"y","arrival":1,"status":"backlog"}]
	check(Scheduling.release(orders,{"kind":"all","limit":0},5,Scheduling.default_rules())==["x","y"] and Scheduling.valid_state({"scheduling_rules":Scheduling.default_rules()}),"no policy means push")
	var saved=JSON.parse_string(JSON.stringify({"scheduling_rules":Scheduling.default_rules().merged({"policy":kanban(2)})}))
	check(Scheduling.valid_state(saved),"a policy survives a JSON save round trip")
	print("Kanban: %d checks, %d failures." % [checks,failures.size()])
	for f in failures: printerr(f)
	if failures.is_empty():
		print("PASS: kanban cards cap WIP physically, return on downstream consumption, and cannot be exploited with 0 or huge counts.")
		quit(0)
	else: quit(1)
