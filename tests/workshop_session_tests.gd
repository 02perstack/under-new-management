extends "res://tests/test_case.gd"
## ACC-1232 (#65): two machines open identical sessions, and the wall-clock limit stops the shift.

const Session=preload("res://game/sim/workshop_session.gd")
const Ui=preload("res://game/ui/workshop_session_ui.gd")

func run() -> void:
	for index in Session.PREPARED.size():
		var checked: Dictionary=Session.parse(JSON.stringify(Session.prepared(index)))
		check(not checked.has("error"),"prepared session %d is valid: %s" % [index,checked.get("error","")])
	var pack: Dictionary=Session.prepared(0)
	var states: Array=[]
	var codes: Array=[]
	var games: Array=[]
	# two machines: separate games, the second from a re-laid-out copy of the same file
	for text in [JSON.stringify(pack,"\t"),JSON.stringify(pack,"",true)]:
		var game=load("res://main.tscn").instantiate()
		root.add_child(game)
		await process_frame
		var checked: Dictionary=Session.parse(text)
		codes.append(checked.code)
		check(Ui.start(game,checked.pack).is_empty(),"the session starts")
		games.append(game)
		states.append([JSON.stringify(game.model.s,"",true),JSON.stringify(game.ghost.s,"",true)])
	check(codes[0]==codes[1] and states[0]==states[1],"both machines have the same code, opening state and Ghost")
	for game in games:
		for minute in 60:
			game.model.tick()
			game.ghost.tick()
	check(JSON.stringify(games[0].ghost.s,"",true)==JSON.stringify(games[1].ghost.s,"",true),"the Ghost baselines stay equal")
	var changed: Dictionary=pack.duplicate(true)
	changed.minutes=21
	check(Session.code(changed)!=codes[0],"a different limit gives a different code")

	var game=games[0]
	var node=game.get_node(Ui.NODE)
	var pause: Button=node.find_child("PauseTimer",true,false)
	pause.button_pressed=true
	var left: int=node.left_msec
	node.advance(5000)
	check(node.left_msec==left,"a paused timer keeps its time")
	game.running=true
	node.advance(16)
	check(not game.running,"no simulated time passes while the timer is paused")
	pause.button_pressed=false
	var minute: int=game.model.s.minute
	node.advance(int(pack.minutes)*60000)
	check(node.expired and not game.running,"time ends the shift")
	var saved: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("user://workshop-result-%s.json" % codes[0]))
	check(saved.minute==minute and saved.open_orders>0 and saved.state.jobs.size()==game.model.s.jobs.size(),"the result keeps the unfinished work")
	game.running=true
	for frame in 30: await process_frame
	check(not game.running and game.model.s.minute==minute,"pressing Run after the limit advances nothing")

	for bad in [{"minutes":0},{"minutes":1.5},{"id":"../x"},{"objectives":[]},{"pause_allowed":"yes"},{"extra":1},{"scenario":{"version":1}}]:
		var candidate: Dictionary=pack.duplicate(true)
		candidate.merge(bad,true)
		check(Session.parse(JSON.stringify(candidate)).has("error"),"refused: "+str(bad))
	var with_url: Dictionary=pack.duplicate(true)
	with_url.scenario.brief="see https://example.invalid"
	check(Session.parse(JSON.stringify(with_url)).has("error") and Session.parse(" ".repeat(Session.MAX_BYTES+1)).has("error"),"links and oversized files are refused")
	if failures.is_empty(): print("PASS: two machines open identical timed sessions and the limit stops the shift with the result kept.")
	quit(0 if failures.is_empty() else 1)
