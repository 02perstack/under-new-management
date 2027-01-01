extends "res://tests/test_case.gd"
## Epic #1493: days on which the learner says what the problem is (#1556), asks the crew their own questions (#1562), meets one thing
## that nobody points out (#1568), and agrees the goal with people who want different things (#1570).

const RoleDay=preload("res://game/sim/role_day.gd")
const Days=preload("res://game/ui/role_day_ui.gd")
const Own=preload("res://game/ui/role_day_own.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const Record=preload("res://game/sim/learner_record.gd")
const L=preload("res://game/ui/localization.gd")
const MethodCasesUi=preload("res://game/ui/method_cases_ui.gd")
const PILE="pile_at_the_bench"
const WISHES="three_wishes"
const WORDS="Everything waits for Ren's machine."

var game
var spanish: bool=false

func links() -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button and not node.is_queued_for_deletion())

func link(caption: String) -> Button:
	for node in links(): if node.text.begins_with(caption): return node
	check(false,"no button %s in %s" % [caption,links().map(func(node): return node.text)])
	return null

func press(caption: String) -> void:
	var node: Button=link(caption)
	if node!=null: node.pressed.emit()

func has(caption: String) -> bool:
	return links().any(func(node): return node.text.begins_with(caption))

func field(title: String) -> LineEdit:
	return game.report_links.get_children().filter(func(node): return node is LineEdit and not node.is_queued_for_deletion() and str(node.name).begins_with(title))[0]

func said(entry) -> String:
	return RoleDay.text(entry,spanish)

func text() -> String:
	return game.report_text.text

## Every text in both languages.
func one_language(entry, path: String) -> Array:
	if entry is Array: return range(entry.size()).reduce(func(found,index): return found+one_language(entry[index],"%s/%d" % [path,index]),[])
	if not entry is Dictionary: return []
	if entry.has("en") or entry.has("es"): return [] if RoleDay._both(entry) else [path]
	return entry.keys().reduce(func(found,key): return found+one_language(entry[key],path+"/"+str(key)),[])

func data() -> void:
	check(RoleDay.open_cases().size()==2,"two open cases are there")
	for id in RoleDay.open_cases():
		var role: Dictionary=RoleDay.open_cases()[id]
		check(one_language(role,id).is_empty(),"every text of the case is there in both languages: %s" % [one_language(role,id)])
		check(RoleDay._own_problems(id,role).is_empty() and role.play.measures.all(func(key): return RoleDay.measures().has(key)),id+" names known measures and a decision for its line")
		check(not RoleDay.roles().has(id) and not RoleDay.dilemmas().has(id),id+" has a name of its own")

func picks_after(first: Array, sizes: Array) -> Array:
	var all: Array=[first]
	for size in sizes:
		var longer: Array=[]
		for picks in all: for pick in size: longer.append(picks+[pick])
		all=longer
	return all

func pile_paths() -> void:
	var role: Dictionary=RoleDay.open_cases()[PILE]
	var first: Dictionary=RoleDay.play(PILE,[])
	check(not (str(role.title.en)+str(first.prompt)).to_lower().contains("problem"),"#1556: the scene shows signs and never says that there is a problem, or which")
	check(role.moments[0].options.all(func(option): return option.moments[0].options.size()==3),"#1556: each name for the problem opens decisions of its own")
	var next: Array=range(4).map(func(name): return RoleDay.play(PILE,[name]).options)
	check(range(4).all(func(name): return next.count(next[name])==1),"#1556: and they differ from name to name")
	var won: Array=[]
	var one: int=0
	for picks in picks_after([],[4,3,3]):
		var day: Dictionary=RoleDay.play(PILE,picks+[0])
		check(day.done and day.valid and day.bare.is_empty() and not day.debrief.contains("{") and not "".join(day.log).contains("{"),"#1556: path %s runs to its end: %s" % [picks,day.bare])
		if day.goals.all(func(goal): return goal.met): won.append(picks)
		elif day.goals.any(func(goal): return goal.met): one+=1
	check(won==[[1,0,0],[1,0,1],[1,0,2]],"#1556: only the machine as the problem, serviced at once, saves the whole day: %s" % [won])
	check(RoleDay.play(PILE,[1,0,1,0]).log.has(str(role.moments[1].options[1]["else"].en)),"#1556: a second service of a machine that runs well is refused, and costs nothing")
	check(one>=9,"#1556: a new name in the middle of the day still saves part of it: %d" % one)
	check(RoleDay.play(PILE,[2,0,1,0]).goals[1].met,"#1556: whoever names the machine at a quarter past nine is spared the breakdown")

