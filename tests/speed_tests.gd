extends SceneTree
## Speed work must not change what the game does or shows. Shared route searches give exactly the routes a
## single search gives; the still floor layer and the paused floor redraw only when what they show changes;
## the mini-map tiles follow a new site at once; and the busiest 50-person minutes stay fast.

const Model=preload("res://game/sim/simulation.gd")
const Zones=preload("res://game/sim/planner_zones.gd")

var failures: Array[String]=[]
var checks: int=0

func _initialize() -> void: call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		printerr("CHECK FAILED: "+message)

func frames(n: int=3) -> void:
	for k in n: await process_frame

func run() -> void:
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await frames()
	check(not game.tick_budget_used(0,11000) and not game.tick_budget_used(1,9999) and game.tick_budget_used(1,10000),"allow one tick and defer further work at 10 ms")
	var minute=game.model.s.minute
	var saved=game.autosaved_ms
	game.model.s.minute=60
	game.autosaved_ms=0
	check(not game.periodic_save_due(59999,true) and game.periodic_save_due(60000,true),"fast forward respects the real minute between saves")
	game.model.s.minute=minute
	game.autosaved_ms=saved
	var painter=game.floor_painter
	painter.next_state_hash_ms=0
	painter.paused_key(100)
	painter.paused_key(349)
	check(painter.next_state_hash_ms==350 and game.PAUSED_REDRAW_MS>=2000,"paused frames reuse the state hash between samples")
	painter.paused_key(350)
	check(painter.next_state_hash_ms==600,"paused state is sampled again after a quarter second")
	painter.next_state_hash_ms=0
	routes(game)
	await drawing(game)
	await fast_drawing(game)
	await minimap(game)
	busy_minutes(game)
	if failures.is_empty():
		print("PASS: speed checks, %d checks." % checks)
		quit(0)
	else:
		print("FAIL: %d of %d speed checks failed." % [failures.size(),checks])
		quit(1)

func load_case(game, name: String) -> void:
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/%s.json" % name)).is_empty(),"%s loads" % name)

## Every pair of tiles on two real sites, with and without restricted tiles: a shared search gives the route
## path_between() gives.
func routes(game) -> void:
	for name in ["mature-workshop","live-regional-network"]:
		load_case(game,name)
		var model=game.model
		for k in 40: model.tick()
		if name=="mature-workshop":
			# No authored site has one-way aisles yet; add some so that rule is compared too.
			var rules: Array=[]
			for x in range(2,model.site_width()-2,3): rules.append({"tile":[x,model.site_height()/2],"direction":["east","north","west","south"][x%4]})
			model.s.site["aisle_rules"]=rules
			check(not Zones.direction_map(model.s.site).is_empty(),"the compared site has one-way aisles")
		var cells: Array[Vector2i]=[]
		for y in model.site_height():
			for x in model.site_width():
				if model.floor_has(Vector2i(x,y)) and (x+y)%3==0: cells.append(Vector2i(x,y))
		var restricted: Dictionary={cells[cells.size()/2]:true,cells[cells.size()/3]:true}
		for restrictions in [{},restricted]:
			var shared: Dictionary=model.path_context(Vector2i(-1,-1),restrictions)
			shared.single=false
			var compared: int=0
			var differing: int=0
			for a in range(0,cells.size(),4):
				for b in range(0,cells.size(),3):
					compared+=1
					var single: Array=model.path_between(cells[a],cells[b],Vector2i(-1,-1),restrictions)
					if model.route_in(shared,cells[a],cells[b])!=single or model.route_in(shared,cells[a],cells[b],false)!=single: differing+=1
			check(compared>100 and differing==0,"%s: %d of %d shared routes differ (%d restricted tiles)" % [name,differing,compared,restrictions.size()])

func drawing(game) -> void:
	load_case(game,"rush-order")
	game.shell.enter_session()
	game.running=false
	await frames(4)
	var backdrop=game.floor_backdrop
	game.paused_floor_drawn_ms=Time.get_ticks_msec()
	var drawn: Array=[0]
	var count=func(): drawn[0]+=1
	game.draw.connect(count)
	await frames(6)
	check(drawn[0]==0,"a paused floor with nothing changing is not redrawn: %d redraws" % drawn[0])
	game.selected_worker=2
	await frames(2)
	check(drawn[0]>=1,"selecting a worker while paused redraws the floor")
	drawn[0]=0
	game.paused_floor_drawn_ms=Time.get_ticks_msec()-game.PAUSED_REDRAW_MS
	await frames(2)
	check(drawn[0]>=1,"a paused floor is still redrawn as a backstop")
	game.draw.disconnect(count)
	check(backdrop.key!=0 and backdrop.key==game.floor_painter.backdrop_key(),"the still layer knows what it shows")
	backdrop.sync()
	var before: int=backdrop.key
	backdrop.sync()
	check(backdrop.key==before,"an unchanged still layer keeps its key")
	game.pan+=Vector2(40,0)
	backdrop.sync()
	check(backdrop.key!=before,"moving the camera redraws the still layer")
	before=backdrop.key
	game.zoom_camera(-0.2) # out: a small shop opens at the largest zoom
	backdrop.sync()
	check(backdrop.key!=before,"zooming redraws the still layer")
	game.running=true
	game.model.tick()
	check(backdrop.key==game.floor_painter.backdrop_key(),"a running minute alone does not redraw the still layer")
	game.running=false

## #1354: at 12x with frame pacing on, the running floor keeps asking to be drawn as the minutes pass.
func fast_drawing(game) -> void:
	load_case(game,"mature-workshop")
	game.shell.enter_session()
	var drawn: Array=[0]
	var count=func(): drawn[0]+=1
	game.draw.connect(count)
	game.paced=true
	game.speed=12
	game.running=true
	var minute: int=game.model.s.minute
	var began: int=Time.get_ticks_msec()
	while Time.get_ticks_msec()-began<game.FAST_REDRAW_MS*12: await process_frame
	check(game.running and game.model.s.minute>minute and drawn[0]>=3,"12x: %d minutes passed and the floor was drawn %d times in %d ms" % [game.model.s.minute-minute,drawn[0],Time.get_ticks_msec()-began])
	game.running=false
	game.paced=false
	game.draw.disconnect(count)

func minimap(game) -> void:
	var map=game.hud.minimap
	for name in ["mature-workshop","rush-order"]:
		load_case(game,name)
		game.refresh()
		await frames(2)
		check(game.wall_view.width==game.model.site_width() and game.wall_view.height==game.model.site_height(),"%s: the mini-map is measured with its own site" % name)
		check(map.tiles_key==hash([map.size,game.wall_view.view_size(),game.wall_view.turn,game.model.site_width(),game.model.site_height(),game.model.s.get("site",{}).get("mask",[])]),"%s: the mini-map tiles follow the site" % name)

## The opening hour of the 50-person workshop was the slowest stretch: about 18 ms a minute before this work.
func busy_minutes(game) -> void:
	load_case(game,"mature-workshop")
	var started=Time.get_ticks_usec()
	var valid=true
	for repeat in 20:
		if not game.model.valid_layout(): valid=false
	print("Mature workshop layout validation, us per pass: ",(Time.get_ticks_usec()-started)/20)
	check(valid,"the mature workshop remains reachable across repeated validation")
	var times: Array=[]
	for k in 60:
		var start: int=Time.get_ticks_usec()
		game.model.tick()
		times.append(Time.get_ticks_usec()-start)
	times.sort()
	var median: float=times[30]/1000.0
	check(median<8.0,"the busiest 50-person minutes stay under 8 ms (median %.2f ms)" % median)
