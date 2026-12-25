extends "res://tests/test_case.gd"
## ACC-1232 (#65): two machines open identical sessions, and the wall-clock limit stops the shift.

const L=preload("res://game/ui/localization.gd")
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
	games[0].free()
	await steps(games[1])
	any_case(games[1])
	if failures.is_empty(): print("PASS: two machines open identical timed sessions and the limit stops the shift with the result kept.")
	quit(0 if failures.is_empty() else 1)

## T-094, T-095 and T-097: the brief opens with the session, the five steps share its time, and the talk gets the board.
func steps(game) -> void:
	var node=game.get_node(Ui.NODE)
	var pack: Dictionary=node.pack
	check(node.find_child("SessionBriefPage",true,false)!=null,"the brief opens with the session")
	var brief: String=Ui.brief(pack)
	check(brief.contains("You start with ") and brief.contains("The first is due at %s." % L.clock(int(pack.scenario.orders.map(func(order): return order.due).min()))) and brief.contains(str(pack.objectives[0])),"the brief gives the opening facts and the objectives: "+brief)
	var late: String=Ui.brief(Session.prepared(1))
	check(late.begins_with("Test whether buying ahead protects delivery"),"the brief opens with the story of the case: "+late)
	check(Session.STEPS.reduce(func(sum,step): return sum+int(step[1]),0)==100,"the steps share all of the time")
	check(node.step==0 and node.task.text.contains("Step 1 of 5 · Predict"),"it begins with the prediction: "+node.task.text)
	var total: int=node.left_msec
	var before: int=node.step_left
	node.next_step.pressed.emit()
	check(node.step==1 and node.left_msec==total and node.step_left==before+node.share(1),"moving on early keeps the time for the next step")
	node.advance(node.step_left)
	check(node.step==2 and node.task.text.contains("Compare"),"a step ends by itself")
	var pause: Button=node.find_child("PauseTimer",true,false)
	pause.button_pressed=true
	check(pause.text=="Resume timer","the button says what it will do")
	pause.button_pressed=false
	node.next_step.pressed.emit()
	node.next_step.pressed.emit()
	await process_frame
	check(node.step==4 and node.next_step.disabled and game.debrief_board.visible,"the last step opens the debrief board")
	game.debrief_board.hide()
	var end=func() -> void: # "End session", confirmed
		node.confirm_end()
		var asked: ConfirmationDialog=node.get_children().filter(func(child): return child is ConfirmationDialog)[-1]
		asked.hide()
		asked.confirmed.emit()
	end.call()
	check(node.is_queued_for_deletion() and game.debrief_board.visible,"ending a session early opens the debrief board (#1424)")
	game.debrief_board.hide()
	var kept=game.ghost
	game.ghost=null
	end.call()
	check(not game.debrief_board.visible and game.status.text==load("res://game/ui/report_insights.gd").comparison(game.model,null),"without a Ghost the player hears why no board opens: "+game.status.text)
	game.ghost=kept
	Ui.open(game)
	var dialog=game.get_children().filter(func(child): return child is ConfirmationDialog and child.title=="Run a workshop")[0]
	check(dialog.find_child("SessionBriefing",true,false).text.contains("Teams with the same code have the same case"),"the code is explained")
	dialog.free()

## T-093: every built-in case and every lesson makes a valid session, and a lesson session opens the lesson.
func any_case(game) -> void:
	for case in game.casual_mode.built_in_cases():
		var scenario: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/%s.json" % case[1]))
		var made: Dictionary=Session.parse(JSON.stringify(Session.of_case(case[1],case[0],scenario,[case[2]],30)))
		check(not made.has("error"),"%s: %s" % [case[1],made.get("error","")])
	var Lessons=load("res://game/ui/lesson_list.gd")
	for module in Lessons.lessons():
		for lang in ["en","es"]:
			var made: Dictionary=Session.parse(JSON.stringify(Session.of_module(module,Lessons.short_title(module),lang)))
			check(not made.has("error"),"%s: %s" % [module.id,made.get("error","")])
	var lesson: Dictionary=Session.of_module(Lessons.lessons()[0],"A lesson","en")
	for bad in [lesson.merged({"scenario":{}}),lesson.merged({"module":"../x"},true)]: check(Session.parse(JSON.stringify(bad)).has("error"),"refused: a session with two bodies, or a lesson that is not there")
	var before: String=JSON.stringify(game.model.s)
	check(Ui.start(game,lesson).is_empty(),"a lesson session starts")
	var node=game.get_node(Ui.NODE)
	node.next_step.pressed.emit()
	check(game.get_node_or_null("ModulePlayer")!=null and JSON.stringify(game.model.s)==before,"the run step opens the lesson and leaves the shift alone")
	game.get_node("ModulePlayer").free()
