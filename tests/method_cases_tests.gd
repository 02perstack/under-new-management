extends "res://tests/test_case.gd"
## ACC-380..387: the method learner cases (#236 #237 #239 #232 #233 #234 #32 #245). The learner meets the problem first;
## the method's name appears only after a pass (no zero, 6 of 8); the practice map and campaign board lead to the cases.

const Model=preload("res://game/sim/simulation.gd")
const Cases=preload("res://game/sim/method_cases.gd")
const Save=preload("res://game/sim/save_validation.gd")
const ConceptIndex=preload("res://game/ui/concept_index.gd")
const CampaignProgressUI=preload("res://game/ui/campaign_progress_ui.gd")
const L=preload("res://game/ui/localization.gd")

const NameAfter=preload("res://game/sim/name_after_cases.gd")
const Hazards=preload("res://game/ui/plant_hazard_ui.gd")

## ACC-2850 (#1222): length must not point at the answer. rows: [[right?, text], ...] per question, in the selected locale.
## No right option may be over 1.25 times the longest wrong one, and the longest option may be a right one only about as
## often as chance (the chance share plus `slack` questions).
func length_tells(name: String, questions: Array, chance: float, slack: int) -> void:
	var longest_right := 0
	for rows in questions:
		var right := 0
		var wrong := 0
		for row in rows:
			var size: int=L.dynamic(str(row[1])).length()
			if row[0]: right=maxi(right,size)
			else: wrong=maxi(wrong,size)
		check(wrong>0 and right<=wrong*1.25,"%s: the right option (%d) is within 1.25x of the longest wrong one (%d): %s" % [name,right,wrong,str(rows[0][1]).left(50)])
		if right>wrong: longest_right+=1
	check(longest_right<=ceili(questions.size()*chance)+slack,"%s: a right option is the longest in %d of %d questions" % [name,longest_right,questions.size()])

func check_option_lengths() -> void:
	for locale in ["en","es"]:
		L.select_locale(locale)
		var every: Array=[]
		for id in Cases.cases():
			var own: Array=Cases.cases()[id].questions.map(func(q): return q.options.map(func(o): return [int(o.score)==2,o.text]))
			length_tells("%s %s" % [locale,id],own,1.0/3,0)
			every.append_array(own)
		length_tells(locale+" method-cases.json",every,1.0/3,0)
		# The mirror tell: once the right options were cut down, always tapping the shortest passed every case.
		var shortest_right: int=every.filter(func(rows):
			var sizes: Array=rows.map(func(r): return L.dynamic(str(r[1])).length())
			return rows[sizes.find(sizes.min())][0]).size()
		check(shortest_right<=ceili(every.size()/3.0)+1,"%s method-cases.json: the right option is the shortest in %d of %d questions" % [locale,shortest_right,every.size()])
		var model=Model.new()
		model.start_business(1)
		var named: Array=[]
		for c in NameAfter.cases():
			if not c.has("options"): continue
			var rows: Array=[]
			for index in c.options.size(): rows.append([NameAfter.evaluate(model,c.id,index).passed,c.options[index].label])
			check(rows.filter(func(r): return r[0]).size()==1,str(c.id)+": exactly one passing option")
			named.append(rows)
		length_tells(locale+" name-after-cases.json",named,0.25,0)
		for file in DirAccess.get_files_at(Hazards.DIR):
			if not file.ends_with(".json"): continue
			var lessons: Array=[]
			for entry in JSON.parse_string(FileAccess.get_file_as_string(Hazards.DIR+file)).cases:
				lessons.append(entry.responses.map(func(r): return [r.defensible,str(Hazards.text(r,"label"))]))
			# Two of the three responses are defensible in most lessons, so chance is two thirds.
			length_tells("%s %s" % [locale,file],lessons,2.0/3,0)
	L.select_locale("en")

