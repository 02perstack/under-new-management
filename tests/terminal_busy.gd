extends "res://tests/test_case.gd"
## #2224: how long a frame takes with 2,000 containers and 100 trucks on the page of the terminal. No suite: a time is no
## pass or fail on a shared computer. python -m harness.perf_release --target web --scene terminal runs it as a release
## build in Chrome; docs/PERFORMANCE.md says more. The yard is invented and far larger than
## the one in the game.
const Screen=preload("res://game/ui/terminal_screen.gd")
const Yard=preload("res://game/sim/terminal/yard.gd")
const FRAMES=120

static func site() -> Dictionary:
	var out: Dictionary=Yard.Site.read(Screen.FIRST).site
	out.id="busy-yard"
	var wide: int=17000+30*13000
	var deep: int=8000+23*3000
	out.size_mm=[wide,deep]
	out.kinds.crane.size_mm=[wide,deep]
	out.kinds.gate.lanes=100
	out.kinds.track.size_mm=[wide,3000]
	out.kinds.track.points=[{"id":"rail","at_mm":[wide,1500]}]
	for i in 80: out.kinds.track.points.append({"id":"lift","at_mm":[2000+i*5000,1500]})
	out.parts=[{"id":1,"kind":"gate","at_mm":[0,8000]},{"id":2,"kind":"track","at_mm":[0,2000]}]
	for i in 667: out.parts.append({"id":10+i,"kind":"stack","at_mm":[17000+i%30*13000,8000+i/30*3000]})
	for i in 8: out.parts.append({"id":1000+i,"kind":"crane","at_mm":[0,0]})
	out.work.patience_seconds=604800
	out.shift.erase("one_problem_at_a_time")
	out.shift.road.merge({"letter":"Z","boxes":0,"busy":[]},true)
	out.shift.merge({"lasts":200000,"trucks_from":0,"trucks_until_before_cutoff":100000,"trains":[]},true)
	for i in 25: out.shift.trains.append({"letter":char(65+i),"to":"Ashmere","arrives":100000+i*1200,"cutoff":101000+i*1200,"leaves":101100+i*1200,"boxes":80,"in_yard":76})
	return out

func stats(samples: Array) -> Dictionary:
	var sorted: Array=samples.duplicate()
	sorted.sort()
	return {"n":sorted.size(),"median_ms":snappedf(sorted[sorted.size()/2],0.1),"p95_ms":snappedf(sorted[mini(sorted.size()-1,ceili(sorted.size()*0.95)-1)],0.1),"max_ms":snappedf(sorted.back(),0.1)}

## Milliseconds from frame to frame while `each` runs once a frame.
func frames(each: Callable) -> Dictionary:
	for warm in 10: await process_frame
	var out: Array=[]
	for i in FRAMES:
		var began: int=Time.get_ticks_usec()
		each.call(i)
		await process_frame
		out.append((Time.get_ticks_usec()-began)/1000.0)
	return stats(out)

func run() -> void:
	root.size=Vector2i(1440,900)
	if not OS.has_feature("web") and DisplayServer.get_name()!="headless": DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 10: await process_frame
	game.set_process(false) # the factory behind the menu is not what is measured
	Screen.begin(game.shell,site(),1)
	var yard=game.shell.get_meta(Screen.PLAY)
	yard.advance(50000)
	var page=game.shell.menu_box.get_node("Terminal")
	page.refresh()
	for frame in 20: await process_frame
	var standing: int=yard.s.stacks.reduce(func(sum,stack): return sum+stack.boxes.size(),0)
	var perf: Dictionary={"scene":"terminal","containers":standing+yard.waiting().size(),"trucks":yard.waiting().size(),"stacks":yard.s.stacks.size(),
		"headless":DisplayServer.get_name()=="headless","debug_build":OS.is_debug_build(),"os":OS.get_name(),"cpu":OS.get_processor_name(),"graphics":RenderingServer.get_video_adapter_name(),
		"godot":Engine.get_version_info().string,"window":[root.size.x,root.size.y]}
	check(perf.containers==2000 and perf.trucks==100,"2,000 containers and 100 trucks: %s" % perf)
	perf.still=await frames(func(_i): pass)
	perf.scrolling=await frames(func(i): game.shell.menu_scroll.scroll_vertical=i*40)
	game.shell.menu_scroll.scroll_vertical=0
	# One press on a truck: every stack says what it would cost.
	var press: Array=[]
	for i in 10:
		var began: int=Time.get_ticks_usec()
		page.choose(yard.s.trucks[yard.waiting()[i]].box)
		press.append((Time.get_ticks_usec()-began)/1000.0)
	perf.choose=stats(press)
	page.held=-1
	page.refresh()
	# One step of the game a frame, the rules and the page: a crane takes the next container, or the next thing happens.
	var open: Array=[0]
	var rules: Array=[]
	perf.one_step=await frames(func(_i):
		var began: int=Time.get_ticks_usec()
		if yard.crane_free() and not yard.waiting().is_empty():
			var box: int=yard.s.trucks[yard.waiting()[0]].box
			while not yard.act({"box":box,"to":yard.s.stacks[open[0]].part}).is_empty(): open[0]=(open[0]+1)%yard.s.stacks.size()
		else: yard.advance_to_next()
		rules.append((Time.get_ticks_usec()-began)/1000.0)
		page.refresh())
	perf.one_step_rules=stats(rules)
	check(yard.waiting().size()<50,"the cranes worked")
	print("PERFJSON "+JSON.stringify(perf))
	quit(0 if failures.is_empty() else 1)
