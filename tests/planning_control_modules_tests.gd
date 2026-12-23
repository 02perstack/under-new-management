extends "res://tests/planning_warehouse_modules_tests.gd"
## Method modules PR4 (rough-cut capacity), PR6 (dispatch rules) and PR7 (lot sizes), ACC-4680. Uses the helpers of the
## suite above. Each published worked example is asserted as printed, then reworked; plans of the player's own are judged
## by their effect, and the game's own planning models must agree with the lesson.
const Capacity=preload("res://game/sim/capacity_plan.gd")

func run() -> void:
	pr4()
	if failures.is_empty(): print("PASS: planning and control modules %d checks: ACC-4680" % checks)
	quit(0 if failures.is_empty() else 1)

## The criteria and cells a plan fails. `plan` is {column: [one value a row]} laid over the right answers.
func fails(m: Dictionary, sid: String, plan: Dictionary) -> Array:
	var r: Dictionary=judge(m,sid,planned(m,sid,plan))
	return r.keys().filter(func(k): return (k.begins_with("crit.") or k.begins_with("ok.")) and not r[k])

func planned(m: Dictionary, sid: String, plan: Dictionary) -> Dictionary:
	var cells: Dictionary=right_cells(m,sid)
	var ids: Array=Module.register_spec(m,sid).rows.map(func(r): return str(r.id))
	for col in plan:
		for i in ids.size(): cells["%s.%s" % [ids[i],col]]=float(plan[col][i])
	return cells

