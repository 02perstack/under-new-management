extends "res://tests/test_case.gd"
## ACC-3300 (#452): the shared role-day screen. A day is decision moments over the one simulation; the player's
## choices change what is measured, and the screen plays it in English and Spanish.

const RoleDay=preload("res://game/sim/role_day.gd")
const Ui=preload("res://game/ui/role_day_ui.gd")
const RoleDayCase=preload("res://tests/role_day_case.gd")
const L=preload("res://game/ui/localization.gd")
const RoleDayUi=preload("res://game/ui/role_day_ui.gd")
const ID="production_operator"
const SAFE=[0,0,0]     # stop and tell, keep it off, say what you saw
const CARELESS=[2,2,1] # say nothing, leave it, "it is probably fine"

var game

func press(text: String) -> bool:
	for found in game.report_panel.find_children("*","Button",true,false):
		if found.is_visible_in_tree() and (found.text==text or found.text.begins_with(text+"\n") or found.text.begins_with(text+" · ")): # a card names the job first
			found.pressed.emit()
			return true
	check(false,"the player sees the choice: "+text+" in "+game.report_text.text.left(200))
	return false

## Every text a player can read in a day: English and Spanish strings under these keys of its data.
func words(entry, out: Array=[]) -> Array:
	if entry is Dictionary:
		if entry.get("en") is String: out.append([entry.en,entry.es])
		else: for key in entry: words(entry[key],out)
	elif entry is Array: for part in entry: words(part,out)
	return out

## T-073, T-075: who does what is said for everyone a day names, and a count never stands beside "(s)".
func people_and_words() -> void:
	for id in RoleDay.roles():
		var role: Dictionary=RoleDay.roles()[id]
		var said: Array=words([role.get("play_question",role.question),role.play,role.moments,role.play_goals,role.play_debrief,role.get("play_also",[]),role.get("play_tradeoffs",role.tradeoffs)])
		var all: String="\n".join(said.map(func(pair): return pair[0]+"\n"+pair[1]))
		for person in ["Mara","Jules","Ren","Sam"]:
			if all.contains(person): check(role.cast.has(person) and str(role.cast[person].en).length()>3 and str(role.cast[person].es).length()>3 and role.cast[person].en!=role.cast[person].es,"%s says what %s does there" % [id,person])
		check(not all.contains("(s)") and not all.contains("(es)"),"%s has a word for one and a word for more" % id)
	var say={"en":"{sent} {sent|order has|orders have} gone out.","es":"{sent} {sent|pedido|pedidos}."}
	check(RoleDay.say(say,[],{"sent":1},false)=="1 order has gone out." and RoleDay.say(say,[],{"sent":0},false)=="0 orders have gone out." and RoleDay.say(say,[],{"sent":4},true)=="4 pedidos.","a count takes the right word")

## The faces above the story, with their jobs.
func people() -> Array:
	var row: Node=game.session_panels.briefing.get_node_or_null("People")
	return [] if row==null else row.find_children("*","Label",true,false).map(func(label): return label.text)

## What can wait, folded under the choices; the test reads it open or closed.
func foot() -> String:
	return "\n".join(game.session_panels.story.get_children().filter(func(part): return part is Label).map(func(part): return part.text))

