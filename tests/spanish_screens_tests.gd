extends "res://tests/test_case.gd"

## ACC-3681 (#1004): with Spanish chosen, no main page shows a line of English. It opens every page that needs no
## selection, reads what the player would see, and fails on a line with English function words in it.
const FieldGuide=preload("res://game/ui/field_guide.gd")
const L=preload("res://game/ui/localization.gd")
const ENGLISH=["the","of","and","is","are","with","for","this","that","not","your","you","from","when","before","after","each","order","orders","shift","open","close","back","review","none","yet","machine","worker","cost","customer","due","waiting","ready","at","by","to","add","set","show","choose","select","start","stop","save","load","new","all","units","minutes","stock","quality","work","in","or","has","have","was","were","will","can","cannot","need","needs","it","its","planned","held","closed"]
## Names that stay as they are: the game's title and its customers.
const NAMES=["Under New Management:","A Matter of Process","10 ft 6 in","Northline Service","Cedar Works"]
## Words of four letters or more that both languages spell alike, and names of things.
const ALIKE=["audio","home","delete","bracketleft","bracketright","roles","gemba","kaizen","kanban","heijunka","poka","yoke","normal","english","espa"] # "espa": the scan stops at the ñ of Español
var people: Array=[]
## Pages that need a selection or a running event first: extra() opens each one with it.
const SKIP=["open_landing","open_problem_report","open_workplace_import","open_workshop_library","show_overhaul","show_recurring","show_replacement","show_gemba","show_inherited","show_kaizen","show_five_s","open_casual_orders","show_receiving","show_move","open_receipt_check"]

var game
var word:=RegEx.create_from_string("[A-Za-z']+")
var seen: Dictionary={}
var digits:=RegEx.create_from_string("[0-9][0-9.,:]*")
## True on the second walk, in English, which only collects what each line says.
var gather: bool=false
var english_lines: Dictionary={}

func read(node: Node, out: Array) -> void:
	# A page's text can be folded behind a button in a narrow window; it is still the page's text.
	if (node is CanvasItem or node is CanvasLayer or node is Window) and not node.visible and node.name!="SelectedItem": return
	if node.name=="ScenarioJSON": return # a data file, not a text for the player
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
			if gather:
				english_lines[digits.sub(line,"#",true)]=true
				continue
			if line in seen: continue
			seen[line]=where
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

func open(page: String, action: Callable) -> void:
	for dialog in root.find_children("*","AcceptDialog",true,false): dialog.hide()
	action.call()
	for frame in 2: await process_frame
	scan(page)
	for dialog in root.find_children("*","AcceptDialog",true,false): dialog.hide()

## Opens a page, then takes its first choice again and again, so its later states are read too.
func open_steps(page: String, action: Callable, steps: Array) -> void:
	await open(page,action)
	for step in steps:
		step.call()
		await open(page,action)

func run_to(minute: int) -> void:
	while int(game.model.s.minute)<minute: game.model.tick()

func know_people() -> void:
	for worker in game.model.s.workers: people.append(worker.name)

func workshop(file: String) -> void:
	check(game.start_workplace_case(FileAccess.get_file_as_string("res://Training/"+file)).is_empty(),file+" starts")
	know_people()
	await process_frame

## The site designer after a test, and every window that can be opened from there.
func designer() -> void:
	game.reduced_motion=true
	game.casual_mode.open_site_setup()
	for frame in 2: await process_frame
	var editor=root.find_children("SiteEditor","",true,false).filter(func(node): return node.is_visible_in_tree())[0]
	know_plan(editor)
	editor.test_button.pressed.emit()
	for frame in 2: await process_frame
	scan("the tested layout")
	for button in editor.test.find_children("Open*","Button",true,false):
		button.pressed.emit()
		for frame in 2: await process_frame
		scan("the window "+button.name)
		editor.get_child(-1).confirmed.emit()
	for dialog in root.find_children("*","AcceptDialog",true,false): dialog.hide()
	await process_frame

func know_plan(editor) -> void:
	for worker in JSON.parse_string(editor.source.text).workers: people.append(worker.name)

