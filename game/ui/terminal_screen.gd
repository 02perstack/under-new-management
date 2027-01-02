extends VBoxContainer
## #2222, #2225, #2227, #2230, #2235, #2238, #2241: one shift of the container terminal on one page of the menu. The rules live in
## game/sim/terminal/yard.gd; this page reads its state and sends choices. Time stands still while the player thinks.
## Every place is one button: press it to choose its container, then press where it should go. That is the same for a
## mouse, a finger, the keyboard and a controller.

const Yard=preload("res://game/sim/terminal/yard.gd")
const Ghost=preload("res://game/sim/terminal/ghost.gd")
const Causes=preload("res://game/sim/terminal/causes.gd")
const Save=preload("res://game/sim/terminal/terminal_save.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")
const FIRST="res://Training/terminal-first-yard.json"
const PLAY="terminal"
const START="terminal_start"
const RESULT="terminal_result"
const JOURNEY="terminal_journey"
const TEXT_PAGES=[START,RESULT,JOURNEY] # the arrows also scroll these
const SAVED="This shift is saved on this computer after everything you do. Close the game and go on later as you like."
const UNSAVED="This shift could not be saved on this computer. You can go on playing, but closing the game loses what you did since the last save."
## Each destination has a letter, in the name of the container, and a shape: one for each train, and the last for the road.
const SHAPES=["square","diamond","plus","triangle with the point up","two bars"]
const FIRST_WORDS="Choose a container, then the place where it should go."
const NEWS=4 # so many of the last events stand in the line above the button, and half of them in a small window

## What a refusal is called in the narrow space under a stack. Pressing the place says it in full.
const SHORT={"This stack is full.":"Full","A crane is working at this stack.":"Crane at work","The container stands there already.":"It is here"}
const MISSED={
	"missed_road":"%s had not arrived yet.",
	"missed_gate":"%s was still on its truck at the gate.",
	"missed_back":"The driver of %s could not wait longer and had taken it back.",
	"missed_crane":"%s was hanging on a crane.",
	"missed_buried":"Other containers stood on top of %s.",
	"missed_free":"%s stood free and was not loaded before the cut-off.",
	"missed_driver":"The driver who came for %s could not wait longer and left without it.",
	"missed_shift":"The driver who came for %s was still waiting when the shift ended."}

## What held a late container. Each names a choice or a circumstance, never a person.
const HELD={
	"road":"its truck was still on the road",
	"queue":"its truck stood behind the gate, because other trucks filled the lanes",
	"full":"no stack had room for it",
	"buried":"%s stood on top of it",
	"crane":"it hung on a crane",
	"busy":"every crane did other work",
	"shut":"a crane was at work at every stack that had room",
	"free":"it could be lifted and a crane was free, but something else or nothing was chosen",
	"short":"its driver came so late in the shift that no lift could end in time"}
## What happened to a container, one line for each record.
const STEPS={
	"start":"It stood on stack %d when the shift began.",
	"truck_in":"Its truck came to the gate.",
	"placed":"It was put on stack %d.",
	"moved":"It was moved to stack %d.",
	"called":"A driver came for it.",
	"covered":"%s was put on top of it.",
	"uncovered":"%s was taken off it.",
	"driver_left":"Its driver could not wait longer and took it back.",
	"missed_driver":"Its driver could not wait longer and left without it.",
	"missed_shift":"The shift ended while its driver waited."}

var shell
var yard
var held: int=-1
var called: Array=[] # the containers whose drivers are here
var lanes: Array=[]
var piles: Array=[]
var train: Place
var waiters: VBoxContainer
var nobody: Label
var costs: Label
var cranes: Label
var timetable: Array=[]
var recent: Label
var said: Label
var help: Label
var kept: Label
var wait: Button

# ------------------------------------------------------------------ the three pages

static func scale_of(control: Control) -> float: return minf(1.0,UiTheme.window_scale(UiTheme.window_pixels(control.get_window()))) if control.is_inside_tree() else 1.0

## 44 pixels on the screen, also where a small window shrinks the whole picture.
static func finger(control: Control) -> float: return ceilf(44.0/maxf(scale_of(control),0.1))

static func for_a_finger(button: Button) -> Button:
	var fit=func(): button.custom_minimum_size.y=finger(button)
	fit.call()
	button.theme_changed.connect(fit) # the text grows when the window shrinks
	return button

static func text_of(words: Dictionary) -> String: return words["es" if L.spanish() else "en"]

## #2241: the saved shift for the title's Continue card, like a slot's data, when it is newer than `than`; else {}.
static func latest(than: int) -> Dictionary:
	if not FileAccess.file_exists(Save.path()): return {}
	var modified: int=FileAccess.get_modified_time(Save.path())
	if modified<=than: return {}
	var saved: Dictionary=Save.read()
	if not saved.has("yard"): return {}
	var s: Dictionary=saved.yard.s
	return {"terminal":true,"shift":s.number,"saved_at":Time.get_datetime_string_from_unix_time(modified+int(Time.get_time_zone_from_system().bias)*60),"current":{"business":{"shift":s.number},"minute":s.time/60}}

