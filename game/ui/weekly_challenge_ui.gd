extends RefCounted
## #1665: the page of the weekly challenge and the board with its solutions, which is the board of the crew race.
## The weeks and the one attempt are in weekly_challenge.gd.

const Weekly=preload("res://game/sim/weekly_challenge.gd")
const RaceUi=preload("res://game/ui/crew_race_ui.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const L=preload("res://game/ui/localization.gd")
const SCREEN="weekly_challenge"
const STATES={"new":"You have not used your attempt of this week.","open":"Your attempt of this week is open.",
	"done":"Your scored day of this week is kept. The solutions open when the week is over.","closed":"You opened the solutions of this week, so a run is practice now."}
const STARTS={"new":"Start my scored attempt","open":"Go on with my scored attempt","done":"Play this week for practice (not scored)","closed":"Play this week for practice (not scored)"}

static func show_page(shell, today: Dictionary, note: String="") -> void:
	keep_place(shell.game) # who left the attempt for the menu finds it here as it was
	var week: int=Weekly.of_day(today)
	var status: String=Weekly.status(week)
	shell.show_page(SCREEN,"Challenge of the week",L.f("Week %s: one factory with three orders and three surprises, the same for everybody. It is open until Sunday. After that the solutions open here.",[Weekly.title(week)]) if note.is_empty() else note)
	label(shell,"WeekRules",L.t("You have one scored attempt. Starting uses it. If you close the game, this page goes on from your last save, or from the morning if there is none. You cannot start over. Practice comes after the scored day.")
		+"\n"+L.t("The attempt is kept only on this device and nobody checks it. Anyone can delete the file or load an older save. One honest try is a promise to yourself."))
	label(shell,"WeekState",L.t(STATES[status]))
	shell.add_action(L.t(STARTS[status]),func(): play(shell,week)).name="StartWeek"
	for past in Weekly.past(today):
		var open: bool=Weekly.status(past)=="open"
		if open: shell.add_action(L.f("Week %s: finish my scored attempt",[Weekly.title(past)]),func(): play(shell,past)).name="Finish_%d" % past
		shell.add_action(L.f("Week %s: open the solutions. This ends your open attempt." if open else "Week %s: open the solutions",[Weekly.title(past)]),func(): from_menu(shell,past,today)).name="Solutions_%d" % past

static func label(shell, id: String, text: String) -> void:
	var made:=Label.new()
	made.name=id
	made.text=text
	made.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	shell.menu_box.add_child(made)

static func play(shell, week: int) -> void:
	var game=shell.game
	var status: String=Weekly.status(week)
	if status=="open":
		var place: Dictionary=game.parse_save_text(str(Weekly.read(week).get("place","")))
		if not place.is_empty():
			shell.enter_session()
			game.restore_save_data(place)
			return
	var found: Dictionary=Weekly.opening(week)
	var problem: String=found.get("error","")
	# The attempt is written down before the day opens, so closing the game at once does not give a second one.
	if problem.is_empty() and status=="new": problem=Weekly.write(week,{"place":""})
	if problem.is_empty(): problem=game.open_numbered_day(found)
	if problem.is_empty(): keep_place(game)
	else: shell.message.text=L.t(problem)

## Called with every save: the open attempt is kept with its place, and its finished day as the result.
static func keep_place(game) -> void:
	var week: int=Weekly.of_state(game.model.s)
	if week==0 or Weekly.status(week)!="open": return
	if game.session_ended(): finish(game)
	else: Weekly.write(week,{"place":game.portable_save_text()})

## True while the shift on the floor is the open scored attempt.
static func scored(game) -> bool:
	var week: int=Weekly.of_state(game.model.s)
	return week>0 and Weekly.status(week)=="open"

## Keeps the finished day of the scored attempt. Returns the line for the report.
static func finish(game) -> String:
	var week: int=Weekly.of_state(game.model.s)
	if Weekly.status(week)=="open":
		if game.ghost==null or game.ghost.s.minute!=game.model.s.minute: return L.t("This day has no Ghost beside it, so it cannot be kept for the week.")
		var row: Dictionary=Weekly.keep(RaceUi.Cohort.team_export(game.model,game.ghost))
		if row.has("error"): return L.t(row.error)
	return L.f("Week %s: your scored day is kept. The solutions open when the week is over. Other runs of this week are practice.",[Weekly.title(week)]) if Weekly.status(week)=="done" else L.t("This run is practice. It is not scored.")

# ---------------------------------------------------------------- the solutions

static func from_menu(shell, week: int, today: Dictionary) -> void:
	var solution: Dictionary=Weekly.solve(week)
	var problem: String=solution.get("error","")
	# Who has seen the solutions has no scored attempt left, also when the clock is set back.
	if problem.is_empty() and Weekly.status(week)!="done": problem=Weekly.write(week,{"seen":true,"place":""})
	if not problem.is_empty():
		shell.message.text=L.t(problem)
		return
	var in_session: bool=shell.session_open
	shell.enter_session()
	open_board(shell.game,week,solution,{},func():
		shell.session_open=in_session
		show_page(shell,today))

## `guest` is the day of another player from a file. It stays on the board until the board closes.
static func open_board(game, week: int, solution: Dictionary, guest: Dictionary, back: Callable, note: String="") -> void:
	var own: Dictionary=Weekly.own(week)
	var rows: Array=[solution.merged({"team":L.t("The game's best plan")},true)]
	if not own.is_empty(): rows.append(own.merged({"team":L.t("Your day")},true))
	if not guest.is_empty(): rows.append(guest.merged({"team":L.t("The other player")},true))
	var actions: Array=[]
	if guest.is_empty(): actions.append(["BringDay",L.t("Bring in the file of another player…"),func():
		Exchange.open_json(game,RaceUi.Cohort.GhostVariants.MAX_BYTES,func(file: Dictionary):
			var found: Dictionary=file if file.has("error") else Weekly.Race.entry(file.text)
			var fits: bool=int(found.get("seed",0))==Weekly.BASE+week
			open_board(game,week,solution,found if fits else {},back,"" if fits else L.t(found.error) if file.has("error") else L.f("This file is not a finished day of week %s.",[Weekly.title(week)])))])
	if not own.is_empty(): actions.append(["SaveDay",L.t("Save the file of my day…"),func():
		Exchange.save_json(game,"weekly_challenge_%s.json" % Weekly.title(week),own.export,func(outcome: Dictionary): game.set_status(outcome.get("error",L.t("Your day is saved. Another player can open the file on this board."))))])
	game.debrief_board.open_race({"title":L.f("CHALLENGE OF THE WEEK · %s",[Weekly.title(week)]),"heads":[""]+rows.map(func(row): return row.team)+([L.t("Your day")] if rows.size()==1 else []),
		"verdict":verdict(solution,own),"note":note,"rows":RaceUi.sheet(rows,Weekly.BASE+week),"actions":actions},rows,back)

static func verdict(solution: Dictionary, own: Dictionary) -> String:
	var how: String=L.f("The game played this day without a change and with %d plans of one change in the morning. You see the best of them. There may be better ones.",[Weekly.PLANS.size()-1])
	if own.is_empty(): return L.t("This device has no finished day of yours in this week.")+" "+how
	var found: Dictionary=Weekly.Race.decide(solution,own)
	if found.is_empty(): return L.t("Your day has the same figures as the game's best plan.")+" "+how
	var id: String=found.measure[0]
	return L.f("Your day was better than the game's best plan. What decided it: %s, %s against %s." if found.winner==1 else "The game's best plan did better than your day. What decided it: %s, %s against %s.",
		[L.t(found.measure[1]),RaceUi.shown(own if found.winner==1 else solution,id),RaceUi.shown(solution if found.winner==1 else own,id)])+" "+how