## The pages of SKIP, each with the case, machine or delivery it is about.
func extra() -> void:
	var desk=game.operations_desk
	await open("the landing page",game.shell.open_landing)
	game.shell.enter_session()
	await open("the problem report",game.shell.open_problem_report)
	for page in ["open_workplace_import","open_site_setup","open_workshop_library"]: await open(page,Callable(game.casual_mode,page))
	await designer()
	game.casual_mode.open_workshop_library()
	var picker: ItemList=root.find_child("CasePicker",true,false)
	for row in picker.item_count:
		picker.item_selected.emit(row)
		scan("the workshop library")
	for dialog in root.find_children("*","AcceptDialog",true,false): dialog.hide()
	for challenge in ["First Workshop","Packaging Changeover"]:
		game.start_casual_factory(challenge)
		know_people()
		await open("open_casual_orders",game.casual_mode.open_casual_orders)
	await workshop("method-go-and-see.json")
	desk.move_offer=str(desk.Sites.offers(game.model.s)[0].id)
	await open("show_move",desk.show_move)
	await workshop("mature-workshop.json")
	var at: int=0
	desk.Maintenance.configure(game.model,{})
	await open("show_replacement",func(): desk.show_replacement(at))
	await open("show_overhaul",func(): desk.show_overhaul(at))
	for repeat in 2:
		desk.Maintenance.open_order(game.model,at,"breakdown").state="closed"
	check(desk.Maintenance.recurring(game.model,at),"the machine has a repeat failure")
	await open("show_recurring",func(): desk.show_recurring(at))
	await workshop("method-go-and-see.json")
	var gemba=desk.Gemba
	await open_steps("show_gemba",desk.show_gemba,[func(): gemba.start(game.model),func(): run_to(30),func(): for place in ["order","dock","machine"]: gemba.observe(game.model,place),
		func(): for prompt in gemba.data().prompts: gemba.ask(game.model,prompt.id),func(): gemba.hypothesise(game.model,gemba.data().hypotheses[0].id),func(): gemba.verify(game.model),
		func(): gemba.agree(game.model,gemba.data().actions[0].id,desk.owner_name(),60),func(): run_to(95),func(): gemba.revisit(game.model)])
	await workshop("inherited-opening.json")
	await open_steps("show_inherited",desk.show_inherited,[func(): desk.Inherited.inspect(game.model),func(): desk.Inherited.remove(game.model)])
	await workshop("method-the-kaizen-event.json")
	var kaizen=desk.Kaizen
	await open_steps("show_kaizen",desk.show_kaizen,[func(): kaizen.join(game.model,0),func(): kaizen.join(game.model,1),func(): kaizen.open(game.model),
		func(): kaizen.observe(game.model,kaizen.area(game.model).items[0].id),func(): kaizen.plan(game.model,kaizen.area(game.model).items[0].id,"set",2),func(): kaizen.trial(game.model),
		func(): kaizen.standardise(game.model,desk.owner_name()),func(): kaizen.report_out(game.model),func(): run_to(481),func(): kaizen.follow_up(game.model)])
	await workshop("method-the-bench-that-eats-minutes.json")
	var five=game.model.FiveS
	var area: Dictionary=game.model.s[five.KEY].areas[0]
	game.production_surface.open(0)
	await open_steps("show_five_s",game.production_surface.show_five_s,[func(): five.sort(game.model,area.id,area.items[0].id),func(): five.shine(game.model,area.id),func(): five.audit(game.model,area.id)])
	await workshop("short-delivery.json")
	await open("show_receiving",game.report_dialogs.show_receiving)
	for minute in 200:
		if game.model.Receiving.ready(game.model.s.supply.receiving.dock,game.model.s.minute): break
		game.model.tick()
	await open("show_receiving",game.report_dialogs.show_receiving)
	await open("open_receipt_check",game.report_dialogs.open_receipt_check)
	check(root.find_children("*","ConfirmationDialog",true,false).any(func(dialog): return dialog.title=="Check in shipment"),"the receipt check opened")
	game.model.check_in_delivery(1,1)
	await open("show_receiving",game.report_dialogs.show_receiving)

