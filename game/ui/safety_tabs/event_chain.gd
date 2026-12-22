extends RefCounted
## #534: rebuild an event from its records. The accounts and records are shown out of order with their times
## hidden; the player builds the chain, then checks it. The page always ends with what stays uncertain.

const Exercise=preload("res://game/sim/safety_evidence_exercises.gd")
const Work=preload("res://game/sim/safety_work.gd")
const L=preload("res://game/ui/localization.gd")

const TITLE="Rebuild an event"

var choice: int=0
var event: Dictionary={}
var chain: Array=[]
var checked: bool=false

func build(ui, lines: Array) -> void:
	var model=ui.model()
	lines.append(L.t("Draft, not reviewed by a qualified person; sources not yet recorded"))
	var events: Array=Exercise.events(model)
	if events.is_empty():
		lines.append(L.t("Nothing to rebuild yet. This needs an incident, or a machine with two or more safety records: reports, restarts or checks."))
		return
	var now: Dictionary=events[choice%events.size()]
	if now!=event:
		event=now
		chain=[]
		checked=false
	var cards: Array=Exercise.event_cards(model,event)
	var records: Array=Exercise.dated(cards)
	records.sort_custom(func(a,b): return a.id.hash()<b.id.hash())
	var by_id: Dictionary={}
	for row in records: by_id[row.id]=row
	chain=chain.filter(func(id): return by_id.has(id))
	lines.append(L.t("Put the records in the order you think things happened. The times are hidden until you check. Records can disagree: that is normal, and nobody has to be lying."))
	lines.append("")
	lines.append(L.f("WHAT YOU HAVE · %s",L.dynamic(model.station_name(model.s.stations[int(event.station)]))))
	for row in records: lines.append("  "+card_text(model,row,checked))
	lines.append("")
	lines.append(L.t("YOUR CHAIN"))
	if chain.is_empty(): lines.append("  "+L.t("Empty. Choose what came first."))
	for index in chain.size(): lines.append("  %d. %s" % [index+1,card_text(model,by_id[chain[index]],checked)])
	if checked: verdict(model,cards,by_id,lines)
	else:
		for row in records:
			if row.id in chain: continue
			ui.link(L.f("Next: %s",card_text(model,row,false)),func():
				chain.append(row.id)
				ui.open())
		if chain.size()==records.size(): ui.link(L.t("Check my chain"),func():
			checked=true
			ui.open())
	if not chain.is_empty():
		if not checked: ui.link(L.t("Take back the last one"),func():
			chain.pop_back()
			ui.open())
		ui.link(L.t("Start the chain again"),func():
			chain=[]
			checked=false
			ui.open())
	if events.size()>1: ui.link(L.t("Choose another event"),func():
		choice+=1
		ui.open())

func verdict(model, cards: Array, by_id: Dictionary, lines: Array) -> void:
	var result: Dictionary=Exercise.reconstruct(cards,chain)
	lines.append("")
	if result.complete and result.chronology_consistent: lines.append(L.t("YOUR CHAIN FITS THE RECORDED TIMES"))
	else: lines.append(L.t("THE RECORDED TIMES DISAGREE WITH YOUR CHAIN"))
	for pair in result.inversions: lines.append("  "+L.f("You put this first: %s. It was recorded after: %s.",[card_text(model,by_id[pair[0]],true),card_text(model,by_id[pair[1]],true)]))
	for id in result.missing: lines.append("  "+L.f("Not in your chain: %s",card_text(model,by_id[id],true)))
	lines.append("")
	lines.append(L.t("WHAT STAYS UNCERTAIN"))
	lines.append("  "+L.t("Order is not cause. One thing coming before another does not show that it caused it."))
	lines.append("  "+L.t("A time shows when something was recorded, not when it began."))
	for pair in result.same_minute: lines.append("  "+L.f("Recorded in the same minute, so the order is unknown: %s / %s",[card_text(model,by_id[pair[0]],true),card_text(model,by_id[pair[1]],true)]))
	for pair in Exercise.differing_accounts(cards): lines.append("  "+L.f("These accounts name different hazards: %s / %s. Ask both people again.",[card_text(model,by_id[pair[0]],true),card_text(model,by_id[pair[1]],true)]))
	var present: Array=cards.filter(func(row): return row.kind=="condition")
	if not present.is_empty(): lines.append("  "+L.t("The machine as it is now. It may have been different then:"))
	for row in present: lines.append("    "+card_text(model,row,true))

## One record in a line. Its time shows only once `timed`.
static func card_text(model, row: Dictionary, timed: bool) -> String:
	var name: Callable=func(index): return str(model.s.workers[int(index)].name)
	var text: String=""
	match row.kind:
		"incident": text=L.f("Incident record: %s",L.t(row.data.hazard))
		"control": text=L.t("Control record: controls verified after the incident")
		"worker": text=L.f("%s reported %s: \"%s\"",[name.call(row.data.worker),L.t(row.data.hazard),L.dynamic(row.data.note)])
		"restart": text=L.f("Restart record: %s authorised the restart",name.call(row.data.by))
		"verification": text=L.f("Check record: the fix held. %s" if row.data.held else "Check record: the fix did not hold. %s",L.dynamic(row.data.note))
		"condition": text=L.f(Work.T[row.data.key],row.data.args.map(func(value): return L.t(value) if value is String else value))
	return L.f("minute %d · %s",[int(row.minute),text]) if timed and int(row.minute)>=0 else text
