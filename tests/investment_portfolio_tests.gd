extends "res://tests/test_case.gd"
## #1293: several capital proposals against one budget and one installer.
const Model=preload("res://game/sim/simulation.gd")
const Capital=preload("res://game/sim/capital_plan.gd")

func run() -> void:
	var m=Model.new()
	m.start_business(1)
	m.s.cash=100000
	var rows: Array=Capital.proposals(m)
	check(rows.size()==9,"three proposals on each of three stages")
	var buys: Array=rows.filter(func(r): return r.id=="buy")
	var pair: Array=[buys[0].key,buys[1].key]
	var two: Dictionary=Capital.portfolio(m,pair)
	check(two.affordable and two.conflicts.is_empty() and two.cost==int(buys[0].cash_now)+int(buys[1].cash_now),"an affordable pair on two stages")
	var largest: Dictionary=rows.reduce(func(best, r): return r if best.is_empty() or int(r.cash_now)>int(best.cash_now) else best,{})
	var one: Dictionary=Capital.portfolio(m,[largest.key])
	print([two.useful,one.useful,two.cost,one.cost])
	check(two.useful>one.useful,"the pair gives open orders more usable minutes than the largest single option")
	check(two.rows[0].finish==two.rows[1].start,"one installer works in the chosen order")
	var clash: Dictionary=Capital.portfolio(m,[buys[0].key,"lease:%d" % int(buys[0].kind)])
	check(clash.conflicts.size()==1 and str(clash.conflicts[0][1][2])==buys[0].stage,"two proposals on one stage name the conflict")
	check(Capital.approve_portfolio(m,[buys[0].key,"lease:%d" % int(buys[0].kind)],m.s.workers[0].name).begins_with("Remove") and not m.s.has("capital"),"a conflicting set plans nothing")
	m.s.cash=1
	check(Capital.approve_portfolio(m,pair,m.s.workers[0].name).contains("available") and not m.s.has("capital"),"an unaffordable set plans nothing")
	m.s.cash=100000
	check(Capital.approve_portfolio(m,pair,m.s.workers[0].name).begins_with("Portfolio approved"),"the set is approved")
	check(m.s.capital.projects.size()==2 and m.s.capital.projects[0].kind==int(buys[0].kind) and m.s.capital.projects[1].kind==int(buys[1].kind) and Capital.valid_state(m.s),"both become capital projects in order")
	if failures.is_empty(): print("PASS: investment portfolio %d checks" % checks)
	quit(1 if not failures.is_empty() else 0)
