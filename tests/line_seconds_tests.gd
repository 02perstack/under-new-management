extends "res://tests/test_case.gd"
## ACC-6872 (#1691): one line, one product; the cost per piece after each change, and a new press that wins only over a long run.
const Ui=preload("res://game/ui/line_seconds_ui.gd")
const Line=preload("res://game/sim/line_seconds.gd")
const L=preload("res://game/ui/localization.gd")
const Shell=preload("res://game/ui/shell.gd")

var game

func settle() -> void:
	for frame in 3: await process_frame

func link(node_name: String) -> Button:
	for b in game.report_links.get_children()+[game.session_panels.primary_action]: if b is Button and b.name==node_name and not b.is_queued_for_deletion(): return b
	return null

func press(node_name: String) -> void:
	var button: Button=link(node_name)
	check(button!=null,"the page offers "+node_name)
	if button!=null: button.pressed.emit()
	await settle()

func run() -> void:
	L.install()
	L.select_locale("en")
	sums()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	await screen()
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: %d line seconds checks: the cost per piece follows from the inputs." % checks)
	quit(0 if failures.is_empty() else 1)

## The second calculation: buy what is needed for the whole run, then divide all the money by the good pieces.
func tally(made: Array, volume: int) -> float:
	var price:=0.0
	var seconds:=30.0
	var scrap:=4.0
	for id in made:
		price+={"bin":200,"guide":6000,"fast":0,"press":120000}[id]
		seconds-={"bin":2,"guide":3,"fast":4,"press":12}[id]
		scrap+={"bin":0,"guide":-1,"fast":4,"press":-2}[id]
	var started: float=volume*100.0/(100.0-scrap)
	var wages: float=started*seconds/3600.0*30.0
	return (price+wages+started*0.60)/volume

func sums() -> void:
	var ids: Array=["bin","guide","fast","press"]
	for mask in 16:
		var made: Array=range(4).filter(func(i): return mask&(1<<i)).map(func(i): return ids[i])
		for volume in [20000,2000000]: check(absf(Line.cost(made,volume)-tally(made,volume))<1e-9,"both sums agree for %s over %d" % [made,volume])
	check(absf(Line.cost([],20000)-0.885417)<1e-6 and absf(Line.cost(["press"],2000000)-0.825306)<1e-6,"by hand: 0.85/0.96, and 0.75/0.98 plus 6 cents")
	var best: Array=[]
	for volume in Line.VOLUMES:
		var gains: Array=ids.map(func(id): return Line.cost([],volume)-Line.cost([id],volume))
		best.append(ids[gains.find(gains.max())])
	check(best==["bin","press"],"no single change is always best: "+str(best))
	check(Line.cost(["press"],20000)>Line.cost([],20000) and Line.cost(["press"],2000000)<Line.cost([],2000000),"the new press loses a short run and wins a long one")
	check(Line.VOLUMES.all(func(v): return Line.cost(["fast"],v)>Line.cost([],v)),"fewer seconds with more scrap costs more")

func screen() -> void:
	root.size=Vector2i(1440,900)
	await settle()
	game.shell.open_door("Learn")
	await settle()
	var cards: Array=game.shell.menu_box.get_children().filter(func(b): return b is Button and b.text.begins_with("Seconds out of a line"))
	check(cards.size()==1,"the Learn page has the line")
	if cards.is_empty(): return
	cards[0].pressed.emit()
	await settle()
	var save: String=var_to_str(game.model.s)
	check(game.report_text.text.contains("Not reviewed") and game.report_text.text.contains(Ui.costs([])) and Ui.costs([]).contains("88.5"),"it starts with the cost as it is: "+game.report_text.text)
	link("Change_press").grab_focus()
	await press("Change_press")
	check(link("Change_press").has_focus(),"the keys stay on the change")
	var after_press: String=Ui.costs(["press"])
	check(after_press.contains("676.5") and after_press.contains("82.5") and game.report_text.text.contains(after_press),"both runs after the press: "+after_press)
	await press("Change_bin")
	check(game.report_text.text.contains(after_press) and game.report_text.text.contains(Ui.costs(["press","bin"])),"the cost after each change stays listed")
	await press("Change_press")
	check(game.report_text.text.contains(Ui.costs(["bin"])) and not game.report_text.text.contains(after_press) and game.report_text.text.contains("%s spent" % L.money(200)) ,"a change can be taken back, and is not paid twice: "+game.report_text.text)
	check(var_to_str(game.model.s)==save,"nothing is saved in the factory")
	for size in [Vector2i(844,390),Vector2i(800,600)]:
		root.size=size
		game.shell.settings.set_value("accessibility","menu_text_size",Shell.MENU_TEXT_SIZES.max())
		game.shell.apply_settings()
		L.select_locale("es")
		Ui.show(game,["fast"])
		await settle()
		for id in ["bin","guide","fast","press"]:
			link("Change_"+id).grab_focus()
			await settle()
			check(link("Change_"+id).has_focus() and Rect2(Vector2.ZERO,root.get_visible_rect().size).encloses(link("Change_"+id).get_global_rect()),"%s can be reached in large Spanish text at %s" % [id,size])
	check(game.report_text.text.contains("Tal como está"),"in Spanish too")
	L.select_locale("en")
