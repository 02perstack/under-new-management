extends RefCounted
## Draft evidence exercises (#534, #537), reusing MF-026/MF-028.
## Read-only views: no reward, restart, purchase, change to morale or claim of causality.
## Presentation uses identifiers and bilingual labels, not a second incident model.

const Safety=preload("res://game/sim/safety_incidents.gd")
const Work=preload("res://game/sim/safety_work.gd")
const LABELS={
	"worker":{"en":"Worker account","es":"Relato del trabajador"},
	"incident":{"en":"Incident record","es":"Registro del incidente"},
	"control":{"en":"Control record","es":"Registro del control"},
	"restart":{"en":"Restart record","es":"Registro de reinicio"},
	"condition":{"en":"Current condition (not historical proof)","es":"Condición actual (no es prueba histórica)"},
	"verification":{"en":"Verification record","es":"Registro de verificación"},
	"share":{"en":"Share evidence before proposing a response.","es":"Compartan las pruebas antes de proponer una respuesta."},
	"challenge":{"en":"Challenge the sequence and identify missing evidence.","es":"Cuestionen la secuencia e identifiquen las pruebas que faltan."},
	"agree":{"en":"Agree on protection and an evidence check.","es":"Acuerden la protección y una comprobación de las pruebas."},
}
const MAX_CARDS=10
const ROLES=["worker","supervisor","investigator"]
const SAFEGUARDS=["preserve_reports","maintain_protection","consult_workers","check_conditions","verify_correction"]

static func card(id: String, role: String, kind: String, minute: int, data: Dictionary) -> Dictionary:
	return {"id":id,"role":role,"kind":kind,"minute":minute,"data":data.duplicate(true)}

## Only records that exist at or before the observation minute are included.
## Present observations are deliberately undated for reconstruction: -1 means no historical timestamp.
static func evidence(model, index: int) -> Array:
	var incident: Dictionary=Work.incident(model,index)
	var now: int=int(model.s.minute)
	if incident.is_empty() or int(incident.minute)>now: return []
	var station: int=int(incident.station)
	var cards: Array=[card("event","supervisor","incident",int(incident.minute),{"hazard":incident.hazard,"station":station})]
	if incident.has("controlled_at") and int(incident.controlled_at)<=now:
		cards.append(card("control","supervisor","control",int(incident.controlled_at),{"station":station,"hazard":incident.hazard}))
	return station_cards(model,station,cards)

## The reports, restarts, checks and present conditions at one machine, added to `cards`.
static func station_cards(model, station: int, cards: Array=[]) -> Array:
	var now: int=int(model.s.minute)
	for report in Safety.reports(model.s):
		if int(report.station)!=station or int(report.minute)>now: continue
		var prefix: String="report:%d" % int(report.id)
		cards.append(card(prefix,"worker","worker",int(report.minute),{"worker":int(report.by),"note":report.note,"hazard":report.hazard}))
		var history: Array=report.get("history",[])
		for attempt_index in history.size():
			var attempt: Dictionary=history[attempt_index]
			var previous: Dictionary=attempt.get("restart",{})
			if not previous.is_empty() and int(previous.minute)<=now:
				cards.append(card(prefix+":restart:%d" % attempt_index,"supervisor","restart",int(previous.minute),previous))
			var failed: Dictionary=attempt.get("failed",{})
			if not failed.is_empty() and int(failed.minute)<=now:
				cards.append(card(prefix+":failed:%d" % attempt_index,"investigator","verification",int(failed.minute),failed.merged({"held":false},true)))
		if report.has("restart") and int(report.restart.minute)<=now:
			cards.append(card(prefix+":restart","supervisor","restart",int(report.restart.minute),report.restart))
		if report.has("verified") and int(report.verified.minute)<=now:
			cards.append(card(prefix+":verified","investigator","verification",int(report.verified.minute),report.verified.merged({"held":true},true)))
	for entry in Work.assess_station(model,station).evidence:
		cards.append(card("current:%d" % cards.size(),"investigator","condition",-1,entry))
	return cards

## What can be rebuilt: each incident that has happened, then each other machine whose reports left
## two or more dated records. `incident` is -1 for the second kind.
static func events(model) -> Array:
	var found: Array=[]
	var covered: Array=[]
	var incidents: Array=model.s.get("safety_incidents",[])
	for index in incidents.size():
		if int(incidents[index].minute)>int(model.s.minute): continue
		found.append({"incident":index,"station":int(incidents[index].station)})
		covered.append(int(incidents[index].station))
	for station in model.s.stations.size():
		if station not in covered and dated(station_cards(model,station)).size()>=2: found.append({"incident":-1,"station":station})
	return found

