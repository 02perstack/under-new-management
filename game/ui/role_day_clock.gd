extends Label
## #1662: a role day against a running clock, for who asks for it. Each page gives a fair time for its amount of text. After that the
## day goes on without the decision, minute by minute in the same simulation, and what arrives is told. The clock can be stopped at
## any moment, and what is kept of the day is the result of the choices without the waiting, so slow reading never costs a record.
## This label under the choices counts while its page is open. The clock of a visit is Own.visit.clock:
## {"wpm", "late": minutes waited before each decision, "spent": seconds on this page, "gone": its minutes so far, "stopped"}.

const L=preload("res://game/ui/localization.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const Own=preload("res://game/ui/role_day_own.gd")
## Words a minute that the fair time reckons with. Choices of this game, not measured norms.
const PACES=[["With the clock, and a lot of time to read",50],["With the clock, and the usual time to read",100],["With the clock, and little time to read",200]]
const LEAST=30 ## seconds for the shortest page
const WEIGH=1000 ## seconds to weigh one answer, times words a minute: 10 at the usual pace
const MINUTE=500 ## the same for one minute of the day once the fair time is over: 5 at the usual pace

var game
var clock: Dictionary
var id: String
var picks: Array
var opened: Dictionary ## the day as the page shows it
var fair: int
var most: int
var told: Array=[]
var away: bool=false
var button: Button ## stops the clock or lets it run

static func offered(day: String) -> bool:
	var entry: Dictionary=RoleDay.entry_for(day)
	# Never in a painful scene, nor in an assessment. A decision that books work for a fixed minute cannot be taken after that minute.
	return not RoleDay.assessed.has(day) and not entry.has("warning") and not JSON.stringify(entry.get("moments",[])).contains("\"start\":")

static func fair_seconds(text: String, answers: int, wpm: int) -> int:
	var words: int=text.replace("\n"," ").split(" ",false).size()
	return maxi(LEAST,ceili(words*60.0/wpm)+answers*WEIGH/wpm)

static func span(seconds: int) -> String:
	return "%d:%02d" % [seconds/60,seconds%60]

## The page that explains the clock. The untimed day stays beside Back.
static func show_offer(game, day: String) -> void:
	var days=load("res://game/ui/role_day_ui.gd")
	game.clear_report_links()
	game.session_panels.set_report_style("ROLE DAYS")
	game.session_panels.directory=true
	game.session_panels.other_floor=true
	game.session_panels.report_header.text=days.heading(RoleDay.entry_for(day),0,day)
	game.report_text.text="\n\n".join([L.t("Against the clock"),
		L.t("Every page gives you a fair time for its text. After that the day goes on without your decision: work runs, reports come in, and the price of waiting is real."),
		L.t("You can stop the clock at any moment and read in peace. Your best result and your learner record count your choices without the waiting.")])
	game.report_text.set_meta("story",true)
	for pace in PACES: game.report_link(L.t(pace[0]),func(): begin(game,day,pace[1]))
	var calm: Button=game.report_link(L.t("Play without a clock"),func(): days.show_day(game,day,[]))
	game.open_detail_report()
	game.session_panels.pin_report_action(calm)

static func begin(game, day: String, wpm: int) -> void:
	# With a screen reader the clock stands still until the player lets it run.
	Own.visit={"id":day,"said":{},"asked":[],"clock":{"wpm":wpm,"late":[],"spent":0.0,"gone":0,"stopped":DisplayServer.accessibility_screen_reader_active()==1}}
	Own.again(func(): load("res://game/ui/role_day_ui.gd").show_day(game,day,[]))

## The clock of this visit, {} without one. A day that was cut off goes on with its clock standing still.
static func of(taken: Array, place: Dictionary) -> Dictionary:
	var kept=place.get("clock")
	if not Own.visit.has("clock") and kept is Dictionary and not taken.is_empty():
		var late: Array=kept.get("late",[]).map(func(minutes): return int(minutes)).slice(0,taken.size())
		while late.size()<taken.size(): late.append(0)
		Own.visit.clock={"wpm":maxi(1,int(kept.get("wpm",100))),"late":late,"spent":0.0,"gone":0,"stopped":true}
	return Own.visit.get("clock",{})

## The decision falls now: the minutes of this page join the day.
static func take(clock: Dictionary, moment: int) -> void:
	if clock.is_empty() or clock.late.size()!=moment: return
	clock.late.append(int(clock.gone))
	clock.merge({"spent":0.0,"gone":0},true)

## Under the choices of a page with answers, with the button beside Back.
static func start(parent: Control, game, clock: Dictionary, day_id: String, role: Dictionary, picks: Array, day: Dictionary, text: String) -> Label:
	var made=new()
	made.name="Clock"
	made.game=game
	made.clock=clock
	made.id=day_id
	made.picks=picks
	made.opened=day
	made.fair=fair_seconds(text,day.options.size(),clock.wpm)
	made.most=RoleDay.longest_wait(role,picks.size())
	made.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	made.add_theme_color_override("font_color",game.UiTheme.INK)
	made.add_theme_font_size_override("font_size",game.hud.figure_body)
	parent.add_child(made)
	parent.move_child(made,0)
	made.button=game.report_link("",func():
		clock.stopped=not clock.stopped
		made.tell())
	made.look()
	made.tell()
	return made

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT: away=true
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN: away=false

func _process(delta: float) -> void:
	if is_instance_valid(button) and is_visible_in_tree() and not away and not game.shell.visible: advance(delta)

func advance(seconds: float) -> void:
	if clock.stopped or clock.gone>=most and clock.spent>=fair: return
	clock.spent+=seconds
	var gone: int=clampi(floori((clock.spent-fair)*clock.wpm/MINUTE),0,most)
	if gone!=int(clock.gone):
		clock.gone=gone
		look()
	tell()

## What arrived since the page opened: what others did, and the figures this job may see that are no longer the same.
func look() -> void:
	if int(clock.gone)==0: return
	var now: Dictionary=RoleDay.play(id,picks,L.spanish(),{},0,clock.late+[int(clock.gone)])
	var seen: Callable=load("res://game/ui/role_day_ui.gd").seen
	var lines: Array=now.log.slice(opened.log.size()).map(func(line): return L.dynamic(str(line),true))
	for index in now.view.sees.size():
		var row: Dictionary=now.view.sees[index]
		if index<opened.view.sees.size() and str(opened.view.sees[index].value)!=str(row.value): lines.append(L.f("%s is now %s",[row.label,seen.call(str(row.value))]))
	var fresh: Array=lines.filter(func(line): return line not in told)
	told=lines
	if not fresh.is_empty(): game.set_status("\n".join(fresh))

func tell() -> void:
	var left: int=maxi(0,ceili(fair-clock.spent))
	var gone: int=int(clock.gone)
	var state: String=span(left) if left>0 else L.t("1 minute late") if gone==1 else L.f("%d minutes late",[gone])
	var press: String=L.t("Let the clock run" if clock.stopped else "Stop the clock")
	button.text=press+" · "+state
	button.accessibility_name=press # a screen reader is not told every second
	var beside: Button=game.session_panels.primary_action
	if beside.visible and beside.pressed.is_connected(button.pressed.emit):
		beside.text=button.text
		beside.accessibility_name=press
	text="\n".join([L.f("Fair time for this page: %s. After that the day goes on without your decision.",[span(fair)]),
		L.t("The clock stands still. Take the time you need.") if clock.stopped else L.t("The day has come to its next decision and waits for you now.") if gone>=most and left==0 else ""]+told.map(func(line): return "• "+line)).replace("\n\n","\n").strip_edges()

## The result: what the waiting cost, beside the same choices without it. "" for a day without a clock.
static func cost(ctx: Dictionary) -> String:
	if not ctx.has("waited"): return ""
	var minutes: int=ctx.waited.reduce(func(sum,part): return sum+part,0)
	var end=load("res://game/ui/role_day_end.gd")
	var lines: Array=[L.t("Against the clock"),L.t("You made every decision within the fair time.") if minutes==0 else L.t("The day waited 1 minute for your decisions after the fair time.") if minutes==1 else L.f("The day waited %d minutes for your decisions after the fair time.",[minutes])]
	if minutes>0: lines.append(L.f("The same choices without the waiting: %d of %d goals. With the waiting: %d. Only the result without the waiting is kept.",[end.known(calm(ctx)),ctx.day.goals.size(),end.known(ctx)]))
	return "\n".join(lines)

## The same visit as if no decision had waited.
static func calm(ctx: Dictionary) -> Dictionary:
	return ctx.merged({"day":RoleDay.play(ctx.id,ctx.picks,L.spanish())},true) if ctx.has("waited") else ctx
