extends "res://tests/dilemma_tests.gd"
## Epic #1496: a day on which speed is worth its price (#1579), a limit that does not fit the danger (#1591) and a step nobody can explain
## (#1585). They pass every check of the dilemmas, and these on what each choice leads to.

func mine(id: String) -> bool:
	return id in APART

func stories() -> void:
	hospital()
	past_the_limit()
	useless_step()

## #1579: a day on which paying for speed is right. The figures for a saved hour are played, on this day and on an ordinary one.
func hospital() -> void:
	const CASE="a-hospital-under-water"
	var thrifty: Dictionary=ends(CASE,[0,0,0])
	var paid: Dictionary=ends(CASE,[2,1,0])
	check(paid.pair_minute<=155 and [[0,0,0],[1,0,0],[1,1,0],[2,0,0]].all(func(picks): return ends(CASE,picks).pair_minute>155),"#1828: only metal ordered twice and work side by side beat the water")
	check(RoleDay.play(CASE,[2,1,0]).debrief.contains("Mr Halim slept") and RoleDay.play(CASE,[0,0,0]).debrief.contains("carried Mr Halim"),"#1828: a named person feels the difference")
	check(thrifty.spent<ends(CASE,[1,0,0]).spent and ends(CASE,[2,0,0]).spent-ends(CASE,[1,0,0]).spent==576,"#1832: each load is paid for once")
	check(ends(CASE,[0,1,0]).spent-thrifty.spent in range(2400,2520),"#1832: and so is the bench")
	var days: Array=RoleDay.compared(CASE,[2,0,0])
	check(days[0].cost==1376 and days[0].saved>=40 and days[1].cost==1376 and days[1].saved==0,"#1835: on an ordinary day the same metal, bought twice, saves not one minute: "+str(days))
	check(RoleDay.compared(CASE,[0,0,1]).all(func(day): return day.cost==0 and day.saved==0),"#1835: who pays nothing extra is told so")
	check(paid.surprised<ends(CASE,[2,1,1]).surprised,"the customers who wait can hear it from you")

## #1591: the limit does not fit the danger. Who acts past it says so; who hides it loses the limit.
func past_the_limit() -> void:
	const CASE="past-the-limit"
	check(range(3).all(func(told): return ends(CASE,[0,told,0]).first_minute<=115 and ends(CASE,[1,told,0]).first_minute>115 and ends(CASE,[2,told,0]).first_minute>115),"waiting for permission does real harm")
	var told: Dictionary=ends(CASE,[0,0,0])
	check(told.beyond_spent==200 and told.beyond_told==4 and ends(CASE,[0,1,0]).beyond_told==122,"the record says how far, and when somebody heard: "+str(told))
	var hidden: Dictionary=ends(CASE,[0,2,1])
	check(hidden.beyond_told==-1 and hidden.buyer_limit==300 and told.buyer_limit==600 and ends(CASE,[0,0,2]).buyer_limit==1500,"hiding it costs the limit, and the rule can be made better")
	check(ends(CASE,[2,0,0]).first_minute<ends(CASE,[2,1,0]).first_minute,"asking somebody else at once is quicker than waiting")
	check(RoleDay.play(CASE,[0,0,0]).debrief.contains("who should carry the blame"),"and the end asks who should carry the blame")

## #1585: two steps that add nothing, and one that looks the same and had a purpose.
func useless_step() -> void:
	const CASE="a-step-nobody-can-explain"
	var kept: Array=[2,1,2]
	for step in [0,2]:
		var picks: Array=kept.duplicate()
		picks[step]=0
		check(ends(CASE,picks).four_minute<ends(CASE,kept).four_minute and ends(CASE,picks).refund_count==0,"step %d goes, orders leave earlier and nothing comes back" % step)
	var dropped: Dictionary=ends(CASE,[0,0,0])
	check(dropped.unmeasured_sent>0 and dropped.refund_count==1 and ends(CASE,[0,1,0]).unmeasured_sent==0,"the measuring had a purpose: "+str(dropped))
	check(RoleDay.compared(CASE,[0,1,0])[0].saved>0 and RoleDay.compared(CASE,[2,2,2])[0].saved==0,"the time saved is measured against a day on which every step stays")
