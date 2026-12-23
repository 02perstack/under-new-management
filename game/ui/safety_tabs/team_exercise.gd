extends RefCounted
## #537: a safety challenge for a group round one screen. Each role sees only its own records, the facilitator
## stops the group at each step, and two teams' answers are compared. Nothing here restarts a machine.

const Exercise=preload("res://game/sim/safety_evidence_exercises.gd")
const Chain=preload("res://game/ui/safety_tabs/event_chain.gd")
const L=preload("res://game/ui/localization.gd")

const TITLE="Team exercise"
const ROLE_NAMES={"worker":"Worker","supervisor":"Supervisor","investigator":"Investigator"}
const PROMPTS={"share":"Share evidence before proposing a response.","challenge":"Challenge the sequence and identify missing evidence.","agree":"Agree on protection and an evidence check."}
const SAFEGUARDS={"preserve_reports":"Keep every report as it was given","maintain_protection":"Keep the danger area protected","consult_workers":"Ask the people who do the work","check_conditions":"Check the conditions at the machine","verify_correction":"Check later that the fix held"}
const TEAMS=["A","B"]

var choice: int=0
var event: Dictionary={}
var step: int=0
var role: int=-1
var team: int=0
var answers: Array=[]

func restart() -> void:
	step=0
	role=-1
	team=0
	answers=TEAMS.map(func(_team): return {"evidence":[],"safeguards":[],"protection":"","check":""})

func build(ui, lines: Array) -> void:
	var model=ui.model()
	lines.append(L.t("Draft, not reviewed by a qualified person; sources not yet recorded"))
	var events: Array=Exercise.events(model)
	if events.is_empty():
		lines.append(L.t("Nothing to rebuild yet. This needs an incident, or a machine with two or more safety records: reports, restarts or checks."))
		return
	var now: Dictionary=events[choice%events.size()]
	if now!=event or answers.is_empty():
		event=now
		restart()
	var cards: Array=Exercise.event_cards(model,event)
	var steps: Array=Exercise.facilitator_steps()
	lines.append(L.t("For a group with a facilitator. The facilitator reads each step aloud and moves on only when the group is ready."))
	lines.append(L.f("THE EVENT · %s",L.dynamic(model.station_name(model.s.stations[int(event.station)]))))
	lines.append("")
	if step<steps.size(): lines.append(L.f("FACILITATOR · step %d of %d: %s",[step+1,steps.size(),L.t(PROMPTS[steps[step]])]))
	match step:
		0: share(ui,model,cards,lines)
		1: challenge(ui,model,cards,lines)
		2: agree(ui,model,cards,lines)
		_: compare(cards,lines)
	ui.link(L.t("Start the exercise again"),func():
		restart()
		ui.open())
	if events.size()>1: ui.link(L.t("Choose another event"),func():
		choice+=1
		ui.open())

func go(ui, to: int) -> void:
	step=to
	ui.open()

func share(ui, model, cards: Array, lines: Array) -> void:
	var packets: Dictionary=Exercise.role_packets(cards)
	if role<0: lines.append(L.t("Give each role to a person or a pair. Only they look at the screen for their role. Then everyone says what they saw."))
	elif role<Exercise.ROLES.size():
		var id: String=Exercise.ROLES[role]
		lines.append(L.f("FOR THE %s ONLY",L.t(ROLE_NAMES[id]).to_upper()))
		if packets[id].is_empty(): lines.append("  "+L.t("No records for this role. Say so: a gap is evidence too."))
		for row in packets[id]: lines.append("  "+Chain.card_text(model,row,true))
	else: lines.append(L.t("Every role has looked. Now each one tells the others what they saw."))
	if role+1<Exercise.ROLES.size(): ui.link(L.f("Show the screen for: %s",L.t(ROLE_NAMES[Exercise.ROLES[role+1]])),func():
		role+=1
		ui.open())
	elif role<Exercise.ROLES.size(): ui.link(L.t("Hide this and talk"),func():
		role+=1
		ui.open())
	else: ui.link(L.t("Everyone has shared: go on"),func(): go(ui,1))

func challenge(ui, model, cards: Array, lines: Array) -> void:
	var by_id: Dictionary={}
	for row in cards:
		by_id[row.id]=row
		lines.append("  "+Chain.card_text(model,row,true))
	for pair in Exercise.differing_accounts(cards): lines.append("  "+L.f("These accounts name different hazards: %s / %s. Ask both people again.",[Chain.card_text(model,by_id[pair[0]],true),Chain.card_text(model,by_id[pair[1]],true)]))
	lines.append(L.t("Ask the group: what happened first, what is missing, and who else should be asked?"))
	ui.link(L.t("The group is ready: go on"),func(): go(ui,2))

func agree(ui, model, cards: Array, lines: Array) -> void:
	var answer: Dictionary=answers[team]
	lines.append(L.f("TEAM %s · choose the evidence you rely on and what you will do.",TEAMS[team]))
	for row in cards: toggle(ui,answer.evidence,row.id,Chain.card_text(model,row,true),lines)
	for id in Exercise.SAFEGUARDS: toggle(ui,answer.safeguards,id,L.t(SAFEGUARDS[id]),lines)
	ui.field(L.t("How will you protect people now?"),answer.protection,func(text): answer.protection=text)
	ui.field(L.t("How will you check the fix?"),answer.check,func(text): answer.check=text)
	if team+1<TEAMS.size(): ui.link(L.f("Team %s is done: next team",TEAMS[team]),func():
		team+=1
		ui.open())
	else: ui.link(L.t("Compare the teams"),func(): go(ui,3))

func toggle(ui, chosen: Array, id: String, text: String, lines: Array) -> void:
	var on: bool=id in chosen
	if on: lines.append("  ✓ "+text)
	ui.link(("✓ " if on else "")+text,func():
		if on: chosen.erase(id)
		else: chosen.append(id)
		ui.open())

func compare(cards: Array, lines: Array) -> void:
	lines.append(L.t("THE TWO TEAMS · for discussion. There is no score."))
	var results: Array=Exercise.compare_choices(cards,answers)
	for index in results.size():
		var row: Dictionary=results[index]
		lines.append("")
		lines.append(L.f("TEAM %s · used %d of %d records",[TEAMS[index],row.cited.size(),cards.size()]))
		if not row.roles_missing.is_empty(): lines.append("  "+L.f("Used nothing from: %s",", ".join(row.roles_missing.map(func(id): return L.t(ROLE_NAMES[id])))))
		for id in row.missing_safeguards: lines.append("  "+L.f("Left out: %s",L.t(SAFEGUARDS[id])))
		lines.append("  "+(L.f("Protect people now: %s",answers[index].protection) if row.protection_planned else L.t("No plan to protect people now.")))
		lines.append("  "+(L.f("Check the fix: %s",answers[index].check) if row.check_planned else L.t("No plan to check the fix.")))
	lines.append("")
	lines.append(L.t("Neither plan restarts the machine. That still needs the recorded fix, its evidence and someone with authority."))
