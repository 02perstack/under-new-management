extends "res://tests/test_case.gd"
## #440: one delivery request from three levels (ACC-2995..3000). Runs the real simulation and the real dialog.

const Request=preload("res://game/sim/delivery_request.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	_sim()
	await _dialog()
	if failures.is_empty(): print("PASS: delivery request tests (%d checks)" % checks)
	quit(failures.size())

## Better or equal on every count the levels care about, and better on one.
func beats(a: Dictionary, b: Dictionary) -> bool:
	var gains: Array=[a.price-b.price,b.others_late-a.others_late,b.late_minutes-a.late_minutes,b.cost-a.cost,
		a.price_percent-b.price_percent,int(a.kept)-int(b.kept)]
	return gains.all(func(x): return x>=0) and gains.any(func(x): return x>0)

## The values of `key` that reach at least one result no other run in the same situation beats.
func defensible(key: String, values: Array, fixed: Dictionary) -> Array:
	var runs: Array=[]
	for floor in Request.FLOORS:
		for measure in Request.MEASURES:
			for commit in Request.DATES:
				var c:={"floor":floor,"measure":measure,"commit":commit}
				if fixed.keys().all(func(k): return c[k]==fixed[k]): runs.append([c,Request.outcome(c)])
	var best: Array=runs.filter(func(r): return not runs.any(func(other): return beats(other[1],r[1])))
	return values.filter(func(value): return best.any(func(r): return r[0][key]==value))

func _sim() -> void:
	check(defensible("floor",Request.FLOORS,{}).size()==2,"both floor priorities are defensible for the supervisor")
	for floor in Request.FLOORS:
		var kept:=defensible("measure",Request.MEASURES,{"floor":floor})
		check(kept.size()>=2,"plant manager has two defensible measures after %s: %s" % [floor,kept])
	var dates:=defensible("commit",Request.DATES,{"floor":"Due date","measure":"train"})
	check(dates.size()>=2,"chief executive has two defensible dates: %s" % [dates])
	# Existence only: elsewhere the decisions below leave one date that is best. Pinned so the claim stays true.
	var open: Array=[]
	for floor in Request.FLOORS:
		for measure in Request.MEASURES:
			if defensible("commit",Request.DATES,{"floor":floor,"measure":measure}).size()>1: open.append([floor,measure])
	check(open==[["Due date","train"],["High value","none"]],"the date stays a real trade-off after: %s" % [open])
	var due:=Request.outcome({"floor":"Due date","measure":"train","commit":130})
	var high:=Request.outcome({"floor":"High value","measure":"train","commit":130})
	check(due.trained=="Jules" and high.trained=="Mara","the supervisor's priority decides who the plant manager can train")
	var missed:=Request.outcome({"floor":"Due date","measure":"none","commit":130})
	check(not missed.kept and missed.price==Request.PRICE[Request.BOOKED] and missed.money<due.money+300,
		"a missed early date earns only the booked price")
	check(due.kept and due.price==Request.PRICE[130] and missed.price_percent<due.price_percent,"a kept early date earns the premium and keeps standing")
	check(Request.outcome({"floor":"Due date","measure":"train","commit":200}).rails!=due.rails,"the agreed date changes what the floor does")
	check(Request.outcome({"floor":"Due date","measure":"train","commit":130})==due,"the same decisions give the same result")

func _press(root_node: Node, text: String) -> bool:
	for button in root_node.find_children("*","Button",true,false):
		if button.text==text:
			button.pressed.emit()
			return true
	return false

func _text(dialog: Node) -> String:
	var lines: Array=[]
	for label in dialog.find_children("*","Label",true,false): lines.append(label.text)
	return "\n".join(lines)

func _dialog() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var before: int=game.model.s.hash()
	game.shell.open_door("Train others")
	await process_frame
	check(root.find_children("*","Button",true,false).any(func(button): return button.is_visible_in_tree() and (button.text+button.accessibility_name).contains("One request, three levels")),"Train others offers the request by name")
	load("res://game/ui/delivery_request_ui.gd").open(game)
	await process_frame
	var dialog=root.find_child("DeliveryRequest",true,false)
	check(dialog!=null,"the request opens")
	if dialog==null: return
	var first:=_text(dialog)
	check(first.contains("Forecast") and not first.contains("$"),"the supervisor sees forecasts and no money")
	var picker: OptionButton=dialog.find_child("Advice",true,false)
	picker.item_selected.emit(1)
	check(_press(dialog,"Floor works earliest promise first"),"supervisor decides")
	var second:=_text(dialog)
	check(second.contains("advised minute 150") and second.contains("Jules is free") and second.contains("ready at minute 125") and dialog.find_children("*","GridContainer",true,false).size()==1 and not second.contains("Cash and money"),"the plant manager sees what the supervisor did and no cash")
	check(_press(dialog,"Cross-train the free cutter ($300)"),"plant manager decides")
	var third:=_text(dialog)
	check(third.contains("supervisor minute 150") and third.contains("$2,350") and third.contains("Cash and money"),"the chief executive sees advice and money")
	check(_press(dialog,"Accept minute 130"),"chief executive decides")
	var end:=_text(dialog)
	check(end.contains("Jules went on the course") and end.contains("minute 125 for minute 130, kept") and end.contains("What you chose") and end.contains("At work:"),"the result traces back to the decisions")
	check(_press(dialog,"Start again from the supervisor") and _text(dialog).contains("Level 1 of 3"),"the case can be replayed")
	check(game.model.s.hash()==before,"the player's business is untouched")
	L.install()
	L.select_locale("es")
	dialog._show() # redraw in Spanish
	for step in [L.t("Floor works %s") % L.t("earliest promise first"),L.t("Change nothing"),L.t("Accept minute 130")]:
		var shown:=_text(dialog)
		check(not shown.contains("minute ") and not shown.contains("Forecast") and not shown.contains("orders"),"Spanish level shows no English: "+shown.left(60))
		_press(dialog,step)
	var spanish:=_text(dialog)
	check(spanish.contains("Recelo") and not spanish.contains("minute ") and not spanish.contains("Wary"),"the Spanish result, including the clinic's memory, has no English")
	L.select_locale("en")
	game.queue_free()