## The shift that is still running or was saved, the result of the last one, or the start page.
static func open(host) -> void:
	var saved: Dictionary={} if host.has_meta(PLAY) else Save.read()
	if saved.has("yard"): host.set_meta(PLAY,saved.yard)
	if host.has_meta(PLAY):
		if host.get_meta(PLAY).s.over: show_result(host)
		else: play(host)
		return
	var read: Dictionary=Yard.Site.read(FIRST)
	host.show_page(START,L.t("Container terminal"),L.t("A training game. What happens here is no forecast for a real site."))
	if read.has("problem"):
		add_line(host.menu_box,L.dynamic(read.problem))
		return
	if saved.has("problem"):
		add_line(host.menu_box,L.t(saved.problem),true)
		add_line(host.menu_box,L.t("The file stays on this computer, also when you start a new shift."))
	add_line(host.menu_box,text_of(read.site.title),true)
	add_line(host.menu_box,text_of(read.site.basis))
	for line in ["Trucks bring containers for three trains. The letter of a container is the letter of its train.",
		"Containers with the letter %s leave by road. A driver comes for each of them without a booking, and nobody knows when.",
		"Give each container a place, and load each train before its cut-off. You know which containers are booked, but not when their trucks come.",
		"A crane takes only the top container of a stack. What you put down in a near place may have to step aside later.",
		"A driver waits %d minutes at most, then leaves.",
		"Time stands still while you think. It goes on when both cranes are at work, or when you press “Wait for the next event”."]:
		add_line(host.menu_box,L.f(line,[int(read.site.work.patience_seconds)/60]) if line.contains("%d") else L.f(line,[read.site.shift.road.letter]) if line.contains("%s") else L.t(line))
	for_a_finger(host.add_action(L.t("Start the shift"),func(): begin(host,read.site,last_shift(host)),false,host.page_bar)).theme_type_variation="AccentButton"

static func last_shift(host) -> int:
	var number=host.settings.get_value("terminal","last_shift",1)
	return number if number is int and number>0 else 1

static func begin(host, site: Dictionary, number: int) -> void:
	var made=Yard.new()
	var refusal: String=made.start(site,number)
	assert(refusal.is_empty(),refusal)
	Save.clear()
	host.set_meta(PLAY,made)
	play(host)

static func play(host) -> void:
	host.show_page(PLAY,L.t("Container terminal"))
	host.page_scroll[PLAY]=0
	host.heading.visible=scale_of(host)>=0.6 # the yard needs the room; the line with the time stays
	if host.get_meta(PLAY).s.time==0: host.page_focus.erase(PLAY) # a new shift begins at the gate
	var view=new()
	view.name="Terminal"
	host.menu_box.add_child(view)
	view.setup(host,host.get_meta(PLAY))

static func add_line(into: Container, text: String, strong: bool=false) -> Label:
	var line:=Label.new()
	line.text=text
	line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if strong: line.add_theme_font_override("font",UiTheme.heading_font())
	into.add_child(line)
	return line

static func show_result(host) -> void:
	var done=host.get_meta(PLAY)
	var result: Dictionary=done.result()
	host.show_page(RESULT,L.t("The shift is over"),L.t("A training game. What happens here is no forecast for a real site."))
	host.page_scroll[RESULT]=0
	add_line(host.menu_box,L.t("What left"),true)
	for i in result.trains.size(): add_line(host.menu_box,train_name(done,i)+": "+L.f("left with %d of %d containers.",[result.trains[i].left,result.trains[i].all]))
	if result.road.all>0: add_line(host.menu_box,L.f("By road: %d of %d containers left with their drivers.",[result.road.left,result.road.all]))
	add_line(host.menu_box,L.t("What waited"),true)
	if result.trucks>0: add_line(host.menu_box,L.f("Trucks at the gate: %d. They waited %d minutes on average, and the longest wait was %d minutes.",[result.trucks,roundi(result.waited/60.0/result.trucks),roundi(result.longest/60.0)]))
	if result.back>0: add_line(host.menu_box,L.f("Drivers who could not wait longer and drove back: %d.",[result.back]))
	if result.empty>0: add_line(host.menu_box,L.f("Drivers who could not wait longer and left without their container: %d.",[result.empty]))
	add_line(host.menu_box,L.f("Containers still in the yard: %d.",[result.in_yard]))
	add_line(host.menu_box,L.f("Extra lifts, from one stack to another: %d.",[result.extra]))
	add_line(host.menu_box,L.t("What was not away on time"),true)
	if result.missed.is_empty(): add_line(host.menu_box,L.t("Nothing. Every container left on time."))
	else: add_line(host.menu_box,L.t("Choose one to read its journey backwards."))
	for one in result.missed: for_a_finger(host.add_action(L.f(MISSED[one.reason],[done.s.boxes[one.box].name]),func(): show_journey(host,one.box))).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	beside_the_ghost(host,done,result)
	for_a_finger(host.add_action(L.t("Play the same shift again"),func(): begin(host,done.s.site,done.s.number),false,host.page_bar))
	for_a_finger(host.add_action(L.t("Next shift"),func(): begin(host,done.s.site,done.s.number+1),false,host.page_bar)).theme_type_variation="AccentButton"

## #2238: the same shift by the rule of the Ghost, number beside number, and what made the difference.
static func beside_the_ghost(host, done, result: Dictionary) -> void:
	# Counted once for each shift; the page opens again after every journey.
	if not host.has_meta("terminal_ghost") or host.get_meta("terminal_ghost")[0]!=done: host.set_meta("terminal_ghost",[done,Ghost.compare(done)])
	var found: Dictionary=host.get_meta("terminal_ghost")[1]
	var ghost: Dictionary=found.result
	add_line(host.menu_box,L.t("The same shift without you"),true)
	add_line(host.menu_box,L.t("The Ghost met the same trucks and trains.")+" "+L.t(Ghost.RULE))
	add_line(host.menu_box,verdict(result,ghost)).name="Verdict"
	var rows: Array=[[L.t("What is counted"),L.t("You"),L.t("The Ghost")]]
	for i in result.trains.size(): rows.append([L.f("On train %s, of %d",[result.trains[i].letter,result.trains[i].all]),str(result.trains[i].left),str(ghost.trains[i].left)])
	if result.road.all>0: rows.append([L.f("Left by road, of %d",[result.road.all]),str(result.road.left),str(ghost.road.left)])
	rows.append([L.t("Not away on time"),str(result.missed.size()),str(ghost.missed.size())])
	rows.append([L.t("Minutes that all drivers waited"),str(roundi(result.waited/60.0)),str(roundi(ghost.waited/60.0))])
	rows.append([L.t("Extra lifts"),str(result.extra),str(ghost.extra)])
	var table:=GridContainer.new()
	table.name="Ghost"
	table.columns=3
	table.add_theme_constant_override("h_separation",18)
	host.menu_box.add_child(table)
	for row in rows:
		for i in 3:
			var cell:=add_line(table,row[i],row==rows[0])
			cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			cell.size_flags_stretch_ratio=2.0 if i==0 else 1.0
			if i==0 or row==rows[0]: continue
			UiTheme.set_accessible(cell,"%s, %s: %s" % [row[0],rows[0][i],row[i]],"")
	if found.turns.is_empty():
		add_line(host.menu_box,L.t("Every choice had the same worth as the choice of the Ghost."))
		return
	add_line(host.menu_box,L.t("What made the largest difference"),true)
	add_line(host.menu_box,turn_text(done,found.turns[0])).name="Turn"
	var other: Array=found.turns.filter(func(turn): return helped(turn)!=helped(found.turns[0]))
	if not other.is_empty(): add_line(host.menu_box,(L.t("What helped most:") if helped(other[0]) else L.t("What cost most:"))+" "+turn_text(done,other[0]))
	add_line(host.menu_box,L.t("Counted by letting the Ghost finish the shift, once from before and once from after that moment."))