func pr4() -> void:
	var file:="pr4-rough-cut-capacity.json"
	var p: Dictionary=Walk.walk(self,file,4,false)
	if p.is_empty(): return
	var m: Dictionary=p.module
	# University of Vienna, KFK PM chapter 7, slide 118. Printed: assembly 1133, 1083, 1333!! and 883 h of 1200; inspection
	# 107, 104, 128!! and 83 h of 110.
	var plan: Array=[[1000,0,1500,600],[1000,500,1500,0],[1000,500,1500,600],[1000,0,1500,0]]
	var hours=func(minutes: Array) -> Array: return plan.map(func(w): return range(4).reduce(func(sum,i): return sum+w[i]*minutes[i],0.0)/60.0)
	var assembly: Array=hours.call([20,24,22,25])
	var inspection: Array=hours.call([2,2.5,2,2.4])
	check(assembly.map(func(x): return int(x))==[1133,1083,1333,883] and inspection.map(func(x): return roundi(x))==[107,104,128,83],"PR4 published: Vienna slide 118 %s %s" % [assembly,inspection])
	# Najy 2014, table 2, department 1: printed 650, 770, 780 and 670 h for weeks 1 to 4.
	var syringes: Array=[[1500,2000,2300],[1800,3000,2300],[2000,2500,2300],[1500,2000,2500]]
	check(syringes.map(func(w): return roundi(w[0]*0.20+w[1]*0.06+w[2]*0.10))==[650,770,780,670],"PR4 published: Najy, department 1")
	var spec: Dictionary=Module.register_spec(m,"s1").answer.cells
	for i in 4:
		var w: String="w%d." % (i+1)
		check(Reg.accepts(spec[w+"asm"].accept[0],[1133,1083,1333,883][i]) and Reg.accepts(spec[w+"ins"].accept[0],[107,104,128,83][i]) and not Reg.accepts(spec[w+"asm"].accept[0],assembly[i]+5),"PR4 s1: the printed hours of week %d are accepted" % (i+1))
		# The game's capacity report calls the same week too full, and only that week.
		var report: Dictionary=Capacity.plan({0:roundi(assembly[i]*60),1:roundi(inspection[i]*60)},{0:1200*60,1:110*60})
		check((spec[w+"say"].accept==["both"])==report.rows.all(func(r): return r.state=="over") and report.rows.any(func(r): return r.state=="over")==(i==2),"PR4 s1: the game's capacity report agrees on week %d" % (i+1))
	check(assembly.reduce(func(a,b): return a+b)<4800 and inspection.reduce(func(a,b): return a+b)<440 and inspection[2]/110>assembly[2]/1200,"PR4 s1: the month as a whole fits, and inspection is the tighter step")
	# ETH Zurich exercise 14.7.1. Printed: theoretical 400, demonstrated 230 with week 2 brought to five days.
	var made: Array=[220,160*5/4.0,240,280,220,220]
	var right: Dictionary=Walk.right(Module.scenario(m,"s2"))
	check(Stats.mean(made)==230.0 and right.paper==5*10*8 and right.paper==400 and right.proven==230 and absf(right.full-24500.0/230)<0.1 and right.ana==2*400-480,"PR4 s2: ETH 14.7.1 as printed "+str(right))
	# s3: the paint line and assembly, reworked here from the hours a piece; two different plans pass.
	var stock: Dictionary={"tables":[28,32,40,24,40,32],"benches":[62,66,60,32,64,48],"extra":[0,0,0,0,0,0]}
	var extra: Dictionary={"tables":[22,28,38,36,40,32],"benches":[60,64,64,32,64,48],"extra":[0,0,0,6,0,0]}
	check(fails(m,"s3",stock).is_empty() and fails(m,"s3",extra).is_empty(),"PR4 create: a plan with stock and a plan with extra hours both pass %s %s" % [fails(m,"s3",stock),fails(m,"s3",extra)])
	check(fails(m,"s3",{"tables":[20,24,36,44,40,32],"benches":[48,40,60,72,64,48],"extra":[0,0,0,0,0,0]})==["ok.w4.tables","crit.paint","crit.crew"],"PR4 create: painting what is due overfills week 4")
	check(fails(m,"s3",stock.merged({"benches":[62,66,60,24,72,48]},true)).has("crit.benches"),"PR4 create: putting work off leaves customers without benches")
	check(fails(m,"s3",stock.merged({"tables":[20,24,36,40,40,32],"benches":[62,66,76,16,64,48]},true)).has("crit.crew"),"PR4 create: only benches early helps the paint line and overfills assembly")
	check(fails(m,"s3",stock.merged({"benches":[72,67,60,21,64,48]},true))==["crit.benches"],"PR4 create: the store holds 50 benches, not 51")
	check(fails(m,"s3",extra.merged({"extra":[3,3,3,6,0,0]},true))==["crit.rest"],"PR4 create: 15 extra hours are too many")
	check(Module.check_task(m,"s3",{"state":{"cells":planned(m,"s3",stock),"order":[]}},"en").criteria[0].text.ends_with("Yours, row by row: 29.5, 32.5, 35, 20, 36, 28."),"PR4 create: the player sees the paint hours of each week")
	# s4: hours left follow from the released plan.
	var s4: Dictionary=right_cells(m,"s4")
	var left: Array=range(6).map(func(i): return [36,36,36,20,36,36][i]-[31,30,36,20,36,28][i])
	check(s4["sales.left"]==left[5]-12*0.5 and s4["bench.left"]==left[4] and s4["service.left"]==left[3]+16 and is_equal_approx(s4["rework.left"],left[4]-0.05*36) and s4["train.left"]==left[1]-8,"PR4 s4: hours left "+str(left))
	check(left[1]>=1.8 and left[0]>=2,"PR4 s4: the work that must move fits in the week named")
	# f1: the surgeons' list and two weeks that work.
	var list: Array=[[5,4],[4,6],[4,4],[6,2],[3,6]]
	var f1: Dictionary=right_cells(m,"f1")
	for i in 5: check(f1["d%d.wish" % (i+1)]==list[i][0]*1.5+list[i][1]*0.5,"PR4 f1: washer hours of day %d" % (i+1))
	var week: Dictionary={"hips":[5,4,3,6,4],"hands":[5,6,3,2,6]}
	check(fails(m,"f1",week).is_empty() and fails(m,"f1",{"hips":[5,5,2,6,4],"hands":[4,5,6,2,5]}).is_empty(),"PR4 f1: two different weeks pass")
	check(fails(m,"f1",{"hips":[5,4,4,6,3],"hands":[4,6,4,2,6]})==["crit.washer"],"PR4 f1: the list as it came does not fit Wednesday")
	check(fails(m,"f1",{"hips":[5,4,4,6,3],"hands":[4,7,0,2,9]})==["crit.steriliser"],"PR4 f1: moving only hands overfills the steriliser")
	check(fails(m,"f1",{"hips":[5,4,3,6,3],"hands":[5,6,3,2,6]})==["crit.hips"],"PR4 f1: an operation left out is not a plan")
	slips(m,"s1")
	slips(m,"s3",planned(m,"s3",stock))
	slips(m,"s4")
	slips(m,"f1",planned(m,"f1",week))
	finish(m,file,p,{"s3":planned(m,"s3",stock),"f1":planned(m,"f1",week)})
