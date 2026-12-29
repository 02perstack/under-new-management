extends "res://tests/test_case.gd"
## ACC-6162 (#1759): every session marks its core, offers cuts and additions in minutes, and the clock follows the plan.
const L=preload("res://game/ui/localization.gd")
const Session=preload("res://game/sim/workshop_session.gd")
const Ui=preload("res://game/ui/workshop_session_ui.gd")
const MINUTE=60000

func settle() -> void:
	for frame in 4: await process_frame

func total(need: Array, step: int) -> int:
	return need.slice(step).reduce(func(sum,part): return sum+part,0)

func words(node: Node) -> String:
	return "\n".join(node.find_children("*","",true,false).filter(func(part): return part is Label or part is CheckBox).map(func(part): return part.text))

func run() -> void:
	L.install()
	L.select_locale("en")
	rules()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	cores(game)
	await late(game)
	await early(game)
	await sizes(game)
	if failures.is_empty(): print("PASS: %d time plan checks: the core is marked, cuts and additions are in minutes and the clock follows." % checks)
	quit(0 if failures.is_empty() else 1)

func rules() -> void:
	check(Session.ADAPT.size()==Session.STEPS.size() and [0,2,4].all(func(i): return Session.ADAPT[i].core) and not Session.ADAPT[1].core,"predict, compare and discuss are the core")
	var need: Array=[3,7,3,4,3].map(func(m): return m*MINUTE)
	var cuts: Array=Session.offers(need,0,true)
	check(cuts.map(func(o): return [o.step,o.minutes])==[[0,-1],[1,-4],[3,-3]],"cuts in whole minutes, none in comparing and discussing: "+str(cuts))
	check(Session.offers(need,3,true).map(func(o): return o.step)==[3],"steps that are over offer nothing")
	check(Session.suggest(cuts,-3*MINUTE).map(func(i): return cuts[i].step)==[1],"the largest cut outside the core comes first")
	check(Session.suggest(cuts,-8*MINUTE).map(func(i): return cuts[i].step)==[1,3,0],"the core is touched last")
	check(Session.suggest(cuts,0).is_empty(),"a plan that fits needs no cut")
	var more: Array=Session.offers(need,0,false)
	var picked: Array=Session.suggest(more,7*MINUTE).map(func(i): return more[i])
	check(picked.size()>0 and picked.reduce(func(sum,o): return sum+o.minutes,0)<=7,"additions stay inside the time: "+str(picked))
	check(total(Session.adapted(need,0,[cuts[1]],16*MINUTE),0)==16*MINUTE,"one cut of four minutes gives sixteen")
	var tight: Array=Session.adapted(need,0,[],5*MINUTE)
	check(total(tight,0)<=5*MINUTE and tight.all(func(part): return part>0),"without enough cuts every step is shorter and none is lost: "+str(tight))

func cores(game) -> void:
	for index in Session.PREPARED.size():
		var lines: Array=Ui.core(Session.prepared(index))
		check(lines[0]=="The main point: "+str(Session.prepared(index).objectives[0]),"a prepared session marks its main point: "+str(lines))
	var Lessons=load("res://game/ui/lesson_list.gd")
	var safe: int=0
	for module in Lessons.lessons():
		var lines: Array=Ui.core(Session.of_module(module,Lessons.short_title(module),"en"))
		var wanted: bool=Lessons.TOPICS[Lessons.topic(module.method_id)][0]=="Safety"
		safe+=int(wanted)
		check(lines[0].length()>20 and (lines.size()==2)==wanted,"%s keeps its safety part: %s" % [module.id,lines])
	check(safe>0,"there are safety lessons")
	for case in game.casual_mode.built_in_cases():
		var scenario: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/%s.json" % case[1]))
		check((Ui.core(Session.of_case(case[1],case[0],scenario,[case[2]],30)).size()==2)==(scenario.has("hazards") or scenario.has("safety_incidents")),case[1]+" keeps its safety part")

func open(game) -> ConfirmationDialog:
	var node=game.get_node(Ui.NODE)
	node.time_plan.pressed.emit()
	await settle()
	return node.get_node("TimePlan")

func use(dialog: ConfirmationDialog) -> void:
	dialog.confirmed.emit()
	await settle()