static func helped(turn: Dictionary) -> bool: return turn.late<0 or turn.late==0 and turn.waited<0

static func verdict(mine: Dictionary, ghost: Dictionary) -> String:
	var late: int=mine.missed.size()-ghost.missed.size()
	if late<0: return L.f("You did better than the Ghost. Containers late: %d with you, %d with the Ghost.",[mine.missed.size(),ghost.missed.size()])
	if late>0: return L.f("You did worse than the Ghost. Containers late: %d with you, %d with the Ghost.",[mine.missed.size(),ghost.missed.size()])
	var waited: int=roundi(mine.waited/60.0)-roundi(ghost.waited/60.0)
	if waited<0: return L.f("As many containers were late as with the Ghost, and drivers waited %d min less in all.",[-waited])
	if waited>0: return L.f("As many containers were late as with the Ghost, and drivers waited %d min more in all.",[waited])
	if mine.waited==ghost.waited and mine.extra==ghost.extra: return L.t("You did exactly as well as the Ghost.")
	return L.f("As many containers were late as with the Ghost, and drivers waited about as long in all. Extra lifts: %d with you, %d with the Ghost.",[mine.extra,ghost.extra])

static func turn_text(from_yard, turn: Dictionary) -> String:
	var at: String=clock(from_yard,turn.time)
	var what: String
	if turn.box<0: what=L.f("From %s to %s a crane was free and waited.",[at,clock(from_yard,turn.until)])
	elif turn.to==from_yard.track: what=L.f("%s: %s went to the train.",[at,from_yard.s.boxes[turn.box].name])
	elif turn.to==from_yard.gate: what=L.f("%s: %s went to its driver.",[at,from_yard.s.boxes[turn.box].name])
	else: what=L.f("%s: %s went to stack %d.",[at,from_yard.s.boxes[turn.box].name,from_yard.stack_index[turn.to]+1])
	var worth: String
	if turn.late<0: worth=L.f("It helped. Fewer containers late: %d.",[-turn.late])
	elif turn.late>0: worth=L.f("It cost time. More containers late: %d.",[turn.late])
	elif turn.waited<0: worth=L.f("It helped. Drivers waited %d min less in all.",[ceili(-turn.waited/60.0)])
	else: worth=L.f("It cost time. Drivers waited %d min more in all.",[ceili(turn.waited/60.0)])
	return what+" "+worth

## One late container: what held it longest, then everything that happened to it, the last first.
static func show_journey(host, box: int) -> void:
	var done=host.get_meta(PLAY)
	var one: Dictionary=done.s.boxes[box]
	host.show_page(JOURNEY,L.f("Why was %s late?",[one.name]))
	host.page_scroll[JOURNEY]=0
	add_line(host.menu_box,L.f(MISSED[one.missed],[one.name]))
	var cause: Dictionary=Causes.find(done,box)
	add_line(host.menu_box,L.t("What held it longest") if cause.most.size()==1 else L.t("What held it longest: two or more things took the same time"),true)
	for part in cause.most: add_line(host.menu_box,cause_text(done,part))
	if cause.most[0].kind!="short": add_line(host.menu_box,L.f("Counted from %s, when it could first have left, to %s, the last moment for a lift.",[clock(done,cause.from),clock(done,cause.until)]))
	add_line(host.menu_box,L.t("Its journey, the last first"),true)
	for step in Causes.journey(done,box): add_line(host.menu_box,clock(done,step.time)+" "+step_text(done,box,step))
	for_a_finger(host.add_action(L.t("Back to the result"),func(): show_result(host),false,host.page_bar)).theme_type_variation="AccentButton"

static func cause_text(from_yard, part: Dictionary) -> String:
	var held_it: String=L.f(HELD[part.kind],[from_yard.s.boxes[part.by].name]) if part.by>=0 else L.t(HELD[part.kind])
	var text: String=L.f("%d min: %s.",[roundi(part.seconds/60.0),held_it])
	if part.by<0: return text
	return text+" "+(L.t("It stood there from the start.") if part.since<0 else L.f("It was put there at %s.",[clock(from_yard,part.since)]))

static func step_text(from_yard, box: int, step: Dictionary) -> String:
	if step.by>=0: return (L.f("%s stood on top of it.",[from_yard.s.boxes[step.by].name]) if step.what=="covered" and step.time==0 else L.f(STEPS[step.what],[from_yard.s.boxes[step.by].name]))
	if step.what in ["start","placed","moved"]: return L.f(STEPS[step.what],[from_yard.stack_index[step.part]+1])
	if STEPS.has(step.what): return L.t(STEPS[step.what])
	return L.f("Cut-off: %s",[L.f(MISSED[step.what],[from_yard.s.boxes[box].name])])

# ------------------------------------------------------------------ the page of the shift