func crew_data() -> void:
	var role: Dictionary=RoleDay.open_cases()[PILE]
	var ask: Dictionary=role.moments[0].ask
	var questions: Array=ask.topics.reduce(func(all,topic): return all+topic.questions,[])
	check(ask.people.keys()==role.cast.keys() and ask.people.values().all(func(person): return RoleDay._both(person.knows) and RoleDay._both(person["not"]) and RoleDay._both(person.unknown)),"#1562: each person has a list of what they know and do not know")
	check(ask.topics.size()>=5 and questions.size()>=12 and questions.size()>=2*int(ask.limit),"#1562: there are many more questions than turns, by topic")
	check(questions.filter(func(question): return question.has("matters")).size() in range(3,questions.size()/2) and questions.any(func(question): return question.has("assumes")),"#1562: some lead somewhere, many do not, and some assume the answer")
	check(questions.all(func(question): return question.has("any") or not question.answers.is_empty() and question.answers.keys().all(func(person): return person in ask.people)),"#1562: every question has an answer, or somebody who has one")

func open_case(id: String) -> void:
	Days.show_list(game)
	press(L.t("Days without a question"))
	press(said(RoleDay.open_cases()[id].title).to_upper())
	press(L.t("Start the day"))

## The whole visit to the first case, once missing what is hidden and once seeing it.
func pile_visit(sees: bool) -> void:
	var role: Dictionary=RoleDay.open_cases()[PILE]
	var ask: Dictionary=role.moments[0].ask
	var question=func(topic: int, index: int) -> Dictionary: return ask.topics[topic].questions[index]
	open_case(PILE)
	check(text().contains(RoleDay.play(PILE,[],spanish).prompt) and not has(said(role.moments[0].options[0].text)),"#1556: the learner sees the signs, and no list of problems")
	press(L.f("Ask the crew (%d questions left)",[5]))
	for person in ask.people: check(links().any(func(node): return node.text.contains(person) and node.text.contains(said(ask.people[person].knows)) and node.text.contains(said(ask.people[person]["not"]))),"#1562: the page tells what %s knows and does not know" % person)
	for row in [["Sam",0,0],["Ren",0,1],["Ren",1,2],["Mara",4,0],["Jules",2,1]]:
		press(row[0])
		press(said(question.call(row[1],row[2]).text))
	check(text().contains(said(ask.people.Sam.unknown)) and text().contains(said(question.call(0,1).answers.Ren)) and text().contains(said(question.call(1,2).any)),"#1562: people answer what they know, and say so when they do not: "+text())
	check(link("Ren").disabled and link("Mara").disabled,"#1562: five questions are all there are")
	press(L.t("Back to the decision"))
	check(text().contains(said(question.call(0,1).answers.Ren)) and not has(said(role.moments[0].options[0].text)),"#1562: the answers stand beside the decision, which still waits for the learner's words")
	field("OwnAnswer").text=WORDS
	press(L.t("Compare my answer"))
	check(role.moments[0].options.all(func(option): return has(said(option.text))) and Journal.notes("role_day/"+PILE)[0].text==WORDS,"#1556: the learner wrote the problem, and picks the name that comes closest")
	press(said(role.moments[0].options[1].text))
	check(game.session_panels.report_header.text.contains("2") and game.session_panels.report_header.text.contains("4") and has(said(role.moments[0].options[1].moments[0].options[0].text)),"#1556: the decisions follow the name: "+game.session_panels.report_header.text)
	press(said(role.moments[0].options[1].moments[0].options[0].text))
	press(said(role.moments[1].options[0].text))
	var sheet: Dictionary=role.moments[2]
	var hidden: String=L.t("What nobody pointed out")
	check(text().contains(said(sheet.prompt).get_slice("\n",0)) and not said(sheet.prompt).to_lower().contains("dentist") and not text().contains(hidden) and not text().contains(said(sheet.quiet.where)) and has(said(sheet.options[0].text)),"#1568: the sheet is one more routine page, and nothing on it points anywhere: "+text())
	check(text().contains(said(role.play.events[1].after)),"#1568: whoever reads what happened before can see that the line is untrue")
	press(said(sheet.options[3 if sees else 0].text))
	check(not text().contains(hidden),"#1568: the result says nothing before the learner explained the day")
	press(L.t("Skip this question"))
	check(text().contains(hidden+"\n"+said(sheet.quiet.seen if sees else sheet.quiet.missed)) and text().contains(L.f("Where it was: decision %d. %s",[4,said(sheet.quiet.where)])),"#1568: the debrief points to the exact moment and line: "+text())
	check(text().contains(L.f("In your own words: %s",[WORDS])),"#1556: the learner's own name for the problem stands in the course of the day")
	check(text().contains(L.f("You never asked: %s To ask: %s. %s",[said(question.call(1,0).text),"Ren, Mara, Sam",said(question.call(1,0).matters)])),"#1562: the end shows a question that was never asked, and whom to ask")
	check(text().contains(L.f("You asked somebody who could not know: %s To ask: %s. %s",[said(question.call(0,0).text),"Jules",said(question.call(0,0).matters)])),"#1562: and one that went to the wrong person")
	check(text().contains(L.f("You asked: %s It assumes %s",[said(question.call(1,2).text),said(question.call(1,2).assumes)])),"#1562: and what a question took for granted")
	var record=Record.new()
	record.load_record()
	var lesson: Dictionary=record.data.attempts[-1].lesson
	check(lesson.id==PILE and lesson.noticed==sees and Record._attempt_problem(record.data.attempts[-1]).is_empty(),"#1568: the record says whether the learner noticed: %s" % [lesson])
	check(not JSON.stringify(record.data).contains(WORDS),"#1556: the learner's words are not in the record")

