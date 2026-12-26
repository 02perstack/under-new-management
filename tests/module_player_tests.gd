extends "res://tests/test_case.gd"
## ACC-1860, ACC-1861: the module player. The save section method_modules keeps small, validated attempt books; the player
## screen opens a module from the case files, takes the player's numbers, marks them, saves the evidence and shows the result.
const Model=preload("res://game/sim/simulation.gd")
const Modules=preload("res://game/sim/method_modules.gd")
const Module=preload("res://game/sim/method_module.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Save=preload("res://game/sim/save_validation.gd")
const Player=preload("res://game/ui/module_player.gd")
const CasesUi=preload("res://game/ui/method_cases_ui.gd")
const L=preload("res://game/ui/localization.gd")

func text_of(node: Node) -> String:
	return " ".join(node.find_children("*","Label",true,false).map(func(l): return l.text))

func find(node: Node, node_name: String) -> Node:
	return node.find_child(node_name,true,false)

## Every name and word in a scenario's data.
func data_words(value) -> Array:
	if value is String: return [value]
	var out: Array=[]
	if value is Dictionary:
		for key in value: out.append_array([str(key)]+data_words(value[key]))
	elif value is Array:
		for entry in value: out.append_array(data_words(entry))
	return out

## Every caption on the pages the shipped floor tasks send the player to.
func captions(game) -> Array:
	var menu: PopupMenu=game.game_menu.get_popup()
	var out: Array=range(menu.item_count).map(func(i): return menu.get_item_text(i))
	for button in [game.game_menu,game.orders_toggle,game.optional_toolbar[0],game.cap_button,game.policy_button]+game.business_panel.find_children("*","Button",true,false): out.append(L.t(button.text))
	for open_page in [game.inventory_surface.open_flow,game.inventory_surface.open_ledger,game.operations_desk.open_desk,game.operations_desk.show_performance,game.finance_surface.open_desk,game.finance_surface.show_daily,game.shift_rituals.show_handover,game.hud_panels.talk_to_worker.bind(0),func(): game.operations_desk.safety_management.open()]:
		open_page.call()
		for button in game.report_links.get_children(): out.append(button.text)
	return out

## ACC-4860: the names a floor task quotes: "Menu" in English, «Menú» in Spanish.
func quoted(text: String, pattern: String) -> Array:
	return RegEx.create_from_string(pattern).search_all(text).map(func(found): return found.get_string(1))

func floor_tasks(game) -> void:
	var told: Dictionary={} # name in English: its name in Spanish
	for id in Module.list():
		var m: Dictionary=Module.load_file(Module.DIR+id+".json").module
		if not m.has("floor_task"): continue
		var en: Array=quoted(m.floor_task.en,"\"([^\"]+)\"")
		var es: Array=quoted(m.floor_task.es,"«([^»]+)»")
		check(not en.is_empty() and en.size()==es.size(),"ACC-4860: %s names a button, and the same number in both languages" % id)
		for i in mini(en.size(),es.size()): told[en[i]]=es[i]
	check(told.size()>=8,"ACC-4860: floor tasks were found")
	var shown: Dictionary={"en":[],"es":[]}
	for start in [func(): game.start_workplace_case(FileAccess.get_file_as_string("res://Training/picking-shift.json")),func(): game.launch_business(1)]: # one keeps a stock ledger, the other has a finance desk
		start.call()
		for locale in shown:
			L.select_locale(locale)
			game.refresh()
			await process_frame
			shown[locale].append_array(captions(game))
	for pair in [["en",told.keys()],["es",told.values()]]:
		for name in pair[1]: check(shown[pair[0]].any(func(text): return text.begins_with(name)),"ACC-4860: no button on these pages is called \"%s\" (%s)" % [name,pair[0]])
	L.select_locale("en")
	game.refresh()

func run() -> void:
	L.install()
	L.select_locale("en")
	var m: Dictionary=Module.load_file(Module.DIR+"framework-example.json").module
	var model=Model.new()
	model.start_business(1)
	check(Modules.valid_state(model.s) and not model.s.has(Modules.KEY),"an old save with no section is valid and stays without one")
	# Marking and saving.
	var wrong: Dictionary=Modules.attempt(model,m,"s1",{"values":{"mtbf":300}},"en")
	var le2: Dictionary=Module.load_file(Module.DIR+"le2-eight-wastes.json").module
	var cells: Dictionary={}
	for k in le2.registers.walk.answer.cells: cells[k]=le2.registers.walk.answer.cells[k].accept[0]
	var full: Array=le2.registers.walk.answer.rank.accept[0]
	for slip in ["",cells.keys()[0]]: # one wrong entry, whether the rubric reads it or not, and there is no tick
		var state: Dictionary={"cells":cells.duplicate(),"order":full.duplicate()}
		state.cells.erase(slip)
		var other=Model.new()
		other.start_business(1)
		Modules.attempt(other,le2,"s1",{"state":state},"en")
		check(Modules.book(other,le2.id).attempts[0].metrics.all_right==(slip==""),"ACC-5724: the save knows whether all of a part is right: "+slip)
	check(wrong.metrics["misconception.average_failed_only"] and wrong.items[0].explain.contains("failed lives only"),"a known slip is named")
	var right: Dictionary=Modules.attempt(model,m,"s1",{"values":{"mtbf":900}},"en")
	check(right.metrics["ok.mtbf"] and model.s[Modules.KEY]["framework-example"].attempts.size()==2,"both attempts are saved")
	check(Modules.attempt(model,m,"nope",{},"en").has("error"),"an unknown scenario is refused")
	for i in 30: Modules.attempt(model,m,"s2",{"values":{"availability":0.5}},"en")
	var saved: Dictionary=model.s[Modules.KEY]["framework-example"]
	check(saved.attempts.size()==Modules.MAX_ATTEMPTS and Rubric.latest(saved).has("s1") and Rubric.latest(saved).has("s2"),"the book is capped, and the latest attempt of each scenario is kept")
	check(Rubric.first(saved).attempts[0].metrics["misconception.average_failed_only"],"ACC-4100: the first attempt of a scenario survives the cap")
	for id in Module.list(): check((Module.load_file(Module.DIR+id+".json").module.scenarios.size()+1)*2<=Modules.MAX_ATTEMPTS,"ACC-4100: the cap leaves room for the first and latest attempt of every scenario: "+id)
	check(JSON.stringify(model.s[Modules.KEY]).length()<2500,"the section is small: %d bytes" % JSON.stringify(model.s[Modules.KEY]).length())
	var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(restored) and Modules.valid_state(restored) and model.validate_state(),"the section survives a save round trip")
	for bad in [{"nope":{"attempts":[]}},{"framework-example":{"attempts":[{"n":1,"scenario":"zz","metrics":{},"minute":0}]}},{"framework-example":{"attempts":[{"n":1,"scenario":"s1","metrics":{"x":[1]},"minute":0}]}},{"framework-example":{"attempts":[]," extra":1}},"text"]:
		check(not Modules.valid_state({Modules.KEY:bad}),"crafted section refused: "+JSON.stringify(bad))
	# The screen: reachable from the case files, takes numbers, saves, shows feedback.
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	CasesUi.show_list(game)
	check(game.report_links.get_children().any(func(b): return b.text==L.t("Method modules")),"the case files link to the module list")
	Player.show_list(game)
	check(game.report_text.text.contains("Research-based, not reviewed by a qualified person") and game.report_links.get_children().size()>=Module.list().size()-1 and not game.report_links.get_children().any(func(b): return b.text.begins_with("FRAMEWORK EXAMPLE")) and not game.report_text.text.contains("FRAMEWORK EXAMPLE"),"the list shows the method modules with their label and not the framework example")
	var dialog: AcceptDialog=Player.open(game,"framework-example")
	await process_frame
	var box: LineEdit=find(dialog,"item_mtbf")
	check(box!=null and find(dialog,"CheckButton").custom_minimum_size.y>=44,"the calculation task has an entry box and a 44-pixel check button")
	var page: Node=box.get_parent().get_parent()
	check(find(dialog,"TaskRibbon").get_index()<find(dialog,"TaskCard").get_index() and find(dialog,"TaskCard").get_index()<find(dialog,"CheckButton").get_index(),"ACC-3746: the task leads, then its facts, then the work")
	check(find(dialog,"InstructorPack")==null,"ACC-5727: a learner is not offered the answers")
	check(dialog.title=="Framework example" or not dialog.title.contains("not reviewed"),"ACC-5720: the title carries no label: "+dialog.title)
	var tab: Button=find(dialog,"scenario_s1")
	var untried: Texture2D=tab.icon
	var wide: float=tab.get_combined_minimum_size().x
	for unread in ["8.000","three hundred"]: # refused with the right form; the attempt is not used up
		box.text=unread
		find(dialog,"CheckButton").pressed.emit()
		await process_frame
		check(find(dialog,"Refused")!=null and find(dialog,"Refused").text.contains("8,000" if unread=="8.000" else "12,345.5") and game.model.s.get(Modules.KEY,{}).get("framework-example",{}).get("attempts",[]).is_empty(),"an entry that cannot be read is not marked: "+unread)
	box.text="8,000"
	box.focus_exited.emit()
	check(box.text=="8000","the box shows what was read: "+box.text)
	box.text="300"
	find(dialog,"CheckButton").pressed.emit()
	await process_frame
	var text: String=" ".join(dialog.find_children("*","Label",true,false).map(func(l): return l.text))
	check(find(dialog,"Compare_calc")==null,"ACC-4100: one try has nothing to compare")
	check(find(dialog,"Weakest")==null and find(dialog,"Undone")!=null and find(dialog,"Practise").custom_minimum_size.y>=44,"ACC-4101 ACC-5724: a part that is not done comes first, with a practice button")
	check(text.contains("Still to do: ") and text.contains("0 of 1 correct") and text.contains("Needs another look") and text.contains("failed lives only"),"wrong work shows the explanation in words")
	check(text.contains(Module.scenario(m,"s1").task.items[0].label.en+": Needs another look") and not text.contains("mtbf: "),"the feedback names the question, not its data name")
	check(game.model.s[Modules.KEY]["framework-example"].attempts.size()==1,"the screen saves the attempt")
	for frame in 3: await process_frame
	var card: Control=find(dialog,"ResultCard")
	var pane: ScrollContainer=page.get_parent()
	check(find(dialog,"Feedback").get_child(0)==card and find(card,"ResultWord").text.begins_with("Not yet") and find(card,"NextPart")==null,"ACC-5721: one word for the result comes first, and a wrong part offers no way on")
	check(pane.get_global_rect().grow(1.0).encloses(card.get_global_rect()),"ACC-5721: the page scrolls to the result: %s in %s" % [card.get_global_rect(),pane.get_global_rect()])
	var tried: Texture2D=tab.icon
	check(tried!=untried and tab.accessibility_name.ends_with(": tried") and is_equal_approx(tab.get_combined_minimum_size().x,wide),"ACC-5724: a wrong part is marked as tried, not as right, and its tab keeps its width")
	check(find(dialog,"Slip")!=null and find(dialog,"Slip").text.begins_with("You may think: “"),"ACC-5723: a misconception is told as one")
	find(dialog,"item_mtbf").text="900"
	find(dialog,"CheckButton").pressed.emit()
	await process_frame
	text=" ".join(dialog.find_children("*","Label",true,false).map(func(l): return l.text))
	check(text.contains("1 of 1 correct") and text.contains("Your progress") and find(dialog,"Slip")==null and text.contains("Correct. Add all the hours"),"ACC-5723: right work gets its reason, and a slip that was put right is no longer named")
	check(tab.icon!=tried and tab.accessibility_name.ends_with(": all correct") and is_equal_approx(tab.get_combined_minimum_size().x,wide),"ACC-5724: a right part gets the tick, in the same width")
	check(find(dialog,"ResultWord").text.begins_with("Secure") and find(dialog,"NextPart").text.contains(Module.scenario(m,"s2").title.en) and game.workshop_audio.interface_log.has("confirm"),"ACC-5721: right work has a sound and a button to the next part: "+str(game.workshop_audio.interface_log))
	check(find(dialog,"Compare_calc").text=="First saved try: Not yet. Latest try: Partly. That is better than before.","ACC-4100: two tries are compared in words")
	check(find(dialog,"Practise")==null,"ACC-4101: nothing tried falls short, so nothing to practise")
	find(dialog,"item_mtbf").text="300"
	find(dialog,"CheckButton").pressed.emit()
	await process_frame
	find(dialog,"scenario_s2").pressed.emit()
	await process_frame
	var attempts: String=JSON.stringify(game.model.s[Modules.KEY])
	find(dialog,"Practise").pressed.emit()
	for frame in 3: await process_frame
	check(find(dialog,"item_mtbf")!=null and find(dialog,"item_mtbf").text=="" and find(dialog,"scenario_s1").has_focus() and page.get_parent().scroll_vertical==0,"ACC-4101: Practise opens the weak scenario empty, from the top, with the keyboard on it")
	check(JSON.stringify(game.model.s[Modules.KEY])==attempts,"ACC-4100: looking and opening practice change no attempt")
	find(dialog,"scenario_s3").pressed.emit()
	await process_frame
	check(find(dialog,"Register")!=null and find(dialog,"scenario_s3").custom_minimum_size.y>=44,"a register task shows the register table")
	find(dialog,"CheckButton").pressed.emit()
	await process_frame
	check(find(dialog,"NotDone")!=null and find(dialog,"NotDone").text.begins_with("Less than half of this case is right") and find(dialog,"Undone").text.contains(Module.scenario(m,"s3").title.en),"ACC-5092: an empty table says that the case is not done, and the summary names it")
	dialog.queue_free()
	for frame in 2: await process_frame
	var ma1: AcceptDialog=Player.open(game,"ma1-asset-criticality")
	await process_frame
	find(ma1,"scenario_s3").pressed.emit()
	await process_frame
	var ma1_text: String=" ".join(ma1.find_children("*","Label",true,false).map(func(l): return l.text))
	check(find(ma1,"Register")!=null and ma1_text.contains("20 hours of planned service") and ma1_text.contains("Scoring guide"),"a real module shows its facts sheet and register")
	ma1.queue_free()
	for frame in 2: await process_frame
	var wa1: AcceptDialog=Player.open(game,"wa1-slotting")
	find(wa1,"scenario_s2").pressed.emit()
	await process_frame
	find(wa1,"Register").checked.emit({})
	await process_frame
	check(wa1.find_children("*","Label",true,false).any(func(l): return l.text==L.t("Your plan does not pass yet. Fix what is not met.")),"a plan without costs is not called cheap")
	wa1.queue_free()
	for frame in 2: await process_frame
	var qu1: AcceptDialog=Player.open(game,"qu1-control-charts")
	for pair in [["s1",1],["f1",2]]:
		find(qu1,"scenario_"+pair[0]).pressed.emit()
		for frame in 2: await process_frame
		var charts: Array=qu1.find_children("*","Control",true,false).filter(func(part): return part.get_script()==load("res://game/ui/page_chart.gd"))
		var told: Array=[] # the numbers after the colon of each reading line of the sheet
		for line in Module.scenario(Module.load_file(Module.DIR+"qu1-control-charts.json").module,pair[0]).sheet.slice(0,pair[1]): told.append_array(Array(line.en.get_slice(": ",1).split(", ")).map(func(word): return float(word)))
		check(charts.size()==1 and charts[0].data.values==told,"ACC-3745: the control chart lesson plots the readings its sheet lists: "+pair[0])
		check(charts.size()==1 and charts[0].legend.is_empty(),"the plot does not give the limits away")
	qu1.queue_free()
	for frame in 2: await process_frame
	# ACC-4860, ACC-4861: the page after the work: no "0 of 0", no empty list, a mistake named once, then the floor task once.
	var half: Dictionary=m.duplicate(true)
	half.floor_task={"en":"Open a panel."}
	check(Module.module_issue(half).contains("floor_task"),"ACC-4860: a floor task in one language is refused")
	var words:=func(page_of: Node) -> Array: return page_of.find_children("*","Label",true,false).map(func(l): return l.text)
	var pr11: AcceptDialog=Player.open(game,"pr11-wip-limits")
	var pr11_module: Dictionary=Module.load_file(Module.DIR+"pr11-wip-limits.json").module
	for s in pr11_module.scenarios:
		check(find(pr11,"FloorTask")==null,"ACC-4860: no floor task before every scenario is tried: "+s.id)
		find(pr11,"scenario_"+s.id).pressed.emit()
		await process_frame
		find(pr11,"CheckButton").pressed.emit()
		await process_frame
	check(find(pr11,"FloorTask")!=null and find(pr11,"FloorTask").text=="Try it on your own floor: "+pr11_module.floor_task.en and pr11.find_children("FloorTask*","Label",true,false).size()==1,"ACC-4860: the floor task shows once, after the last scenario")
	check(find(pr11,"OpenDesk")!=null and find(pr11,"OpenDesk").text=="Open: Orders","ACC-5731: the floor task has a button to the desk it names")
	check(not words.call(pr11).any(func(line): return line.begins_with("Scenarios still to do")) and words.call(pr11).has("Result: the unfamiliar case is still to do"),"ACC-4861: only the unfamiliar case is left, and the page says so")
	find(pr11,"OpenDesk").pressed.emit()
	check(game.active_drawer=="orders" and not pr11.visible,"ACC-5731: it closes the lesson and opens the order book")
	game.set_floor_drawer("")
	for id in Module.list(): # every desk that a floor task names opens
		var sent: Dictionary=Module.load_file(Module.DIR+id+".json").module.get("floor_task",{})
		for name in Player.DESKS: if str(sent.get("en","")).contains("\"%s\"" % name): check(Player.desk(game,name).is_valid(),"ACC-5731: %s opens %s" % [id,name])
	for frame in 2: await process_frame
	var le13: AcceptDialog=Player.open(game,"le13-takt-line-balancing")
	find(le13,"scenario_s4").pressed.emit()
	await process_frame
	find(le13,"Register").check_now()
	await process_frame
	check(not words.call(le13).any(func(line): return line.contains("0 of 0")) and words.call(le13).any(func(line): return line.begins_with("Not met: ")) and not find(le13,"Goals").text.contains("How your plan is scored"),"ACC-4861: a plan without an answer key shows its rules and no \"0 of 0\"")
	for slip in [["s1","min_stations","3"],["s3","min_stations","4"]]:
		find(le13,"scenario_"+slip[0]).pressed.emit()
		await process_frame
		find(le13,"item_"+slip[1]).text=slip[2]
		find(le13,"CheckButton").pressed.emit()
		await process_frame
	check(words.call(find(le13,"Summary")).filter(func(line): return line.contains("3.75 stations means 3 will do")).size()==1,"ACC-4861: a mistake met in two cases is named once")
	le13.queue_free()
	for frame in 2: await process_frame
	var was: Vector2i=root.size
	for size in [Vector2i(960,600),Vector2i(1440,900)]: # the chart never pushes an answer out of the page
		root.size=size
		for frame in 3: await process_frame
		var wastes: AcceptDialog=Player.open(game,"le2-eight-wastes")
		wastes.size=Vector2i(root.get_visible_rect().size)-Player.MARGINS # a headless popup drops the size it is given; a real window keeps it
		for frame in 3: await process_frame
		var table=find(wastes,"Register")
		check(table.grid.size.x<=table.scroll.size.x+1,"ACC-5725: every column of the table is in view at %s: %d of %d" % [size,table.grid.size.x,table.scroll.size.x])
		check(find(wastes,"Beside").visible==(size.x==1440),"ACC-5725: the chart stands beside the work where there is room: %s" % size)
		wastes.queue_free()
		for frame in 2: await process_frame
	var fi4: AcceptDialog=Player.open(game,"fi4-break-even")
	await process_frame
	var grows: Control=find(fi4,"Beside").find_children("*","Control",true,false).filter(func(part): return part.get_script()==load("res://game/ui/page_chart.gd"))[0]
	check(grows.data.marks.all(func(one): return one.value==null),"ACC-5725: the break-even chart is empty until the learner works out a figure")
	find(fi4,"item_cm_unit").text="10"
	find(fi4,"item_cm_unit").text_changed.emit("10")
	check(grows.data.marks[-1].value==30000.0,"ACC-5725: and then draws that figure")
	fi4.queue_free()
	for frame in 2: await process_frame
	var pr2: AcceptDialog=Player.open(game,"pr2-master-schedule")
	find(pr2,"scenario_s2").pressed.emit()
	await process_frame
	var stock: Control=find(pr2,"Beside").find_children("*","Control",true,false).filter(func(part): return part.get_script()==load("res://game/ui/page_chart.gd"))[0]
	var plan=find(pr2,"Register")
	var first: String=str(plan.spec.rows[0].id)
	plan.enter(first,"count",30.0)
	plan.enter(first,"make",40.0)
	check(stock.data.marks[0].value==30.0 and stock.data.marks[1].value==null,"ACC-5725: the plan's stock is drawn row by row: "+str(stock.data.marks[0]))
	pr2.queue_free()
	root.size=was
	for frame in 2: await process_frame
	var sa4: AcceptDialog=Player.open(game,"sa4-human-performance-learning")
	await process_frame
	find(sa4,"option_footnote").pressed.emit()
	find(sa4,"CheckButton").pressed.emit()
	await process_frame
	check(find(sa4,"ResultWord").text.begins_with("Partly") and find(sa4,"Weakest")!=null and find(sa4,"Practise")!=null and find(sa4,"NextPart")!=null,"ACC-4101: with nothing undone the weakest outcome has a practice button, and a part that is done leads on")
	sa4.queue_free()
	for frame in 2: await process_frame
	var sa26: AcceptDialog=Player.open(game,"sa26-work-at-height")
	find(sa26,"scenario_s4").pressed.emit()
	for frame in 3: await process_frame
	var frame_of: Rect2=find(sa26,"TaskRibbon").get_parent().get_parent().get_global_rect()
	for option in sa26.find_children("option_*","Button",true,false): check(option.autowrap_mode!=TextServer.AUTOWRAP_OFF and option.get_global_rect().end.x<=frame_of.end.x+1.0,"ACC-5726: a long answer wraps inside the page: "+option.text)
	sa26.queue_free()
	for frame in 2: await process_frame
	var ma3: AcceptDialog=Player.open(game,"ma3-fmeca")
	await process_frame
	check(find(ma3,"Facts").get_child_count()==28 and text_of(ma3).contains("Spray of hot oil"),"ACC-5725: the failures stand in a table")
	ma3.queue_free()
	for frame in 2: await process_frame
	var pe10: AcceptDialog=Player.open(game,"pe10-rosters-and-overtime")
	find(pe10,"scenario_s5").pressed.emit()
	for frame in 3: await process_frame
	var hours: Array=find(pe10,"Facts").get_children().map(func(l): return l.text)
	check(hours.has("30") and not hours.any(func(t): return t.ends_with(".0")),"ACC-5725: a whole number in a table has no decimals")
	find(pe10,"scenario_s3").pressed.emit()
	for frame in 3: await process_frame
	var advice: Control=find(pe10,"Facts")
	var text_cell: Rect2=advice.get_child(3).get_global_rect()
	check(absf(text_cell.end.x-advice.get_parent().get_global_rect().end.x)<=1.0 and text_cell.size.x>advice.size.x/2,"ACC-5725: one long column uses the free width: %s of %s" % [text_cell,advice.get_parent().get_global_rect()])
	check(advice.get_global_rect().end.x<=find(pe10,"TaskRibbon").get_parent().get_parent().get_global_rect().end.x+1.0,"ACC-5725: the table stays on the page")
	ma3=pe10
	ma3.queue_free()
	for frame in 2: await process_frame
	await floor_tasks(game)
	# A long question and a long answer wrap in a small window; neither pushes the page past its right edge.
	L.select_locale("es")
	var before: Vector2i=root.size
	root.size=Vector2i(960,600)
	for frame in 4: await process_frame
	for id in ["op1-daily-meetings","op4-andon-escalation"]:
		var narrow: AcceptDialog=Player.open(game,id)
		for page_tab in ["scenario_s1","scenario_s2","scenario_s3"]:
			find(narrow,page_tab).pressed.emit()
			for frame in 6: await process_frame
			var sheet: ScrollContainer=narrow.find_children("*","ScrollContainer",true,false)[0]
			check(sheet.get_child(0).size.x<=sheet.size.x+1.0,"%s %s fits a small window: %d in %d" % [id,page_tab,sheet.get_child(0).size.x,sheet.size.x])
			for asked in sheet.find_children("*","Label",true,false).filter(func(l): return l.is_visible_in_tree() and l.text.length()>40):
				check(asked.size.x>=200,"%s %s: no text squeezed into a strip: %s" % [id,page_tab,asked.text.left(40)])
		narrow.queue_free()
		await process_frame
	await small_tables(game)
	root.size=before
	for frame in 4: await process_frame
	var es: AcceptDialog=Player.open(game,"framework-example")
	await process_frame
	text=" ".join(es.find_children("*","Label",true,false).map(func(l): return l.text))
	check(text.contains("Borrador, no revisado por una persona cualificada; fuentes aún sin registrar") and not text.contains("Draft, not reviewed by a qualified person; sources not yet recorded"),"the screen shows Spanish when Spanish is chosen")
	check(find(es,"CheckButton").text!="Check my answer","screen words are translated")
	# ACC-4284: every figure name and word a shipped module shows as data has Spanish; codes such as A or H1 stay.
	for id in Module.list():
		var shipped: Dictionary=Module.load_file(Module.DIR+id+".json").module
		var untouched: String=JSON.stringify(shipped)
		for s in shipped.scenarios+[shipped.follow_up_case]:
			if s.has("sheet") or s.has("tables"): continue
			for word in data_words(s.get("data",{})): check(word.length()<=2 or word=="start" or L.has_spanish(word.left(1).to_upper()+word.substr(1).replace("_"," ")),"ACC-4284: %s %s has no Spanish for the figure \"%s\"" % [id,s.id,word])
			var shown: String="\n".join(Player.data_lines(s.get("data",{})))
			check(not shown.contains("_") and not shown.contains("{") and not shown.contains("true") and not shown.contains("false"),"ACC-4284: no raw data on the page: %s %s" % [id,s.id])
		check(JSON.stringify(shipped)==untouched,"showing the data does not change it: "+id)
	check(Player.data_lines({"fixed_cost":20000.0,"rate":0.1,"runs":[{"hours":200.0,"failed":true}],"scores":{"H1":[12.0,15.0]}})==(["Costo fijo: 20.000","Tasa: 0,1","Periodos en marcha:","  1. Horas 200, Averiado sí","Puntuaciones:","  H1: 12 · 15"] as Array[String]),"ACC-4284: names, numbers and yes or no are Spanish: "+str(Player.data_lines({"fixed_cost":20000.0,"rate":0.1,"runs":[{"hours":200.0,"failed":true}],"scores":{"H1":[12.0,15.0]}})))
	L.select_locale("en")
	if failures.is_empty():
		print("PASS: module player %d checks: ACC-1860 ACC-1861 ACC-4100 ACC-4101 ACC-4284 ACC-4860 ACC-4861 ACC-5092 ACC-5720 ACC-5721 ACC-5723 ACC-5724 ACC-5725 ACC-5727 ACC-5731" % checks)
		quit(0)
	else:
		for failure in failures: printerr(failure)
		print("FAIL: %d module player checks failed." % failures.size())
		quit(1)

## Every table in every lesson stays on the page of the smallest window, in the language that is on.
func small_tables(game) -> void:
	for id in Module.list():
		var tabled: Array=Module.load_file(Module.DIR+id+".json").module.scenarios.filter(func(s): return s.has("tables"))
		if tabled.is_empty(): continue
		var tables: AcceptDialog=Player.open(game,id)
		tables.size=Vector2i(root.get_visible_rect().size)-Player.MARGINS # as in a real window; without one, Godot assumes a 1280 pixel wide screen
		for s in tabled:
			find(tables,"scenario_"+str(s.id)).pressed.emit()
			for frame in 3: await process_frame
			var card: Control=find(tables,"TaskCard")
			var room: Control=find(tables,"TaskRibbon").get_parent().get_parent()
			check(card.get_global_rect().end.x<=room.get_global_rect().end.x+1.0,"ACC-5725: the tables of %s %s stay on a small page: %d in %d" % [id,s.id,card.size.x,room.size.x])
			if id.begins_with("qu13") and s.id=="s1": check(find(tables,"Facts").get_child(3).position.x<600,"ACC-5725: figures stay beside short labels")
		tables.queue_free()
		await process_frame
