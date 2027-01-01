extends "res://game/ui/desk_page.gd"
## #1517: the pages of an emergency drill, opened from Safety management, Emergency drills. First the minute after the alarm
## (#1721), then the count outside (#1724). The words are drafts in game/data/emergency_rehearsal.json and every page says so.

const Minute=preload("res://game/sim/first_minute.gd")
const Count=preload("res://game/sim/headcount.gd")
const Replay=preload("res://game/ui/emergency_replay.gd")
const GROUPS={"all":"Say to everybody","one":"Say to one person","phone":"Say on the phone to the fire service"}
const DRILLS="SAFETY MANAGEMENT"

func desk_title() -> String:
	return DRILLS

func words(value) -> String:
	return str(value.es if L.spanish() else value.en)

func clock(second: int) -> String:
	return "%d:%02d" % [second/60,second%60]

## `from`: the tab that Back returns to.
func enter(from: Callable, page_opener: Callable) -> void:
	main.inspector_history.step(main,DRILLS,from,page_opener)

func back_link() -> void:
	link(L.t("Emergency drills"),func(): main.inspector_history.up(main,DRILLS,func(): main.operations_desk.safety_management.open_drills()))

func sentence(run: Dictionary, id: String) -> String:
	var text: String=words(Minute.texts().minute.say[id].text)
	return text % Minute.meant(run,id) if text.contains("%s") else text

func event_text(event: Array) -> String:
	var text: String=words(Minute.texts().minute.events[event[1]])
	return text % str(event[2]) if text.contains("%s") else text

## A page whose buttons spend time: one press does one thing. The button that was pressed keeps its place and the focus, and
## where it is gone the focus stands on the text, so a second Enter or a double click never says a sentence nobody has read.
func once(label: String, name: String, action: Callable) -> Button:
	var button: Button=link(label,func():
		action.call()
		keep_focus(name))
	button.name=name
	button.gui_input.connect(func(event: InputEvent): if event is InputEventMouseButton and event.double_click: button.accept_event())
	return button

func keep_focus(name: String) -> void:
	(func():
		var at: Control=main.report_links.get_node_or_null(name)
		if at==null:
			at=main.report_text
			at.focus_mode=Control.FOCUS_ALL
			at.focus_exited.connect(func(): at.focus_mode=Control.FOCUS_NONE,CONNECT_ONE_SHOT)
		at.grab_focus()
		if at is Button: main.report_scroll.ensure_control_visible(at)).call_deferred()

func first_minute() -> void:
	var t: Dictionary=Minute.texts().minute
	var run: Dictionary=Minute.data(model()).get("minute",{})
	begin("THE FIRST MINUTE","first_minute")
	main.report_text.set_meta("story",true)
	var lines: Array=[words(Minute.texts().draft),""]
	if run.is_empty() or run.closed:
		if run.is_empty(): lines.append_array([words(t.intro),"",words(t.assumed)])
		else: after(run,lines)
		var refused: String=Minute.refusal(model())
		if refused.is_empty(): once(L.t("Sound the drill alarm") if run.is_empty() else L.t("Sound the drill alarm again"),"Alarm",func(): act(Minute.start(model()),first_minute))
		else: lines.append_array(["",L.t(refused)])
	else: during(run,lines)
	back_link()
	finish(lines)

func during(run: Dictionary, lines: Array) -> void:
	var t: Dictionary=Minute.texts().minute
	var now: Dictionary=Minute.used(run)
	lines.append(L.f("DRILL · smoke at %s · %s of 1:00 · %d of %d words left",[L.dynamic(run.machine),clock(now.seconds),Minute.WORDS-now.words,Minute.WORDS]))
	if run.said.is_empty(): lines.append_array(["",words(t.intro)])
	else: lines.append(L.f("You said last: %s",L.t("nothing, you listened") if run.said.back()==Minute.LISTEN else sentence(run,run.said.back())))
	lines.append_array(["",L.t("WHAT YOU SEE FROM THE DOOR")])
	var lives: Array=Minute.play(run)
	var hidden: int=0
	for index in lives.size():
		var one: Dictionary=run.people[index]
		var at=Minute.where(one,lives[index],now.seconds)
		if at!=null and Minute.reach(Vector2i(int(run.you[0]),int(run.you[1])),Vector2i(int(at[0]),int(at[1])))>Minute.EAR:
			hidden+=1
			continue
		lines.append("  %s: %s" % [one.name,words(t.events.out) if at==null else words(t.events.leaves) if lives[index].start>=0 and lives[index].start<=now.seconds else words(t.doing[one.kind])])
	if hidden>0: lines.append("  "+L.f("%d more are too far away to see or to hear you.",hidden))
	for group in GROUPS:
		var ids: Array=t.say.keys().filter(func(id): return t.say[id].to==group and Minute.possible(run,id))
		if ids.is_empty(): continue
		heading(GROUPS[group])
		for id in ids: once(L.f("%s · %d words · %d s",[sentence(run,id),Minute.words(id),Minute.takes(run.said,id)]),"Say_"+id,func(): act(Minute.say(model(),id),first_minute)).disabled=id in run.said
	heading("Say nothing")
	once(L.t("Listen for 5 seconds"),"Listen",func(): act(Minute.say(model(),Minute.LISTEN),first_minute))
	once(L.t("Let the minute run out"),"RunOut",func(): act(Minute.finish(model()),first_minute))