func own_question() -> void:
	open_case(PILE)
	press(L.f("Ask the crew (%d questions left)",[5]))
	press("Sam")
	press(L.t("Keep my question"))
	check(game.status.text==L.t("Write something first."),"#1562: an empty question is not kept")
	field("OwnQuestion").text="Who reads the sheet?"
	press(L.t("Keep my question"))
	check(Journal.notes("role_day/"+PILE)[0].text==L.f("My question for %s: %s",["Sam","Who reads the sheet?"]) and Own.visit.asked.is_empty(),"#1562: a question of the learner's own goes into the journal and costs no turn")

## #1689: a day whose decisions depend on the first name goes on where it stopped, and still knows what was asked.
func cut_off() -> void:
	var role: Dictionary=RoleDay.open_cases()[PILE]
	var ask: Dictionary=role.moments[0].ask
	open_case(PILE)
	press(L.f("Ask the crew (%d questions left)",[5]))
	press("Ren")
	press(said(ask.topics[0].questions[1].text))
	press(L.t("Back to the decision"))
	press(L.t("Go on without writing"))
	press(said(role.moments[0].options[1].text))
	Own.visit={}
	Own.kept={}
	Days.show_list(game)
	press(L.t("Days without a question"))
	press(said(role.title).to_upper())
	press(L.f("Go on with decision %d of %d",[2,4]))
	check(has(said(role.moments[0].options[1].moments[0].options[0].text)) and Own.visit.asked==[[0,"Ren",0,1]],"#1689: a day that was cut off goes on after the name for the problem: %s" % [Own.visit])

