extends PanelContainer

const GuideState=preload("res://game/sim/workshop_guide_state.gd")
const Ladder=preload("res://game/sim/guidance_ladder.gd")
const Track=preload("res://game/sim/shift_track.gd")
const L=preload("res://game/ui/localization.gd")
const TRANSFER_PATH="res://Training/revised-eta.json"
## #33: the transfer attempt starts unhinted; hints are given only on request and counted.
const TRANSFER_HELP={"guidance":{"level":3,"hints":[
	"Which orders use electrical kits, and when is each one due? Open Orders and Inventory.",
	"A delay only moves kits still on the way. Compare each supplier's quoted lead time with minute 18.",
	"One sound answer: buy from a supplier whose kits arrive before minute 18, and record what the higher price cost you."]}}
const RUBRIC_VERSION=1
const JUDGEMENTS=["No facilitator watched","Applied it on their own","Applied it with help","Did not apply it yet"]
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const DocumentExchange=preload("res://game/ui/document_exchange.gd")
const WorkshopUpgradeTrial=preload("res://game/sim/workshop_upgrade_trial.gd")
const Balance=preload("res://game/sim/economy_balance.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const TALLEST=690.0  # leaves the top strip and the crew row of the 900 high canvas free

var game
var heading: Label
var instruction: Label
var note_button: Button
var evidence_button: Button
var dismiss_button: Button
var collapsed_model
var suppressed_model
var note_key: String=""

## PX-050: the leadership debrief. For each route, what the leader did, the measured
## result, and the documented benefit, cost and risk. The shift debrief shows it.
static func leadership_debrief_lines(entry: Dictionary, results: Array) -> Array[String]:
	var lines: Array[String]=["%s · %s" % [entry.get("title",""),entry.get("question","")]]
	for route in entry.get("routes",[]):
		var measured: Dictionary={}
		for result in results:
			if result.get("id","")==route.id: measured=result
		var numbers: String="not run"
		if not measured.is_empty():
			numbers="%d of %d on time · $%d closing cash · $%d lowest cash" % [measured.on_time,measured.orders,measured.end_cash,measured.min_cash]
		lines.append("%s · %s · %s" % [route.label,route.leader_action,numbers])
		lines.append("Benefit · %s" % route.benefit)
		lines.append("Cost · %s" % route.cost)
		lines.append("Risk · %s" % route.risk)
	return lines

func setup(host) -> void:
	game=host
	position=Vector2(18,148)
	custom_minimum_size.x=274
	add_theme_stylebox_override("panel",game.box_style(Color("182e31"),Color("527970")))
	var body=VBoxContainer.new()
	body.custom_minimum_size.x=250
	add_child(body)
	heading=Label.new()
	heading.add_theme_font_size_override("font_size",16)
	body.add_child(heading)
	instruction=Label.new()
	instruction.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(instruction)
	note_button=Button.new()
	note_button.pressed.connect(func(): take_hint() if note_key=="hint" else open_note(note_key))
	body.add_child(note_button)
	evidence_button=Button.new()
	evidence_button.pressed.connect(open_evidence)
	body.add_child(evidence_button)
	dismiss_button=Button.new()
	dismiss_button.text="Close workshop guidance"
	dismiss_button.pressed.connect(dismiss)
	body.add_child(dismiss_button)
	instruction.resized.connect(reset_size,CONNECT_DEFERRED)  # the card shrinks with its text
	hide()

## #62: larger text in a small window makes a long card taller than the screen. It gets wider first, then its text smaller,
## until Hide help is on screen. Nothing changes at full size.
func fit() -> void:
	var words: int=game.hud.least_text
	var across: float=maxf(274.0,words*17.0)
	set_type(words,across)
	while words>0 and get_combined_minimum_size().y>TALLEST and (across<640.0 or words>UiTheme.BODY_SIZE):
		if across<640.0: across+=60.0
		else: words-=1
		set_type(words,across)
	reset_size()

func set_type(words: int, across: float) -> void:
	theme=UiTheme.text_theme(words)
	custom_minimum_size.x=across
	instruction.size=Vector2(across-get_theme_stylebox("panel").get_minimum_size().x,0)  # a wrapped label is as tall as its present width makes it
	instruction.update_minimum_size()

## #434: on a practice shift the help folds away instead of closing, so it can be asked for again.
func dismiss() -> void:
	if folds():
		collapsed_model=null if collapsed_model==game.model else game.model
	else:
		suppressed_model=game.model
		hide()

func folds() -> bool:
	return game.model.s.has(Track.KEY) or guide().get("kind")==GuideState.TRANSFER

func start_next_shift(skipped: bool) -> void:
	var error: String=game.start_workplace_case(Track.next_source(game.model,game.opening_shift,Ladder.hints_used(game.model.s),skipped))
	if error.is_empty(): game.report_panel.hide()
	else: game.refuse(error)

func activate_case(source: String) -> void:
	var authored=JSON.parse_string(source)
	var ladder: Dictionary=Ladder.from_case(authored)
	if not ladder.is_empty(): game.model.set_record(Ladder.KEY,ladder)
	var track: Dictionary=Track.from_case(authored)
	if not track.is_empty(): game.model.set_record(Track.KEY,track)
	if game.is_rush_workshop():
		activate_rush()
	elif authored is Dictionary and authored.get("guided_case")==GuideState.FIRST_SHIFT_AWAY:
		GuideState.activate_first_shift_away(game.model.s,game.Model.SHIFT_LENGTH)

func activate_rush() -> void:
	if not game.model.s.has("workshop_guide"):
		game.model.set_record("workshop_guide",{"kind":GuideState.RUSH,"notes":{}})

func activate_first_shift() -> void:
	game.model.set_record("workshop_guide",{"kind":GuideState.FIRST_SHIFT,"notes":{}})
	game.opening_shift=game.model.s.duplicate(true)

func open_first_shift_prediction() -> void:
	if not game.model.s.has("workshop_guide"): activate_first_shift()
	open_note("prediction")

func guide() -> Dictionary:
	return game.model.s.get("workshop_guide",{})

func has_debrief() -> bool:
	var kind: String=guide().get("kind","")
	if kind==GuideState.FIRST_SHIFT_AWAY: return game.model.shift_ended()
	return kind==GuideState.FIRST_SHIFT and game.shell.guide_step>=4

func after_tick() -> bool:
	var hand: int=int(game.model.s.get("hand_send",-1))
	if hand>=0 and hand<game.model.s.jobs.size() and int(game.model.s.minute) not in guide().get("outage",[]) and game.model.s.jobs[hand].status=="Ready to dispatch" and int(game.model.s.jobs[hand].get("inspected_at",game.model.s.minute))==int(game.model.s.minute):
		game.running=false
		game.advance_until=-1
		game.set_status(L.f("Order %02d is finished and checked. Open it and send it to the customer.",hand+1))
		game.refresh()
		return true
	var exercise=guide()
	if exercise.get("kind")!=GuideState.FIRST_SHIFT_AWAY or suppressed_model==game.model: return false
	var minute: int=game.model.s.minute
	if minute not in exercise.outage: return false
	game.running=false
	game.set_status(L.t("Assembly is offline. Inspect a commitment before deciding how to respond." if minute==exercise.outage[0] else
		"Assembly is back. Check what changed and record how you will recover."))
	game.refresh()
	return true

func _process(_delta: float) -> void:
	var exercise=guide()
	var ladder: bool=exercise.get("kind")!=GuideState.FIRST_SHIFT_AWAY and Ladder.level(game.model.s)>0
	visible=(exercise.get("kind")==GuideState.FIRST_SHIFT_AWAY or ladder) and suppressed_model!=game.model and not game.shell.is_open() and game.active_drawer!="orders" \
		and not game.hud.desk_open() and not game.model.shift_ended()
	if not visible: return
	if ladder:
		show_ladder()
		return
	var minute: int=game.model.s.minute
	var first: Dictionary=game.model.s.jobs[exercise.orders[0]]
	if prediction_available() and not exercise.notes.has("prediction"):
		show_prompt("Your First Shift Away",L.f("No electrical kits are available. %s is due at minute %d. Predict the effect of buying now or giving a lead purchasing authority.",[L.job(first.name),first.due]),"prediction")
	elif minute<exercise.outage[0]:
		show_prompt("Set the shift plan",L.t("Choose coverage and purchasing authority in Business, or buy the kits yourself in Inventory. Record your choice before the disruption."), "decision")
	elif minute<exercise.outage[1]:
		show_prompt("Assembly outage",L.f("Assembly is offline until minute %d. Inspect the order and decide whether to protect a promise, coach the setup, or wait for recovery.",exercise.outage[1]),"recovery")
	else:
		show_prompt("Recover the promises",L.t("Assembly is back. Inspect the evidence and record your response. At shift close compare on-time delivery, cash and rework with Ghost."),"recovery")

func show_prompt(title: String, text: String, key: String) -> void:
	title=L.t(title)
	if heading.text!=title: heading.text=title
	if instruction.text!=text:
		instruction.text=text
		fit.call_deferred()
	note_key=key
	var action="Edit" if guide().notes.has(key) else "Record"
	note_button.text=L.t("%s %s" % [action,key])
	instruction.show()
	evidence_button.show()
	note_button.show()
	evidence_button.text="Inspect kit order"
	note_button.tooltip_text=L.f("Pause to record your %s.",[L.t(key)])

## #434: the case's guidance at its level. Level 3 shows only the hints the learner asked for.
func show_ladder() -> void:
	var state: Dictionary=game.model.s
	var level: int=Ladder.level(state)
	var title: String=L.t(["Shift guidance · evidence shown","Shift guidance · optional question","Shift guidance · help on request"][level-1])
	var lines: Array=[Ladder.prompt(state)] if level<Ladder.ON_REQUEST else [L.t("Find the evidence yourself. Ask for a hint if you are stuck; each hint is recorded.")]
	lines.append_array(Ladder.shown_hints(state))
	var track: Dictionary=state.get(Track.KEY,{})
	if not track.is_empty():
		title=L.f("Shift %d of 3 · practice",int(track.index))
		lines.push_front(L.f("Target: at least %d of %d orders on time.",[int(track.target),state.jobs.size()]))
		# The brief and history give way to hints: together they push Hide help off a 900px screen.
		if int(state.minute)==0 and Ladder.hints_used(state)==0:
			lines.push_front(L.t(str(state.workplace.get("brief",""))))
			lines.append_array(history_lines(track))
		lines.append(L.t("Help never changes the simulation. This is practice, not an assessment."))
	var text: String="\n".join(lines.map(func(line): return L.t(line)))
	var folded: bool=folds() and collapsed_model==game.model
	instruction.visible=not folded
	dismiss_button.text=L.t("Show help" if folded else "Hide help") if folds() else "Close workshop guidance"
	if heading.text!=title: heading.text=title
	if instruction.text!=text:
		instruction.text=text
		fit.call_deferred()
	note_key="hint"
	evidence_button.visible=not folded and int(track.get("index",0))==1 and int(state.minute)==0
	if evidence_button.visible: evidence_button.text=L.t("Skip the introduction")
	note_button.visible=not folded and Ladder.hints_left(state)>0
	note_button.text=L.t("Ask for a hint (%d left)") % Ladder.hints_left(state)

static func history_lines(track: Dictionary) -> Array:
	return track.history.map(func(past):
		if past.skipped: return L.f("Shift %d: skipped.",int(past.index))
		return L.f("Shift %d: %d of %d on time, target %d. You: %s.",[int(past.index),int(past.on_time),int(past.orders),int(past.target),
			", ".join(past.did.map(func(d): return L.t(d)))]))

func append_shift_debrief(lines: Array[String]) -> void:
	var track: Dictionary=game.model.s[Track.KEY]
	if not game.model.shift_ended(): return
	var index: int=int(track.index)
	var on_time: int=game.model.on_time()
	lines.append(L.f("Shift %d of 3: %d of %d orders on time, target %d. %s",[index,on_time,game.model.s.jobs.size(),int(track.target),
		L.t("Target met." if on_time>=int(track.target) else "Target missed. Try this shift again, or go on and come back.")]))
	lines.append(L.f("This shift asked you to: %s",L.t(track.capability)))
	lines.append(L.f("The decision: %s",L.t(track.decision)))
	lines.append(L.f("Evidence that was there to find: %s",L.t(track.evidence)))
	for line in history_lines(track): lines.append(line)
	if index<Track.FILES.size(): game.report_link(L.f("Continue to shift %d",index+1),func(): start_next_shift(false)).set_meta("lead",true)
	else: lines.append(L.t("That was the last shift. Finishing the three shifts is not proof that you can do this at work."))
	game.report_link(L.t("Try this shift again"),func():
		var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Track.path(index)))
		data.shift_history=track.history
		if game.start_workplace_case(JSON.stringify(data)).is_empty(): game.report_panel.hide())