func setup(host, of_yard) -> void:
	shell=host
	yard=of_yard
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",8)
	var ends:=HFlowContainer.new()
	ends.name="Ends"
	add_child(ends)
	for i in yard.s.site.kinds.gate.lanes: lanes.append(add_place(ends,"Lane%d" % (i+1),1,press_lane.bind(i)))
	train=add_place(ends,"Train",yard.s.site.shift.trains.map(func(row): return row.boxes).max(),func(): press_place(yard.track))
	train.sideways=true
	train.column.size_flags_stretch_ratio=3
	var row:=HFlowContainer.new()
	row.name="Stacks"
	add_child(row)
	for stack in yard.s.stacks: piles.append(add_place(row,"Stack%d" % (piles.size()+1),yard.high(),press_stack.bind(piles.size())))
	add_line(self,L.t("A triangle and a number: so many containers stand on top. “!”: one of them must step aside for it. “?”: a driver may ask for it at any time. A dot: its driver is here. A line through the name: it was not away on time."))
	add_line(self,shapes_text())
	costs=add_line(self,"")
	add_line(self,L.t("Who is waiting"),true)
	nobody=add_line(self,L.t("No driver is waiting."))
	waiters=VBoxContainer.new()
	waiters.name="Waiting"
	add_child(waiters)
	cranes=add_line(self,"")
	for i in yard.s.trains.size()+1: timetable.append(add_line(self,"")) # the last one is the road
	recent=add_line(self,"")
	for_a_finger(shell.add_action(L.t("Start this shift again"),func(): shell.confirm_discard("Start this shift again?",func(): begin(shell,yard.s.site,yard.s.number),"What you did in this shift is lost.",["Start again","Go on"]))).name="Again"
	kept=add_line(shell.menu_box,L.t(SAVED if yard.get_meta("kept",true) else UNSAVED))
	if yard.s.number==1:
		var switch: Button=for_a_finger(shell.add_action(L.t("Turn hints off" if hints_on() else "Turn hints on"),func(): pass))
		switch.name="Hints"
		switch.pressed.connect(func():
			shell.settings.set_value("terminal","hints",not hints_on())
			shell.save_settings()
			switch.text=L.t("Turn hints off" if hints_on() else "Turn hints on")
			refresh())
	# In the bar, so that it is seen wherever the yard has scrolled to. A small window has no room there: it stands above the
	# yard, and a new hint is also said in the line that stays in view.
	var small: bool=scale_of(shell)<0.6
	help=add_line(self if small else shell.page_bar,"")
	if small: move_child(help,0)
	help.name="Hint"
	help.custom_minimum_size.x=300
	help.accessibility_live=AccessibilityServer.LIVE_POLITE
	said=add_line(shell.page_bar,L.t(FIRST_WORDS))
	said.name="Said"
	said.custom_minimum_size.x=300 # a new line as narrow as one letter would push the whole page off the screen for good
	said.accessibility_live=AccessibilityServer.LIVE_POLITE
	wait=for_a_finger(shell.add_action(L.t("Wait for the next event"),pass_time,false,shell.page_bar))
	wait.name="Wait"
	refresh()

func add_place(into: Container, id: String, slots: int, pressed: Callable) -> Place:
	var place:=Place.new()
	place.name=id
	place.slots=slots
	place.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	place.pressed.connect(pressed)
	place.column=VBoxContainer.new()
	place.column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	place.column.add_child(place)
	place.under=add_line(place.column,"")
	place.under.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	into.add_child(place.column)
	return place

static func clock(from_yard, seconds: int) -> String:
	var at: int=(from_yard.s.site.shift.starts+seconds)/60
	return L.clock_time(at/60%24,at%60)

static func train_name(from_yard, index: int) -> String:
	var row: Dictionary=from_yard.s.site.shift.trains[index]
	return L.f("Train %s to %s",[row.letter,row.to])

static func minutes(seconds: int) -> int: return ceili(seconds/60.0)

func name_of(box: int) -> String: return yard.s.boxes[box].name
func stack_number(part: int) -> int: return yard.stack_index[part]+1

# ------------------------------------------------------------------ what the player does

func press_lane(index: int) -> void:
	var here: Array=yard.waiting()
	if index>=here.size(): return say(L.t("This lane is empty."))
	press_truck(here[index])

## A driver who brings a container shows it; one who collects gets the chosen container, or shows which one it is.
func press_truck(index: int) -> void:
	var truck: Dictionary=yard.s.trucks[index]
	var name: String=name_of(truck.box)
	if not truck.collects: return choose(truck.box)
	if held==truck.box: return press_place(yard.gate)
	if held>=0: return say(L.f("This driver has come for %s.",[name]))
	if yard.over(truck.box)==0: return choose(truck.box)
	var part: int=yard.s.boxes[truck.box].place
	var lifts: int=yard.lifts(truck.box)
	say(L.f("%s is buried on stack %d, and the other stacks have too little room to reach it.",[name,stack_number(part)]) if lifts<0 else L.f("%s is buried on stack %d. Lifts until it hangs on the crane: %d.",[name,stack_number(part),lifts]))

func press_stack(index: int) -> void:
	var stack: Dictionary=yard.s.stacks[index]
	if held<0 or stack.boxes.has(held):
		if stack.boxes.is_empty(): return say(L.t("This stack is empty."))
		return choose(stack.boxes.back())
	press_place(stack.part)

func choose(box: int) -> void:
	if held==box:
		held=-1
		say(L.f("%s stays where it is. Choose a container.",[name_of(box)]))
		return refresh()
	var refusal: String=yard.pick_problem(box)
	if not refusal.is_empty(): return say(L.t(refusal))
	held=box
	say(L.f("You chose %s. Choose a stack or the lane of its driver, or press %s again to leave it where it is." if yard.s.boxes[box].train==Yard.NO_TRAIN else "You chose %s. Choose a stack or the train, or press %s again to leave it where it is.",[name_of(box),name_of(box)]))
	refresh()

