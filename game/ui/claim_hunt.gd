extends "res://game/ui/hazard_hunt.gd"
## LE19 (#669): the second walk on the floor. The bar carries a claim about a waiting order; a pressed machine says a few
## things, and one press sorts each into fact, somebody's word or guess. The ruling is given on the bar, and the floor
## then shows where the proof was. Bar, card, flags and marks are the safety walk's own. Rules: claim_walk.gd.
const Claim=preload("res://game/sim/claim_walk.gd")

const SORT_NAMES={"fact":["Fact","Lenses"],"said":["Somebody says so","Talk"],"guess":["Guess","Investigate"]}
const SORT_HELP={"fact":"You can see or count it here yourself.","said":"Somebody told you. It may be true, but you have not seen it.","guess":"A conclusion or a judgement. Nobody has checked it."}

func _init(host) -> void:
	super(host)
	prefix="Claim"

func walking() -> bool: return Claim.active(main.model)
## G-049: the marks are the answer to look at; they go when the clock moves on, and make room for any other page.
var ruled_at: int=-1
func debriefing() -> bool: return int(main.model.s.minute)==ruled_at and main.active_drawer in ["","machine"] and shown!=null and shown==main.model and main.model.s.get(Claim.KEY,{}).get("verdict","") in ["true","wrong"]
func sorts() -> Dictionary: return SORT_NAMES
func book() -> Dictionary: return main.model.s[Claim.KEY]
func notes_at(station: int) -> Array: return Claim.notes_at(main.model,station)
func wraps() -> bool: return true

func build(stack: VBoxContainer, root: Control) -> void:
	super(stack,root)
	var undo:=Button.new()
	undo.name="ClaimUndo"
	undo.icon=main.hud.hud_icon("Undo",22)
	undo.alignment=HORIZONTAL_ALIGNMENT_LEFT
	undo.pressed.connect(take_back)
	kinds.add_child(undo)
	kinds.move_child(undo,back_button.get_index())
	buttons.undo=undo
	reason.hide()

func start(about: int=-1) -> String:
	if not clear_floor(): return ""
	if main.running: main.toggle_run()
	var message: String=Claim.start(main.model,about)
	if not message.is_empty():
		main.refuse(L.t(message))
		return message
	noted=[-1,""]
	shown=null
	main.inspected_order=-1 # its card gives the answer away
	main.workshop_audio.play_cue("confirm")
	main.set_status(L.t("Press a machine to see and hear what is there. Then say on the bar whether the claim is true."))
	main.refresh()
	return ""

## The Lenses menu starts a walk, or leaves one without a ruling.
func toggle() -> void:
	if not walking():
		start()
		return
	Claim.rule(main.model,"none")
	main.set_status(L.t("You left the claim undecided."))
	main.refresh()

func decide(verdict: String) -> void:
	Claim.rule(main.model,verdict)
	shown=main.model
	ruled_at=int(main.model.s.minute)
	finished_ms=Time.get_ticks_msec()
	main.workshop_audio.play_cue("confirm")
	main.set_status(L.t("Press a marked machine to see what was there."))
	main.refresh()
	settle()

## The bar's two buttons rule on the claim while the walk is on.
func finish() -> void: decide("true")
func close() -> void:
	if walking(): decide("wrong")
	else: super()

func press(kind: String) -> void:
	var at: int=main.selected_station
	if not Claim.sort(main.model,at,kind): return
	noted=[at,kind]
	planted_ms=Time.get_ticks_msec()
	main.workshop_audio.play_cue("action")
	main.refresh()
	keep_focus()

func take_back() -> void:
	if not Claim.take_back(main.model,main.selected_station): return
	main.workshop_audio.play_cue("ui")
	main.refresh()
	keep_focus()

## The button with the focus may have gone with the last statement.
func keep_focus() -> void:
	if main.get_viewport().gui_get_focus_owner()!=null: return
	(buttons.fact if buttons.fact.visible else back_button).grab_focus()

func say(entry: Dictionary) -> String:
	return L.f(Claim.template(entry.key),entry.args.map(func(value): return L.dynamic(value) if value is String else int(value)))

func ruling(row: Dictionary) -> String:
	return L.f(Claim.CAUSES[row.cause].claim,L.dynamic(row.place))

func noted_at(station: int) -> String:
	return " · %d/%d" % [notes_at(station).size(),Claim.rows_at(main.model,station).size()] if walking() and station>=0 else ""

func tally() -> void:
	results.clear()
	if not debriefing(): return
	result=Claim.debrief(main.model)
	for at in result.proven_at+result.missed+result.slips.map(func(row): return row.station): results[at]={"found":[],"unproven":[],"missed":[]}
	for at in result.proven_at: results[at].found.append(at)
	for at in result.missed: results[at].missed.append(at)
	for row in result.slips: results[row.station].unproven.append(row)

