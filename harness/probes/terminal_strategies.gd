extends SceneTree
## #2231: plays many shifts of the container terminal with simple ways of playing (tests/terminal_plays.gd) and prints, for
## each, how many containers were not away on time, how often it was among the best and how often another was better.
## Run: godot --headless --path . --script harness/probes/terminal_strategies.gd -- shifts=200 first=1001 ways=ahead,due
## set=work.lift_seconds:300,shift.road.boxes:5 tries other numbers without changing the site file.
const Yard=preload("res://game/sim/terminal/yard.gd")
const Plays=preload("res://tests/terminal_plays.gd")

func _initialize() -> void:
	if preload("res://tests/test_case.gd").isolated_profile(self): call_deferred("run")

func run() -> void:
	var asked: Dictionary={"shifts":"200","first":"1","ways":",".join(Plays.WAYS.keys()),"set":""}
	for arg in OS.get_cmdline_user_args(): asked[arg.get_slice("=",0)]=arg.get_slice("=",1)
	var site: Dictionary=Yard.Site.read("res://Training/terminal-first-yard.json").site
	for change in asked.set.split(",",false):
		var at: PackedStringArray=change.get_slice(":",0).split(".")
		var holder=site
		for key in at.slice(0,-1): holder=holder[key.to_int()] if holder is Array else holder[key]
		holder[at[-1]]=change.get_slice(":",1).to_int()
	var refusal: String=Yard.Site.problem(site)
	if not refusal.is_empty():
		printerr(refusal)
		return quit(1)
	var ways: PackedStringArray=asked.ways.split(",")
	var late: Dictionary={}
	var more: Dictionary={}
	for way in ways:
		late[way]=[]
		more[way]={"trains":0,"drivers":0,"extra":0,"waited":0,"orders":0}
		for n in asked.shifts.to_int():
			var yard=Yard.new()
			yard.start(site,asked.first.to_int()+n)
			more[way].orders+=Plays.play(yard,way,n)
			var result: Dictionary=yard.result()
			var road: int=result.missed.filter(func(one): return yard.s.boxes[one.box].train==Yard.NO_TRAIN).size()
			late[way].append(result.missed.size())
			more[way].trains+=result.missed.size()-road
			more[way].drivers+=road
			more[way].extra+=result.extra
			more[way].waited+=result.waited/60
	var shifts: int=asked.shifts.to_int()
	var best: Array=range(shifts).map(func(n): return Array(ways).map(func(way): return late[way][n]).min())
	print("%d shifts from number %s; mean for each shift" % [shifts,asked.first])
	print("way       late  trains drivers extra  waited orders | among the best  alone the best  another was better")
	for way in ways:
		var among: int=range(shifts).filter(func(n): return late[way][n]==best[n]).size()
		var alone: int=range(shifts).filter(func(n): return Array(ways).all(func(other): return other==way or late[other][n]>late[way][n])).size()
		print("%-9s %5.2f %6.2f %6.2f %6.2f %7.1f %5.1f | %5.1f %% %15.1f %% %15.1f %%" % [way,mean(late[way],shifts),more[way].trains/float(shifts),more[way].drivers/float(shifts),more[way].extra/float(shifts),more[way].waited/float(shifts),more[way].orders/float(shifts),100.0*among/shifts,100.0*alone/shifts,100.0*(shifts-among)/shifts])
	print("the best of them in each shift: %.2f late; shifts in which one of them loses nothing: %d" % [mean(best,shifts),best.count(0)])
	quit()

func mean(list: Array, count: int) -> float: return list.reduce(func(a,b): return a+b,0)/float(count)
