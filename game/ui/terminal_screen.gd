extends VBoxContainer
## #2222, #2225, #2227: one shift of the container terminal on one page of the menu. The rules live in
## game/sim/terminal/yard.gd; this page reads its state and sends choices. Time stands still while the player thinks.
## Every place is one button: press it to choose its container, then press where it should go. That is the same for a
## mouse, a finger, the keyboard and a controller.

const Yard=preload("res://game/sim/terminal/yard.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")
const FIRST="res://Training/terminal-first-yard.json"
const PLAY="terminal"
const START="terminal_start"
const RESULT="terminal_result"
const NEWS=4 # so many of the last events stand in the line above the button

## What a refusal is called in the narrow space under a stack. Pressing the place says it in full.
const SHORT={"This stack is full.":"Full","A crane is working at this stack.":"Crane at work","The container stands there already.":"It is here"}
const MISSED={
	"missed_road":"%s had not arrived yet.",
	"missed_gate":"%s was still on its truck at the gate.",
	"missed_back":"The driver of %s could not wait longer and had taken it back.",
	"missed_crane":"%s was hanging on a crane.",
	"missed_buried":"Other containers stood on top of %s.",
	"missed_free":"%s stood free and was not loaded before the cut-off."}

var shell
var yard
var held: int=-1
var lanes: Array=[]
var piles: Array=[]
var train: Place
var queue: Label
var cranes: Label
var timetable: Array=[]
var said: Label
var wait: Button

# ------------------------------------------------------------------ the three pages

static func text_of(words: Dictionary) -> String: return words["es" if L.spanish() else "en"]

## The start page, or the shift that is still running.
static func open(host) -> void:
	if host.has_meta(PLAY) and not host.get_meta(PLAY).s.over: return play(host)
	var read: Dictionary=Yard.Site.read(FIRST)
	host.show_page(START,L.t("Container terminal"),L.t("A training game. What happens here is no forecast for a real site."))
	if read.has("problem"):
		add_line(host.menu_box,L.dynamic(read.problem))
		return
	add_line(host.menu_box,text_of(read.site.title),true)
	add_line(host.menu_box,text_of(read.site.basis))
	for line in ["Trucks bring containers for three trains. The letter of a container is the letter of its train.",
		"Give each container a place, and load each train before its cut-off. You know which containers are booked, but not when their trucks come.",
		"A crane takes only the top container of a stack. What you put down in a near place may have to step aside later.",
		"A driver waits %d minutes at most, then drives back with the container.",
		"Time stands still while you think. It goes on when both cranes are at work, or when you press “Wait for the next event”."]:
		add_line(host.menu_box,L.f(line,[int(read.site.work.patience_seconds)/60]) if line.contains("%d") else L.t(line))
	host.add_action(L.t("Start the shift"),func(): begin(host,read.site,1),false,host.page_bar).theme_type_variation="AccentButton"

static func begin(host, site: Dictionary, number: int) -> void:
	var made=Yard.new()
	var refusal: String=made.start(site,number)
	assert(refusal.is_empty(),refusal)
	host.set_meta(PLAY,made)
	play(host)

static func play(host) -> void:
	host.show_page(PLAY,L.t("Container terminal"))
	host.page_scroll[PLAY]=0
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
	add_line(host.menu_box,L.t("What waited"),true)
	if result.trucks>0: add_line(host.menu_box,L.f("Trucks at the gate: %d. They waited %d minutes on average, and the longest wait was %d minutes.",[result.trucks,roundi(result.waited/60.0/result.trucks),roundi(result.longest/60.0)]))
	if result.back>0: add_line(host.menu_box,L.f("Drivers who could not wait longer and drove back: %d.",[result.back]))
	add_line(host.menu_box,L.f("Containers still in the yard: %d.",[result.in_yard]))
	add_line(host.menu_box,L.f("Extra lifts, from one stack to another: %d.",[result.extra]))
	add_line(host.menu_box,L.t("What missed its train"),true)
	if result.missed.is_empty(): add_line(host.menu_box,L.t("Nothing. Every container left on its train."))
	for one in result.missed: add_line(host.menu_box,L.f(MISSED[one.reason],[done.s.boxes[one.box].name]))
	host.add_action(L.t("Play the same shift again"),func(): begin(host,done.s.site,done.s.number),false,host.page_bar)
	host.add_action(L.t("Next shift"),func(): begin(host,done.s.site,done.s.number+1),false,host.page_bar).theme_type_variation="AccentButton"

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
	queue=add_line(self,"")
	var row:=HFlowContainer.new()
	row.name="Stacks"
	add_child(row)
	for stack in yard.s.stacks: piles.append(add_place(row,"Stack%d" % (piles.size()+1),yard.high(),press_stack.bind(piles.size())))
	add_line(self,L.t("A triangle and a number: so many containers stand on top. “!”: one of them leaves later and must step aside. A line through the name: it missed its train."))
	cranes=add_line(self,"")
	for i in yard.s.trains.size(): timetable.append(add_line(self,""))
	shell.add_action(L.t("Start this shift again"),func(): shell.confirm_discard("Start this shift again?",func(): begin(shell,yard.s.site,yard.s.number),"What you did in this shift is lost.",["Start again","Go on"])).name="Again"
	add_line(shell.menu_box,L.t("Leave this page and come back as you like. Closing the game ends the shift: it is not saved yet."))
	said=add_line(shell.page_bar,L.t("Choose a container, then the place where it should go."))
	said.name="Said"
	said.accessibility_live=AccessibilityServer.LIVE_POLITE
	wait=shell.add_action(L.t("Wait for the next event"),pass_time,false,shell.page_bar)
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
func stack_name(part: int) -> String: return L.f("Stack %d",[stack_number(part)])

