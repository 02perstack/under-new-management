extends "res://game/ui/desk_page.gd"
## #1517: the pages of an emergency drill, opened from Safety management, Emergency drills. First the minute after the alarm
## (#1721). The words are drafts in game/data/emergency_rehearsal.json and every page says so.

const Minute=preload("res://game/sim/first_minute.gd")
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