## A day that was started again and left keeps the place of the first try, and with it what was asked then.
func started_again() -> void:
	var role: Dictionary=RoleDay.open_cases()[PILE]
	open_case(PILE)
	press(L.f("Ask the crew (%d questions left)",[5]))
	press("Ren")
	press(said(role.moments[0].ask.topics[0].questions[1].text))
	press(L.t("Back to the decision"))
	field("OwnAnswer").text=WORDS
	press(L.t("Compare my answer"))
	press(said(role.moments[0].options[1].text))
	open_case(PILE)
	check(Own.visit.asked.is_empty(),"#1562: a new start has asked nothing")
	Days.show_list(game)
	press(L.t("Days without a question"))
	press(said(role.title).to_upper())
	press(L.f("Go on with decision %d of %d",[2,4]))
	check(Own.visit.asked==[[0,"Ren",0,1]] and Own.said(0)==WORDS,"#1562: going on brings back what was asked and written: %s" % [Own.visit])
	check(Days.place("role_day/"+PILE,PILE).get("asked",[]).size()==1,"#1562: and the saved place keeps it")

## The same through "Go on where you stopped", which skips the first page of the day.
func stopped_here() -> void:
	var role: Dictionary=RoleDay.open_cases()[PILE]
	open_case(PILE)
	press(L.f("Ask the crew (%d questions left)",[5]))
	press("Ren")
	press(said(role.moments[0].ask.topics[0].questions[1].text))
	press(L.t("Back to the decision"))
	field("OwnAnswer").text=WORDS
	press(L.t("Compare my answer"))
	press(said(role.moments[0].options[1].text))
	open_case(PILE)
	Days.show_list(game)
	MethodCasesUi.stopped(game).open.call(game)
	check(Own.visit.asked==[[0,"Ren",0,1]] and Own.said(0)==WORDS,"#1562: going on from the Learn page brings back what was asked and written: %s" % [Own.visit])
	check(Days.place("role_day/"+PILE,PILE).get("asked",[]).size()==1,"#1562: and the saved place keeps it")

## A question is credited only to whoever heard the fact.
func unheard() -> void:
	var role: Dictionary=RoleDay.open_cases()[PILE]
	var praised: Dictionary=role.moments[0].ask.topics[3].questions[0]
	var why: String=said(praised.matters)
	check(Own.questions(role,[[0,"Ren",3,0]]).contains(L.f("You asked somebody who could not know: %s To ask: %s. %s",[said(praised.text),"Mara",why])),"#1562: Ren's answer does not explain Mara's pile: "+Own.questions(role,[[0,"Ren",3,0]]))
	check(Own.questions(role,[[0,"Mara",3,0]]).contains(L.f("You asked: %s %s",[said(praised.text),why])),"#1562: Mara's does")

func goals(counts: Dictionary, wanted: Array) -> bool:
	return wanted.all(func(goal): return int(counts[goal.fact])>=int(goal.at_least))

func wishes_paths() -> void:
	var role: Dictionary=RoleDay.open_cases()[WISHES]
	var wishes: Array=role.play_goals
	check(wishes.size()==3 and ["Jules","Sam","Ren"].all(func(person): return RoleDay.play(WISHES,[]).prompt.contains(person)),"#1570: three people have three wishes")
	var days: Array=picks_after([0,0],[3,3,3]).map(func(picks): return RoleDay.play(WISHES,picks))
	check(days.all(func(day): return day.done and day.valid and day.bare.is_empty() and not day.debrief.contains("{")),"#1570: every way through the day runs to its end")
	check(not days.any(func(day): return goals(day.counts,wishes)),"#1570: the three wishes compete: no course of the day fulfils them all")
	for wish in wishes: check(days.any(func(day): return goals(day.counts,[wish])),"#1570: each wish alone can be fulfilled: "+wish.id)
	for proposal in 4:
		var second: Dictionary=role.moments[0].options[proposal].moments[0]
		check(["Jules","Sam","Ren"].all(func(person): return str(second.prompt.en).contains(person)),"#1570: proposal %d is answered by all three" % proposal)
		var agreed: Array=second.options[0].play_goals
		var won: int=days.filter(func(day): return goals(day.counts,agreed)).size()
		check(agreed!=wishes and won in range(1,8),"#1570: what was agreed can be reached, and not by chance: %d of 27" % won)
		check(not JSON.stringify(second.options[0]).contains("never falls") and not JSON.stringify(second.options[0]).contains("no order is late because") and not JSON.stringify(second.options[0]).contains("no baja de"),"#1570: proposal %d promises only what the day is judged by" % proposal)
		for goal in agreed: if goal.fact=="bank": check(goal.text.en.contains("at twenty to twelve") and goal.text.es.contains("a las doce menos veinte") and second.options[0].text.en.contains("in the bank") == (proposal!=1),"#1570: the sum counts at the end of the morning")
		for choice in [1,2]: check(second.options[choice].play_goals==wishes,"#1570: without an agreement everybody's wish counts")
	var judged=func(picks: Array) -> Array: return RoleDay.play(WISHES,picks).goals.map(func(goal): return goal.met)
	check(judged.call([2,0,0,0,0])==[true,true] and judged.call([2,1,0,0,0])==[true,false,true],"#1570: the same day is a full success with the agreement and an argument without it")