# ------------------------------------------------------------------ what the player does

func press_lane(index: int) -> void:
	var here: Array=yard.waiting()
	if index>=here.size(): return say(L.t("This lane is empty."))
	choose(yard.s.trucks[here[index]].box)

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
	say(L.f("You chose %s. Choose a stack or the train, or press %s again to leave it where it is.",[name_of(box),name_of(box)]))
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
	if yard.s.over: return show_result(shell)
	say(" ".join(news.slice(-NEWS)))
	refresh()

func say(text: String) -> void:
	said.text=text
	shell.update_menu_layout()

func tell(events: Array) -> Array: return events.map(func(event): return clock(yard,event.time)+" "+news_of(event))

func news_of(event: Dictionary) -> String:
	match event.kind:
		"lift_ends":
			if event.to==yard.track: return L.f("%s is on its train.",[name_of(event.box)])
			return L.f("%s stands on stack %d.",[name_of(event.box),stack_number(event.to)])
		"truck_in": return L.f("A truck brings %s.",[name_of(yard.s.trucks[event.who].box)])
		"driver_leaves": return L.f("The driver of %s could not wait longer and drove back with it.",[name_of(yard.s.trucks[event.who].box)])
		"train_in": return L.f("Train %s is on the track.",[yard.s.trains[event.who].letter])
		"train_out": return L.f("Train %s left with %d of %d containers.",[yard.s.trains[event.who].letter,yard.s.trains[event.who].boxes.size(),yard.s.site.shift.trains[event.who].boxes])
	return L.t("The shift is over.")

# ------------------------------------------------------------------ what the player sees

func refresh() -> void:
	if held>=0 and not yard.pick_problem(held).is_empty(): held=-1
	shell.message.text=headline()
	var here: Array=yard.waiting()
	for i in lanes.size(): show_lane(lanes[i],i,here)
	var behind: Array=here.slice(lanes.size()).map(func(i): return name_of(yard.s.trucks[i].box))
	queue.text=L.f("Behind the gate: %s.",[", ".join(behind)])
	queue.visible=not behind.is_empty()
	show_train()
	for i in piles.size(): show_stack(piles[i],yard.s.stacks[i],i)
	cranes.text=" · ".join(range(yard.s.cranes.size()).map(crane_text))
	for i in timetable.size(): timetable[i].text=train_text(i)
	shell.update_menu_layout()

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
	return L.f("Crane %d: %s to %s until %s",[index+1,name_of(crane.box),L.t("the train") if crane.to==yard.track else stack_name(crane.to).to_lower(),clock(yard,crane.until)])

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

## What a box looks like: its name, the train that gives it its colour, and its signs.
func look(box: int, on_top: int=0, first: bool=false) -> Dictionary:
	return {"name":name_of(box),"train":yard.s.boxes[box].train,"on_top":on_top,"first":first,"held":box==held,"missed":not yard.s.boxes[box].missed.is_empty()}

func said_box(one: Dictionary) -> String:
	var signs: Array=[one.name]
	if one.on_top>0: signs.append(L.f("on top of it: %d",[one.on_top]))
	if one.first: signs.append(L.t("leaves before one that stands on it"))
	if one.missed: signs.append(L.t("missed its train"))
	return " · ".join(signs)