## Twenty minutes planned, and after the first step the group has to be out in ten.
func late(game) -> void:
	check(Ui.start(game,Session.prepared(0)).is_empty(),"the session starts")
	await settle()
	var node=game.get_node(Ui.NODE)
	node.set_process(false)
	node.advance(node.step_left)
	check(node.step==1 and node.left_msec==17*MINUTE,"seventeen minutes for four steps")
	var dialog: ConfirmationDialog=await open(game)
	check(dialog.find_children("Offer_*","",true,false).is_empty() and words(dialog).contains("The plan fits the time.") and words(dialog).contains("Compare · 3 min · Core of the session") and words(dialog).contains("Run · 7 min · May be shortened"),"the core is marked before anything is changed: "+words(dialog))
	dialog.find_child("Minutes",true,false).value=10
	await settle()
	var cuts: Array=dialog.find_child("Steps",true,false).get_children().filter(func(child): return child is CheckBox)
	check(cuts.size()==2 and cuts.all(func(box): return box.button_pressed) and cuts[0].text.begins_with("-4 min: Stop at the first surprise."),"the cuts are ticked: "+words(dialog))
	check(words(dialog).contains("The plan fits the time."),"seven minutes of cuts are enough: "+words(dialog))
	cuts[1].button_pressed=false
	check(words(dialog).contains("The plan is 3 min too long."),"the trainer sees what a cut is worth: "+words(dialog))
	cuts[1].button_pressed=true
	await use(dialog)
	check(node.left_msec==10*MINUTE and node.clock.text.contains("10:00 left") and node.task.text.contains("Run · 03:"),"the clock follows: %s | %s" % [node.clock.text,node.task.text])
	check(node.share(2)==3*MINUTE and node.share(4)==3*MINUTE and node.share(3)==MINUTE and node.step_left+node.share(2)+node.share(3)+node.share(4)==node.left_msec,"comparing and discussing keep their time: %s" % [node.shares])
	for step in 3: node.advance(node.step_left)
	check(node.step==4 and node.step_left==3*MINUTE and node.left_msec==3*MINUTE,"the discussion still gets its three minutes")
	node.advance(node.left_msec)
	check(node.expired and node.time_plan.disabled,"the session ends when the plan ends")
	var saved: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("user://workshop-result-%s.json" % Session.code(node.pack)))
	check(saved.changed_minutes==-7,"the result says that this team had less time")

## A team that finishes early fills the time it saved, and the session does not get longer.
func early(game) -> void:
	Ui.start(game,Session.prepared(0))
	await settle()
	var node=game.get_node(Ui.NODE)
	node.set_process(false)
	node.next_step.pressed.emit()
	node.advance(MINUTE)
	node.next_step.pressed.emit()
	var left: int=node.left_msec
	var dialog: ConfirmationDialog=await open(game)
	var ticked: Array=dialog.find_child("Steps",true,false).get_children().filter(func(child): return child is CheckBox and child.button_pressed)
	check(ticked.size()>1 and ticked.all(func(box): return box.text.begins_with("+")),"nine minutes saved offer something to add: "+words(dialog))
	check(ticked.any(func(box): return box.text=="+3 min: Everybody writes one line before anybody speaks."),"the discussion gets more first")
	await use(dialog)
	check(node.left_msec==left and node.share(4)==6*MINUTE,"the session is as long as before, and the discussion is longer: %s" % [node.shares])
	dialog=await open(game)
	dialog.find_child("Minutes",true,false).get_line_edit().text="30"
	await use(dialog)
	check(node.left_msec==30*MINUTE,"minutes that are typed count without Enter")
	node.confirm_end()
	var asked: ConfirmationDialog=node.get_children().filter(func(child): return child is ConfirmationDialog)[-1]
	asked.hide()
	asked.confirmed.emit()
	await settle()
	game.debrief_board.hide()

func sizes(game) -> void:
	Ui.start(game,Session.of_module(load("res://game/ui/lesson_list.gd").lessons()[0],"A lesson","en"))
	await settle()
	var node=game.get_node(Ui.NODE)
	for size in [Vector2i(1440,900),Vector2i(960,600),Vector2i(1920,1080)]:
		for locale in ["en","es"]:
			root.size=size
			L.select_locale(locale)
			node.show_clock()
			await settle()
			var screen: Rect2=Rect2(Vector2.ZERO,game.get_viewport().get_visible_rect().size)
			check(screen.encloses(node.panel.get_global_rect()),"the session bar fits %s %s: %s" % [size,locale,node.panel.get_global_rect()])
			var dialog: ConfirmationDialog=await open(game)
			dialog.find_child("Minutes",true,false).value=5
			await settle()
			check(screen.encloses(Rect2(dialog.position,dialog.size)),"the plan fits %s %s: %s %s" % [size,locale,dialog.position,dialog.size])
			if locale=="es": check(words(dialog).contains("Parar en la primera sorpresa.") and not words(dialog).contains("The "),"the plan is in Spanish: "+words(dialog))
			dialog.free()
	L.select_locale("en")
