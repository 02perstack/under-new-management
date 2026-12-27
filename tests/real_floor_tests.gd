extends "res://tests/test_case.gd"
## The realistic floor shows the shift itself: steps wear the floor, a machine moves only while somebody works at it, a batch looks
## like the step it has reached, and people are shown doing what the game says they do.
const Model=preload("res://game/sim/simulation.gd")
const RealArt=preload("res://game/render/real_art.gd")

func run() -> void:
	footsteps()
	machines()
	batches()
	people()
	pictures()
	memory()
	if failures.is_empty(): print("PASS: real floor %d checks: footsteps, moving machines, batches and people follow the shift" % checks)
	quit(0 if failures.is_empty() else 1)

func shop() -> Model:
	var model=Model.new()
	model.start_business(1,1,true)
	return model

func footsteps() -> void:
	var model:=shop()
	check(not model.s.has("footfall"),"a new shop has no worn lines")
	for minute in 120: model.tick()
	var steps: Dictionary=model.s.get("footfall",{})
	var total: int=0
	for tile in steps: total+=int(steps[tile])
	check(total>0 and total==int(model.s.travel),"every step is counted on its tile: %d of %d" % [total,int(model.s.travel)])
	check(model.validate_state(),"a shop with footsteps is a valid save")
	var kept=JSON.parse_string(JSON.stringify(model.s))
	check(kept.footfall.size()==steps.size(),"the footsteps are saved")
	for wrong in [[],{"a,b":3},{"1":3},{"1,2":"many"},{"1,2":-4}]:
		model.s.footfall=wrong
		check(not model.validate_state(),"a broken record is refused: "+str(wrong))

func machines() -> void:
	var model:=shop()
	var idle: Dictionary=model.s.stations[0]
	check(RealArt.progress(idle,model)<0.0 and RealArt.work_step("m01",-1.0,900)==-1,"a machine nobody works at stands still")
	var seen: Dictionary={}
	for minute in 120:
		model.tick()
		for st in model.s.stations:
			var part: float=RealArt.progress(st,model)
			if part>=0.0: seen[RealArt.work_step("m01",part,0)]=true
	check(seen.size()>=3,"a cut goes through its steps with the batch: "+str(seen.keys()))
	check(RealArt.work_step("m01",0.0,0)==0 and RealArt.work_step("m01",1.0,0)==3,"from its first step to its last")
	check(RealArt.work_step("m01",0.5,0)==RealArt.work_step("m01",0.5,5000),"a cut follows the batch and not the clock on the wall")
	check(RealArt.work_step("m13",0.5,0)!=RealArt.work_step("m13",0.5,140),"a press repeats its stroke")
	check(RealArt.work_step("m59",0.5,0)==RealArt.work_step("m59",0.5,5000),"a hoist lowers one cover for a batch, not two a second")
	check(RealArt.work_step("m32",0.5,0)==RealArt.work_step("m32",0.5,140) and RealArt.work_step("m32",0.5,0)!=RealArt.work_step("m32",0.5,700),"a welding robot stays at a joint before it goes to the next")
	for id in RealArt.BY_PROGRESS+RealArt.STROKES: check(RealArt.picture(id+"_a0").has("work"),id+" has the working pictures its pace is for")
	check(RealArt.BY_PROGRESS.all(func(id): return id not in RealArt.STROKES),"no machine has two paces")

func batches() -> void:
	var route: Array=[3,4,1,6,2]
	var last: int=-1
	for at in route.size()+1:
		var stage: int=RealArt.batch_stage({"status":"Waiting","route":route,"route_index":at,"stage":0})
		check(stage>=last,"a batch never looks less finished: %d after %d" % [stage,last])
		if at==0: check(stage==0,"it starts as raw material")
		last=stage
	check(last==4,"and ends packed")
	var core: Array=[0,1,2,3].map(func(stage): return RealArt.batch_stage({"status":"Waiting","stage":stage}))
	check(core==[0,1,2,4],"the first shop's three steps each show: "+str(core))

func people() -> void:
	check(RealArt.frame_name("Cleaning",false,Vector2.DOWN,0)=="toward_sweep0","somebody who cleans sweeps")
	check(RealArt.frame_name("Tired",false,Vector2.UP,0)=="away_tired0","an exhausted person shows it")
	check(RealArt.frame_name("Carrying",true,Vector2.DOWN,95)=="toward_carry1","a carrier walks with the box")

## A machine that changes its condition shows another picture; the one before must not stay in memory for good.
func memory() -> void:
	RealArt.texture("ground_concrete")
	RealArt.texture("m01_a0")
	for frame in RealArt.KEEP*3:
		RealArt.next_frame()
		RealArt.texture("m01_a1")
	check(not RealArt._textures.has("m01_a0"),"a machine's picture that is no longer shown is let go")
	check(RealArt._textures.has("m01_a1"),"the one that is shown stays")
	check(RealArt._textures.has("ground_concrete"),"and so does the ground, which the still layer goes on showing")

## A missing picture is not an error in the game: the old drawing stands in, and one drawn machine among real ones looks wrong.
func pictures() -> void:
	var gone: Array=[]
	for sheet in ["res://Art/Machines/sprites.json","res://Art/Floor/sprites.json"]:
		var sprites: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(sheet))
		for id in sprites.get("machines",{}):
			var size: Array=sprites.machines[id].footprint
			for way in ["a"] if size[0]==size[1] else ["a","b"]:
				for level in 4:
					var rec: Dictionary=RealArt.picture("%s_%s%d" % [id,way,level])
					if rec.is_empty() or not rec.has("work"): gone.append("%s_%s%d" % [id,way,level])
		for id in sprites.get("vehicles",{}):
			for way in ["a","b","c","d"]:
				for full in ["empty","loaded"]:
					if RealArt.picture("%s_%s_%s0" % [id,full,way]).is_empty() and RealArt.picture("%s_carriage_%s_%s0" % [id,full,way]).is_empty(): gone.append("%s %s %s" % [id,full,way])
	check(gone.is_empty(),"every machine and vehicle has its realistic picture for each condition and each way it stands: "+str(gone))
	for id in RealArt.LAYERS:
		check(RealArt.LAYERS[id].all(func(order): return ["driver","load"].all(func(part): return order.has(part) or order.has("+"+part))) and RealArt.DRIVER.has(id),"%s shows its driver and its load from both sides" % id)
	check([Vector2(2,1),Vector2(2,-1),Vector2(-2,-1),Vector2(-2,1)].map(RealArt.side)==["a","b","c","d"],"a vehicle turns with its heading")
