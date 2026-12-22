extends "res://tests/test_case.gd"

## ACC-3681 (#1004): with Spanish chosen, no main page shows a line of English. It opens every page that needs no
## selection, reads what the player would see, and fails on a line with English function words in it.
const L=preload("res://game/ui/localization.gd")
const ENGLISH=["the","of","and","is","are","with","for","this","that","not","your","you","from","when","before","after","each","order","orders","shift","open","close","back","review","none","yet","machine","worker","cost","customer","due","waiting","ready","at","by","to","add","set","show","choose","select","start","stop","save","load","new","all","units","minutes","stock","quality","work","in","or","has","have","was","were","will","can","cannot","need","needs","it","its","planned","held","closed"]
## Names that stay as they are: the game's title.
const NAMES=["Under New Management:","A Matter of Process","10 ft 6 in"]
## Pages that open a file dialog or a browser, or that only open once their event is running.
const SKIP=["open_landing","open_problem_report","open_workplace_import","open_workshop_library","show_overhaul","show_recurring","show_replacement","show_gemba","show_inherited","show_kaizen","show_five_s","open_casual_orders","show_receiving","show_move","open_receipt_check"]

var game
var word:=RegEx.create_from_string("[A-Za-z']+")
var seen: Dictionary={}

func read(node: Node, out: Array) -> void:
	if (node is CanvasItem and not node.is_visible_in_tree()) or (node is Window and not node.visible): return
	for key in ["text","tooltip_text","placeholder_text","title","dialog_text"]:
		var value=node.get(key)
		if value is String and not value.is_empty(): out.append(node.atr(value))
	if node is OptionButton:
		for index in node.item_count: out.append(node.atr(node.get_item_text(index)))
	if node is TabContainer:
		for index in node.get_tab_count(): out.append(node.atr(node.get_tab_title(index)))
	for child in node.get_children(true): read(child,out)

func english(line: String) -> bool:
	for name in NAMES: line=line.replace(name,"")
	var words: Array=word.search_all(line).map(func(found): return found.get_string().to_lower())
	var hits: int=words.filter(func(found): return found in ENGLISH).size()
	return hits>=2 or (hits==1 and words.size()<=4)

func scan(where: String) -> void:
	var out: Array=[]
	read(root,out)
	for text in out:
		for line in str(text).split("\n"):
			if line in seen: continue
			seen[line]=true
			check(not english(line),"%s shows English: %s" % [where,line.left(170)])

func pages(owner: Object, name: String) -> void:
	for method in owner.get_script().get_script_method_list():
		var id: String=method.name
		if not (id.begins_with("show_") or id.begins_with("open_")) or id in SKIP or method.args.size()>method.default_args.size(): continue
		owner.call(id)
		await process_frame
		await process_frame
		scan("%s.%s" % [name,id])
		for dialog in root.find_children("*","AcceptDialog",true,false): dialog.hide()

func play(minute: int, sandbox: bool) -> void:
	game.shell.launch(1,sandbox)
	for frame in 3: await process_frame
	while int(game.model.s.minute)<minute: game.model.tick()
	game.refresh()
	await process_frame
	scan("the floor")

func run() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 4: await process_frame
	check(english("Choose the machine first.") and not english("Elige primero la máquina."),"the check tells the two languages apart")
	L.select_locale("es")
	for door in game.shell.DOORS:
		game.shell.open_door(door[0])
		await process_frame
		scan("the "+door[0]+" door")
	await pages(game.shell,"shell")
	await play(90,true)
	await pages(game.finance_surface,"finance")
	await pages(game.production_surface,"production")
	await play(220,false)
	await pages(game.operations_desk,"operations")
	await pages(game.report_dialogs,"report")
	await play(220,false)
	await pages(game,"main")
	check(seen.size()>1100,"the pages were read: %d lines" % seen.size())
	L.select_locale("en")
	if failures.is_empty(): print("PASS: ACC-3681 Spanish screens, %d lines read." % seen.size())
	quit(0 if failures.is_empty() else 1)
