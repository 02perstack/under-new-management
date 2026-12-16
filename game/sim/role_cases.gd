extends RefCounted
## Paper cases behind the role days for #466 #467 #468 #483 #489 #490 #495. Each function recomputes one drafted case
## from its stated assumptions so its numbers can be checked; nothing here runs on, or changes, the simulation. The
## role day itself (Training/roles/role-days.json, game/sim/role_day.gd) plays on the one model; these are the
## arithmetic a player reasons about. Original synthetic cases, draft, not reviewed. Numbers come from the issue
## comments (Stage 56 UNM-SL-01/02/03, Stage 49 UNM-XF-09, Stage 63 CP05/CP08); none is a calibrated forecast.

const CASES={
	"UNM-SL-01":{"issue":466,"stage":56},
	"UNM-SL-03":{"issue":467,"stage":56},
	"UNM-SL-02":{"issue":468,"stage":56},
	"UNM-XF-09":{"issue":483,"stage":49,"also":490},
	"CP05":{"issue":489,"stage":63},
	"CP08":{"issue":495,"stage":63},
}

## UNM-SL-01: one picker, one packer, one loader, each doing one task at a time, orders in the given order.
## jobs: [[pick,pack,load],...]; returns the minute each order's loading ends.
static func despatch(jobs: Array) -> Array:
	var free: Array=[0,0,0]
	var ends: Array=[]
	for job in jobs:
		var ready: int=0
		for stage in 3:
			ready=maxi(ready,free[stage])+int(job[stage])
			free[stage]=ready
		ends.append(ready)
	return ends

## UNM-SL-03: one technician; asset P (service 20 + restart 5, spare at minute 20) may run until minute 40, then
## stays stopped until serviced; asset Q (repair 15 + restart 5, spare at q_spare) is stopped until repaired.
## P needs 8 units and Q 6, at 5 minutes a unit. p_finish_first runs P's order out before its service.
static func maintenance(q_spare: int, q_first: bool, p_finish_first: bool) -> Dictionary:
	const UNIT=5
	const P_SPARE=20
	const P_STOP_BY=40
	var tech: int=0
	var q_ready: int=0
	if q_first:
		q_ready=maxi(tech,q_spare)+20
		tech=q_ready
	var p_runs_until: int=mini(P_STOP_BY,P_STOP_BY if p_finish_first else maxi(tech,P_SPARE))
	var made: int=mini(8,p_runs_until/UNIT)
	var p_service: int=maxi(maxi(tech,P_SPARE),p_runs_until if p_finish_first else 0)
	var p_ready: int=p_service+25
	tech=p_ready
	if not q_first: q_ready=maxi(tech,q_spare)+20
	return {"p_done":made*UNIT if made==8 else p_ready+(8-made)*UNIT,"p_ready":p_ready,"q_done":q_ready+6*UNIT}

## UNM-SL-02: 20 boards. Job A used R1 1-6, job B R1 7-10 and R2 1-2, job C R2 3-6; R1 11-12 and R2 7-8 are unused.
## An alert covers lot R1. Until B's unit mapping is proven, all of B is suspect. After a test, the named R1
## units are rejected and other R1 units become eligible; nothing is released in proportion.
static func trail(tested: bool, rejected: Array, b_traced: bool) -> Dictionary:
	var items: Array=[]
	for u in range(1,7): items.append(["A","R1",u])
	for u in range(7,11): items.append(["B","R1",u])
	for u in range(1,3): items.append(["B","R2",u])
	for u in range(3,7): items.append(["C","R2",u])
	for u in [11,12]: items.append(["raw","R1",u])
	for u in [7,8]: items.append(["raw","R2",u])
	var out: Dictionary={"held":0,"eligible":0,"rejected":0,"A":0,"B":0,"C":0,"raw":0}
	for item in items:
		var suspect: bool=item[1]=="R1" or (item[0]=="B" and not b_traced)
		var state: String="eligible"
		if suspect: state="held" if not tested or item[1]!="R1" or (item[0]=="B" and not b_traced) else ("rejected" if item[2] in rejected else "eligible")
		out[state]+=1
		if state=="eligible": out[item[0]]+=1
	out.total=out.held+out.eligible+out.rejected
	out.short={"A":maxi(0,6-out.A),"B":maxi(0,6-out.B),"C":maxi(0,4-out.C)}
	return out

## UNM-XF-09: three weeks of sales and cash costs; costs are paid before the week's receipts, invoices are collected
## two weeks (plus delay) later. advance is the percent of each week's sales received before its costs. A loan pays
## 1% interest after the week 3 receipt. Opening cash and equity 10000.
static func growth(equity_in: int, loan: int, advance: int, delay: int=0) -> Dictionary:
	const SALES=[12000,18000,24000]
	const COSTS=[8000,12000,16000]
	var cash: int=10000+equity_in+loan
	var low: int=cash
	var closes: Array=[]
	var received: int=0
	var interest: int=loan/100
	for week in 3:
		var upfront: int=SALES[week]*advance/100
		cash+=upfront-COSTS[week]
		received+=upfront
		low=mini(low,cash)
		var due: int=week-2-delay
		if due>=0:
			cash+=SALES[due]-SALES[due]*advance/100
			received+=SALES[due]-SALES[due]*advance/100
		if week==2: cash-=interest
		low=mini(low,cash)
		closes.append(cash)
	var ar: int=54000-received
	var profit: int=18000-interest
	return {"closes":closes,"low":low,"ar":ar,"profit":profit,"assets":cash+ar,"equity":10000+equity_in+profit,
		"operating":received-36000-interest,"financing":equity_in+loan}

## Smallest whole percent advance that keeps cash at or above reserve at every event (no other funding).
static func least_advance(reserve: int) -> int:
	var need: int=reserve-10000+36000
	return ceili(need*100.0/54000.0)

## CP05: two sites' qualified machine-minutes; moving work from A to B before release.
static func sites(need_a: int, have_a: int, need_b: int, have_b: int, moved: int) -> Dictionary:
	return {"a_load":need_a-moved,"b_load":need_b+moved,"short_a":maxi(0,need_a-moved-have_a),
		"spare":have_a+have_b-need_a-need_b,"group_percent":snappedf(100.0*(need_a+need_b)/(have_a+have_b),0.001)}

## CP05: minutes late when a moved job must travel before it is worked.
static func late(due: int, transport: int, work: int) -> int:
	return maxi(0,transport+work-due)

## CP08: cash after an approved project and the commitments due before any benefit, against a reserve.
static func board(opening: int, project: int, commitments: int, reserve: int, funding: int=0) -> Dictionary:
	var after: int=opening-project-commitments+funding
	return {"after_project":opening-project,"after_commitments":after,"shortfall":maxi(0,reserve-after)}