static func dated(cards: Array) -> Array:
	return cards.filter(func(row): return row.kind!="condition")

## The event's cards: its present conditions and its newest MAX_CARDS dated records, so a long history stays playable.
static func event_cards(model, event: Dictionary) -> Array:
	var cards: Array=evidence(model,int(event.incident)) if int(event.incident)>=0 else station_cards(model,int(event.station))
	var records: Array=dated(cards)
	records.sort_custom(func(a,b): return a.minute>b.minute or (a.minute==b.minute and a.id<b.id))
	return records.slice(0,MAX_CARDS)+cards.filter(func(row): return row.kind=="condition")

## Check the learner's proposed chronology without treating temporal order as cause.
## Equal timestamps are not ordered; present conditions cannot establish past conditions.
static func reconstruct(cards: Array, sequence: Array) -> Dictionary:
	var by_id: Dictionary={}
	for row in cards:
		if row.kind!="condition": by_id[row.id]=row
	var seen: Array=[]
	var inversions: Array=[]
	var invalid: Array=[]
	var ties: Array=[]
	for id in sequence:
		if not id is String or not by_id.has(id) or id in seen:
			invalid.append(id)
			continue
		for earlier in seen:
			if int(by_id[earlier].minute)>int(by_id[id].minute): inversions.append([earlier,id])
			elif int(by_id[earlier].minute)==int(by_id[id].minute): ties.append([earlier,id])
		seen.append(id)
	var missing: Array=by_id.keys().filter(func(id): return id not in seen)
	return {"complete":invalid.is_empty() and missing.is_empty() and not seen.is_empty(),
		"chronology_consistent":inversions.is_empty() and invalid.is_empty(),
		"inversions":inversions,"same_minute":ties,"missing":missing,"invalid":invalid,
		"causation_established":false,"historical_conditions_established":false}

## Contrasting accounts are surfaced for discussion, not automatically labelled false.
static func differing_accounts(cards: Array) -> Array:
	var accounts: Array=cards.filter(func(row): return row.kind=="worker")
	var pairs: Array=[]
	for i in accounts.size():
		for j in range(i+1,accounts.size()):
			if accounts[i].data.hazard!=accounts[j].data.hazard and accounts[i].data.worker!=accounts[j].data.worker:
				pairs.append([accounts[i].id,accounts[j].id])
	return pairs

static func role_packets(cards: Array) -> Dictionary:
	var packets: Dictionary={}
	for role in ROLES: packets[role]=[]
	for row in cards:
		if packets.has(row.role): packets[row.role].append(row.duplicate(true))
	return packets

static func facilitator_steps() -> Array:
	return ["share","challenge","agree"]

## Compare submitted team choices by evidence cited and whether protection/checks
## were explicitly planned. This is discussion feedback, never a restart authority.
static func compare_choices(cards: Array, choices: Array) -> Array:
	var all_ids: Array=cards.map(func(row): return row.id)
	var results: Array=[]
	for choice in choices:
		if not choice is Dictionary: continue
		var cited: Array=[]
		var roles: Array=[]
		var unknown: Array=[]
		var ids=choice.get("evidence",[])
		if not ids is Array: ids=[]
		for id in ids:
			if id not in all_ids:
				unknown.append(id)
				continue
			if id in cited: continue
			cited.append(id)
			var role: String=cards[all_ids.find(id)].role
			if role not in roles: roles.append(role)
		var missing: Array=ROLES.filter(func(role): return role not in roles)
		var selected=choice.get("safeguards",[])
		if not selected is Array: selected=[]
		var unrecognised: Array=selected.filter(func(item): return item not in SAFEGUARDS)
		var omitted: Array=SAFEGUARDS.filter(func(item): return item not in selected)
		results.append({"cited":cited,"unknown":unknown,"roles_missing":missing,
			"missing_safeguards":omitted,"unknown_safeguards":unrecognised,
			"protection_planned":Safety.note_ok(choice.get("protection")),
			"check_planned":Safety.note_ok(choice.get("check")),
			"authorises_restart":false})
	return results
