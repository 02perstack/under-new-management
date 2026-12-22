extends "res://tests/test_case.gd"
## #451 role days: a role is data over the one simulation. Checks the data of every role (sources cited, Spanish,
## review status never claimed), what a role sees and cannot see, that out-of-authority decisions are escalated
## and the three pilot days (#452 operator, #461 team leader, #488 plant manager) run on the real model.

const RoleDay=preload("res://game/sim/role_day.gd")
const PILOTS=["production_operator","team_leader","plant_manager"]
const DRAFTS=["new_starter","worker_safety_representative","shift_supervisor","internal_auditor","apprentice_tradesperson","maintenance_technician","quality_inspector","procurement_officer","supply_chain_manager","storeperson","dispatch_coordinator","department_manager","production_planner","continuous_improvement_lead","process_engineer","project_manager","estimator","sales_representative","customer_service_officer","commercial_manager","accounts_officer","environmental_officer","people_adviser","chief_people_officer","small_business_owner","chief_commercial_officer","chief_technology_officer","chief_executive_officer","product_design_engineer","systems_manager"]

## Every role with `moments`, by its data alone: a new playable day needs no code here. `play_best` in its data is a set of picks
## that meets every goal (the first options when absent). The loop plays that day and each day one pick away from it, about a
## dozen days a role; playing every combination would take minutes.
func playable(id: String, role: Dictionary) -> void:
	var started: int=Time.get_ticks_msec()
	var best: Array=[]
	for moment in role.moments.size(): best.append(int(role.play_best[moment]) if role.has("play_best") else 0)
	for answered in best.size():
		var open: Dictionary=RoleDay.play(id,best.slice(0,answered),answered%2==1)
		check(not open.done and open.valid and open.moment==answered and open.options.size()>=2 and open.prompt.find("{")<0,"%s stops for a complete question at moment %d" % [id,answered])
	var results: Dictionary={} # picks -> how many goals they meet
	var different: Dictionary={}
	var play=func(picks: Array) -> void:
		var day: Dictionary=RoleDay.play(id,picks)
		check(day.done and day.valid and day.log.size()>=picks.size(),"%s %s finishes in a valid state" % [id,picks])
		check((day.debrief+"".join(day.log)).find("{")<0,"%s %s fills its texts" % [id,picks])
		different[JSON.stringify(day.counts)]=true
		results[picks]=day.goals.filter(func(goal): return goal.met).size()
	play.call(best)
	var goals: int=role.play_goals.size()
	check(goals>=2 and results[best]==goals,"%s: play_best %s meets every goal: %d of %d" % [id,best,results[best],goals])
	var worst: Array=best
	for moment in best.size():
		for option in role.moments[moment].options.size():
			var picks: Array=best.duplicate()
			picks[moment]=option
			if not results.has(picks): play.call(picks)
			if results[picks]<results[worst]: worst=picks
	check(different.size()>=3,"%s: different picks give different days, not %d" % [id,different.size()])
	# No option may win the day whatever else is picked: each must also be part of a day that misses a goal.
	for moment in best.size():
		for option in role.moments[moment].options.size():
			var misses=func(): return results.keys().any(func(picks): return picks[moment]==option and results[picks]<goals)
			if not misses.call():
				# Start from a day that misses a goal because of another moment; changing the same moment back would rebuild the best day.
				var others: Array=results.keys().filter(func(row): return results[row]<goals and row[moment]==best[moment])
				var picks: Array=(worst if others.is_empty() else others[0]).duplicate()
				picks[moment]=option
				if not results.has(picks): play.call(picks)
			check(misses.call(),"%s: option %d of moment %d does not meet every goal by itself" % [id,option,moment])
	var spanish: Dictionary=RoleDay.play(id,best,true)
	check((spanish.debrief+"".join(spanish.log)).find("{")<0 and spanish.debrief!=RoleDay.play(id,best).debrief,id+" has a complete Spanish day")
	print("%s: %d days played in %d ms, goals met %s" % [id,results.size(),Time.get_ticks_msec()-started,results])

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
	# #1226: no role day may teach that stopping for danger needs permission; restart and override do.
	var operator: Dictionary=roles.production_operator
	for part in [operator.question,operator.debrief]:
		check(part.en.to_lower().contains("stop for danger") and part.en.to_lower().contains("restart") and part.en.contains("overrid"),"operator text says anyone can stop for danger and restart/override need authority")
		check(part.es.to_lower().contains("parar ante un peligro") and part.es.to_lower().contains("rearrancar") and part.es.to_lower().contains("anular"),"the Spanish operator text says the same")
	var taught: String=JSON.stringify(roles).to_lower()
	for wrong in ["stopping a machine is not yours","do not hold stop-work authority","stopping the line is their call","no tienes autoridad para parar","parar una máquina no te corresponde","parar la línea le corresponde"]:
		check(not taught.contains(wrong),"no role day says: "+wrong)
	check(results.production_operator.counts.escalated==1,"the operator's stop-work decision is escalated, not performed")
	check(results.production_operator.counts.concerns>=1,"the operator's concern is on the real safety record")
	check(results.production_operator.goals.all(func(g): return g.met),"the operator day meets its goals")
	check(results.team_leader.counts.audit_refused>=1,"the team leader meets the edge of their authority")
	check(results.plant_manager.counts.audit_refused>=1 and results.plant_manager.counts.done>=1,"the manager's limit refuses a move after one lands")
	for id in DRAFTS:
		check(roles.has(id),id+" has draft content")
		var result: Dictionary=RoleDay.run(id)
		check(not result.is_empty(),id+" produces a result")
		if result.is_empty(): continue
		check(result.valid,id+" leaves a valid model state")
		check(result.review==RoleDay.UNCHECKED,id+" does not claim practitioner review")
		check(result.debrief.find("{")<0,id+" fills all debrief placeholders")
		var spanish: Dictionary=RoleDay.run(id,true)
		check(spanish.debrief.find("{")<0 and spanish.debrief!=result.debrief,id+" provides a complete Spanish debrief")
		check(result.goals.all(func(g): return g.met),id+" scripted objectives are met")
		check("cash" not in result.view.sees.map(func(row): return row.id),id+" cannot see company cash")
		if id in ["new_starter","worker_safety_representative"]:
			check(result.counts.concerns>=1 and result.counts.escalated==1,id+" reports a real concern and cannot execute the repair")
		if id=="internal_auditor":
			check(result.counts.audit_refused>=1 and result.counts.escalated==1,id+" sees actual refusal and cannot make an operational purchase")
		if id=="shift_supervisor":
			check(result.counts.audit_refused>=1,id+" cannot purchase using floor delegation")
		if id in ["procurement_officer","supply_chain_manager"]:
			check(result.counts.suppliers_observed==2 and result.counts.supplier_late>=1 and result.counts.supplier_short>=3,id+" exposes observed late and short receipts")
			check(result.counts.done>=1,id+" commits an actual order")
		if id=="storeperson":
			check(result.counts.receipts==2 and result.counts.rack_units==5,id+" observes real putaway and separate receiving lots")
		if id=="dispatch_coordinator":
			check(result.counts.collection_booked==1 and result.counts.refused>=1,id+" books one actual collection without duplicate purchase")
		if id=="department_manager":
			check(result.counts.backup_decisions==1 and result.counts.audit_refused>=1,"qualified backup shares the budget")
		if id=="production_planner":
			check(result.counts.plan_months==1 and result.counts.refused==1,"frozen plan cannot be overwritten")
		if id=="continuous_improvement_lead":
			check(result.counts.kaizen_trials==2 and result.counts.kaizen_better==1 and result.counts.kaizen_reported==1,"real bench trials retain failed evidence")
		if id=="process_engineer":
			check(result.counts.comparable_trials==2 and result.comparisons.size()==1,"paired control and disruption result returned")
			if result.comparisons.size()==1:
				var origins: Dictionary=result.comparisons[0].origins
				check(not origins.is_empty() and origins.values().all(func(row): return row.get("difference")=="counterfactual"),"each metric difference explicitly counterfactual")
		if id=="project_manager":
			check(result.counts.project_steps==1 and result.counts.project_links==1 and result.counts.refused==1,"premature benefit check refused")
		if id in ["estimator","sales_representative","commercial_manager"]:
			check(result.quote_evidence.size()==2 and result.counts.booked_quote==1,id+" compares actual quote economics and retains a booked estimate")
			for quote in result.quote_evidence:
				check(quote.has("margin") and quote.has("cash_out") and quote.has("contribution_per_scarce_minute"),id+" reports margin, cash and scarce capacity")
		if id=="sales_representative":
			check(result.counts.refused==1,"second booking refused")
		if id=="customer_service_officer":
			check(result.counts.revised_commitment==1 and result.counts.refused==1,"one accepted commitment change only")
		if id=="accounts_officer":
			check(result.account_evidence.size()==3 and result.counts.account_checks==3 and result.counts.returned_orders==1,"three reconciliations and one return")
			if result.account_evidence.size()==3:
				check(result.account_evidence[0].outstanding>result.account_evidence[1].outstanding and result.account_evidence[2].outstanding==0,"invoice cancellation and subsequent collection are distinct")
		if id=="environmental_officer":
			check(result.environment_evidence.size()==1 and result.counts.environment_pairs==1,"equal-duration environmental comparison")
			if result.environment_evidence.size()==1:
				var pair: Dictionary=result.environment_evidence[0]
				for branch in [pair.current,pair.option]:
					check(branch.has("energy_kwh") and branch.has("carbon_kg") and branch.has("scrap_cents") and branch.has("delivered") and branch.has("machine_minutes"),"environmental evidence includes output and waste")
		if id=="people_adviser":
			check(result.counts.reserved_windows==1 and result.counts.conversations==1 and result.labour_evidence.size()==2,"listening and protected appointment with paired coverage")
			if result.labour_evidence.size()==2:
				var before: Dictionary=result.labour_evidence[0]
				var after: Dictionary=result.labour_evidence[1]
				check(before.window==after.window and int(before.available_minutes[0].minutes)-int(after.available_minutes[0].minutes)==10,"reserved appointment removes ten regular minutes from the next-shift window")
				check(before.available_minutes.slice(1)==after.available_minutes.slice(1),"no unrelated workers lose time")
		if id=="chief_people_officer":
			check(result.counts.development_goals==1 and result.counts.refused==1 and result.counts.labour_previews==1,"evidence-based development and qualified cover")
		if id=="small_business_owner":
			check(result.counts.audit_refused>=1,"owner's purchasing delegation enforces a limit")
		if id=="chief_commercial_officer":
			check(result.quote_evidence.size()==2 and result.counts.customer_terms==1,"future terms after comparing customer economics")
		if id=="chief_technology_officer":
			check(result.counts.capital_comparisons==1 and result.counts.capital_planned==1,"investment options and named capability project")
		if id=="chief_executive_officer":
			check(result.counts.board_targets==1 and result.counts.board_reads==1 and result.counts.strategy_pairs==1 and result.counts.refused>=1,"frozen target and paired strategy evidence")
		if id=="product_design_engineer":
			check(result.counts.product_revision==2 and result.counts.product_preserved==2 and result.counts.refused==1,"future revision preserves committed orders and refuses incompatible module")
		if id=="systems_manager":
			check(result.counts.capital_planned==1 and result.counts.refused==1,"not-ready capability launch remains blocked")
		print(id,result.counts,result.goals.map(func(g): return g.met))
	for id in roles: if roles[id].has("moments"): playable(id,roles[id])
	# #453, #457, #458: what these three may not do is refused by the simulation or the day itself, not only by the text.
	check("Record an incoming inspection before releasing this lot." in RoleDay.play("storeperson",[0,0,0,0,2]).log,"a storeperson cannot release kits nobody has inspected")
	var vans: Dictionary=RoleDay.play("dispatch_coordinator",[1,1,0,0,1])
	check(vans.counts.van_empty==1 and "No earlier collection can be booked for this shift." in vans.log,"the van leaves without a boxed order, and there is no second one")
	check(RoleDay.play("new_starter",[0,2,1,1,1]).counts.exposed_minutes>0 and RoleDay.play("new_starter",[1,2,1,1,1]).counts.exposed_minutes==0,"only a starter who was shown the stop button can stop the machine at once")
	# #486, #494: what the owner and the chief executive are not told, and what nobody may do for them, comes from the simulation.
	var pressed: Dictionary=RoleDay.play("chief_executive_officer",[0,1,2,0,1,2])
	var listened: Dictionary=RoleDay.play("chief_executive_officer",[0,1,2,1,1,2])
	check(pressed.counts.exposed_minutes>0 and not "\n".join(pressed.log).contains("guard") and pressed.debrief.contains("Jules knew"),"a crew under pressure keeps the loose guard to itself until the debrief")
	check(listened.counts.exposed_minutes==0 and "\n".join(listened.log).contains("loose guard"),"an hour of listening brings the loose guard to light")
	var waiting: Dictionary=RoleDay.play("small_business_owner",[1,0,2,1,1])
	check(waiting.counts.loads_by_others==0 and waiting.log.any(func(line): return line.contains("had to wait")),"nobody orders material while only the owner may")
	# #491: cover that nobody prepared lands on one person, and a name needs finished work behind it.
	var alone: Dictionary=RoleDay.play("chief_people_officer",[2,0,1,1,1])
	var covered: Dictionary=RoleDay.play("chief_people_officer",[2,2,1,1,1])
	check(alone.counts.rested==0 and covered.counts.rested==1 and covered.counts.kept>alone.counts.kept,"a second assembler keeps orders moving and the weight off one person")
	check(alone.counts.proven==0 and alone.log.any(func(line): return line.contains("nothing to read")) and covered.counts.proven==1,"nobody is named on a reputation alone")
	for id in PILOTS: print(id,results[id].counts,results[id].goals.map(func(g): return g.met))
	if failures.is_empty():
		print("PASS: role days %d checks: #451 pilot and draft roles run as data over the one simulation with sourced research, Spanish text and no claimed expert check." % checks)
		quit(0)
	else:
		print("FAIL: %d role day checks failed." % failures.size())
		quit(1)