## The replay and what each person did, in words and on the floor from above.
func after(run: Dictionary, lines: Array) -> void:
	var t: Dictionary=Minute.texts().minute
	var found: Dictionary=Minute.result(run)
	lines.append(L.f("THE DRILL · smoke at %s · %d of %d people were out after one minute",[L.dynamic(run.machine),found.out,run.people.size()]))
	lines.append(L.f("Words: %d of %d. In the first half of the minute: %d, in the second: %d.",[found.words,Minute.WORDS,found.early,found.late]))
	if found.late>found.early: lines.append(L.t("You used more words the longer it lasted. Short sentences are easiest to follow when it gets crowded."))
	lines.append(L.t("The call had none of its three facts.") if found.facts.is_empty() else L.f("The call said: %s.",", ".join(found.facts.map(func(id): return words(t.facts[id])))))
	if found.claimed>0: lines.append(L.f("You said that everybody was out. At that second %d people were still inside.",found.claimed))
	if found.rumour_at>=0:
		lines.append(L.f("At %s the street heard “on fire”. %s",[clock(found.rumour_at),L.t("The facts never followed.") if found.facts_at<0 else L.f("The facts were known at %s.",clock(found.facts_at))]))
	lines.append_array(["",L.f("PRACTISE NEXT · %s",words(t.next[found.next])),"",L.t("WHAT EACH PERSON DID")])
	for index in run.people.size():
		var one: Dictionary=run.people[index]
		lines.append("%s (%s)" % [one.name,words(t.doing[one.kind])])
		for event in found.people[index].events: lines.append("  %s  %s" % [clock(event[0]),event_text(event)])
	lines.append_array(["",words(t.assumed)]+([words(t.parts)] if Minute.frozen(run)>=0 else []))
	var replay=Replay.new(model(),run)
	main.session_panels.add_chart(replay)
	link(L.t("Play the minute"),func(): replay.play(main.reduced_motion)).name="PlayMinute"
	link(L.t("5 seconds back"),func(): replay.step(-5)).name="StepBack"
	link(L.t("5 seconds on"),func(): replay.step(5)).name="StepOn"

# ---------------------------------------------------------------- is everybody here? (#1724)

func sources(ids: Array) -> Array:
	var all: Dictionary=Minute.texts().sources
	return ["",L.t("PUBLIC SOURCES BEHIND THIS DRILL")]+ids.map(func(id): return "• %s %s (%s)" % [words(all[id].claim),all[id].title,all[id].url])

func headcount() -> void:
	var t: Dictionary=Count.texts()
	var run: Dictionary=Minute.data(model()).get("count",{})
	begin("IS EVERYBODY HERE?","headcount")
	main.report_text.set_meta("story",true)
	var lines: Array=[words(Minute.texts().draft),""]
	if run.is_empty(): lines.append_array([words(t.intro),"",words(t.assumed)]+sources(["account","everyone","wardens"]))
	elif run.closed: counted(run,lines)
	elif run.stand=="": choose_place(run,lines)
	else: counting(run,lines)
	if run.is_empty() or run.closed:
		once(L.t("Start the headcount") if run.is_empty() else L.t("Hold the headcount again"),"StartCount",func(): act(Count.start(model()),headcount))
		heading("The list of the morning")
		for habit in Count.HABITS:
			var on: bool=habit in Count.habits(model())
			link(L.f("Undo from tomorrow: %s",words(t.habits[habit].on)) if on else words(t.habits[habit].do),func(): act(Count.set_habit(model(),habit,not on),headcount)).name="Habit_"+habit
	back_link()
	finish(lines)