## #1222: the pass or fail line is on screen when the last answer is given, and Back returns to the Learn door.
func check_result_and_back(game) -> void:
	for size in [Vector2i(960,600),Vector2i(1440,900)]:
		for best in [true,false]:
			root.size=size
			game.model.s.erase(Cases.KEY)
			game.shell.open_door("Learn")
			for frame in 3: await process_frame
			game.shell.open_learning(preload("res://game/ui/method_cases_ui.gd").show_case.bind("the_customer_return"))
			for frame in 4: await process_frame
			for choice in pick("the_customer_return",best):
				game.report_scroll.scroll_vertical=100000
				say(game,"the_customer_return",choice)
				for frame in 4: await process_frame
			if best:
				var following: Button=game.report_links.find_child("NextCase",true,false)
				check(following!=null and game.report_scroll.get_global_rect().encloses(following.get_global_rect()),"ACC-5737: the next case is in reach without scrolling at "+str(size))
			var line: String="Score %d of 8" % (8 if best else 0)
			var where := "%s %s" % [str(size),"pass" if best else "fail"]
			# A compact window folds the report behind Details and shows its first line, so any label may carry it.
			var seen_at: Array=[]
			for label in game.report_panel.find_children("*","Label",true,false):
				var at: int=label.text.find(line)
				if at<0 or not label.is_visible_in_tree(): continue
				var box: Rect2=label.get_character_bounds(at)
				box.position+=label.global_position
				var frame_rect: Rect2=game.report_scroll.get_global_rect() if game.report_scroll.is_ancestor_of(label) else game.report_panel.get_global_rect()
				if frame_rect.encloses(box) and root.get_visible_rect().encloses(box): seen_at.append(box)
			check(not seen_at.is_empty(),"ACC-2851: the result is visible without scrolling, "+where)
			check(game.report_back.text==L.t("Back to Learn"),"ACC-2852: the button says where it goes, "+where)
			game.report_back.pressed.emit()
			for frame in 3: await process_frame
			check(game.shell.visible and game.shell.screen=="door_Learn" and not game.report_panel.visible,"ACC-2852: Back returns to Learn, "+where)

## The option index of the highest score (or lowest) for each question.
func pick(id: String, best: bool) -> Array:
	var out: Array=[]
	for question in Cases.cases()[id].questions:
		var chosen := 0
		for index in question.options.size():
			var score: int=question.options[index].score
			if (best and score>question.options[chosen].score) or (not best and score<question.options[chosen].score): chosen=index
		out.append(chosen)
	return out

## One question stands on a page (T-032); the page after an answer leads on to the next.
func next_question(game) -> void:
	for button in game.report_links.get_children():
		if button.name=="NextQuestion" and not button.is_queued_for_deletion():
			button.pressed.emit()
			return

## The page and the captions of its buttons.
func page(game) -> String:
	return "\n".join([game.report_text.text]+game.report_links.get_children().filter(func(b): return b is Button and not b.is_queued_for_deletion()).map(func(b): return b.text))

## Presses an answer by its words: the list is mixed, so its place says nothing (T-030).
func say(game, id: String, choice: int) -> void:
	next_question(game)
	var words: String=Cases.cases()[id].questions[Cases.answers(game.model,id).size()].options[choice].text
	game.report_links.get_children().filter(func(b): return b.text==words and not b.is_queued_for_deletion())[0].pressed.emit()

func play(model, id: String, choices: Array) -> void:
	for choice in choices: check(Cases.answer(model,id,choice).is_empty(),id+": answer accepted")

