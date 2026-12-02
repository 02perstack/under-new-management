extends SceneTree

const Model=preload("res://game/sim/simulation.gd")

func _initialize():
	var model=Model.new()
	model.start_business(1)
	var mask: Array=[]
	for row in range(10): mask.append(".....#......")
	model.s.site={"width":12,"height":10,"receiving":[0,5],"dispatch":[10,5],"mask":mask}
	var job: Dictionary=model.s.jobs[0]
	job.cell=[1,5]
	job.status="Ready to dispatch"
	var route: Array=model.path_between(Vector2i(1,5),model.dispatch_cell())
	if not route.is_empty():
		printerr("FAIL: invalid blocked-route fixture")
		quit(2)
		return
	model.advance_logistics()
	print("route_tiles=",route.size()," status=",job.status," scheduled_delivery=",job.get("delivery_due",-1))
	if job.status=="In transit":
		printerr("FAIL: blocked dispatch route still permits transit")
		quit(1)
		return
	print("PASS: blocked route prevents dispatch")
	quit(0)
