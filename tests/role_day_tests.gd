extends "res://tests/test_case.gd"
## #451 role days: a role is data over the one simulation. Checks the data of every role (sources cited, Spanish,
## review status never claimed), what a role sees and cannot see, that out-of-authority decisions are escalated
## and the three pilot days (#452 operator, #461 team leader, #488 plant manager) run on the real model.

const RoleDay=preload("res://game/sim/role_day.gd")
const PILOTS=["production_operator","team_leader","plant_manager"]

func run() -> void:
	var roles: Dictionary=RoleDay.roles()
	check(PILOTS.all(func(p): return roles.has(p)),"the file holds the three pilot roles")
	for id in roles:
		for problem in RoleDay.problems(id,roles[id]): check(false,problem)
	check(RoleDay.problems("bad",{"issue":1}).size()>0,"a role missing parts is reported")
	var forged: Dictionary=roles.team_leader.duplicate(true)
	forged.review.status="checked by a team leader"
	check(RoleDay.problems("forged",forged).any(func(p): return p.contains("claims a check")),"a claimed expert check is rejected")
	var results: Dictionary={}
	for id in PILOTS:
		results[id]=RoleDay.run(id)
		check(not results[id].is_empty() and results[id].valid,id+" runs and leaves a valid state")
		check(results[id].review==RoleDay.UNCHECKED,id+" stays unchecked by a person who does the job")
		check(results[id].debrief.find("{")<0,id+" debrief has no unfilled placeholder")
		check(RoleDay.run(id,true).debrief!=results[id].debrief,id+" debrief has a Spanish version")
		check(results[id].goals.size()>=2 and results[id].tradeoffs.size()>=2,id+" has goals and trade-offs")
	check(RoleDay.run("nobody").is_empty(),"an unknown role gives nothing")
	var shown=func(id): return results[id].view.sees.map(func(s): return s.id)
	check("cash" not in shown.call("production_operator") and "cash" in shown.call("plant_manager"),"the operator cannot see cash, the manager can")
	check(results.production_operator.counts.escalated==1,"the operator's stop-work decision is escalated, not performed")
	check(results.production_operator.counts.concerns>=1,"the operator's concern is on the real safety record")
	check(results.production_operator.goals.all(func(g): return g.met),"the operator day meets its goals")
	check(results.team_leader.counts.audit_refused>=1,"the team leader meets the edge of their authority")
	check(results.plant_manager.counts.audit_refused>=1 and results.plant_manager.counts.done>=1,"the manager's limit refuses a move after one lands")
	for id in PILOTS: print(id,results[id].counts,results[id].goals.map(func(g): return g.met))
	if failures.is_empty():
		print("PASS: role days %d checks: #451 three pilot roles run as data over the one simulation with sourced research, Spanish text and no claimed expert check." % checks)
		quit(0)
	else:
		print("FAIL: %d role day checks failed." % failures.size())
		quit(1)
