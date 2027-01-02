extends "res://game/ui/desk_page.gd"
## #1517: the pages of an emergency drill, opened from Safety management, Emergency drills. First the minute after the alarm
## (#1721), then the count outside (#1724), then the way back to work (#1728) the week after (#1731) and the same drill again until it holds (#1733). The words are drafts in game/data/emergency_rehearsal.json and every page says so.

const Minute=preload("res://game/sim/first_minute.gd")
const Count=preload("res://game/sim/headcount.gd")
const Back=preload("res://game/sim/safe_return.gd")
const Series=preload("res://game/sim/drill_series.gd")
const Week=preload("res://game/sim/week_after.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const Replay=preload("res://game/ui/emergency_replay.gd")
const GROUPS={"all":"Say to everybody","one":"Say to one person","street":"Shout into the street","phone":"Say on the phone to the fire service"}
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
	var name: String=Minute.meant(run,id) # "" in an older save that sent somebody who could not be sent
	return text.replace("%s, ","") if name=="" else text % name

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
		var refused: String=Minute.hindrance(model())
		if refused.is_empty(): once(L.t("Sound the drill alarm") if run.is_empty() else L.t("Sound the drill alarm again"),"Alarm",func(): act(Minute.start(model()),first_minute))
		else: lines.append_array(["",L.t(refused)])
		if not run.is_empty(): link(L.t("Repeat until it holds"),repeat_drills)
	else: during(run,lines)
	back_link()
	finish(lines)

func during(run: Dictionary, lines: Array) -> void:
	var t: Dictionary=Minute.texts().minute
	var now: Dictionary=Minute.used(run)
	lines.append(L.f("DRILL · smoke at %s · %s of 1:00 · %d of %d words left",[L.dynamic(run.machine),clock(now.seconds),Minute.WORDS-now.words,Minute.WORDS]))
	this_time(run,lines)
	if run.said.is_empty(): lines.append_array(["",words(t.intro)])
	else: lines.append(L.f("You said last: %s",L.t("nothing, you listened") if run.said.back()==Minute.LISTEN else sentence(run,run.said.back())))
	lines.append_array(["",L.t("WHAT YOU SEE FROM THE DOOR")])
	var lives: Array=Minute.play(run)
	var hidden: int=0
	for index in lives.size():
		var one: Dictionary=run.people[index]
		var at=Minute.where(one,lives[index],now.seconds)
		if at!=null and Minute.reach(Vector2i(int(run.you[0]),int(run.you[1])),Vector2i(int(at[0]),int(at[1])))>Minute.ear(run):
			hidden+=1
			continue
		lines.append("  %s: %s" % [one.name,words(t.events.out) if at==null else words(t.events.cut) if lives[index].events.any(func(event): return event[1]=="cut" and event[0]<=now.seconds) else words(t.events.sent) if lives[index].has("walk") else words(t.events.leaves) if lives[index].start>=0 and lives[index].start<=now.seconds else words(t.doing[one.kind])])
	if hidden>0: lines.append("  "+L.f("%d more are too far away to see or to hear you.",hidden))
	if hidden>0 and Minute.possible(run,"back") and not Minute.offered(run,"back"): lines.append("  "+L.t("Nobody near you can be sent to them: whoever goes must be inside, hear you and have a way out clear of the smoke."))
	for group in GROUPS:
		var ids: Array=t.say.keys().filter(func(id): return t.say[id].to==group and Minute.offered(run,id))
		if ids.is_empty(): continue
		heading(GROUPS[group])
		for id in ids: once(L.f("%s · %d words · %d s",[sentence(run,id),Minute.words(id),Minute.takes(run.said,id,Minute.dial(run))]),"Say_"+id,func(): act(Minute.say(model(),id),first_minute)).disabled=id in run.said
	heading("Say nothing")
	once(L.t("Listen for 5 seconds"),"Listen",func(): act(Minute.say(model(),Minute.LISTEN),first_minute))
	once(L.t("Let the minute run out"),"RunOut",func(): act(Minute.finish(model()),first_minute))

## The replay and what each person did, in words and on the floor from above.
func after(run: Dictionary, lines: Array) -> void:
	var t: Dictionary=Minute.texts().minute
	var found: Dictionary=Minute.result(run)
	lines.append(L.f("THE DRILL · smoke at %s · %d of %d people were out after one minute",[L.dynamic(run.machine),found.out,run.people.size()]))
	this_time(run,lines)
	if Minute.detail(run)=="door": lines.append(words(t.locked))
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
		var state: String=words(t.asked[what[0]]) % str(what[1]) if not what.is_empty() else L.t("answers") if Count.answers(run,index) else L.t("no answer")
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
		once(L.f("Take %s off the message" if Count.is_named(run,index) else "Name %s as not accounted for",str(run.people[index].name)),"Name_%d" % index,func(): act(Count.name_inside(model(),index),headcount))
	once(L.f("Hand over the count: %d not accounted for",run.named.size()),"HandOver",func(): act(Count.finish(model()),headcount))

func seen(run: Dictionary) -> String:
	var text: Dictionary=Count.texts().stand[run.stand]
	match str(run.stand):
		"gate": return words(text.saw if Count.inside(run,Count.role_at(run,"driver")) else text.empty)
		"point":
			var guest: int=Count.role_at(run,"visitor")
			return words(text.missing if Count.inside(run,guest) else text.saw) % str(run.people[guest].name)
	var left: Array=range(run.people.size()).filter(func(index): return run.people[index].role!="driver" and Count.inside(run,index)).map(func(index): return str(run.people[index].name))
	return words(text.all) if left.is_empty() else words(text.saw) % ", ".join(left)

func counted(run: Dictionary, lines: Array) -> void:
	var t: Dictionary=Count.texts()
	var found: Dictionary=Count.result(run)
	lines.append(L.f("THE COUNT · you named %d · really inside: %d · %d seconds",[run.named.size(),found.inside,found.seconds]))
	lines.append(L.f("Inside and not named: %d. Named and safe: %d.",[found.missed,found.wrong]))
	lines.append(L.f("The list had %d names. %d people were on the site.",[found.on_list,found.on_site]))
	lines.append(seen(run))
	lines.append_array(["",L.t("YOUR COUNT AND WHO WAS REALLY INSIDE")])
	for line in found.lines:
		lines.append("  %s %s: %s" % [L.t("Right ·") if line.right else L.t("Named and safe ·") if Count.is_named(run,line.index) else L.t("Wrong ·"),run.people[line.index].name,words(t.why[line.why])])
	lines.append_array(["",L.t("WHAT THE MORNING LIST DID TO THE COUNT")])
	if found.gaps.is_empty(): lines.append("  "+L.t("Nothing was missing on the list."))
	for gap in found.gaps: lines.append("  "+words(t.gap[gap[0]]) % str(gap[1]))
	lines.append_array(["",L.f("PRACTISE NEXT · %s",words(t.next[found.next])),"",words(t.assumed)]+sources(["account","everyone","wardens"]))

# ---------------------------------------------------------------- when is it safe to return? (#1728)

var who: int=0

func machine_name(run: Dictionary, index: int) -> String:
	return "%d. %s" % [index+1,L.dynamic(run.machines[index].name)]

func safe_return() -> void:
	var t: Dictionary=Back.texts()
	var run: Dictionary=Minute.data(model()).get("back",{})
	begin("WHEN IS IT SAFE TO RETURN?","safe_return")
	main.report_text.set_meta("story",true)
	var lines: Array=[words(Minute.texts().draft),""]
	if run.is_empty() or run.closed:
		if run.is_empty(): lines.append_array([words(t.intro),"",words(t.assumed)]+sources(["restart","wardens"]))
		else: returned(run,lines)
		var refused: String=Minute.refusal(model())
		if refused.is_empty(): once(L.t("Start the drill") if run.is_empty() else L.t("Hold the drill again"),"StartReturn",func(): act(Back.start(model()),safe_return))
		else: lines.append_array(["",L.t(refused)])
	else: returning(run,lines)
	back_link()
	finish(lines)

func check_links(run: Dictionary, ids: Array) -> void:
	for id in ids:
		var tag: String=id.replace(":","_")
		if id in run.checked and not Back.done(run,id): once(L.f("Put right: %s",words(Back.texts().checks[Back.kind_of(id)].mend))+" · 3 min","Mend_"+tag,func(): act(Back.mend(model(),id),safe_return))
		else: once(words(Back.texts().checks[Back.kind_of(id)].name)+(" · "+L.t("in order") if Back.done(run,id) else " · 1 min"),"Check_"+tag,func(): act(Back.check(model(),id),safe_return)).disabled=Back.done(run,id)

func customer(run: Dictionary) -> String:
	var t: Dictionary=Back.texts()
	var call: String=words(t.calls.broken if not run.replies.is_empty() and run.replies.back()=="atonce" else t.calls.rings[run.replies.size()])
	var order: Dictionary=run.order
	if order.name=="": return call
	return call+" "+L.f("The order: %s, promised for minute %d.",[L.job(order.name),int(order.due)])

func returning(run: Dictionary, lines: Array) -> void:
	var t: Dictionary=Back.texts()
	lines.append(L.f("DRILL · %d min since the alarm went silent · %d of %d checks done",[Back.minutes(run),Back.checks(run).filter(func(id): return Back.done(run,id)).size(),Back.checks(run).size()]))
	if run.checked.is_empty(): lines.append_array(["",words(t.intro)])
	if Back.ringing(run): lines.append_array(["",L.t("THE TELEPHONE RINGS"),"  "+customer(run)])
	var found: Array=run.checked.filter(func(id): return Back.faulty(run,id) and not Back.done(run,id))
	if not found.is_empty(): lines.append_array(["",L.t("NOT IN ORDER")])
	for id in found: lines.append("  "+(machine_name(run,id.to_int())+": " if id.contains(":") else "")+words(t.checks[Back.kind_of(id)].found))
	lines.append_array(too_early(run))
	lines.append_array(["",L.t("WHO MAY SAY YES"),"  "+(L.f("%s, to each machine without an open check.",run.yes) if run.yes!="" else L.t("The owner, on the telephone, to each machine without an open check.") if run.owner else L.t("Nobody has said yes yet."))])
	if model().s.has("business") and not model().s.has("delegation") and int(model().s.business.get("lead",-1))<0: lines.append("  "+L.t("No lead is named here, so only the owner may decide, on the telephone. On a real site that person is named before the day it matters."))
	lines.append_array(["",L.t("THE MACHINES")])
	for index in run.machines.size():
		var one: Dictionary=Back.started(run,index)
		lines.append("  %s: %s" % [machine_name(run,index),L.f("off, %d checks open",Back.open_checks(run,index).size()) if one.is_empty() else L.t("running")])
		if not one.is_empty(): lines.append_array(harm(run,one.open))
	if Back.ringing(run):
		heading("The telephone")
		for answer in Back.REPLIES: once(words(t.replies[answer]),"Reply_"+answer,func(): act(Back.reply(model(),answer),safe_return))
	heading("Before anybody goes in")
	check_links(run,Back.OUTSIDE)
	if run.yes=="" and not run.owner:
		heading("Who says yes?")
		var crew: Array=range(model().s.workers.size()).filter(func(index): return Safety.present(model(),index))
		if not crew.is_empty():
			var person: int=crew[who%crew.size()]
			link(L.f("Person: %s (change)",worker_name(person)),func():
				who+=1
				safe_return()).name="Person"
			once(L.f("Ask %s to decide · 1 min",worker_name(person)),"AskYes",func(): act(Back.ask(model(),person),safe_return))
		if not Back.somebody_may(model()): once(L.t("Nobody here may decide: call the owner · 5 min"),"AskOwner",func(): act(Back.ask_owner(model()),safe_return))
	heading("Inside, once people may go in")
	check_links(run,["cause"])
	for index in run.machines.size():
		if not Back.started(run,index).is_empty(): continue
		heading(machine_name(run,index))
		check_links(run,Back.of_machine(index))
		var missing: int=Back.open_checks(run,index).size()
		once(L.f("Start %s with %d checks open",[machine_name(run,index),missing]) if missing>0 else L.f("Start %s",machine_name(run,index)) if run.yes!="" or run.owner else L.f("Start %s without a yes",machine_name(run,index)),"Start_%d" % index,func(): act(Back.start_machine(model(),index),safe_return))
	heading("Or not today")
	once(L.t("Leave the other machines off and end the drill"),"LeaveOff",func(): act(Back.finish(model()),safe_return))

## Somebody went in before it was allowed. What a start shows already is not said twice.
func too_early(run: Dictionary) -> Array:
	var ids: Array=Back.early(run).filter(func(id): return not run.started.any(func(one): return id in one.open))
	if ids.is_empty(): return []
	return ["",L.t("SOMEBODY WENT IN TOO EARLY")]+ids.map(func(id): return "  "+L.f("Still open then: %s.",words(Back.texts().checks[id].name))+" "+words(Back.texts().checks[id].harm))

## What an open check would have found. Where nothing was wrong, that was luck, and the page says so.
func harm(run: Dictionary, missed: Array) -> Array:
	var out: Array=[]
	for id in missed:
		var text: Dictionary=Back.texts().checks[Back.kind_of(id)]
		out.append("    "+L.f("Not checked: %s",words(text.name)))
		out.append("      "+(words(text.found)+" "+words(text.harm) if Back.faulty(run,id) else L.t("This time nothing was wrong there. Nobody knew that at the start.")))
	return out

func returned(run: Dictionary, lines: Array) -> void:
	var t: Dictionary=Back.texts()
	var found: Dictionary=Back.result(run)
	lines.append(L.f("THE RETURN · %d of %d machines started · %d minutes",[run.started.size(),run.machines.size(),found.minutes]))
	lines.append(L.f("Every check, every repair and the yes take %d minutes together.",found.whole))
	if not run.replies.is_empty(): lines.append(L.t("Each answer to the customer takes 1 minute on top of that."))
	if not found.hurt.is_empty(): lines.append(words(t.cost))
	lines.append_array(too_early(run))
	lines.append_array(["",L.t("THE MACHINES")])
	var told: Array=[]
	for index in run.machines.size():
		var one: Dictionary=Back.started(run,index)
		lines.append("  %s: %s" % [machine_name(run,index),L.t("stayed off") if one.is_empty() else L.t("started with every check done and a yes") if one.yes else L.t("started without a yes") if one.open.is_empty() else L.f("started with %d checks open",one.open.size())])
		if one.is_empty(): continue
		lines.append_array(harm(run,one.open.filter(func(id): return id not in told)))
		told.append_array(one.open)
	if found.hurried: lines.append_array(["",L.t("THE CUSTOMER"),"  "+words(t.hurried)])
	elif not run.replies.is_empty(): lines.append_array(["",L.t("THE CUSTOMER"),"  "+words(t.honest)])
	lines.append_array(["",L.f("PRACTISE NEXT · %s",words(t.next[found.next])),"",words(t.assumed)]+sources(["restart","wardens"]))

# ---------------------------------------------------------------- the week after (#1731)

var facing: int=-1 # whom you are about to visit

func week_after() -> void:
	facing=-1
	week_page()

func week_page() -> void:
	var t: Dictionary=Week.texts()
	var run: Dictionary=Minute.data(model()).get("week",{})
	var step: int=int(run.get("step",0))
	begin("THE WEEK AFTER","week_after")
	main.report_text.set_meta("story",true)
	var lines: Array=[words(Minute.texts().draft),words(t.assumed),""]
	if run.is_empty() or step==Week.END:
		if run.is_empty(): lines.append_array([words(t.intro) % L.t("a machine"),"",words(t.parts)]+sources(["support"]))
		else: month_later(run,lines)
		var refused: String=Minute.refusal(model())
		if refused.is_empty(): once(L.t("Start the week") if run.is_empty() else L.t("Live the week again"),"StartWeek",func(): act(Week.start(model()),week_after))
		else: lines.append_array(["",L.t(refused)])
	else:
		lines.append(L.f("EXERCISE · %s",words(t.days[step])))
		if step in Week.HOURS: an_hour(run,lines)
		elif step==1: the_question(run,lines)
		else: the_plan(run,lines)
	back_link()
	finish(lines)

func visit_lines(run: Dictionary, step: int) -> Array:
	var t: Dictionary=Week.texts()
	var out: Array=[]
	for at in run.visits.size():
		var visit: Dictionary=run.visits[at]
		if int(visit.step)==step: out.append_array(["  "+L.f("You to %s: “%s”",[run.people[int(visit.person)],words(t.say[visit.say])]),"    "+words(t.people[Week.ROLES[int(visit.person)]].reply[Week.reply(run,at)])])
	return out

func yesterday(run: Dictionary, step: int, lines: Array) -> void:
	var said: Array=visit_lines(run,step)
	if not said.is_empty(): lines.append_array(["",L.t("YESTERDAY")]+said)

func part(run: Dictionary, person: int) -> String:
	return "%s (%s)" % [run.people[person],words(Week.texts().people[Week.ROLES[person]].part)]

func an_hour(run: Dictionary, lines: Array) -> void:
	var t: Dictionary=Week.texts()
	var step: int=int(run.step)
	if step==0: lines.append_array([words(t.intro) % L.dynamic(run.machine),words(t.rule)])
	else: lines.append(words(t.promise[run.promise].now))
	lines.append_array(["",L.t("WHAT YOU SEE")])
	for person in Week.ROLES.size(): lines.append("  %s %s" % [part(run,person),words(t.people[Week.ROLES[person]].seen[str(Week.DAYS[step])])])
	var said: Array=visit_lines(run,step)
	if not said.is_empty(): lines.append_array(["",L.t("TODAY")]+said)
	if facing>=0:
		heading(L.f("What do you say first to %s?",str(run.people[facing])))
		for say in Week.SAYS: once(words(t.say[say]),"Say_"+say,func():
			var person: int=facing
			facing=-1
			act(Week.visit(model(),person,say),week_page))
		once(L.t("Visit somebody else"),"Nobody",week_after)
		return
	heading(L.f("Whom do you visit? %d minutes left",Week.minutes_left(run)))
	for person in Week.ROLES.size():
		once(L.f("%s · 20 min",part(run,person)),"Visit_%d" % person,func():
			facing=person
			week_page()).disabled=Week.visited(run,person,step)
	once(L.t("End the hour here"),"GoOn",func(): act(Week.go_on(model()),week_after))

func the_question(run: Dictionary, lines: Array) -> void:
	var t: Dictionary=Week.texts()
	lines.append(words(t.asked))
	yesterday(run,0,lines)
	heading("What do you answer?")
	for promise in Week.PROMISES: once(words(t.promise[promise].say),"Answer_"+promise,func(): act(Week.answer(model(),promise),week_after))

func the_plan(run: Dictionary, lines: Array) -> void:
	var t: Dictionary=Week.texts()
	lines.append(words(t.ordinary))
	for item in run.plan: lines.append("  "+L.f("In the plan: %s",words(t.plan[item].do)))
	yesterday(run,2,lines)
	heading("The plan for next week")
	for item in Week.PLANS: once(words(t.plan[item].do),"Plan_"+item,func(): act(Week.put_in_plan(model(),item),week_after)).disabled=item in run.plan

func month_later(run: Dictionary, lines: Array) -> void:
	var t: Dictionary=Week.texts()
	var found: Dictionary=Week.result(run)
	lines.append(L.f("A MONTH LATER · %d of %d people had a visit or a call that was about them",[Week.ROLES.size()-found.left.size(),Week.ROLES.size()]))
	for person in Week.ROLES.size():
		lines.append("  %s %s" % [part(run,person),words(t.people[Week.ROLES[person]].month["alone" if Week.ROLES[person] in found.left else "heard"])])
	lines.append_array(["",L.t("WHAT YOU TOLD THE CREW"),"  "+L.f("“%s”",words(t.promise[run.promise].say)),"  "+words(t.promise[run.promise]["waited" if found.waited else "month"])])
	var other: String="honest" if run.promise=="comfort" else "comfort"
	lines.append_array([L.t("And if you had said the other sentence:"),"  "+L.f("“%s”",words(t.promise[other].say)),"  "+words(t.promise[other].month),"",L.t("THE FIRST ORDINARY WEEK")])
	for item in run.plan: lines.append_array(["  "+words(t.plan[item].do),"    "+words(t.plan[item].month)])
	lines.append_array(["",L.f("TRY NEXT · %s",words(t.next[found.next])),"",L.t("YOUR VISITS")]+visit_lines(run,0)+visit_lines(run,2)+["",words(t.parts)]+sources(["support"]))

# ---------------------------------------------------------------- the same drill until it holds (#1733)

const SHOWN=6 # drills of each part on the page

func turn_text(hour: String, detail: String) -> String:
	var t: Dictionary=Series.texts()
	return "%s · %s" % [words(t.hour[hour]),words(t.detail[detail])]

func this_time(run: Dictionary, lines: Array) -> void:
	if not run.has("turn"): return
	lines.append(L.f("THIS TIME · %s",turn_text(run.turn.hour,run.turn.detail)))
	if run.turn.away!="": lines.append(L.f("%s is away in this drill, and everybody stands somewhere else.",str(run.turn.away)))

func repeat_drills() -> void:
	var t: Dictionary=Series.texts()
	begin("REPEAT UNTIL IT HOLDS","repeat_drills")
	main.report_text.set_meta("story",true)
	var lines: Array=[words(Minute.texts().draft),"",words(t.intro),words(t.standard),""]
	var weak: Dictionary=Series.weak(model())
	lines.append(L.f("PRACTISE NEXT · %s",words(t.part[weak.part])))
	lines.append("  "+words(t.weak[weak.key] if t.weak.has(weak.key) else Minute.texts()[Minute.PARTS[weak.part]].next[weak.key]))
	if weak.times>1: lines.append("  "+L.f("The same weak point in %d of the last %d drills.",[weak.times,weak.of]))
	for part in Minute.PARTS:
		var done: Array=Series.rows(model(),part)
		lines.append_array(["",words(t.part[part])+" · "+(L.t("not practised yet") if done.is_empty() else L.t("it holds") if Series.holds(done) else L.f("good drills in a row: %d",Series.in_a_row(done)))])
		for at in range(maxi(0,done.size()-SHOWN),done.size()): lines.append("  "+row_text(part,done[at],done[at-1] if at>0 else {}))
		if done.any(func(row): return row.get("detail","none")=="door"): lines.append("  "+words(Minute.texts().minute.locked))
		if done.size()>1: lines.append("  "+L.f("From the first of these drills to the last: %s",changes(part,done[-1],done[maxi(0,done.size()-SHOWN)])))
	lines.append_array(["",words(t.assumed)])
	var run: Dictionary=Minute.data(model()).get("minute",{})
	if not run.is_empty() and not run.closed: link(L.t("Go on with the open minute"),first_minute).name="OpenMinute"
	else:
		var turn: Dictionary=Series.next_turn(model())
		var refused: String=Minute.hindrance(model(),turn)
		if refused.is_empty(): once(L.f("Sound the next alarm: %s",turn_text(turn.hour,turn.detail)),"NextAlarm",func(): act(Minute.start(model(),turn),first_minute))
		else: lines.append_array(["",L.t(refused)])
	link(words(t.part.count),headcount).name="GoCount"
	link(words(t.part.restart),safe_return).name="GoReturn"
	back_link()
	finish(lines)

func row_text(part: String, row: Dictionary, before: Dictionary) -> String:
	var t: Dictionary=Series.texts()
	var out: String=L.f("Minute %d",int(row.at))
	if part=="minute": out+=" · "+turn_text(row.get("hour","now"),row.get("detail","none"))
	out+=" · "+words(t.missed[part]) % [int(row.missed),int(row.people)]+(" · "+L.f("named and safe: %d",int(row.extra)) if int(row.get("extra",0))>0 else "")+" · "+clock(int(row.seconds))
	if part=="minute": out+=" · "+L.f("%d words",int(row.words))
	return out if before.is_empty() else out+" ("+changes(part,row,before)+")"

## Each measure against an earlier drill, with its sign; less is better in all three.
func changes(part: String, row: Dictionary, before: Dictionary) -> String:
	var out: Array=[L.f("missed %+d",int(row.missed)-int(before.missed)),L.f("time %+d s",int(row.seconds)-int(before.seconds))]
	if part=="minute": out.append(L.f("words %+d",int(row.words)-int(before.words)))
	return ", ".join(out)