func show_lane(place: Place, index: int, here: Array) -> void:
	var caption: String=L.f("Gate, lane %d",[index+1])
	if index>=here.size(): return place.show_boxes([],L.t("No truck"),caption,L.t("No truck"))
	var truck: Dictionary=yard.s.trucks[here[index]]
	var until: String=L.f("waits until %s",[clock(yard,truck.came+yard.s.site.work.patience_seconds)])
	var one: Dictionary=look(truck.box)
	place.show_boxes([one],L.t("Chosen") if one.held else until,caption,said_box(one)+" · "+until+(" · "+L.t("Chosen") if one.held else ""))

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
	var state: Array=[] if held>=0 else [stack.boxes.duplicate(),yard.working_at(stack.part),yard.s.trains.filter(func(one): return one.state=="gone").size()]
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
	place.warns=held>=0 and not stack.boxes.has(held) and yard.buries(held,stack.part).extra>0
	place.show_boxes(boxes,under,caption,full)

## What a place costs, before anything is put down: the time of the crane, what it buries and the extra lifts.
func offer_text(part: int) -> String:
	var cost: Dictionary=yard.buries(held,part)
	var lines: Array=[L.f("%d min",[minutes(yard.lift_seconds(yard.s.boxes[held].place,part))])]
	lines.append(L.t("Buries none") if cost.under==0 else L.f("Buries %d",[cost.under]))
	if cost.extra>0: lines.append("! "+L.f("At least +%d lift",[cost.extra]))
	return "\n".join(lines)

# ------------------------------------------------------------------ one place, drawn with plain boxes

class Place extends Button:
	## One fill for each train; the letter in the box says the same without colour.
	const FILLS=[Color("fff0bc"),Color("ddefe9"),Color("ffe7d6"),Color("dce8cf"),Color("d5dadd")]
	const INK=Color("2b2622")
	const GAP=4.0
	var slots: int=1
	var sideways: bool=false
	var warns: bool=false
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
		var wide: float=letter_size()*(1.9+1.3*int(slots>1 and not sideways))+GAP # a buried box also needs room for its signs
		custom_minimum_size=Vector2(wide*slots+12,maxf(44,high+12)) if sideways else Vector2(wide+12,maxf(44,high*slots+12))

	func _notification(what: int) -> void:
		if what==NOTIFICATION_THEME_CHANGED: fit()

	## The ground of one box: from the bottom up in a stack, from left to right on a train.
	func ground(index: int) -> Rect2:
		var room:=Rect2(Vector2(6,6),size-Vector2(12,12))
		if sideways: return Rect2(room.position+Vector2(room.size.x/slots*index,0),Vector2(room.size.x/slots-GAP,room.size.y))
		return Rect2(room.position+Vector2(0,room.size.y/slots*(slots-1-index)),Vector2(room.size.x,room.size.y/slots-GAP))

	func _draw() -> void:
		var font: Font=get_theme_font("font")
		var text: int=letter_size()
		for i in slots:
			var spot: Rect2=ground(i)
			draw_rect(spot,Color(INK,0.25),false,1.0)
			if i>=boxes.size(): continue
			var one: Dictionary=boxes[i]
			# A buried one is darker as well as marked.
			draw_rect(spot,FILLS[int(one.train)%FILLS.size()].darkened(0.22*int(one.on_top>0)))
			draw_rect(spot,INK,false,2.0+2.0*int(one.held))
			var line: float=spot.get_center().y+font.get_ascent(text)/2.0-font.get_descent(text)/2.0
			var left: float=spot.position.x+5
			draw_string(font,Vector2(left,line),one.name,HORIZONTAL_ALIGNMENT_LEFT,-1,text,INK)
			if one.missed: draw_line(Vector2(left-2,spot.get_center().y),Vector2(left+font.get_string_size(one.name,HORIZONTAL_ALIGNMENT_LEFT,-1,text).x+2,spot.get_center().y),INK,2.0)
			if one.on_top==0: continue
			# Triangle, number and "!": told by shape. They stand at the right edge and give way in a very narrow box.
			var sign: String=str(one.on_top)+"!".repeat(int(one.first))
			var start: float=spot.end.x-5-font.get_string_size(sign,HORIZONTAL_ALIGNMENT_LEFT,-1,text).x
			draw_string(font,Vector2(start,line),sign,HORIZONTAL_ALIGNMENT_LEFT,-1,text,INK)
			var tip:=Vector2(start-text*0.35-2,spot.get_center().y+text*0.25)
			draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-text*0.3,-text*0.5),tip+Vector2(text*0.3,-text*0.5)]),INK)
		if not warns: return
		# Where the chosen container would stand: an open box with "!", because it would have to step aside again.
		var next: Rect2=ground(mini(boxes.size(),slots-1))
		draw_string(font,Vector2(next.get_center().x,next.get_center().y+text*0.35),"!",HORIZONTAL_ALIGNMENT_LEFT,-1,text,INK)
