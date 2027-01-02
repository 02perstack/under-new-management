extends RefCounted
## #1658: the page on which two crews start the same bad day, and the board with both days beside each other. The days themselves
## are in crew_race.gd; the board is the debrief board with a column for each crew.

const Race=preload("res://game/sim/crew_race.gd")
const Moments=preload("res://game/sim/debrief_moments.gd")
const Cohort=preload("res://game/sim/cohort_view.gd")
const LiveUi=preload("res://game/ui/live_exercise_ui.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const L=preload("res://game/ui/localization.gd")
const SCREEN="crew_race"

static var typed: Array=["",""] # the number and the name, so that the page comes back as it was left

static func problem(found: Dictionary) -> String:
	return L.f(found.error,[found.detail]) if found.has("detail") else L.t(found.error)

static func show_page(shell, note: String="") -> void:
	shell.show_page(SCREEN,"Race another crew",L.t("Two crews play the same bad day: the same orders, the same people and the same three faults at the same minute. Play one after the other here, or on two computers with the same number.") if note.is_empty() else note)
	if typed[0].is_empty(): typed[0]=str(randi_range(1,9999))
	var inputs: Array=[]
	for index in 2:
		var label:=Label.new()
		label.text=L.t(["Number of the race, the same for both crews","Name of your crew"][index])
		shell.menu_box.add_child(label)
		var field:=LineEdit.new()
		field.name=["RaceNumber","CrewName"][index]
		field.max_length=[9,LearnerRecord.NAME_MAX][index]
		field.text=typed[index]
		field.accessibility_name=label.text
		field.custom_minimum_size.y=shell.theme.default_font_size+20
		shell.menu_box.add_child(field)
		inputs.append(field)
	var go:=func():
		var refused: String=shell.game.start_crew_race(int(typed[0]),typed[1])
		if not refused.is_empty(): shell.message.text=refused
	var start: Button=shell.add_action(L.t("Start this race"),go)
	start.name="StartRace"
	var board: Button=shell.add_action(L.t("Open the race board"),func(): from_menu(shell,int(typed[0])))
	board.name="RaceBoard"
	var forget: Button=shell.add_action(L.t("Delete the results of this race"),func():
		var number: int=int(typed[0])
		shell.confirm_discard(L.t("Delete the results of this race?"),func():
			Race.forget(number)
			show_page(shell,L.f("The results of race %d are deleted.",[number])),L.t("Both crews can then race this number again. Files that you saved stay where they are."),["Delete","Cancel"]))
	forget.name="ForgetRace"
	var state:=Label.new()
	state.name="RaceState"
	state.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	shell.menu_box.add_child(state)
	var look:=func():
		typed=[inputs[0].text,inputs[1].text]
		var number_ok: bool=not typed[0].is_empty() and typed[0].lstrip("0123456789").is_empty()
		var kept: Array=Race.results(int(typed[0])) if number_ok else []
		start.disabled=not number_ok
		board.disabled=not number_ok
		forget.disabled=kept.is_empty()
		# The figures wait on the board, so that the second crew does not read them by chance.
		state.text=L.t("Type a number of up to nine digits, without signs or letters.") if not number_ok else L.t("No crew has finished this race here.") if kept.is_empty() else L.f("Finished here: %s",[", ".join(kept.map(func(row): return row.team))])
	for field in inputs:
		field.text_changed.connect(func(_text): look.call())
		field.text_submitted.connect(func(_text): if not start.disabled: go.call())
	look.call()

## The board from the menu stands over the floor, and Back leads to this page again.
static func from_menu(shell, number: int) -> void:
	var in_session: bool=shell.session_open
	shell.enter_session()
	open_board(shell.game,number,func():
		shell.session_open=in_session
		show_page(shell))

## The report of a finished race keeps the day and puts the board beside Back. Returns the line for the report.
static func finish(game) -> String:
	var number: int=int(Race.mark(game.model.s).get("seed",0))
	if game.ghost==null or game.ghost.s.minute!=game.model.s.minute: return L.t("This day has no Ghost beside it, so it cannot be kept for the race.")
	var row: Dictionary=Race.keep(Cohort.team_export(game.model,game.ghost),true)
	return problem(row) if row.has("error") else L.f("Race %d: the day of %s is kept. The first finished day of a crew counts.",[number,row.team])

static func pin_board(game) -> void:
	game.session_panels.pin_report_action(game.report_link(L.t("Race board: both days"),func(): open_board(game,int(Race.mark(game.model.s).get("seed",0)),game.show_report)))

static func open_board(game, number: int, back: Callable, note: String="") -> void:
	var rows: Array=Race.results(number)
	var again: Callable=func(said: String): open_board(game,number,back,said)
	var actions: Array=[]
	if rows.size()<Race.CREWS: actions.append(["BringResult",L.t("Bring in the other crew's file…"),func():
		Exchange.open_json(game,Cohort.GhostVariants.MAX_BYTES,func(file: Dictionary):
			var found: Dictionary=file if file.has("error") else Race.keep(file.text,false,number)
			again.call(problem(found) if found.has("error") else ""))])
	for row in rows.filter(func(one): return one.mine): actions.append(["SaveResult_%d" % rows.find(row),L.f("Save the file of %s…",[row.team]),func():
		Exchange.save_json(game,"crew_race_%d.json" % number,row.export,func(outcome: Dictionary): game.set_status(outcome.get("error",L.t("The result is saved. Give the file to the other crew."))))])
	game.debrief_board.open_race({"title":L.f("CREW RACE · number %d",[number]),"heads":[""]+rows.map(func(row): return row.team)+([L.t("The other crew")] if rows.size()==1 else []),
		"verdict":verdict(rows),"note":note,"rows":sheet(rows,number),"actions":actions},rows,back)

static func verdict(rows: Array) -> String:
	if rows.is_empty(): return L.t("No crew has finished this race here.")
	if rows.size()<Race.CREWS: return L.t("One day is in. When the other crew's day is here too, both stand side by side.")
	var found: Dictionary=Race.decide(rows[0],rows[1])
	if found.is_empty(): return L.t("Nobody wins: every figure of the two days is the same. Take another number and race again.")
	var winner: Dictionary=rows[found.winner]
	var loser: Dictionary=rows[1-found.winner]
	return L.f("%s wins. What decided it: %s, %s against %s. Another number gives %s another chance.",[winner.team,L.t(found.measure[1]),shown(winner,found.measure[0]),shown(loser,found.measure[0]),loser.team])

static func shown(row: Dictionary, id: String) -> String:
	return L.money(int(row.cash)) if id=="cash" else str(int(row[id]))

## [what, this crew, that crew]: the figures, what each crew met, and each decision with its time.
static func sheet(rows: Array, number: int) -> Array:
	if rows.is_empty(): return []
	var other: Array=["—"] if rows.size()==1 else []
	var out: Array=[]
	for measure in Race.MEASURES: out.append([L.t(measure[1])]+rows.map(func(row): return shown(row,measure[0]))+other)
	var model=Race.opening(number,"").model
	for index in rows[0].faults.size(): out.append([LiveUi.fault_name(model,rows[0].faults[index])]+rows.map(func(row): return LiveUi.arrival(row.faults[index]))+other)
	for topic in Moments.TOPICS: out.append([L.t(topic.label)]+rows.map(func(row): return row.choices[topic.id].text+("" if int(row.choices[topic.id].minute)<0 else " · "+L.clock(int(row.choices[topic.id].minute))))+other)
	return out
