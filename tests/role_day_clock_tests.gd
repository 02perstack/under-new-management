extends "res://tests/test_case.gd"
## ACC-6904 to ACC-6906 (#1662): a role day against a running clock. The day goes on while the player decides, each page has a fair
## time for its text, and every day can be played without a clock, which stays the usual way.
const RoleDay=preload("res://game/sim/role_day.gd")
const Days=preload("res://game/ui/role_day_ui.gd")
const Clock=preload("res://game/ui/role_day_clock.gd")
const Own=preload("res://game/ui/role_day_own.gd")
const Place=preload("res://game/sim/lesson_place.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const L=preload("res://game/ui/localization.gd")
var game
var day_id: String="" # a day on which waiting costs a goal
var picks: Array=[]

func settle(frames: int=4) -> void:
	for frame in frames: await process_frame

func label() -> Label:
	var found: Node=game.session_panels.story.get_node_or_null("Clock")
	return found if found!=null and not found.is_queued_for_deletion() and found.is_visible_in_tree() else null

func pinned() -> Button: return game.session_panels.primary_action

func press(words: String) -> void:
	var found: Array=([pinned()]+game.report_links.get_children()).filter(func(link): return link is Button and link.visible and not link.is_queued_for_deletion() and link.text==words)
	check(found.size()==1,"the page offers: %s in %s" % [words,game.report_text.text.left(120)])
	if found.size()==1: found[0].pressed.emit()

func met(day: Dictionary) -> int: return day.goals.filter(func(goal): return goal.met).size()

func timed_days() -> Dictionary:
	var days: Dictionary=RoleDay.roles().merged(RoleDay.open_cases())
	for id in days.keys(): if not days[id].has("moments") or not Clock.offered(id): days.erase(id)
	return days

func run() -> void:
	L.install()
	L.select_locale("en")
	simulation()
	fairness()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	await untimed()
	await running()
	await cut_off()
	await small_windows()
	if failures.is_empty(): print("PASS: %d role day clock checks: the day runs on, a fair time for each text, and always a way without a clock." % checks)
	quit(0 if failures.is_empty() else 1)

func simulation() -> void:
	var days: Dictionary=timed_days()
	check(days.size()>30,"most days can be played with a clock: %d" % days.size())
	var costly: Array=[]
	for id in days:
		var best: Array=days[id].get("play_best",[]).map(func(pick): return int(pick))
		var role: Dictionary=RoleDay.followed(RoleDay.entry_for(id),best)
		while best.size()<role.moments.size(): # a choice can add decisions of its own
			best.append(0)
			role=RoleDay.followed(RoleDay.entry_for(id),best)
		var calm: Dictionary=RoleDay.play(id,best)
		check(calm.done and RoleDay.play(id,best,false,{},0,best.map(func(_pick): return 0)).counts==calm.counts,"%s: no waiting changes nothing" % id)
		for index in best.size():
			check(RoleDay.longest_wait(role,index)>=0 and (index+1==best.size() or int(role.moments[index].at)+RoleDay.waited(role,[999,999,999,999,999,999,999,999],index)<=maxi(int(role.moments[index].at),int(role.moments[index+1].at)-1)),"%s: no decision waits past the next" % id)
		for late in [1,7,999]:
			var slow: Dictionary=RoleDay.play(id,best,false,{},0,best.map(func(_pick): return late))
			check(slow.done and slow.valid and slow.marks.size()==best.size(),"%s goes on to its end after %d minutes at each decision" % [id,late])
			if late==999 and met(slow)<met(calm): costly.append(id)
	check(costly.size()>=5,"waiting has a price on days of their own: %s" % [costly])
	for id in costly: if day_id.is_empty() and RoleDay.roles().has(id) and days[id].has("play_best") and not days[id].moments.any(func(moment): return moment.has("own") or moment.has("quiet")) and RoleDay.versions(days[id])==0: day_id=id
	picks=days[day_id].play_best.map(func(pick): return int(pick))

func fairness() -> void:
	var text: String=" ".join(range(100).map(func(_at): return "word"))
	check(Clock.fair_seconds(text,3,100)==90 and Clock.fair_seconds(text,3,50)==180 and Clock.fair_seconds(text,3,200)==45,"100 words and three answers: a minute and a half, twice that, or half")
	check(Clock.fair_seconds(text+" "+text,3,100)==150 and Clock.fair_seconds("",0,200)==Clock.LEAST,"more text gives more time, and there is always some")

func untimed() -> void:
	for id in timed_days():
		Days.show_start(game,id)
		var offer: Array=game.report_links.get_children().filter(func(link): return link is Button and not link.is_queued_for_deletion() and link.text=="Play against a running clock (optional)")
		check(pinned().visible and pinned().text=="Start the day" and offer.size()==1,"%s: the day without a clock comes first" % id)
		pinned().pressed.emit()
		check(label()==null and not Own.visit.has("clock"),"%s starts without a clock" % id)
	for id in RoleDay.roles(): if RoleDay.roles()[id].has("warning"): check(not Clock.offered(id),"no clock in a painful scene: "+id)
	check(not Clock.offered("project_manager") and not Clock.offered("people_adviser"),"no clock where a decision books work for a fixed minute")
	Days.show_start(game,day_id)
	press("Play against a running clock (optional)")
	check(pinned().text=="Play without a clock","the page about the clock keeps the way without one beside Back")
	pinned().pressed.emit()
	check(label()==null,"and it leads to the day without a clock")
	await settle()

func begin(wpm: int=100) -> void:
	Days.show_start(game,day_id)
	press("Play against a running clock (optional)")
	press(Clock.PACES.filter(func(pace): return pace[1]==wpm)[0][0])

func running() -> void:
	begin()
	await settle()
	var clock: Label=label()
	check(clock!=null and pinned().visible and pinned().text.begins_with("Stop the clock · ") and not clock.clock.stopped,"the clock runs: "+pinned().text)
	var fair: int=clock.fair
	clock.advance(fair-clock.clock.spent-1.0)
	check(clock.clock.gone==0 and pinned().text=="Stop the clock · 0:01","the fair time costs nothing: "+pinned().text)
	pinned().pressed.emit()
	clock.advance(10000.0)
	check(clock.clock.gone==0 and pinned().text=="Let the clock run · 0:01" and clock.text.contains("Take the time you need"),"a stopped clock waits for ever: "+pinned().text)
	pinned().pressed.emit()
	clock.advance(6.0)
	check(clock.clock.gone==1 and pinned().text=="Stop the clock · 1 minute late" and pinned().accessibility_name=="Stop the clock","then the day goes on minute by minute: "+pinned().text)
	# The same page again, as after a question to a colleague, keeps what was waited.
	Own.again(func(): Days.show_day(game,day_id,[]))
	await settle()
	clock=label()
	check(clock.clock.gone==1,"the page shown again goes on with its clock")
	clock.advance(5.0*10000)
	check(clock.clock.gone==clock.most and clock.text.contains("waits for you now"),"at the next decision the day waits")
	# Decide at once from here on, or as late as possible: what the page says is what the simulation does.
	for at in picks.size():
		clock=label()
		clock.advance(100000.0)
		var waiting: Array=clock.clock.late+[int(clock.clock.gone)]
		var now: Dictionary=RoleDay.play(day_id,picks.slice(0,at),false,{},0,waiting)
		var news: Array=now.log.slice(clock.opened.log.size())
		check(news.all(func(line): return clock.text.contains(L.dynamic(str(line),true))),"what happened meanwhile is told: %s in %s" % [news,clock.text])
		var changed: Array=range(now.view.sees.size()).filter(func(index): return str(now.view.sees[index].value)!=str(clock.opened.view.sees[index].value))
		check(changed.all(func(index): return clock.text.contains(str(now.view.sees[index].label)+" is now ")),"a figure that changed is reported")
		if not (news+changed).is_empty(): reported+=1
		var choice: Button=game.report_links.get_children().filter(func(link): return link is Button and link.text==clock.opened.options[picks[at]])[0]
		choice.pressed.emit()
		choice.pressed.emit() # a second click on the same answer
		await settle()
	check(reported>0,"reports arrived while the clock ran")
	check(label()==null,"the result has no clock")
	var late: Array=Own.visit.clock.late
	check(late.size()==picks.size(),"each decision waited once: %s" % [late])
	while game.report_links.get_children().any(func(link): return link is Button and link.text=="I think so" and not link.is_queued_for_deletion()): press("I think so")
	var slow: Dictionary=RoleDay.play(day_id,picks,false,{},0,late)
	var calm: Dictionary=RoleDay.play(day_id,picks)
	var said: String=game.report_text.text
	var End=load("res://game/ui/role_day_end.gd")
	check(met(slow)<met(calm) and said.contains(L.f("The day waited %d minutes for your decisions after the fair time.",[late.reduce(func(sum,part): return sum+part,0)])) and said.contains("With the waiting: %d." % End.known({"id":day_id,"dilemma":false,"job":{},"day":slow})),"the result says what the waiting cost: "+said.left(900))
	check(int(game.shell.settings.get_value(Days.SECTION,day_id,-1))==End.known({"id":day_id,"dilemma":false,"job":{},"day":calm}),"the best result counts the choices without the waiting")
	var record=LearnerRecord.new()
	record.load_record()
	var kept: Dictionary=record.data.attempts.back().lesson
	check(kept.id==day_id and kept.result.begins_with("%d of" % End.known({"id":day_id,"dilemma":false,"job":{},"day":calm})),"so does the learner record: %s" % [kept])
	for minutes in [[0,"within the fair time"],[1,"waited 1 minute for"],[2,"waited 2 minutes for"]]: check(Clock.cost({"id":day_id,"picks":picks,"dilemma":false,"job":{},"day":slow,"waited":[minutes[0],0]}).contains(minutes[1]),"its own sentence for %d" % minutes[0])
	Days.show_day(game,day_id,[])
	check(label()==null,"the next try has no clock unless it is asked for")
	await settle()

var reported: int=0

func cut_off() -> void:
	begin(50)
	label().advance(100000.0)
	var gone: int=label().clock.gone
	press(label().opened.options[picks[0]])
	await settle()
	check(label()!=null and label().clock.late==[gone] and label().clock.gone==0,"the next page has a fair time of its own")
	# The game was closed: only the file knows the day.
	Own.visit={}
	Own.kept={}
	Days.show_start(game,day_id)
	press(L.f("Go on with decision %d of %d",[2,RoleDay.followed(RoleDay.entry_for(day_id),[picks[0]]).moments.size()]))
	await settle()
	check(label()!=null and label().clock.late==[gone] and label().clock.stopped and label().clock.wpm==50,"a day that was cut off goes on with the clock standing still")
	# A place from before this change, and the same day in a career, have no clock.
	Own.visit={}
	Own.kept={}
	var role: Dictionary=RoleDay.entry_for(day_id)
	Place.keep("role_day/"+day_id,[role,{}],{"picks":[picks[0]],"version":0})
	Days.show_day(game,day_id,[picks[0]])
	check(label()==null,"an older place has no clock")
	begin()
	press(label().opened.options[picks[0]])
	Days.show_day(game,day_id,[picks[0]],Callable(),"",{"back":func(): Days.show_list(game),"done":func(_picks,_day): pass})
	check(label()==null,"a career has no clock")
	await settle()

func small_windows() -> void:
	game.shell.settings.set_value("accessibility","locale","es")
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	game.shell.apply_settings()
	L.select_locale("es")
	for window in [Vector2i(844,390),Vector2i(800,600)]:
		root.size=window
		Clock.show_offer(game,day_id)
		await settle(6)
		var sheet: Rect2=game.report_panel.get_global_rect().grow(1)
		check(pinned().is_visible_in_tree() and sheet.encloses(pinned().get_global_rect()),"the way without a clock is in sight in %s" % window)
		for pace in Clock.PACES:
			var link: Button=game.report_links.get_children().filter(func(one): return one is Button and one.text==L.t(pace[0]))[0]
			link.grab_focus()
			await settle()
			check(link.has_focus() and sheet.encloses(link.get_global_rect()),"the keys reach %s in %s" % [pace[0],window])
		check(not ["the ","clock","You "].any(func(word): return game.report_text.text.contains(word)),"the page is in Spanish: "+game.report_text.text)
		Clock.begin(game,day_id,100)
		await settle(6)
		sheet=game.report_panel.get_global_rect().grow(1)
		label().advance(100000.0)
		await settle()
		check(pinned().is_visible_in_tree() and sheet.encloses(pinned().get_global_rect()) and pinned().focus_mode==Control.FOCUS_ALL,"the clock and its stop are in sight in %s" % window)
		for option in label().opened.options:
			var link: Button=game.report_links.get_children().filter(func(one): return one is Button and one.text==option)[0]
			link.grab_focus()
			await settle()
			check(link.has_focus() and sheet.intersects(link.get_global_rect()),"the keys reach each answer in %s" % window)
		pinned().grab_focus()
		pinned().pressed.emit()
		check(label().clock.stopped and pinned().text.begins_with(L.t("Let the clock run")) and not ["the ","late","clock"].any(func(word): return (label().text+pinned().text).contains(word)),"the clock is in Spanish: "+label().text+pinned().text)