func fill_bar(on: bool) -> void:
	var walk: Dictionary=book()
	bar_title.visible=not on
	if on:
		bar_text.text=L.f(Claim.BAR,[L.t(Claim.REPORT) if walk.who==Claim.REPORT else walk.who,L.job(walk.order),ruling(walk.claim)])
		if walk.claim.cause in ["material","held"]: bar_text.text+=" "+L.f("Its first step is %s.",L.dynamic(Claim.place(main.model,int(walk.claim.kind))))
		if int(walk.minute)!=int(main.model.s.minute): bar_text.text+=" "+L.f("You see it as it was at minute %d.",int(walk.minute))
	else:
		var so: bool=Claim.is_true(walk)
		bar_title.text=L.t("The claim is true." if so else "The claim is wrong.")
		var words: Array=[]
		if not result.right: words.append(L.t("You ruled the other way."))
		elif result.proof and result.mixed: words.append(L.t("You ruled right and saw the proof, but you also took a word or a guess for a fact."))
		elif result.proof: words.append(L.t("You ruled right, and you can prove it."))
		else: words.append(L.t("You ruled right, but you only have somebody's word for it." if result.hearsay else "You ruled right, but without a fact that proves it."))
		if not so: words.append(L.f("What holds the order: %s",ruling(walk.truth)))
		words.append(L.f("Proven so far: %d of %d.",[int(walk.proven),int(walk.count)]))
		bar_text.text="\n".join(words)
	finish_button.text=L.t("It is true" if on else "Next claim")
	close_button.text=L.t("It is wrong" if on else "Close")
	close_button.show()

func show_kinds() -> void:
	reason.hide()
	var at: int=main.selected_station
	var rows: Array=Claim.rows_at(main.model,at)
	var notes: Array=notes_at(at)
	var next: int=Claim.open_row(main.model,at)
	if rows.is_empty(): intro.text=L.t(Claim.NOWHERE)
	elif next>=0: intro.text=L.f("%d of %d · What is this?",[next+1,rows.size()])+"\n"+say(rows[next])
	else: intro.text=facts(rows,notes)
	for kind in SORT_NAMES:
		buttons[kind].visible=next>=0
		buttons[kind].text=L.t(SORT_NAMES[kind][0])
		buttons[kind].tooltip_text=L.t(SORT_HELP[kind])
		UiTheme.set_accessible(buttons[kind],buttons[kind].text,intro.text+"\n"+buttons[kind].tooltip_text)
	buttons.undo.visible=not notes.is_empty()
	buttons.undo.text=L.t("Undo")
	back_button.text=L.t("Close")

## A phone's card has room for three.
func fit(lines: Array) -> String:
	var most: int=3 if UiTheme.phone_window(UiTheme.window_pixels(main.get_window())) else lines.size()
	return "\n".join(lines.slice(0,most))+(" (+%d)" % (lines.size()-most) if lines.size()>most else "")

## What you would rule on: only the notes taken as fact.
func facts(rows: Array, notes: Array) -> String:
	var taken: Array=range(rows.size()).filter(func(index): return notes[index]["as"]=="fact").map(func(index): return L.t("Fact")+" · "+say(rows[index]))
	return fit(taken) if not taken.is_empty() else L.t("You noted no fact here.")

func show_result() -> void:
	var at: int=main.selected_station
	var walk: Dictionary=book()
	var kind: int=int(main.model.s.stations[at].kind)
	var rows: Array=Claim.rows_at(main.model,at)
	var lines: Array=[]
	var slips: Array=[] # last, so what was proven and what to do next always fit
	if kind==int(walk.truth.kind): lines.append(L.t(Claim.CAUSES[walk.truth.cause].next)) # the bar says what holds the order
	for index in rows.size():
		var slip: Array=result.slips.filter(func(row): return row.station==at and row.row==index)
		if not slip.is_empty(): slips.append(L.f("%s, not %s · %s",[L.t(SORT_NAMES[rows[index].is][0]),L.t(SORT_NAMES[slip[0]["as"]][0]).to_lower(),say(rows[index])]))
		elif rows[index].is=="fact" and [walk.claim,walk.truth].any(func(row): return Claim.settles(rows[index],row,kind)):
			lines.append(L.f("Found · %s" if notes_at(at).size()>index else "Missed · %s",say(rows[index])))
	intro.text=fit(lines+slips) if not (lines+slips).is_empty() else L.t("Nothing here was needed to decide.")
