extends "res://tests/test_case.gd"
## ACC-3061 (#1300): in a normal game the manager presses K, types an action's name in English or Spanish,
## reads its cost and any refusal, and choosing it opens the desk on that action without running it.
const L=preload("res://game/ui/localization.gd")
const ActionSearch=preload("res://game/ui/action_search.gd")

func key(code: int) -> void:
	for pressed in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=pressed
		root.push_input(event)

func dialog(game) -> AcceptDialog:
	for found in game.find_children("*","AcceptDialog",true,false):
		if found.visible and not found.is_queued_for_deletion(): return found
	return null

func texts(box: Node) -> String:
	var out: PackedStringArray=[]
	for node in box.find_children("*","Control",true,false):
		if (node is Label or node is Button) and not node.is_queued_for_deletion(): out.append(node.text)
	return "\n".join(out)

func settle() -> void:
	for frame in 3: await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.model.start_business(1,1,true)
	if game.shell.is_open(): game.shell.enter_session()
	game.refresh()
	root.gui_release_focus()
	key(KEY_K)
	await settle()
	var found: AcceptDialog=dialog(game)
	check(found!=null,"pressing K opens the action search")
	if found!=null:
		var field: LineEdit=found.find_children("*","LineEdit",true,false)[0]
		check(found.gui_get_focus_owner()==field,"the cursor is in the search box")
		check(ActionSearch.matching(ActionSearch.index(game),"count stock").size()==1,"'count' finds the stock count")
		check(ActionSearch.matching(ActionSearch.index(game),"overtime").any(func(row): return "Approve overtime" in row.caption),"'overtime' finds the overtime approval")
		field.text="purchasing backup"
		field.text_changed.emit(field.text)
		await settle()
		var shown: String=texts(found)
		check("Set purchasing backup" in shown and "the backup buys" in shown,"a match shows its cost")
		var rows: Array=ActionSearch.matching(ActionSearch.index(game),"purchasing backup")
		check(rows.size()==1 and not rows[0].why.is_empty() and "Not now: "+rows[0].why in shown,"an unavailable action shows the desk's reason")
		var cash: int=game.model.s.cash
		field.text_submitted.emit(field.text)
		await settle()
		check(game.business_panel.visible and root.gui_get_focus_owner()==rows[0].button and game.model.s.cash==cash,"Enter opens the desk on that action and runs nothing")
	var english_rows: int=ActionSearch.index(game).size()
	L.select_locale("es")
	check(ActionSearch.index(game).size()==english_rows,"Spanish search offers every action English does: %d of %d" % [ActionSearch.index(game).size(),english_rows])
	var spanish: Array=ActionSearch.matching(ActionSearch.index(game),"suplente")
	check(spanish.size()>=1 and spanish[0].caption=="Asignar suplente de compras","Spanish words match Spanish captions")
	check(ActionSearch.matching(ActionSearch.index(game),"horas extra").size()>=1 and ActionSearch.matching(ActionSearch.index(game),"contar").size()>=1,"'contar' and 'horas extra' match")
	check(spanish.size()>=1 and not spanish[0].why.is_empty() and spanish[0].why!="Appoint a dispatch lead first.","the reason reads in Spanish")
	check(ActionSearch.fold("Nómina")=="nomina","accents are not needed")
	check(ActionSearch.matching(ActionSearch.index(game),"zzzz").is_empty(),"nonsense matches nothing")
	L.select_locale("en")
	game.queue_free()
	await process_frame
	if failures.is_empty(): print("PASS: action search %d checks." % checks)
	quit(0 if failures.is_empty() else 1)