## The shift plan and the experiment desk with everything it opens and says. A trial needs a baseline and room to run.
func planning() -> void:
	game.shell.launch(1,false)
	for frame in 3: await process_frame
	while int(game.model.s.minute)<60: game.model.tick()
	game.refresh()
	var plan=root.find_children("*","AcceptDialog",true,false).filter(func(dialog): return dialog.get_script()!=null and dialog.get_script().resource_path.ends_with("shift_plan_ui.gd"))[0]
	await open("the shift plan",plan.open_plan)
	plan.pickers[0].select(1)
	plan.shift_change.value=5
	await open("the saved shift plan",plan.save_plan)
	var desk=game.experiment_ui
	game.ghost=null
	for refused in ["open_experiment","run_experiment","record_experiment_decision","export_comparison","export_readable_comparison","open_tooling_project"]:
		await open("%s, refused" % refused,Callable(desk,refused))
	game.fork_baseline(true)
	game.experiment_name.text=""
	for save in [true,false]:
		await open("no factory comparison",func(): desk.open_factory_variants(save))
		await open("no trial setup",func(): desk.open_trial_setups(save))
	await open("the experiment desk",desk.open_experiment)
	check(game.experiment_limits.rush_orders.get_line_edit().text.ends_with(L.t("orders")),"the rush order field counts in the chosen language")
	game.experiment_name.text="Mara"
	for save in [true,false]:
		await open("factory comparisons",func(): desk.open_factory_variants(save))
		await open("trial setups",func(): desk.open_trial_setups(save))
	await open("the comparison replay",desk.open_comparison_import)
	desk.GhostPlanCompare.open(game)
	var compare=root.find_children("*","AcceptDialog",true,false).filter(func(dialog): return dialog.get_script()==desk.GhostPlanCompare)[0]
	await compare.run_comparison(game.ghost,compare.candidates,5)
	scan("the plan comparison")
	compare.confirm_adoption()
	scan("the plan adoption")
	for dialog in root.find_children("*","AcceptDialog",true,false): dialog.hide()
	game.experiment_name.text=""
	for key in game.experiment_limits: game.experiment_limits[key].value=3
	game.experiment_minutes.value=20
	await desk.run_experiment()
	await open("the trial report",func(): pass)
	await open("the trial decision",desk.record_experiment_decision)
	game.selected_station=0
	game.model.s.stations[0].changeover_observation={"count":2,"minutes":16}
	await open("the tooling project",desk.open_tooling_project)
	game.report_panel.hide()

func play(minute: int, sandbox: bool) -> void:
	game.shell.launch(1,sandbox)
	for frame in 3: await process_frame
	while int(game.model.s.minute)<minute: game.model.tick()
	game.refresh()
	await process_frame
	scan("the floor")

## #1004: a line that reads the same in both languages is untranslated, however few English words it holds. Only
## names, and words that are spelled alike, may repeat.
func unchanged(line: String) -> Array:
	if not digits.sub(line,"#",true) in english_lines: return []
	for name in NAMES+people+[str(ProjectSettings.get_setting("application/config/version",""))]: line=line.replace(name,"")
	return word.search_all(line).map(func(found): return found.get_string()).filter(func(found): return found.length()>=4 and not found.to_lower() in ALIKE)

func walk() -> void:
	L.select_locale("en") # pages built before the language is chosen start from the same text both times
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 4: await process_frame
	if not gather: L.select_locale("es")
	for door in game.shell.DOORS:
		game.shell.open_door(door[0])
		await process_frame
		scan("the "+door[0]+" door")
	await pages(game.shell,"shell")
	await play(90,true)
	await pages(game.finance_surface,"finance")
	await pages(game.finance_surface.guard(),"cash guard")
	await pages(game.production_surface,"production")
	game.help_panel.show()
	await process_frame
	for page in FieldGuide.PAGES.size():
		scan("the field guide")
		if page<FieldGuide.PAGES.size()-1: game.help_panel.find_child("GuidePages",true,false).get_child(1).pressed.emit()
	game.help_panel.hide()
	game.open_save_panel(false)
	await process_frame
	scan("the save panel")
	game.save_panel.hide()
	game.save_game(0,"")
	game.shell.open_load()
	await process_frame
	scan("the load page")
	game.shell.enter_session()
	await play(220,false)
	await pages(game.operations_desk,"operations")
	await pages(game.report_dialogs,"report")
	await play(220,false)
	await pages(game,"main")
	know_people()
	await planning()
	await extra()
	game.queue_free()
	await process_frame

func run() -> void:
	check(english("Choose the machine first.") and not english("Elige primero la máquina."),"the check tells the two languages apart")
	await walk()
	gather=true
	await walk()
	for line in seen:
		var left: Array=unchanged(line)
		check(left.is_empty(),"%s is the same in English: %s (%s)" % [seen[line],line.left(170)," ".join(left)])
	check(seen.size()>1100,"the pages were read: %d lines" % seen.size())
	L.select_locale("en")
	if failures.is_empty(): print("PASS: ACC-3681 Spanish screens, %d lines read." % seen.size())
	quit(0 if failures.is_empty() else 1)