func run() -> void:
	L.install()
	L.select_locale("en")
	var all: Dictionary=Cases.cases()
	check(all.size()==8,"eight method cases")
	# The caller: campaign board opens the case files; the case screen hides the name until passed.
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	for frame in 3: await process_frame
	CampaignProgressUI.show_board(game)
	var link: Button=null
	for button in game.report_links.get_children():
		if button.text==L.t("Case files: problems to solve"): link=button
	check(link!=null,"the campaign progress board links to the case files")
	if link!=null:
		link.pressed.emit()
		check(page(game).contains("The faster machine that shipped nothing extra") and page(game).contains("Seventy to ninety") and page(game).count("Seventy to ninety")==1 and page(game).contains("0 of 8 passed"),"ACC-5737: the list shows every case once by its problem, and how many are passed")
		for data in all.values(): check(not page(game).contains(str(data.method_name)),"the list names no method: "+str(data.method_name))
		var open: Button=game.report_links.get_children().filter(func(b): return b.text.begins_with("Six days for an order that takes under an hour\n"))[0]
		open.pressed.emit()
		check(game.report_text.text.contains("2,880 minutes") and not game.report_text.text.contains("Value Stream Mapping"),"the case opens on the problem without the method name")
		check(game.session_panels.story.is_visible_in_tree() and game.session_panels.story.find_children("*","",true,false).any(func(part): return part.get_script()==load("res://game/ui/page_chart.gd")),"ACC-5737: the situation has a picture")
		var asked: Array=all["where_the_week_goes"].questions
		check(game.report_text.text.contains(asked[0].prompt) and not game.report_text.text.contains(asked[1].prompt),"ACC-5737: one question stands on the page")
		var steps := 0
		for choice in pick("where_the_week_goes",true):
			say(game,"where_the_week_goes",choice)
			steps+=1
			check(steps==4 or (not game.report_text.text.contains(asked[steps].prompt) and game.report_text.text.contains(asked[steps-1].options[choice].why)),"ACC-5737: the page after an answer says why, before question %d" % (steps+1))
			check(steps==4 or not game.report_text.text.contains("Value Stream Mapping"),"the name stays hidden through question %d" % steps)
		check(game.report_text.text.contains("Score 8 of 8") and game.report_text.text.contains("Value Stream Mapping"),"after the pass the screen names the method")
		var following: Array=game.report_links.get_children().filter(func(b): return b.name=="NextCase" and not b.is_queued_for_deletion())
		check(following.size()==1 and game.report_text.text.contains("1 of 8 passed"),"ACC-5737: a passed case says how many are passed and offers the next one")
		var reviewed: String="\n".join(game.session_panels.story.find_children("*","Label",true,false).map(func(part): return part.text))
		for asked_one in asked: check(reviewed.contains(asked_one.prompt),"the review under the buttons keeps every question: "+str(asked_one.prompt))
		check(Cases.passed(game.model,"where_the_week_goes"),"the screen answers are recorded in the model")
		L.select_locale("es")
		CampaignProgressUI.show_board(game)
		var spanish_link: Button=game.report_links.get_children().filter(func(b): return b.text==L.t("Case files: problems to solve"))[0]
		check(spanish_link.text!="Case files: problems to solve","the board link is translated")
		spanish_link.pressed.emit()
		check(page(game).contains("Seis días para un pedido"),"the Spanish list is translated")
		L.select_locale("en")
	check(not game.model.s.has("hoshin"),"ACC-1101: passing another case leaves strategy deployment off")
	for choice in pick("seventy_to_ninety",true): check(Cases.answer(game.model,"seventy_to_ninety",choice).is_empty(),"strategy case answered")
	game.finance_surface.show_review()
	check(game.report_text.text.contains("STRATEGY DEPLOYMENT") and game.model.validate_state(),"ACC-1101: a pass puts strategy deployment on the Balanced review of the learner's own factory")
	var failed=Model.new()
	failed.start_business(1)
	play(failed,"seventy_to_ninety",pick("seventy_to_ninety",false))
	check(not failed.s.has("hoshin"),"ACC-1101: a failed attempt does not")
	for id in all: check(all[id].has("chart") and L.has_spanish(all[id].chart.title) and all[id].chart.labels.size()==all[id].chart.values.size() and all[id].chart.labels.all(func(label): return L.has_spanish(label)),"ACC-5737: every case has a chart in both languages: "+id)
	var needed={"toc":236,"vsm":237,"tpm":239,"dmaic":232,"a3":233,"8d":234,"pdca":32,"hoshin":245}
	var seen: Dictionary={}
	var map_text: String=JSON.stringify(ConceptIndex.build())
	for id in all:
		var data: Dictionary=all[id]
		seen[data.method]=int(data.issue)
		check(data.questions.size()==4,id+": four assessed questions")
		for question in data.questions:
			var scores: Array=question.options.map(func(o): return int(o.score))
			scores.sort()
			check(scores==[0,1,2],id+": every question offers a full, a partial and an absent answer")
		check(ConceptIndex.case_keys().has(id),id+": the practice map knows the case")
		# Name-after-assessment: nothing the learner reads before the pass may carry the method's name.
		var before: String=" ".join([data.title,data.situation]+data.questions.map(func(q): return q.prompt+" "+" ".join(q.options.map(func(o): return o.text))))
		check(not before.to_lower().contains(str(data.method_name).to_lower()),id+": the problem, questions and options never name the method")
		check(not id.contains(str(data.method)) and not map_text.contains(str(data.method_name)),id+": the practice map names no method")
		check(data.reveal.contains(str(data.method_name).split(" ")[0]) or data.reveal.contains(str(data.method_name)),id+": the debrief names it")
		# Spanish for everything the learner reads.
		for text in [data.title,data.situation,data.reveal,data.method_name]: check(L.has_spanish(text) or text==data.method_name,id+": Spanish for "+text.left(30))
		for question in data.questions:
			for text in [question.criterion,question.prompt]: check(L.has_spanish(text),id+": Spanish for "+text.left(30))
			for option in question.options: check(L.has_spanish(option.text) and L.has_spanish(option.why),id+": Spanish option "+option.text.left(30))
		# The gating: a clear best run passes and names the method; a worst run, or one zero, does not.
		var model=Model.new()
		model.start_business(1)
		check(Cases.method_name(model,id).is_empty() and not Cases.passed(model,id),id+": the name is hidden before any answer")
		play(model,id,pick(id,true).slice(0,3))
		check(Cases.method_name(model,id).is_empty(),id+": the name stays hidden with one question left")
		play(model,id,pick(id,true).slice(3))
		check(Cases.passed(model,id) and Cases.total(model,id)==8 and Cases.method_name(model,id)==data.method_name,id+": a full-credit run passes and names the method")
		check(not Cases.answer(model,id,0).is_empty(),id+": a finished case takes no more answers")
		check(not Cases.retry(model,id).is_empty(),id+": a passed case is not reset")
		var restored: Dictionary=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
		check(Save.check_state(restored) and Cases.valid_state(restored) and model.validate_state(),id+": a pass survives a save round trip")
		var poor=Model.new()
		poor.start_business(1)
		play(poor,id,pick(id,false))
		check(Cases.finished(poor,id) and not Cases.passed(poor,id) and Cases.method_name(poor,id).is_empty(),id+": the worst run finishes without a pass and the name stays hidden")
		check(Cases.retry(poor,id).is_empty() and Cases.answers(poor,id).is_empty() and poor.s.method_cases[id].tries==1,id+": a failed case can be retried")
		# One zero blocks the pass even with a high total (2+2+2+0 is 6).
		var one_zero=Model.new()
		one_zero.start_business(1)
		var mixed: Array=pick(id,true)
		var low: Array=pick(id,false)
		mixed[3]=low[3]
		play(one_zero,id,mixed)
		check(Cases.total(one_zero,id)==6 and not Cases.passed(one_zero,id),id+": 6 of 8 with a zero in one criterion does not pass")
	check_option_lengths()
	await check_result_and_back(game)
	check(seen==needed,"the eight cases cover issues 236 237 239 232 233 234 32 245: "+str(seen))
	# Order and bounds.
	var model=Model.new()
	model.start_business(1)
	check(not Cases.answer(model,"no_such_case",0).is_empty() and not Cases.answer(model,"the_faster_machine",3).is_empty() and not Cases.answer(model,"the_faster_machine",-1).is_empty(),"unknown case and out-of-range answers are refused")
	check(not model.s.has(Cases.KEY),"refused answers leave no record")
	check(not Cases.retry(model,"the_faster_machine").is_empty(),"an unfinished case cannot be retried")
	for bad in [{"x":{"answers":[],"tries":0}},{"the_faster_machine":{"answers":[5],"tries":0}},{"the_faster_machine":{"answers":[0,0,0,0,0],"tries":0}},{"the_faster_machine":{"answers":[],"tries":-1}},{"the_faster_machine":{"answers":[]}}]:
		check(not Cases.valid_state({Cases.KEY:bad}),"crafted record refused: "+JSON.stringify(bad))
	check(Cases.valid_state({}),"a save without the section is valid")
	# The practice map lists the cases under neutral concept names.
	var rows: Array=ConceptIndex.build()
	var listed: Array=[]
	for row in rows: listed.append_array(row.cases)
	for id in all: check(L.t(id.replace("_"," ").capitalize()) in listed or id.replace("_"," ").capitalize() in listed,"the practice map lists "+id)
	if failures.is_empty():
		print("PASS: method cases %d checks: eight problem-first cases, name hidden until a pass (no zero, 6 of 8), retry, save round trip, crafted records refused, campaign board caller, practice map, Spanish." % checks)
		quit(0)
	else:
		for failure in failures: printerr(failure)
		print("FAIL: %d method case checks failed." % failures.size())
		quit(1)