func press_place(part: int) -> void:
	if held<0: return say(L.t("Choose a container first."))
	var box: int=held
	var refusal: String=yard.act({"box":box,"to":part})
	if not refusal.is_empty(): return say(L.t(refusal))
	held=-1
	var news: Array=[L.f("A crane takes %s.",[name_of(box)])]
	while not yard.crane_free() and not yard.s.over: news.append_array(tell(yard.advance_to_next()))
	after(news)

func pass_time() -> void: after(tell(yard.advance_to_next()))

func after(news: Array) -> void:
	if yard.s.over:
		Save.clear()
		return show_result(shell)
	if shell.settings.get_value("terminal","last_shift",0)!=yard.s.number: # the browser test also looks for this
		shell.settings.set_value("terminal","last_shift",yard.s.number)
		shell.save_settings()
	var last: String=" ".join(news.slice(-NEWS))
	recent.text=L.f("Last news: %s",[last])
	var was: String=kept.text
	yard.set_meta("kept",Save.write(yard)) # the page may be left and opened again before the next write
	kept.text=L.t(SAVED if yard.get_meta("kept") else UNSAVED)
	if kept.text!=was: say(kept.text) # once, where it is seen; the news stand in their own line too
	else: say(last if scale_of(shell)>=0.6 else " ".join(news.slice(-NEWS/2)))
	refresh()

func say(text: String) -> void:
	said.text=text
	show_help()
	shell.update_menu_layout()

func tell(events: Array) -> Array: return events.map(func(event): return clock(yard,event.time)+" "+news_of(event))

func news_of(event: Dictionary) -> String:
	match event.kind:
		"lift_ends":
			if event.to==yard.track: return L.f("%s is on its train.",[name_of(event.box)])
			if event.to==yard.gate: return L.f("%s leaves with its driver.",[name_of(event.box)])
			return L.f("%s stands on stack %d.",[name_of(event.box),stack_number(event.to)])
		"truck_in": return L.f("A driver has come for %s." if yard.s.trucks[event.who].collects else "A truck brings %s.",[name_of(yard.s.trucks[event.who].box)])
		"driver_leaves": return L.f(MISSED.missed_driver if yard.s.trucks[event.who].collects else "The driver of %s could not wait longer and drove back with it.",[name_of(yard.s.trucks[event.who].box)])
		"train_in": return L.f("Train %s is on the track.",[yard.s.trains[event.who].letter])
		"cut_off": return L.f("Cut-off for train %s: %d of %d containers are loaded.",[yard.s.trains[event.who].letter,yard.s.trains[event.who].boxes.size(),yard.s.site.shift.trains[event.who].boxes])
		"train_out": return L.f("Train %s left with %d of %d containers.",[yard.s.trains[event.who].letter,yard.s.trains[event.who].boxes.size(),yard.s.site.shift.trains[event.who].boxes])
	return L.t("The shift is over.")

# ------------------------------------------------------------------ what the player sees

func refresh() -> void:
	if held>=0 and not yard.pick_problem(held).is_empty(): held=-1
	shell.message.text=headline()
	var here: Array=yard.waiting()
	for i in lanes.size(): show_lane(lanes[i],i,here)
	show_waiting(here)
	show_train()
	called=here.filter(func(i): return yard.s.trucks[i].collects).map(func(i): return yard.s.trucks[i].box)
	for i in piles.size(): show_stack(piles[i],yard.s.stacks[i],i)
	costs.text=L.f("Extra lifts that this yard still costs, at least: %d.",[yard.extra_lifts()])
	cranes.text=" · ".join(range(yard.s.cranes.size()).map(crane_text))
	for i in yard.s.trains.size(): timetable[i].text=train_text(i)
	timetable.back().text=road_text()
	var now: String=hint()
	if help.text!=now: # said again only when it changes
		if help.get_parent()==self and not now.is_empty(): said.text=now
		elif said.text==help.text: said.text=L.t(FIRST_WORDS) # switched off while it stood there
		help.text=now
	show_help()
	shell.update_menu_layout()

## In a small window the line that stays in view says a new hint; above the yard it stands only once other words are there.
func show_help() -> void: help.visible=not help.text.is_empty() and said.text!=help.text

func hints_on() -> bool: return shell.settings.get_value("terminal","hints",true)!=false

## #1909: one sentence in the first shift, about the first of the three problems that is here and was not solved yet. It
## only reads the yard: what was done before is in the log, so a saved shift gets the same hints.
func hint() -> String:
	if yard.s.number!=1 or not hints_on(): return ""
	var done: Array=yard.s.log.map(func(record): return record.reason)
	var brings: Array=[]
	var collects: Array=[]
	for i in yard.waiting():
		var truck: Dictionary=yard.s.trucks[i]
		(collects if truck.collects else brings).append(truck.box) # behind the gate too: digging for them helps already
	if not "placed" in done:
		for box in brings:
			if yard.in_lane(box) and yard.s.stacks.any(func(stack): return yard.goal_problem(box,stack.part).is_empty()): return L.f("A truck brings %s: choose it in its lane, then the stack where it should stand.",[name_of(box)])
	if not "moved" in done:
		var train_now: int=yard.train_here()
		var wanted: Array=collects+range(yard.s.boxes.size()).filter(func(box): return train_now>=0 and yard.s.boxes[box].train==train_now)
		for box in wanted:
			if not yard.s.boxes[box].missed.is_empty() or yard.over(box)==0 or yard.lifts(box)<0: continue
			var top: int=yard.stack_at(yard.s.boxes[box].place).boxes.back()
			if not top in wanted: return L.f("%s is wanted, but %s stands on it: put %s on another stack first.",[name_of(box),name_of(top),name_of(top)])
		# No train needs it now, but a driver waits for the first dig: it must not stay a secret that one is missing.
		if yard.s.trucks.any(func(truck): return truck.collects and truck.came<0 and truck.arrives<=yard.s.time):
			for stack in yard.s.stacks:
				if stack.boxes.size()<2 or not yard.pick_problem(stack.boxes.back()).is_empty(): continue
				if yard.s.stacks.any(func(other): return yard.goal_problem(stack.boxes.back(),other.part).is_empty()): return L.f("Drivers will soon come for containers that stand under others. Try it before: put %s on another stack.",[name_of(stack.boxes.back())])
	if not "handed" in done:
		for box in collects:
			var truck: Dictionary=yard.s.trucks[yard.driver_for(box)]
			if yard.in_lane(box) and yard.stack_index.has(yard.s.boxes[box].place): return L.f("A driver has come for %s without a booking: bring it to this driver before %s.",[name_of(box),clock(yard,truck.came+yard.s.site.work.patience_seconds)])
	return ""

