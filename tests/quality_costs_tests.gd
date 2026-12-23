extends "res://tests/test_case.gd"
## #1280 (ACC-3541): the four cost-of-quality classes reconcile to their source records, each counted once.

const Model=preload("res://game/sim/simulation.gd")
const Gates=preload("res://game/sim/quality_gates.gd")
const Costs=preload("res://game/sim/quality_costs.gd")
const Save=preload("res://game/sim/save_validation.gd")

func posted(model, kind: String, ref: String="") -> int:
	var total: int=0
	for entry in model.s.ledger.entries:
		if entry.kind==kind and str(entry.ref).begins_with(ref): total+=int(entry.lines[0].debit_cents)
	return total

func run() -> void:
	var model=Model.new()
	model.start_business(1)
	model.s.workers[3].role="quality"
	Gates.configure(model,{"gauges":[{"name":"Caliper","interval":100000}],"gates":[{"id":"G1","name":"Assembly gate","stage":1,"every":1,"gauge":"Caliper"}]})
	check(Costs.totals(model)=={"prevention":0,"appraisal":0,"internal":0,"external":0},"a floor with no quality events costs nothing")
	check(Costs.pareto(model).is_empty(),"nothing recorded, no bar")
	Gates.calibrate(model,"Caliper",3)
	Gates.calibrate(model,"Caliper",3)
	check(posted(model,"buy","calibration:")==2*Gates.CALIBRATION_COST*100,"each calibration is its own posting")
	var one: Array=Costs.pareto(model)
	check(one.size()==1 and one[0].name=="Calibration" and one[0].cents==2*Gates.CALIBRATION_COST*100 and one[0].share==100.0,"two records of one kind are one bar that holds everything: "+str(one))
	for minute in 200:
		if model.s.jobs[0].has("gate_due"): break
		model.tick()
	Gates.record_test(model,0,3,false,"Bore out of tolerance")
	Gates.contain(model,1,"lots",3)
	check(Gates.dispose(model,1,0,"scrap",3,"Cannot be recovered").contains("scrap"),"the failed batch is scrapped")
	# A second order is marked as rework, so the floor's processing minutes on it are rework minutes.
	model.s.jobs[1].reworked=true
	for minute in 600:
		if int(model.quality_metrics().rework_minutes)>0: break
		for waiting in model.s.jobs:
			if waiting.has("gate_due") and not waiting.has("ncr"): Gates.record_test(model,int(waiting.id),3,true,"Bore in tolerance")
		model.tick()
	var job: Dictionary=model.s.jobs[0]
	job.returned_at=int(model.s.minute)

	var totals: Dictionary=Costs.totals(model)
	var inspection: int=int(model.s.quality_gates.inspection.G1.cents)
	check(inspection>0 and totals.appraisal==inspection+posted(model,"buy","calibration:"),"appraisal is inspection minutes plus calibration postings: "+str(totals))
	check(posted(model,"scrap")>0,"the scrap is posted")
	check(totals.internal==posted(model,"scrap")+int(model.quality_metrics().get("rework_cents",0)),"internal failure is scrap postings plus rework labour, not the disposition estimate again")
	check(int(model.quality_metrics().get("rework_cents",0))>0,"rework on the floor is priced")
	check(totals.external==int(job.price)*100,"external failure is the returned order")
	var sum: int=0
	var seen: Array=[]
	for row in Costs.rows(model):
		sum+=int(row.cents)
		var key: String=row.class+row.text+str(row.values)+str(seen.filter(func(k): return k.begins_with(row.class+row.text)).size() if "Gauge" in row.text else 0)
		check(key not in seen,"no record appears twice: "+key)
		seen.append(key)
	check(sum==totals.prevention+totals.appraisal+totals.internal+totals.external,"the drill-down adds up to the classes")
	# Lesson DA1 on these records: the sums and running shares are worked out again here from the rows.
	var bars: Array=Costs.pareto(model)
	check(bars.size()==5 and bars.reduce(func(all,bar): return all+bar.cents,0)==sum,"every record stands in one bar: "+str(bars))
	var running: int=0
	for i in bars.size():
		running+=bars[i].cents
		check(bars[i].cents==Costs.rows(model).filter(func(row): return row.bar==bars[i].name).reduce(func(all,row): return all+int(row.cents),0) and is_equal_approx(bars[i].share,100.0*running/sum),"%s adds up its own records" % bars[i].name)
		check(i==0 or bars[i-1].cents>=bars[i].cents,"dearest first")
	check(bars[-1].share==100.0,"the line ends at everything")

	check(Costs.close_period(model).contains("closed"),"the period closes")
	check(Costs.period(model).appraisal==0 and Costs.period(model,1)==totals,"a new period starts at nothing and keeps the last split")
	model.tick()
	Gates.calibrate(model,"Caliper",3)
	check(Costs.period(model).appraisal==Gates.CALIBRATION_COST*100,"the next period shows its own spending")
	job.erase("returned_at") # set by hand above: a real return needs an invoiced delivery
	var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(restored) and Costs.valid_state(restored) and model.validate_state(),"periods save and validate")
	var even=Model.new()
	even.start_business(1)
	for i in 2: even.s.jobs[i].price=500
	even.s.jobs[0].returned_at=0
	even.s.jobs[1].merge({"replaces":0,"cost_cents":50000})
	check(Costs.pareto(even).map(func(bar): return [bar.name,bar.share])==[["Replacements",50.0],["Returns",100.0]],"equal bars keep one order: "+str(Costs.pareto(even)))
	if failures.is_empty(): print("PASS: quality costs %d checks: ACC-3541." % checks)
	quit(1 if not failures.is_empty() else 0)