func run() -> void:
	L.install()
	L.select_locale("es")
	check(RoleDayUi.seen("Assembly, Inspection")==L.t("Assembly")+", "+L.t("Inspection") and L.t("Assembly")!="Assembly","a list of machines is in Spanish: "+RoleDayUi.seen("Assembly, Inspection"))
	check(RoleDayUi.seen("")=="—","an empty value shows a dash")
	L.select_locale("en")
	var safe: Dictionary=RoleDay.play(ID,SAFE)
	var careless: Dictionary=RoleDay.play(ID,CARELESS)
	var waited: Dictionary=RoleDay.play(ID,[1,2,0])
	check(safe.done and careless.done and safe.valid and careless.valid,"both days finish and leave a valid state")
	check(not RoleDay.play(ID,[]).done and RoleDay.play(ID,[]).options.size()==4,"the day opens on a real choice")
	check(safe.counts.exposed_minutes==0 and careless.counts.exposed_minutes>0,"choices change who works beside the guard: %d / %d" % [safe.counts.exposed_minutes,careless.counts.exposed_minutes])
	check(waited.counts.exposed_minutes>0 and waited.counts.exposed_minutes<careless.counts.exposed_minutes,"told but left running is better than silence: %d / %d" % [waited.counts.exposed_minutes,careless.counts.exposed_minutes])
	for first in 3:
		for second in 3:
			for third in 2:
				var path: Dictionary=RoleDay.play(ID,[first,second,third])
				check(path.done and path.valid and (first==0 and second!=1 or not path.goals.all(func(goal): return goal.met)),"only stopping it at once, and leaving the restart to the lead, can meet every goal: %s %s" % [[first,second,third],path.counts])
	# #1822: a second route: keep everybody away and call the lead. It holds only while somebody stands by it.
	check(RoleDay.play(ID,[3,0,0]).goals.all(func(goal): return goal.met),"keeping Ren away and stopping it at the next request also meets every goal: "+str(RoleDay.play(ID,[3,0,0]).counts))
	for second in [1,2]: check(RoleDay.play(ID,[3,second,0]).counts.exposed_minutes>0,"a word alone does not hold the machine: %d" % second)
	check(safe.counts.held_minutes>0 and safe.counts.held_minutes<60,"stopping costs time, and the fix gives the machine back: %d" % safe.counts.held_minutes)
	check(safe.goals.all(func(goal): return goal.met),"the safe day meets every goal: "+str(safe.goals))
	check(careless.goals.all(func(goal): return not goal.met),"saying nothing meets none: "+str(careless.goals))
	var override: Dictionary=RoleDay.play(ID,[0,1,1])
	check(override.counts.restarts==0 and override.refusals.any(func(line): return line.contains("Restart needs")),"the operator cannot restart it: "+str(override.log))
	check(RoleDay.play(ID,SAFE,true).debrief!=safe.debrief,"the debrief has Spanish")
	check(safe.debrief.find("{")<0,"no unfilled placeholder: "+safe.debrief)
	for role in RoleDay.roles():
		for problem in RoleDay.problems(role,RoleDay.roles()[role]): check(false,problem)
	people_and_words()

	var placed: Array=[]
	for area in Ui.AREAS: placed.append_array(area[1])
	for role in RoleDay.roles(): check(placed.count(role)==1,"ACC-3860: %s is in exactly one area of the business" % role)
	var played: Array=[]
	for suite in RoleDayCase.SUITES:
		var days: Array=RoleDayCase.days(suite)
		check(not days.is_empty(),"the %s suite has days to play" % suite)
		played.append_array(days)
		check(ResourceLoader.exists("res://tests/role_day_%s_tests.gd" % suite),"the %s days have a suite" % suite)
	for area in Ui.AREAS: for day in Ui.playable(RoleDay.roles(),area): check(played.count(day)==1,"the %s day is played by exactly one suite" % day)

	root.size=Vector2i(960,600) # the smallest window the game supports
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 4: await process_frame
	for locale in ["en","es"]:
		game.shell.settings.set_value("accessibility","locale",locale)
		game.shell.store_settings()
		game.shell.apply_settings()
		game.shell.open_title()
		check(L.spanish()==(locale=="es"),"the game is in "+locale)
		game.shell.open_door("Learn")
		for i in 4: await process_frame
		var door: Array=game.shell.menu_box.find_children("*","Button",true,false).filter(func(found): return found.text.begins_with(L.t("Role days")))
		check(door.size()==1,"the Learn door offers role days in "+locale)
		if door.is_empty(): break
		door[0].pressed.emit()
		for i in 4: await process_frame
		var spanish: bool=locale=="es"
		var floor_before: Dictionary=game.model.s.duplicate(true)
		press(L.t("On the shop floor"))
		for i in 4: await process_frame
		press(RoleDay.text(RoleDay.roles()[ID].title,spanish).to_upper())
		for i in 4: await process_frame
		for goal in RoleDay.roles()[ID].play_goals: check(game.report_text.text.contains(RoleDay.text(goal.text,spanish)),"T-071: the day's goals are known before it starts, in "+locale)
		check(people()==["Ren\n"+RoleDay.text(RoleDay.roles()[ID].cast.Ren,spanish)],"T-072: the first page shows who is there: "+str(people()))
		var start: Button=game.session_panels.primary_action
		check(start.is_visible_in_tree() and start.text==L.t("Start the day") and not game.report_scroll.is_ancestor_of(start) and root.get_visible_rect().encloses(start.get_global_rect()),"the start of the day is on the screen, outside the text that scrolls, in %s: %s in %s" % [locale,start.get_global_rect(),root.get_visible_rect()])
		press(L.t("Start the day"))
		for moment in SAFE.size():
			await process_frame
			press(RoleDay.text(RoleDay.roles()[ID].moments[moment].options[SAFE[moment]].text,spanish))
		press(L.t("Skip this question"))
		for i in 4: await process_frame
		var shown: String=game.report_text.text
		check(shown.contains(RoleDay.play(ID,SAFE,spanish).debrief) and shown.contains(L.f("Goals met: %d of %d. Your best: %d.",[3,3,3])),"the result is on screen in %s: %s" % [locale,shown.left(400)])
		var safe_day: Dictionary=RoleDay.play(ID,SAFE,spanish)
		for index in SAFE.size(): # ACC-4506: cause beside effect
			check(shown.contains("%d. %s\n   → %s" % [index+1,RoleDay.text(RoleDay.roles()[ID].moments[index].options[SAFE[index]].text,spanish),L.dynamic(safe_day.log[safe_day.marks[index]])]),"each choice stands with what followed it, in %s: %d" % [locale,index+1])
		check(shown.find(safe_day.debrief)<shown.find("1. "+RoleDay.text(RoleDay.roles()[ID].moments[0].options[SAFE[0]].text,spanish)) and shown.count(L.t("Met: %s").trim_suffix("%s"))==3,"T-074: the explanation comes before the list of choices, in "+locale)
		check(foot().contains(L.t("No person who does this job has checked this day.")),"the screen says it is unchecked, in "+locale)
		check(game.model.s==floor_before,"the player's own floor is untouched")
		if spanish: check(not shown.contains("Goals met") and not shown.contains("What happened"),"no English left: "+shown.left(400))
		press(L.t("Play the day again"))
		for moment in CARELESS.size():
			await process_frame
			press(RoleDay.text(RoleDay.roles()[ID].moments[moment].options[CARELESS[moment]].text,spanish))
		press(L.t("Skip this question"))
		check(game.report_text.text.contains(L.f("Goals met: %d of %d. Your best: %d.",[0,3,3])),"a worse replay keeps the best: "+game.report_text.text.left(200))
		for i in 4: await process_frame
		press(L.t("All role days"))
		for i in 4: await process_frame
		var card=func(start: String) -> String: return "".join(game.report_links.get_children().filter(func(link): return link is Button and (link.text.begins_with(start+"\n") or link.text.begins_with(start+" · "))).map(func(link): return link.text))
		check(card.call(L.t("On the shop floor")).ends_with(L.f("%d played of %d",[1,Ui.playable(RoleDay.roles(),Ui.AREAS[0]).size()])),"ACC-3860: the first page counts the jobs already played: "+card.call(L.t("On the shop floor")))
		press(L.t("On the shop floor"))
		for i in 4: await process_frame
		check(card.call(RoleDay.text(RoleDay.roles()[ID].title,spanish).to_upper()).ends_with(L.f("Your best: %d of %d goals.",[3,3])),"ACC-3860: the area shows the best result of each job")
		# ACC-4507: the card tells what the playable day is about, not the question of the older scripted case.
		check(card.call(RoleDay.text(RoleDay.roles().chief_commercial_officer.title,spanish).to_upper()).is_empty(),"a card stands in its own area")
		for area in Ui.AREAS:
			Ui.show_area(game,area)
			for id in Ui.playable(RoleDay.roles(),area):
				var role: Dictionary=RoleDay.roles()[id]
				var about: String=Ui.hook(RoleDay.text(role.get("play_question",role.question),spanish))
				check(about.length()>=20 and card.call(RoleDay.text(role.title,spanish).to_upper()).contains(about),"%s says what its day is about, in %s: %s" % [id,locale,about])
		# ACC-4506: the last choice and the choices of now stand first; what can wait stands at the foot of the page.
		var window: Vector2i=root.size
		root.size=Vector2i(1440,900)
		for id in ["chief_commercial_officer","plant_manager"]:
			var best: Array=RoleDay.roles()[id].get("play_best",[0,0,0,0]).map(func(pick): return int(pick))
			var day: Dictionary=RoleDay.play(id,best.slice(0,best.size()-1),spanish)
			Ui.show_day(game,id,best.slice(0,best.size()-1))
			for i in 4: await process_frame
			var under: String=foot()
			check(not game.session_panels.story.get_node("Fold").button_pressed and not game.session_panels.story.get_child(1).visible,"T-070: figures and older news are folded away")
			game.session_panels.story.get_node("Fold").button_pressed=true
			check(game.session_panels.story.get_child(1).is_visible_in_tree(),"T-070: one press shows them")
			game.session_panels.story.get_node("Fold").button_pressed=false
			var story_end: float=game.report_text.get_global_rect().end.y
			for link in game.report_links.get_children(): check(link.get_global_rect().position.y>=story_end,"T-070: the choices stand under the story: "+link.text)
			check(game.report_links.get_child_count()==day.options.size() and game.report_back.text==L.t("All role days"),"T-070: leaving is no answer; it is the button in the corner")
			var page_words: String=game.report_text.text+"".join(day.options)
			for person in RoleDay.roles()[id].cast: check((person+"\n"+RoleDay.text(RoleDay.roles()[id].cast[person],spanish) in people())==page_words.contains(person),"T-072: %s stands above the story when it names them, in %s" % [person,locale])
			var before: int=day.marks[-1]
			check(before>0 and before<day.log.size(),"%s has news and older news" % id)
			for row in day.view.sees: check(under.contains("%s: %s" % [row.label,Ui.seen(str(row.value))]) and not game.report_text.text.contains(str(row.label)+": "),"%s: what the job can see stands under the choices, in %s: %s" % [id,locale,row.label])
			for line in day.log.size():
				var told: String=L.dynamic(day.log[line])
				check(game.report_text.text.contains(told)==(line>=before) and under.contains(told)==(line<before),"%s: only the news since the last choice stands above, in %s: %s" % [id,locale,told])
			check(under.contains(L.t("No person who does this job has checked this day.")),"%s says it is unchecked while it is played, in %s" % [id,locale])
			check(game.session_panels.report_header.text.contains(str(best.size())) and game.session_panels.report_header.text.contains(RoleDay.text(RoleDay.roles()[id].title,spanish).to_upper()),"the header names the job and the decision: "+game.session_panels.report_header.text)
			for option in day.options:
				var choice: Button=game.report_links.get_children().filter(func(link): return link is Button and link.text==option)[0]
				check(game.report_scroll.get_global_rect().grow(2).encloses(choice.get_global_rect()),"%s: every choice is on the page before scrolling, in %s: %s" % [id,locale,option])
		Ui.show_list(game)
		for i in 4: await process_frame
		check(game.report_links.get_children().all(func(link): return game.report_scroll.get_global_rect().grow(2).encloses(link.get_global_rect())),"ACC-4507: all five areas are on the first page, in "+locale)
		check(not game.session_panels.story.is_visible_in_tree(),"the next page does not keep the foot of the day")
		# ACC-4320: in a small window the story stays on the page, once and in full; an ordinary page still folds its details.
		for small in [Vector2i(960,600),Vector2i(844,390)]:
			root.size=small
			for i in 4: await process_frame
			Ui.show_day(game,ID,[])
			for i in 4: await process_frame
			var fold: Button=game.report_panel.find_child("DetailToggle",true,false)
			var story: String=RoleDay.play(ID,[],spanish).prompt
			check(game.report_text.is_visible_in_tree() and not fold.visible and game.report_text.text.contains(story),"the whole story is on the page at %s in %s" % [small,locale])
			check(not game.session_panels.briefing.get_children().any(func(part): return part is Label and part.text.ends_with("…")),"no cut copy of the story stands above it at %s in %s" % [small,locale])
			Ui.show_list(game)
			for i in 4: await process_frame
			check(game.report_links.get_children().all(func(link): return link.get_global_rect().end.y<=game.report_scroll.get_global_rect().end.y+2),"ACC-4507: all five areas show without scrolling at %s in %s" % [small,locale])
			for id in ["operations_director","accounts_officer"]:
				var course: Array=RoleDay.roles()[id].play_best.map(func(pick): return int(pick))
				for moment in course.size():
					Ui.show_day(game,id,course.slice(0,moment))
					for i in 4: await process_frame
					var first: Button=game.report_links.get_child(0)
					check(first.get_global_rect().end.y<=game.report_scroll.get_global_rect().end.y+2,"ACC-4506: %s, decision %d: the first choice is in view with its question at %s in %s" % [id,moment+1,small,locale])
			check(game.hud.chips.slice(1).all(func(chip): return not chip.visible),"ACC-4509: the player's own clock, cash and orders are not shown above another business")
			game.show_report()
			for i in 4: await process_frame
			check(game.hud.chips.slice(1).all(func(chip): return chip.visible),"ACC-4509: the shift report has them again")
			check(fold.visible,"the shift report still folds its details at %s in %s" % [small,locale])
		root.size=window
		for i in 4: await process_frame
		Ui.show_day(game,ID,[])
		game.report_panel.hide()
		check(game.hud.chips.slice(1).all(func(chip): return chip.visible),"ACC-4509: back on the floor its clock, cash and orders return")
	game.queue_free()
	await process_frame
	if failures.is_empty():
		print("PASS: role day screen %d checks: choices change measured exposure and stopped time; English and Spanish play-through." % checks)
		quit(0)
	else:
		print("FAIL: %d of %d role day screen checks failed." % [failures.size(),checks])
		quit(1)