func headline() -> String:
	var now: String=L.f("Time %s",[clock(yard,yard.s.time)])
	for i in yard.s.trains.size():
		if yard.s.trains[i].state=="gone": continue
		var row: Dictionary=yard.s.site.shift.trains[i]
		return now+" · "+L.f("Next departure: train %s at %s, cut-off %s",[row.letter,clock(yard,row.leaves),clock(yard,row.cutoff)])
	return now+" · "+L.f("The last train has left. The shift ends at %s.",[clock(yard,yard.s.site.shift.lasts)])

func crane_text(index: int) -> String:
	var crane: Dictionary=yard.s.cranes[index]
	if crane.box<0: return L.f("Crane %d: free",[index+1])
	if crane.to==yard.track: return L.f("Crane %d: %s to the train until %s",[index+1,name_of(crane.box),clock(yard,crane.until)])
	if crane.to==yard.gate: return L.f("Crane %d: %s to its driver until %s",[index+1,name_of(crane.box),clock(yard,crane.until)])
	return L.f("Crane %d: %s to stack %d until %s",[index+1,name_of(crane.box),stack_number(crane.to),clock(yard,crane.until)])

func road_text() -> String:
	var road: Dictionary=yard.s.site.shift.road
	if road.boxes==0: return ""
	var own: Array=yard.s.boxes.filter(func(box): return box.train==Yard.NO_TRAIN)
	var text: String=L.f("By road: %d of %d containers left with their drivers.",[own.filter(func(box): return box.place==Yard.AWAY).size(),road.boxes])
	for hour in road.busy: text+=" "+L.f("Many of these drivers come between %s and %s.",[clock(yard,hour.from),clock(yard,hour.until)])
	return text

func train_text(index: int) -> String:
	var row: Dictionary=yard.s.site.shift.trains[index]
	var state: Dictionary=yard.s.trains[index]
	if state.state=="gone": return train_name(yard,index)+": "+L.f("left with %d of %d containers.",[state.boxes.size(),row.boxes])
	var out: int=0
	var back: int=0
	for box in yard.s.boxes:
		if box.train!=index: continue
		out+=int(box.place==Yard.ROAD)
		back+=int(box.place==Yard.BACK)
	var text: String=train_name(yard,index)+": "+L.f("comes %s, cut-off %s, leaves %s",[clock(yard,row.arrives),clock(yard,row.cutoff),clock(yard,row.leaves)])+" · "+L.f("%d booked, %d loaded, %d here, %d not here yet",[row.boxes,state.boxes.size(),row.boxes-state.boxes.size()-out-back,out])
	return text if back==0 else text+" · "+L.f("%d taken back",[back])

static func shape_of(of_train: int) -> int: return SHAPES.size()-1 if of_train==Yard.NO_TRAIN else of_train%(SHAPES.size()-1)

func shapes_text() -> String:
	var parts: Array=range(yard.s.trains.size()).map(func(i): return L.f("%s: train %s",[L.t(SHAPES[shape_of(i)]),yard.s.trains[i].letter]))
	if yard.s.site.shift.road.boxes>0: parts.append(L.f("%s: %s, by road",[L.t(SHAPES[shape_of(Yard.NO_TRAIN)]),yard.s.site.shift.road.letter]))
	return L.f("The letter and the shape of a container say where it goes. %s.",[" · ".join(parts)])

## What a box looks like: its name, the train that gives it its colour, and its signs.
func look(box: int, on_top: int=0, first: bool=false) -> Dictionary:
	return {"name":name_of(box),"train":yard.s.boxes[box].train,"shape":shape_of(yard.s.boxes[box].train),"on_top":on_top,"first":first,"held":box==held,"missed":not yard.s.boxes[box].missed.is_empty(),
		"called":box in called,"maybe":on_top>0 and yard.s.boxes[box].train==Yard.NO_TRAIN and yard.s.boxes[box].missed.is_empty() and not box in called,"awaited":false}

func said_box(one: Dictionary) -> String:
	var signs: Array=[one.name]
	if one.on_top>0: signs.append(L.f("on top of it: %d",[one.on_top]))
	if one.called: signs.append(L.t("its driver is here"))
	if one.first: signs.append(L.t("leaves before one that stands on it"))
	if one.maybe: signs.append(L.t("a driver may ask for it at any time"))
	if one.missed: signs.append(L.t("was not away on time"))
	return " · ".join(signs)

func show_lane(place: Place, index: int, here: Array) -> void:
	var caption: String=L.f("Gate, lane %d",[index+1])
	if index>=here.size(): return place.show_boxes([],L.t("No truck"),caption,L.t("No truck"))
	var truck: Dictionary=yard.s.trucks[here[index]]
	var until: String=L.f("waits until %s",[clock(yard,truck.came+yard.s.site.work.patience_seconds)])
	var one: Dictionary=look(truck.box)
	if truck.collects:
		one.awaited=true # drawn as an empty place with the name of what should stand there
		one.held=false
		var refusal: String=yard.goal_problem(truck.box,yard.gate) if held==truck.box else ""
		var offer: String=L.t("Collects")+"\n"+until
		if held==truck.box: offer=L.f("%d min to hand it over",[minutes(yard.lift_seconds(yard.s.boxes[held].place,yard.gate))]) if refusal.is_empty() else L.t(refusal)
		return place.show_boxes([one],offer,caption,L.f("Collects %s",[one.name])+" · "+until+(" · "+offer if held==truck.box else ""))
	place.show_boxes([one],L.t("Chosen") if one.held else until,caption,said_box(one)+" · "+until+(" · "+L.t("Chosen") if one.held else ""))

