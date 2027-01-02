extends "res://tests/test_case.gd"
## ACC-6874 (#1700): odd parts judged by what their sums do; several unlike sets work, the obvious one fails, and an answer passes on as text.
const Ui=preload("res://game/ui/odd_parts_ui.gd")
const Odd=preload("res://game/sim/odd_parts.gd")
const BarrierReport=preload("res://game/ui/barrier_report.gd")
const L=preload("res://game/ui/localization.gd")
const Shell=preload("res://game/ui/shell.gd")

var game
var copied: Array=[]

func settle() -> void:
	for frame in 3: await process_frame

func control(node_name: String) -> Control:
	for b in game.report_links.get_children()+[game.session_panels.primary_action]: if b!=null and b.name==node_name and not b.is_queued_for_deletion(): return b
	return null

func press(node_name: String) -> void:
	var button: Button=control(node_name)
	check(button!=null,"the page offers "+node_name)
	if button!=null: button.pressed.emit()
	await settle()

func run() -> void:
	L.install()
	L.select_locale("en")
	sums()
	codes()
	var clipboard: Callable=BarrierReport.copy
	BarrierReport.copy=func(text: String): copied.append(text)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	await screen()
	BarrierReport.copy=clipboard
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: %d odd parts checks: answers are judged by what they do and pass on as text." % checks)
	quit(0 if failures.is_empty() else 1)

## By hand, part numbers as shown: tube+carpet 3-1=2 for 3; brick+sock+pump 3-2=1 for 6; bungee+pump+carpet 5-3=2 for 8; tube+strut 5-3=2 for 8.
func sums() -> void:
	for pair in [[[0,4],3,3,1],[[1,2,3],6,3,2],[[5,3,4],8,5,3],[[0,7],8,5,3]]:
		var got: Dictionary=Odd.judge(pair[0])
		check(got.fails.is_empty() and got.price==pair[1] and got.pull==pair[2] and got.drag==pair[3],"%s works: %s" % [pair[0],got])
	for obvious in [[6],[5]]: check(Odd.judge(obvious).fails==["slam"],"the strongest pull alone slams")
	check(Odd.judge([7]).fails==["short","stuck"],"the strut alone holds the door open")
	check(Odd.judge([1]).fails==["short"],"a brick alone does not latch")
	check(Odd.judge([5,7,3]).fails==["dear"],"cord, strut and pump close well but cost too much")
	check(Odd.judge([]).fails==["short","stuck"],"nothing does nothing")

func codes() -> void:
	check(Odd.code([4,0])=="DOOR:1,5" and Odd.read(" door: 5,1 ")==[0,4],"a code goes out and comes back")
	for bad in ["","1,5","DOOR:","DOOR:0","DOOR:9","DOOR:1,1","DOOR:1,x","DOOR:-1","DOOR:1.5","DOOR:1,,2","DOOR:01","DOOR:"+"1,".repeat(100)]:
		check(Odd.read(bad)==[],"refused: "+bad.left(20))

func screen() -> void:
	root.size=Vector2i(1440,900)
	await settle()
	game.shell.open_door("Learn")
	await settle()
	var cards: Array=game.shell.menu_box.get_children().filter(func(b): return b is Button and b.text.begins_with("A door and odd parts"))
	check(cards.size()==1,"the Learn page has the door")
	if cards.is_empty(): return
	cards[0].pressed.emit()
	await settle()
	var save: String=var_to_str(game.model.s)
	check(game.report_text.text.contains("Not reviewed") and game.report_text.text.contains("Nothing is on the door"),"it starts bare")
	await press("Part_7")
	check(game.report_text.text.contains("slams") and control("Copy")==null and control("Part_7").has_focus(),"the spring slams, and a failure is not offered for sharing")
	await press("Part_7")
	await press("Part_1")
	await press("Part_5")
	check(game.report_text.text.contains("It works") and game.report_text.text.contains("DOOR:1,5"),"the tube and the carpet work: "+game.report_text.text)
	await press("Copy")
	check(copied==["DOOR:1,5"],"copied: "+str(copied))
	Ui.show(game)
	await settle()
	(control("SharedAnswer") as LineEdit).text="DOOR:2,3,4"
	await press("TryShared")
	check(game.report_text.text.contains("It works") and control("Part_4").text.begins_with("Take off"),"a typed answer is tried")
	(control("SharedAnswer") as LineEdit).text="[img]res://x[/img]"
	await press("TryShared")
	check(game.report_text.text.contains("not an answer text") and not game.report_text.text.contains("[img]") and game.report_text.text.contains("DOOR:2,3,4"),"a wrong text changes nothing and is not echoed")
	check(var_to_str(game.model.s)==save,"nothing is saved in the factory")
	for size in [Vector2i(844,390),Vector2i(800,600)]:
		root.size=size
		game.shell.settings.set_value("accessibility","menu_text_size",Shell.MENU_TEXT_SIZES.max())
		game.shell.apply_settings()
		L.select_locale("es")
		Ui.show(game,[0,4])
		await settle()
		for id in ["Part_1","Part_8","Copy","SharedAnswer","TryShared"]:
			control(id).grab_focus()
			await settle()
			check(control(id).has_focus() and Rect2(Vector2.ZERO,root.get_visible_rect().size).encloses(control(id).get_global_rect()),"%s can be reached in large Spanish text at %s" % [id,size])
	check(game.report_text.text.contains("Funciona"),"in Spanish too")
	L.select_locale("en")