func take_hint() -> void:
	if game.model.take_guidance_hint().is_empty(): return
	game.set_status(L.t("Hint recorded: %d used this shift.") % Ladder.hints_used(game.model.s))

func open_evidence() -> void:
	if game.model.s.has(Track.KEY):
		start_next_shift(true)
		return
	var exercise=guide()
	if not exercise.is_empty(): game.inspect_order(exercise.orders[0])

func prediction_available() -> bool:
	var exercise=guide()
	if exercise.is_empty() or exercise.get("prediction_locked",false): return false
	var untouched: bool=GuideState.prediction_matches_opening(game.model.s,game.opening_shift) \
		and game.model.layout_history.is_empty() and game.model.layout_redo.is_empty()
	return untouched

func open_note(key: String) -> void:
	var exercise=guide()
	if exercise.is_empty() or key not in GuideState.NOTES: return
	if key=="prediction" and not prediction_available():
		game.refuse(L.t("Predictions are locked after the first operating change or elapsed minute. Record your explanation in the debrief."))
		return
	game.running=false
	game.refresh()
	var model=game.model
	var dialog=ConfirmationDialog.new()
	dialog.title=key.capitalize()
	dialog.ok_button_text="Save note"
	dialog.dialog_hide_on_ok=false
	game.add_child(dialog)
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var prompt=Label.new()
	prompt.custom_minimum_size.x=490
	prompt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	prompt.text={
		"prediction":"What do you expect your plan to change about one delivery promise or closing cash?",
		"decision":"Which person or supplier did you choose, and which commitment are you protecting?",
		"recovery":"What changed during the outage, and what will you do to recover?",
		"debrief":"Which event explains a difference with Ghost? What would you test on the next shift?"
	}[key]
	if exercise.kind==GuideState.FIRST_SHIFT and key=="prediction":
		prompt.text="Which route should become shorter after you move the machine? What change in travel or deliveries would you expect?"
	elif exercise.kind in [GuideState.RUSH,GuideState.TRANSFER]:
		prompt.text={
			"prediction":"Before running the shift, what do you expect to happen to a customer promise?",
			"decision":"What did you change, and what trade-off did you accept?",
			"recovery":"What new evidence changed your plan?",
			"debrief":"Which observed order outcome supports your decision? What will you check on the next shift?"
		}[key]
	elif exercise.kind==GuideState.FIRST_SHIFT and key=="debrief":
		prompt.text="Compare travel and deliveries with Ghost. What matched your prediction, and which layout would you test next?"
	body.add_child(prompt)
	var note=LineEdit.new()
	note.max_length=GuideState.NOTE_LIMIT
	note.text=exercise.notes.get(key,"")
	note.placeholder_text="Record one or two observations"
	body.add_child(note)
	var feedback=Label.new()
	body.add_child(feedback)
	dialog.confirmed.connect(func():
		if model!=game.model:
			dialog.queue_free()
			return
		if key=="prediction" and not prediction_available():
			feedback.text=L.t("The shift changed while this note was open. The prediction is locked.")
			return
		var answer=note.text.strip_edges()
		if answer.is_empty():
			feedback.text="Enter a note before saving."
			return
		exercise.notes[key]=answer
		game.save_game(3)
		dialog.queue_free()
		game.set_status(L.f("%s recorded for this workshop.",[L.t(key.capitalize())]))
		if key=="debrief" or exercise.kind in [GuideState.RUSH,GuideState.TRANSFER]: game.show_report()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()
	note.grab_focus()

func append_debrief(lines: Array[String]) -> void:
	if game.model.s.has(Track.KEY): append_shift_debrief(lines)
	if game.model.s.get("workplace",{}).get("name","")=="The wrong bottleneck":
		game.report_link("Compare equipment upgrades",open_upgrade_comparison)
	if game.model.s.get("workplace",{}).get("name","") in ["The late kit","The wrong bottleneck"]:
		game.report_link("Why the obvious move fails",open_misconception)
	var exercise=guide()
	if exercise.get("kind")==GuideState.FIRST_SHIFT:
		append_first_shift_debrief(lines,exercise)
		return
	if exercise.get("kind")==GuideState.RUSH:
		append_rush_review(lines,exercise)
		return
	if exercise.get("kind")==GuideState.TRANSFER:
		if not game.model.shift_ended(): return
		var original: int=exercise.prior_rubric.reduce(func(total,score): return total+int(score),0)
		var scored: Array[String]=[]
		scored.append("Transfer assessment · %s score %d/8." % [exercise.get("original_case","Your First Shift Away"),original])
		if exercise.has("rubric"):
			var transfer: int=exercise.rubric.reduce(func(total,score): return total+int(score),0)
			scored.append("The revised ETA transfer score %d/8. Compare the evidence and trade-offs across the two cases." % transfer)
			scored.append(L.f("Rubric version %d · prediction %d, evidence %d, trade-off %d, follow-up %d (0-2 each).",[RUBRIC_VERSION]+exercise.rubric.map(func(score): return int(score))))
			if game.model.s.has(Ladder.KEY): scored.append(L.f("Hints used in this attempt: %d",Ladder.hints_used(game.model.s)))
			var judged: Dictionary=exercise.get("judgement",{})
			if not judged.is_empty():
				scored.append(L.f("Facilitator judgement: %s",L.t(JUDGEMENTS[int(judged.verdict)])))
				if not judged.note.is_empty(): scored.append(L.f("Evidence noted: %s",judged.note))
			scored.append(L.t("This score is not proof of transfer. Transfer needs an independent facilitator to watch an unfamiliar run."))
			game.report_link("Export transfer assessment",export_transfer_assessment)
		lines.push_front("\n".join(scored))
		if exercise.has("rush_evidence"):
			game.report_link("Record transfer rationale",func(): open_note("decision"))
			game.report_link("Record transfer follow-up",func(): open_note("debrief"))
		game.report_link("Score the transfer exercise",open_rubric)
		return
	if exercise.is_empty() or not game.model.shift_ended(): return
	var model=game.model
	var baseline=game.ghost
	var summary: Array[String]=[
		"YOUR FIRST SHIFT AWAY",
		"Plan · %d on time · %s closing cash · %d sent to rework" % [model.on_time(),L.money(model.s.cash),model.s.business.defects]
	]
	if baseline!=null and baseline.s.minute==model.s.minute:
		summary.append("Ghost · %d on time · %s closing cash · %d sent to rework" % [
			baseline.on_time(),L.money(baseline.s.cash),baseline.s.business.defects])
		summary.append("What did purchasing authority change, and what did the outage still delay?")
	else:
		summary.append("An aligned Ghost is needed for a paired debrief.")
	summary.append("Lead purchasing: $%d of $%d delegated." % [model.s.business.get("lead_spend",0),model.s.business.get("purchase_limit",0)])
	var on_time_target: int=0
	for order_id in exercise.orders:
		var order: Dictionary=model.s.jobs[order_id]
		if order.finished>=0 and order.finished<=order.due: on_time_target+=1
	summary.append("Customer promises met: %d/%d. Review outcomes and cash before scoring the decision." % [on_time_target,exercise.orders.size()])
	summary.append("Facilitator rubric: score prediction, evidence, trade-off and follow-up from 0 to 2 each. Score The revised ETA separately to check transfer.")
	if exercise.has("rubric"):
		var scores: Array=exercise.rubric
		summary.append("Recorded rubric: prediction %d, evidence %d, trade-off %d, follow-up %d. Total %d/8." % [scores[0],scores[1],scores[2],scores[3],scores[0]+scores[1]+scores[2]+scores[3]])
	for order_id in exercise.orders:
		var order: Dictionary=model.s.jobs[order_id]
		summary.append("%s · %s" % [order.name,model.reason(order)])
	summary.append(GuideState.prediction_review(exercise.notes,"%d on time · %s closing cash" % [model.on_time(),L.money(model.s.cash)],
		GuideState.load_learning().get("prediction",{}).get("prompt","Explain the difference between your prediction and the result.")))
	for key in GuideState.NOTES:
		if key!="prediction" and exercise.notes.has(key): summary.append("%s · %s" % [key.capitalize(),exercise.notes[key]])
	lines.push_front("\n".join(summary))
	for order_id in exercise.orders:
		game.report_link(L.f("Review %s",[L.job(str(model.s.jobs[order_id].name))]),func(): game.inspect_order(order_id))
	game.report_link("Record debrief",func(): open_note("debrief"))
	game.report_link("Score the exercise",open_rubric)
	if not game.opening_shift.is_empty():
		game.report_link("Replay from shift opening",func(): confirm_launch("Replay the same starting conditions?",game.restart))
	if FileAccess.file_exists(TRANSFER_PATH):
		game.report_link("Transfer exercise · The revised ETA",func(): confirm_launch("Start The revised ETA?",start_transfer))

func append_rush_review(lines: Array[String], exercise: Dictionary) -> void:
	for key in GuideState.NOTES:
		if exercise.notes.has(key): lines.append("%s: %s" % [key.capitalize(),exercise.notes[key]])
	if prediction_available(): game.report_link("Record prediction",func(): open_note("prediction"))
	game.report_link("Record decision rationale",func(): open_note("decision"))
	if not game.session_ended(): return
	game.report_link("Record outcome and follow-up",func(): open_note("debrief"))
	game.report_link("Score the rush exercise",open_rubric)
	if not exercise.has("rubric"): return
	var scores: Array=exercise.rubric
	lines.append("Rush rubric: prediction %d, evidence %d, trade-off %d, follow-up %d." % scores)
	game.report_link("Export rush assessment",func(): save_assessment("under-new-management-rush-assessment.json",rush_assessment()))
	game.report_link("Transfer exercise - The revised ETA",func(): confirm_launch("Start The revised ETA?",start_transfer))

func rush_assessment() -> Dictionary:
	var state: Dictionary=game.model.s
	var reference: Dictionary={}
	if game.ghost!=null and game.ghost.s.minute==state.minute:
		reference={
			"policy":game.ghost.s.policy,"on_time":game.ghost.on_time(),"closing_cash":game.ghost.s.cash,
			"orders":[order_result(game.ghost.s.jobs[0]),order_result(game.ghost.s.jobs[4])]
		}
	return {
		"format_version":1,"case":state.workplace.name,"policy":state.policy,
		"purchasing_spend":state.supply.spend,"minute":state.minute,
		"orders":[order_result(state.jobs[0]),order_result(state.jobs[4])],
		"on_time":game.model.on_time(),"closing_cash":state.cash,
		"assumptions":state.workplace.get("input_sources",{}),"ghost":reference,
		"plan_adoption":state.get("plan_adoption",{}).duplicate(true),
		"notes":guide().notes.duplicate(true),"rubric":guide().rubric.duplicate(),
		"criteria":["prediction","evidence","trade_off","follow_up"]
	}

func order_result(order: Dictionary) -> Dictionary:
	return {"name":order.name,"due":order.due,"finished":order.finished,"result":game.rush_result(order)}

func save_assessment(filename: String, record: Dictionary) -> void:
	DocumentExchange.save_json(game,filename,JSON.stringify(record,"\t"),
		func(outcome: Dictionary): game.set_status(outcome.get("error","Assessment exported.")))

func export_transfer_assessment() -> void:
	var exercise:=guide()
	if exercise.get("kind")!=GuideState.TRANSFER or not exercise.has("rubric"): return
	var judged: Dictionary=exercise.get("judgement",{})
	var record={"format_version":1,"original_case":exercise.get("original_case","Your First Shift Away"),"transfer_case":game.model.s.workplace.name,
		"criteria":["prediction","evidence","trade_off","follow_up"],"rubric_version":RUBRIC_VERSION,"original_scores":exercise.prior_rubric,
		"transfer_scores":exercise.rubric,"simulated_minute":game.model.s.minute,
		"on_time":game.model.on_time(),"closing_cash":game.model.s.cash,
		# #33: a save from before hints were tracked here has no count, which is not the same as none.
		"hints_used":Ladder.hints_used(game.model.s) if game.model.s.has(Ladder.KEY) else null,
		"facilitator_judgement":null if judged.is_empty() else {"verdict":JUDGEMENTS[int(judged.verdict)],"note":judged.note},
		"claim":"Game scores are not proof of transfer. Transfer needs an independent facilitator to observe an unfamiliar run."}
	if exercise.has("rush_evidence"):
		record.original_evidence=exercise.rush_evidence
		record.transfer_notes=exercise.notes.duplicate(true)
		record.transfer_orders=game.model.s.jobs.map(order_result)
		record.transfer_assumptions=game.model.s.workplace.get("input_sources",{})
	save_assessment("under-new-management-transfer-assessment.json",record)

func open_rubric() -> void:
	var model=game.model
	var exercise:=guide()
	var dialog=ConfirmationDialog.new()
	dialog.title="Score the exercise"
	dialog.ok_button_text="Record score"
	var fields=GridContainer.new()
	fields.columns=2
	dialog.add_child(fields)
	var inputs: Array[SpinBox]=[]
	var recorded: Array=exercise.get("rubric",[0,0,0,0])
	for criterion in ["Prediction","Evidence","Trade-off","Follow-up"]:
		var label=Label.new()
		label.text=criterion
		fields.add_child(label)
		var input=SpinBox.new()
		input.max_value=2
		input.value=recorded[inputs.size()]
		input.get_line_edit().accessibility_name=criterion
		fields.add_child(input)
		inputs.append(input)
	var verdict: OptionButton=null
	var seen: LineEdit=null
	if exercise.get("kind")==GuideState.TRANSFER:
		var judged: Dictionary=exercise.get("judgement",{"verdict":0,"note":""})
		verdict=OptionButton.new()
		for choice in JUDGEMENTS: verdict.add_item(L.t(choice))
		verdict.select(int(judged.verdict))
		seen=LineEdit.new()
		seen.max_length=GuideState.NOTE_LIMIT
		seen.text=judged.note
		for field in [["Facilitator judgement",verdict],["What was seen",seen]]:
			var label=Label.new()
			label.text=L.t(field[0])
			fields.add_child(label)
			field[1].accessibility_name=label.text
			fields.add_child(field[1])
	dialog.confirmed.connect(func():
		if game.model==model:
			exercise.rubric=inputs.map(func(input): return int(input.value))
			if verdict!=null: exercise.judgement={"verdict":verdict.selected,"note":seen.text.strip_edges()}
			game.save_game(3)
			game.show_report()
		dialog.queue_free()
	)
	Dialogs.present(game,dialog)

func append_first_shift_debrief(lines: Array[String], exercise: Dictionary) -> void:
	if game.shell.guide_step<4 or game.ghost==null or game.model.s.minute!=game.ghost.s.minute: return
	var observation: String=game.shell.assembly_gain()
	# T-003: before the end the faster crew has often walked further, because it is already carrying the next order.
	var extra: bool=game.model.s.jobs.size()>game.ghost.s.jobs.size()
	if game.session_ended(): observation+="\n"+L.f("The crew walked %d tiles in all, also for the extra order. The Ghost did not take that order and walked %d." if extra else "The crew walked %d tiles in all. Without your move it was %d.",[game.model.s.travel,game.ghost.s.travel])
	elif game.model.s.travel>game.ghost.s.travel: observation+="\n"+L.t("Your crew has walked further so far, because it is already carrying the next order.")
	if exercise.notes.has("prediction"): observation+="\nPrediction · "+exercise.notes.prediction
	if exercise.notes.has("debrief"): observation+="\nDebrief · "+exercise.notes.debrief
	lines.push_front(observation)
	game.report_link("Record layout debrief",func(): open_note("debrief"))
	game.report_link("Try another layout",func(): confirm_launch("Restart Guided First Shift?",game.shell.start_guide))

func confirm_launch(title: String, action: Callable) -> void:
	var dialog=ConfirmationDialog.new()
	dialog.title=title
	dialog.dialog_text="This replaces the current shift. Save the result first if you want to keep it."
	game.add_child(dialog)
	dialog.confirmed.connect(func():
		dialog.queue_free()
		action.call()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()

func start_transfer() -> void:
	var prior: Array=guide().get("rubric",[]).duplicate()
	var rush: Dictionary=rush_assessment() if guide().get("kind")==GuideState.RUSH else {}
	var error: String=game.start_workplace_case(FileAccess.get_file_as_string(TRANSFER_PATH))
	if not error.is_empty(): game.refuse(error)
	elif not prior.is_empty():
		var record: Dictionary={"kind":GuideState.TRANSFER,"notes":{},"prior_rubric":prior}
		if not rush.is_empty():
			record.original_case=rush.case
			record.rush_evidence=rush
		game.model.set_record("workshop_guide",record)
		game.model.set_record(Ladder.KEY,Ladder.from_case(TRANSFER_HELP))
		game.opening_shift=game.model.s.duplicate(true)
		game.save_game(3)

## Misconception cases (#217): the obvious move and what worked, each run from the authored opening.
## Never touches the player's factory. Returns {} when the workplace has no such case.
static func misconception_results(workplace: String) -> Dictionary:
	var cases: Dictionary=GuideState.load_cases()
	for file in cases:
		var spec: Dictionary=cases[file].get("misconception",{})
		if spec.get("name","")!=workplace: continue
		var rows: Array=[]
		for run in spec.runs:
			var steps: Dictionary=GuideState.option_steps(run)
			steps.buy=run.get("buy",true)
			var result: Dictionary=Balance.run_authored("res://Training/"+file,steps)
			result.label=run.label
			rows.append(result)
		return {"instinct":spec.instinct,"why":spec.why,"worked":spec.worked,"rows":rows}
	return {}

func open_misconception() -> void:
	game.running=false
	var found: Dictionary=misconception_results(game.model.s.get("workplace",{}).get("name",""))
	if found.is_empty(): return
	var dialog=AcceptDialog.new()
	dialog.title=L.t("Why the obvious move fails")
	var scroll=ScrollContainer.new()
	scroll.name="Misconception"
	scroll.follow_focus=true
	scroll.custom_minimum_size=Vector2(860,520)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	dialog.add_child(scroll)
	var body=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var causes: Array=["Waiting for Cutting","Waiting for Assembly","Waiting for Inspection","Waiting for material","Waiting for a release slot"]
	var figures: Array=found.rows.map(func(row): return [row.waits.stage[0],row.waits.stage[1],row.waits.stage[2],row.waits.material,row.waits.slot])
	var bars: Array=range(causes.size()).map(func(cause): return {"name":L.t(causes[cause]),"values":figures.map(func(row): return int(row[cause])),"shown":figures.map(func(row): return L.f("%d min",[int(row[cause])]))})
	var longest: int=figures.map(func(row): return int(row.max())).max()
	var chart=PageChart.compare(L.t("How long the orders waited, all orders added together"),found.rows.map(func(row): return L.t(row.label)),bars,-1)
	chart.data.most=longest # one scale for the five causes, so the longest bar is the real cause
	body.add_child(chart)
	var text=Label.new()
	text.name="Results"
	text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x=820
	var lines: Array[String]=[L.t("Simulated from the case's starting position. Your factory is not changed."),L.t(found.instinct)]
	for row in found.rows:
		lines.append(L.f("%s · %d of %d delivered · %d on time · cash %s · lowest cash %s",[L.t(row.label),row.delivered,row.orders,row.on_time,L.money(row.end_cash),L.money(row.min_cash)]))
		lines.append(L.f("Order-minutes waiting: Cutting %d · Assembly %d · Inspection %d · material %d · release slot %d",[row.waits.stage[0],row.waits.stage[1],row.waits.stage[2],row.waits.material,row.waits.slot]))
	lines.append(L.f("Why the instinct failed: %s",L.t(found.why)))
	lines.append(L.f("What worked instead: %s",L.t(found.worked)))
	text.text=L.show("\n\n".join(lines))
	body.add_child(text)
	dialog.confirmed.connect(dialog.queue_free)
	Dialogs.present(game,dialog,Vector2i(900,600))

## A bounded, same-opening trial. It never adopts a plan or changes the player's factory.
func open_upgrade_comparison() -> void:
	game.running=false
	var result: Dictionary=WorkshopUpgradeTrial.compare(game.opening_shift)
	if result.has("error"):
		game.refuse(result.error)
		return
	var dialog=AcceptDialog.new()
	dialog.title="Compare equipment upgrades"
	dialog.min_size=Vector2i(520,340)
	var scroll=ScrollContainer.new()
	scroll.follow_focus=true
	scroll.name="Comparison"
	scroll.custom_minimum_size=Vector2(490,300)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	dialog.add_child(scroll)
	var body=VBoxContainer.new()
	body.name="Body"
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var text=Label.new()
	text.name="Results"
	text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x=450
	var lines: Array[String]=[L.f("Same saved opening, same policy, %dm. These simulated alternatives do not change your factory.",[result.minutes])]
	lines.append(L.t("Standard purchasing; train missing stage cover; attend to material movement; only the stated equipment change."))
	for row in result.rows:
		var title: String=["No upgrade","Upgrade Cutting","Upgrade Assembly","Add Assembly and Inspection"][int(row.stage)+1]
		lines.append(L.f("%s · cost %s · %d delivered · %d on time · cash %s · lowest cash %s",[L.t(title),L.money(row.cost),row.delivered,row.on_time,L.money(row.closing_cash),L.money(row.lowest_cash)]))
		lines.append(L.f("Average queue %.2f · average work in process %.2f · %d orders past Cutting · Cutting process %dm",[row.average_queue,row.average_wip,row.cutting_finished,row.cutting_minutes]))
	lines.append(L.t("Which measure improved locally and which improved for the customer? Compare the costs before choosing an upgrade."))
	text.text=L.show("\n\n".join(lines))
	body.add_child(text)
	var export_button=Button.new()
	export_button.text="Export upgrade comparison"
	export_button.pressed.connect(func():
		dialog.hide()
		save_assessment("under-new-management-upgrade-comparison.json",result)
		dialog.queue_free()
	)
	body.add_child(export_button)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	game.add_child(dialog)
	dialog.popup_centered(Vector2i(520,360))
	export_button.grab_focus()

## Authored route-timing exercise, not an intervention in the active factory.
## Reuse the same assessment used by case_pairs_tests; all numbers are model outputs.
func open_changeover_practice(parent: Node) -> void:
	var spec: Dictionary=GuideState.load_learning().get("smed_preparer",{})
	if spec.is_empty():
		game.set_status(L.t("The changeover practice case is unavailable."))
		return
	var dialog=AcceptDialog.new()
	dialog.title=L.t("Changeover preparation practice")
	dialog.ok_button_text=L.t("Close")
	var scroll=ScrollContainer.new()
	scroll.name="Practice"
	scroll.follow_focus=true
	scroll.custom_minimum_size=Vector2(440,300)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	dialog.add_child(scroll)
	var body=VBoxContainer.new()
	body.name="Body"
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var briefing=Label.new()
	briefing.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	briefing.custom_minimum_size.x=400
	briefing.text=L.t(spec.story)+"\n\n"+L.t(spec.decision)+"\n\n"+L.t("Authored schedule exercise. Your active factory is not changed. The preparer option assumes a qualified second worker is free throughout preparation.")
	body.add_child(briefing)
	var result=Label.new()
	result.name="Results"
	result.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	result.custom_minimum_size.x=400
	result.text=L.t("Unassessed — choose a preparation policy.")
	var reflection=CheckButton.new()
	reflection.text=L.t("Show reflection prompt")
	var selected: Array[int]=[-1]
	var render=func():
		var assessment: Dictionary=GuideState.smed_assessment(spec,selected[0],reflection.button_pressed)
		if assessment.status=="unassessed":
			result.text=L.t("Unassessed — choose a preparation policy.")
			return
		var e: Dictionary=assessment.evidence
		var outcome: String=L.t("Objective met") if assessment.status=="met" else L.t("Objective not met")
		var own=func(template: String, values: Array) -> String: return L.show(L.raw(template) % values) # this exercise counts from its own start
		var lines: Array[String]=[L.f("Schedule assessment: %s",outcome),L.t(assessment.option)]
		var batch_names: Dictionary={"long-a":L.t("First thick-sheet batch"),"urgent":L.t("Urgent thin-sheet batch"),"long-b":L.t("Second thick-sheet batch")}
		lines.append(own.call("Urgent batch: finishes at minute %d (due %d; stopped-setup baseline %d).",[e.urgent_finish,e.urgent_due,e.baseline_urgent_finish]))
		lines.append(L.f("Machine occupied: %d min (baseline %d). Person-minutes: %d (baseline %d).",[e.machine_minutes,e.baseline_machine_minutes,e.person_minutes,e.baseline_person_minutes]))
		lines.append(L.f("Stopped setup: %d min. External preparation: %d person-minutes.",[e.setup_minutes,e.external_person_minutes]))
		for row in e.rows:
			lines.append(own.call("%s: start minute %d, run %d min, finish minute %d; stopped setup %d min.",[str(batch_names.get(row.name,row.name)),row.start,row.run_start,row.finish,row.internal_setup]))
			if row.external_preparation!=null:
				lines.append(own.call("External preparation: minute %d to %d.",[row.external_preparation.start,row.external_preparation.finish]))
		lines.append(L.t("Person-time is moved, not removed. If qualified preparation cannot be completed, this saving is not guaranteed."))
		if assessment.has("question"): lines.append(L.t(assessment.question))
		result.text="\n\n".join(lines)
	var first: Button=null
	for i in spec.options.size():
		var option=Button.new()
		option.text=L.t("Stopped-machine setup") if not spec.options[i].preparer else L.t("Prepare during production")
		option.tooltip_text=L.t(spec.options[i].label)
		option.pressed.connect(func(): selected[0]=i; render.call())
		body.add_child(option)
		if first==null: first=option
	body.add_child(reflection)
	reflection.toggled.connect(func(_enabled: bool): render.call())
	body.add_child(result)
	dialog.confirmed.connect(dialog.queue_free)
	Dialogs.present(parent,dialog,Vector2i(480,380))
	if first!=null: first.grab_focus()