## Everybody who waits, the longest wait first. Pressing a line does the same as pressing the truck in its lane.
func show_waiting(here: Array) -> void:
	nobody.visible=here.is_empty()
	var shown: int=waiters.get_children().filter(func(line): return line.visible).size()
	while waiters.get_child_count()<here.size():
		var line:=Button.new()
		line.alignment=HORIZONTAL_ALIGNMENT_LEFT
		line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		line.pressed.connect(press_waiter.bind(waiters.get_child_count()))
		waiters.add_child(line)
		for_a_finger(line)
	for i in waiters.get_child_count():
		var line: Button=waiters.get_child(i)
		if i>=here.size():
			if line.has_focus(): wait.grab_focus()
			line.hide()
			continue
		line.show()
		line.text=waiting_text(here[i],i)
		UiTheme.set_accessible(line,line.text,"")
	if shown!=here.size(): shell.update_tab_order()

func press_waiter(index: int) -> void:
	var here: Array=yard.waiting()
	if index<here.size(): press_truck(here[index])

func waiting_text(index: int, order: int) -> String:
	var truck: Dictionary=yard.s.trucks[index]
	var box: Dictionary=yard.s.boxes[truck.box]
	var parts: Array=[L.f("Collects %s" if truck.collects else "Brings %s",[box.name])]
	if truck.collects:
		if yard.stack_index.has(box.place): parts.append(L.f("it stands on stack %d",[stack_number(box.place)]))
		else: parts.append(L.t("it hangs on a crane"))
		if yard.over(truck.box)>0: parts.append(L.f("on top of it: %d",[yard.over(truck.box)]))
	parts.append(L.f("here for %d min",[(yard.s.time-truck.came)/60]))
	parts.append(L.f("waits until %s",[clock(yard,truck.came+yard.s.site.work.patience_seconds)]))
	if order>=lanes.size(): parts.append(L.t("behind the gate"))
	return " · ".join(parts)

func show_train() -> void:
	var now: int=yard.train_here()
	if now<0: return train.show_boxes([],L.t("No train on the track"),L.t("Track"),L.t("No train on the track"))
	var state: Dictionary=yard.s.trains[now]
	train.slots=yard.s.site.shift.trains[now].boxes
	var loaded: String=L.f("%d of %d loaded",[state.boxes.size(),train.slots])
	var caption: String=train_name(yard,now)
	var offer: String=caption+": "+loaded
	var full: String=loaded
	if held>=0:
		var refusal: String=yard.goal_problem(held,yard.track)
		offer=caption+": "+(L.f("%d min to load it",[minutes(yard.lift_seconds(yard.s.boxes[held].place,yard.track))]) if refusal.is_empty() else L.t(refusal))
		full=loaded+" · "+offer
	train.show_boxes(state.boxes.map(func(box): return look(box)),offer,caption,full)

func show_stack(place: Place, stack: Dictionary, index: int) -> void:
	# With nothing chosen a stack looks as before unless one of these changed; a large yard needs that (#2224).
	var state: Array=[] if held>=0 else [stack.boxes.duplicate(),yard.working_at(stack.part),yard.train_here(),called,stack.boxes.map(func(one): return yard.s.boxes[one].missed)]
	if held<0 and place.shown==state: return
	place.shown=state
	var boxes: Array=[]
	for i in stack.boxes.size():
		var above: Array=stack.boxes.slice(i+1)
		boxes.append(look(stack.boxes[i],yard.over(stack.boxes[i]),above.any(func(one): return yard.goes_first(stack.boxes[i],one))))
	var caption: String=L.f("Stack %d",[index+1])
	var down: Array=boxes.map(said_box)
	down.reverse()
	var full: String=L.t("Empty") if down.is_empty() else L.f("from the top: %s",["; ".join(down)])
	var under: String=caption
	if held>=0:
		if stack.boxes.has(held): under=L.t("Chosen")
		else:
			var refusal: String=yard.goal_problem(held,stack.part)
			under=offer_text(stack.part) if refusal.is_empty() else L.t(SHORT.get(refusal,"Not now"))
			if not refusal.is_empty(): full+=" · "+L.t(refusal)
		full=under+" · "+full
	elif yard.working_at(stack.part):
		under+="\n"+L.t("Crane at work")
		full=L.t("Crane at work")+" · "+full
	place.warns=""
	if held>=0 and not stack.boxes.has(held) and yard.goal_problem(held,stack.part).is_empty():
		var cost: Dictionary=yard.buries(held,stack.part)
		place.warns="!" if cost.extra>0 else "?" if cost.maybe>0 else ""
	place.show_boxes(boxes,under,caption,full)

## What a place costs, before anything is put down: the time of the crane, what it buries and the extra lifts.
func offer_text(part: int) -> String:
	var cost: Dictionary=yard.buries(held,part)
	var lines: Array=[L.f("%d min",[minutes(yard.lift_seconds(yard.s.boxes[held].place,part))])]
	lines.append(L.t("Buries none") if cost.under==0 else L.f("Buries %d",[cost.under]))
	if cost.extra>0: lines.append("! "+L.f("At least +%d lift",[cost.extra]))
	if cost.maybe>0: lines.append("? "+L.f("By road: %d",[cost.maybe]))
	return "\n".join(lines)

# ------------------------------------------------------------------ one place, drawn with plain boxes