func this_morning(run: Dictionary) -> String:
	return L.t("The list is written as always.") if run.habits.is_empty() else L.f("New on this list: %s.",", ".join(run.habits.map(func(habit): return words(Count.texts().habits[habit].on))))

func choose_place(run: Dictionary, lines: Array) -> void:
	lines.append_array([words(Count.texts().intro),"",this_morning(run),L.t("You can stand in one place only.")])
	for place in Count.STANDS: once(words(Count.texts().stand[place].do),"Stand_"+place,func(): act(Count.stand(model(),place),headcount))

func counting(run: Dictionary, lines: Array) -> void:
	var t: Dictionary=Count.texts()
	lines.append(L.f("HEADCOUNT · %d names on the list · %d seconds so far",[range(run.people.size()).filter(func(index): return Count.listed(run,index)).size(),Count.seconds(run)]))
	lines.append(this_morning(run))
	if not run.away.is_empty(): lines.append(L.f("Marked as away today: %s",", ".join(run.away)))
	lines.append(seen(run))
	lines.append_array(["",L.t("THE NAMES")])
	for index in run.people.size():
		var one: Dictionary=run.people[index]
		if not Count.known(run,index): continue
		var what: Array=Count.knowledge(run,index)
		var state: String=L.t("answers") if Count.answers(run,index) else L.t("no answer") if what.is_empty() else words(t.asked[what[0]]) % str(what[1])
		lines.append("  %s%s (%s): %s" % [L.t("STILL INSIDE? ") if Count.is_named(run,index) else "",one.name,words(t.roles[one.role]),state])
	if Count.was_asked(run,Count.OTHERS) and Count.listed(run,Count.role_at(run,"driver")): lines.append("  "+words(t.asked.none))
	heading("Ask, 10 seconds each")
	for index in run.people.size():
		if not Count.listed(run,index) or Count.answers(run,index): continue
		once(L.f("Who saw %s last?",str(run.people[index].name)),"Ask_%d" % index,func(): act(Count.ask(model(),index),headcount)).disabled=Count.was_asked(run,index)
	once(L.t("Who is here or on the site and not on my list?"),"Ask_others",func(): act(Count.ask(model(),Count.OTHERS),headcount)).disabled=Count.was_asked(run,Count.OTHERS)
	heading("The message to the fire service")
	for index in run.people.size():
		if not Count.known(run,index) or Count.answers(run,index): continue
		once(L.f("Take %s off the message" if Count.is_named(run,index) else "Name %s as still inside",str(run.people[index].name)),"Name_%d" % index,func(): act(Count.name_inside(model(),index),headcount))
	once(L.f("Hand over the count: %d still inside",run.named.size()),"HandOver",func(): act(Count.finish(model()),headcount))

func seen(run: Dictionary) -> String:
	var text: Dictionary=Count.texts().stand[run.stand]
	var who: int=Count.role_at(run,"washroom" if run.stand=="door" else "visitor")
	if run.stand=="door" and who<0: return words(text.all)
	return words(text.saw) % str(run.people[who].name) if words(text.saw).contains("%s") else words(text.saw)

func counted(run: Dictionary, lines: Array) -> void:
	var t: Dictionary=Count.texts()
	var found: Dictionary=Count.result(run)
	lines.append(L.f("THE COUNT · you said %d still inside · really inside: %d · %d seconds",[run.named.size(),found.inside,found.seconds]))
	lines.append(L.f("The list had %d names. %d people were on the site.",[found.on_list,found.on_site]))
	lines.append(seen(run))
	lines.append_array(["",L.t("YOUR COUNT AND WHO WAS REALLY INSIDE")])
	for line in found.lines:
		lines.append("  %s %s: %s" % [L.t("Right ·") if line.right else L.t("Wrong ·"),run.people[line.index].name,words(t.why[line.why])])
	lines.append_array(["",L.t("WHAT THE MORNING LIST DID TO THE COUNT")])
	if found.gaps.is_empty(): lines.append("  "+L.t("Nothing was missing on the list."))
	for gap in found.gaps: lines.append("  "+words(t.gap[gap[0]]) % str(gap[1]))
	lines.append_array(["",L.f("PRACTISE NEXT · %s",words(t.next[found.next])),"",words(t.assumed)]+sources(["account","everyone","wardens"]))