func wishes_visit() -> void:
	var role: Dictionary=RoleDay.open_cases()[WISHES]
	Days.show_cases(game)
	press(said(role.title).to_upper())
	check(text().contains(said(role.play_goals_open)),"#1570: at the start no goal is set")
	press(L.t("Start the day"))
	press(L.t("Go on without writing"))
	press(said(role.moments[0].options[1].text))
	var second: Dictionary=role.moments[0].options[1].moments[0]
	check(text().contains(said(second.prompt)),"#1570: the learner hears the replies to the goal they proposed")
	press(said(second.options[0].text))
	check(Days.goals_text(RoleDay.followed(RoleDay.entry_for(WISHES),[1,0])).contains(said(second.options[0].play_goals[1].text)) and game.session_panels.story.find_children("*","Label",true,false).any(func(label): return label.text.contains(said(second.options[0].play_goals[1].text))),"#1570: from then on the page holds the agreed goal")
	press(said(role.moments[1].options[0].text))
	press(said(role.moments[2].options[2].text))
	press(said(role.moments[3].options[0].text))
	for goal in second.options[0].play_goals: check(text().contains(L.f("Met: %s",[said(goal.text)])),"#1570: the day is judged by what was agreed: "+text())
	check(not text().contains(said(role.play_goals[2].text)),"#1570: and by nothing else")
	check(text().contains(L.f("Goals met: %d of %d.",[2,2])) and not game.shell.settings.has_section_key(Days.SECTION,WISHES),"#1570: no best is kept, because the next agreement can set other goals")

func by_keyboard() -> void:
	for size in [Vector2i(960,600),Vector2i(1440,900),Vector2i(1920,1080)]:
		root.size=size
		open_case(PILE)
		press(L.f("Ask the crew (%d questions left)",[5]))
		for i in 4: await process_frame
		link("Mara").grab_focus()
		for code in [KEY_TAB,KEY_ENTER]: await tap(code)
		check(has(said(RoleDay.open_cases()[PILE].moments[0].ask.topics[0].questions[0].text)),"#1562: somebody is chosen with the keys alone at %s" % size)
		var first: Button=link(said(RoleDay.open_cases()[PILE].moments[0].ask.topics[0].questions[0].text))
		if first==null: continue
		first.grab_focus()
		await tap(KEY_ENTER)
		check(Own.visit.asked==[[0,"Jules",0,0]],"#1562: and asked with the keys alone at %s: %s" % [size,Own.visit.asked])
		check(game.report_back.is_visible_in_tree(),"#1562: the way out stays at %s" % size)

func tap(code: Key) -> void:
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.keycode=code
		key.pressed=down
		root.push_input(key)
		await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	data()
	pile_paths()
	crew_data()
	wishes_paths()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 4: await process_frame
	for locale in ["en","es"]:
		game.shell.settings.set_value("accessibility","locale",locale)
		game.shell.store_settings()
		game.shell.apply_settings()
		spanish=locale=="es"
		pile_visit(false)
		pile_visit(true)
		own_question()
		cut_off()
		started_again()
		stopped_here()
		unheard()
		wishes_visit()
		await by_keyboard()
	game.queue_free()
	await process_frame
	print(("PASS: open case %d checks" % checks) if failures.is_empty() else ("FAIL: %d of %d open case checks" % [failures.size(),checks]))
	quit(int(not failures.is_empty()))