class Place extends Button:
	## One fill for each train; the letter in the box says the same without colour.
	const FILLS=[Color("fff0bc"),Color("ddefe9"),Color("ffe7d6"),Color("dce8cf"),Color("d5dadd")]
	const INK=Color("2b2622")
	const GAP=4.0
	var slots: int=1
	var sideways: bool=false
	var warns: String=""
	var boxes: Array=[]
	var column: VBoxContainer
	var under: Label
	var shown: Array=[]

	func show_boxes(list: Array, below: String, caption: String, full: String) -> void:
		under.text=below
		UiTheme.set_accessible(self,caption,full)
		tooltip_text=""
		if "accessibility_description" in self: accessibility_description=full
		boxes=list
		queue_redraw()
		fit()

	func letter_size() -> int: return get_theme_font_size("font_size")

	## A button asks no script how large it must be, so its boxes set the size.
	func fit() -> void:
		var high: float=letter_size()*1.5+GAP
		var wide: float=letter_size()*(2.8+1.3*int(slots>1 and not sideways))+GAP # a buried box also needs room for its signs
		var least: float=ceilf(44.0/maxf(UiTheme.window_scale(UiTheme.window_pixels(get_window())),0.1)) if is_inside_tree() else 44.0
		least=maxf(44,least)
		custom_minimum_size=Vector2(wide*slots+12,maxf(least,high+12)) if sideways else Vector2(maxf(least,wide+12),maxf(least,high*slots+12))

	func _notification(what: int) -> void:
		if what in [NOTIFICATION_THEME_CHANGED,NOTIFICATION_ENTER_TREE]: fit()

	## The ground of one box: from the bottom up in a stack, from left to right on a train.
	func ground(index: int) -> Rect2:
		var room:=Rect2(Vector2(6,6),size-Vector2(12,12))
		if sideways: return Rect2(room.position+Vector2(room.size.x/slots*index,0),Vector2(room.size.x/slots-GAP,room.size.y))
		return Rect2(room.position+Vector2(0,room.size.y/slots*(slots-1-index)),Vector2(room.size.x,room.size.y/slots-GAP))

	func _draw() -> void:
		var font: Font=get_theme_font("font")
		var text: int=letter_size()
		var mark: float=text*0.3 # half the width of the shape before the name
		for i in slots:
			var spot: Rect2=ground(i)
			draw_rect(spot,Color(INK,0.25),false,1.0)
			if i>=boxes.size(): continue
			var one: Dictionary=boxes[i]
			if one.awaited:
				draw_rect(spot,get_theme_color("font_color"),false,2.0)
				draw_shape(one.shape,Vector2(spot.position.x+11+mark,spot.get_center().y),mark,get_theme_color("font_color"))
				draw_string(font,Vector2(spot.position.x+15+mark*2,spot.get_center().y+font.get_ascent(text)/2.0-font.get_descent(text)/2.0),one.name,HORIZONTAL_ALIGNMENT_LEFT,-1,text,get_theme_color("font_color"))
				continue
			# A buried one is darker as well as marked.
			draw_rect(spot,FILLS[int(one.train)%FILLS.size()].darkened(0.22*int(one.on_top>0)))
			draw_rect(spot,INK,false,2.0+2.0*int(one.held))
			var line: float=spot.get_center().y+font.get_ascent(text)/2.0-font.get_descent(text)/2.0
			draw_shape(one.shape,Vector2(spot.position.x+11+mark,spot.get_center().y),mark,INK) # clear of the driver's dot
			var left: float=spot.position.x+15+mark*2
			draw_string(font,Vector2(left,line),one.name,HORIZONTAL_ALIGNMENT_LEFT,-1,text,INK)
			if one.missed: draw_line(Vector2(left-2,spot.get_center().y),Vector2(left+font.get_string_size(one.name,HORIZONTAL_ALIGNMENT_LEFT,-1,text).x+2,spot.get_center().y),INK,2.0)
			if one.called: draw_circle(spot.position+Vector2(6,6),3.5,INK)
			if one.on_top==0: continue
			# Triangle, number and "!": told by shape. They stand at the right edge and give way in a very narrow box.
			var sign: String=str(one.on_top)+("!" if one.first else "?" if one.maybe else "")
			var start: float=spot.end.x-5-font.get_string_size(sign,HORIZONTAL_ALIGNMENT_LEFT,-1,text).x
			draw_string(font,Vector2(start,line),sign,HORIZONTAL_ALIGNMENT_LEFT,-1,text,INK)
			var tip:=Vector2(start-text*0.35-2,spot.get_center().y+text*0.25)
			draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-text*0.3,-text*0.5),tip+Vector2(text*0.3,-text*0.5)]),INK)
		if warns.is_empty(): return
		# Where the chosen container would stand: an open box with "!", because it would have to step aside again, or "?", because nobody knows.
		var next: Rect2=ground(mini(boxes.size(),slots-1))
		draw_string(font,Vector2(next.get_center().x,next.get_center().y+text*0.35),warns,HORIZONTAL_ALIGNMENT_LEFT,-1,text,INK)

	## Filled shapes that differ in outline, in the order of SHAPES. None points down: that is the sign of a buried one.
	func draw_shape(kind: int, at: Vector2, r: float, ink: Color) -> void:
		match kind:
			0: draw_rect(Rect2(at-Vector2(r,r)*0.85,Vector2(r,r)*1.7),ink)
			1: draw_colored_polygon(PackedVector2Array([at+Vector2(0,-r*1.2),at+Vector2(r,0),at+Vector2(0,r*1.2),at+Vector2(-r,0)]),ink)
			2:
				draw_rect(Rect2(at+Vector2(-r,-r*0.3),Vector2(r*2,r*0.6)),ink)
				draw_rect(Rect2(at+Vector2(-r*0.3,-r),Vector2(r*0.6,r*2)),ink)
			3: draw_colored_polygon(PackedVector2Array([at+Vector2(0,-r),at+Vector2(r,r),at+Vector2(-r,r)]),ink)
			_:
				draw_rect(Rect2(at+Vector2(-r,-r*0.8),Vector2(r*2,r*0.5)),ink)
				draw_rect(Rect2(at+Vector2(-r,r*0.3),Vector2(r*2,r*0.5)),ink)
