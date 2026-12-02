extends SceneTree
const Model=preload("res://game/sim/simulation.gd")

func _initialize() -> void:
	var model=Model.new()
	model.start_business(1)
	var mask: Array=[]
	for row in range(10): mask.append(".....#......")
	model.s.site={"width":12,"height":10,"receiving":[0,5],"dispatch":[10,5],"mask":mask}
	var job: Dictionary=model.s.jobs[0]
	job.cell=[1,5]
	job.status="Ready to dispatch"
	job.output_slot=0
	var before: Dictionary=job.duplicate(true)
	var next_dispatch=model.s.finance.next_dispatch
	model.advance_logistics()
	assert(job==before and model.s.finance.next_dispatch==next_dispatch)
	var restored=Model.new()
	restored.s=JSON.parse_string(JSON.stringify(model.s))
	assert(restored.s.jobs[0].status=="Ready to dispatch")
	restored.s.site.mask[5]="............"
	restored.advance_logistics()
	var shipped: Dictionary=restored.s.jobs[0]
	assert(shipped.status=="In transit" and not shipped.has("output_slot"))
	assert(shipped.dispatch_route.size()>1)
	assert(shipped.delivery_due==restored.s.minute+shipped.dispatch_route.size()-1+Model.TRANSIT_TIME)
	var transit=Model.new()
	transit.s=JSON.parse_string(JSON.stringify(restored.s))
	transit.s.minute=shipped.delivery_due
	transit.advance_logistics()
	assert(transit.s.jobs[0].status=="Delivered")
	job.cell=[10,5]
	assert(model.dispatch_order(job)==0 and job.status=="In transit")
	print("PASS: blocked dispatch preserves custody and schedule; restored route dispatches and survives transit reload; same-cell dispatch remains valid.")
	quit()
