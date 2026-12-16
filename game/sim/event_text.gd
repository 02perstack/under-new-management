extends RefCounted
## E5: structured event text. An event logged with Simulation.log_f(template, args) uses one of these
## templates; the localiser matches the logged English line against them and fills the Spanish template
## with the same values (string values are translated in turn), so a new event needs a Spanish entry for
## its template and no hand-written regex. Saved logs keep plain English text and translate the same way.

const TEMPLATES=[
	"Consulted protected time for %s with representative %s.",
	"%s goes home for the night after the job in hand.",
	"The floor runs unattended until the morning.",
	"The unattended night is over. The morning report is ready.",
	"Near miss at the unguarded belt to (%d,%d): the emergency stop was pulled and the load stays on the belt.",
	"Guard fitted to the belt to (%d,%d).",
	"Emergency stop at the belt to (%d,%d).",
	"The belt to (%d,%d) was checked and restarted.",
	"Vehicle requested to take the batch to %s.",
	"Vehicle request cancelled.",
	"%s delivered the batch to %s.",
	"%s moved the %d kg batch with %s.",
	"%s has no equipment for the %d kg batch: half speed and double fatigue.",
	"Now useful: %s. %s",
	"Monitor alarm at %s: order %02d is suspect. Other batches are not shown to be exposed.",
	"%s took a %dm recovery break after a long stretch of work.",
	"%s is tired. New batches will take 15%% longer until they rest.",
	"%s is exhausted. New batches will take 30%% longer.",
	"%s and %s now hand work over smoothly.",
	"%s withdrew their notice. The commitment was kept.",
	"%s: the retention commitment was not kept. They will leave at shift %d.",
	"%s handed in notice (%s). Talk to them before shift %d.",
	"%s will leave after finishing their current assignment.",
	"%s has left the company (%s). Their assignments are released.",
	"%s asked for %dm away %s for %s.",
	"%s is unwell and away for the first %dm. Plan cover; nothing is held against them.",
	"Agreed a lighter load with %s: finish this shift below 50%% fatigue to keep them.",
	"Committed to %s's ambition (%s) before this shift closes.",
	"Approved %s's unpaid time away (%dm–%dm). Plan cover for the gap.",
	"Declined %s's request. They will stay for the full shift.",
	"Outbound desk refused the handover: %s Dispatched from the floor.",
	"Passed inspection. Handed to the outbound desk: %d for order %s.",
	"Delivered with shipment %s.",
	"Order %d outbound_order must name an outbound desk order.",
	"No readable save in this slot: %s Current shift retained.",
	"Portable save is incompatible or invalid: %s Current shift retained.",
	"Include all three station types and keep their access tiles connected to receiving in both directions. Check any one-way aisles. %s",
	"The plan or baseline has an invalid factory state: %s",
	"%s stock is negative.",
	"%s arrived at the inbound yard gate.",
	"%s assigned to unload %s.",
	"%s finished unloading %s. Ready for check-in.",
	"Carrier pickup cancelled. Next planned departure at minute %d.",
	"Carrier reached the yard gate for the minute %d collection.",
	"Leading indicator: concern raised at %s (%s).",
	"Report %d corrective action: %s",
	"Report %d evidence: %s",
	"Investigation of the %s at %s: action recorded, check from minute %d.",
	"Investigation closed: the action held. %s",
	"The corrective action did not hold. Investigation stays open: %s",
	"Report %d correction verified by %s: %s",
	"Report %d correction did not hold: %s Work stopped again at %s.",
	"Recovery plan agreed: %s covers the deficit and a reserve. Surplus cash repays it at shift close.",
	"Kaizen report-out: search %d min per task, sustain owner %s, audit every %d min.",
	"Power is back on %s. Machines stay stopped until the safe restart is done.",
	"%s preventive service missed. Review the station before scheduling again.",
	"Shift change: the crew is changing into work clothes and PPE for %dm.",
	"Shift change: the crew is changing into work clothes and PPE for %dm%s.",
	"Received %s emergency funding. Surplus cash repays it at shift close.",
	"Kaizen event opened: %d people, %d person-minutes in the time-box.",
	"%s failed after completing its batch. Repair requires a spare.",
	"%s completed supervised %s practice and is ready for sign-off.",
	"Power loss %d: %s restored at minute %d (%d machine-minutes lost).",
	"Shift %d started. Orders and crew assignments carried over.",
	"District recovery: %s scheduled offline for %dm at minute %d. %s",
	"%s completed the %s development goal. Follow-up is ready.",
	"Expansion benefits reviewed: %d on time, %s closing cash.",
	"Pallet move %d waits: %s or %s is reserved by another move.",
	"Partial move of lot %d cancelled after a quality hold.",
	"Quick-change tooling commissioned at %s until minute %d.",
	"Moving to %s: the floor is closed until minute %d ($%d).",
	"Workers bypassed the %s at %s after %d false rejects.",
	"%s disruption %d ended. Record the recovery check.",
	"%s works alone after teaching that skipped %s: +%dm.",
	"Supplier delay: no open %s deliveries to delay.",
	"%s: %s needs fit rework. Check the custom setup.",
	"Opened %s as a second site ($%d); %s went with it.",
	"%s supplied %d of %d units to its local customer.",
	"Supplier delay: %d %s delivery(s) moved back %dm.",
	"%s proven in operation: %s ran %d trial minutes.",
	"%s was demolished; the floor is open again.",
	"Split lot %d: %d units put away as lot %d in %s.",
	"First follow-up changeover recorded at %s.",
	"%s: %s's %dm session runs %sx faster (about %dm).",
	"%s of %s was cancelled: %s Cost returned ($%d).",
	"The business has moved to %s (%d × %d tiles).",
	"Lot %d of %s put away in the parts store.",
	"Customer demand %s: %d orders this shift%s.",
	"Shift %d starts in %s. Customer trust %d/6.",
	"%s was certified to operate %s equipment.",
	"%s %sbound truck arrived with %d pallet(s).",
	"Started %s of %s: ready in %d minutes ($%d).",
	"%s recovered at minute %d, %dm after the %s.",
	"%s completed the mentoring assignment.",
	"%s truck left %s after %d pallet move(s).",
	"%s %s is out for %dm of planned service.",
	"%s began supervised %s practice with %s.",
	"%s delivered a %d kg pallet from %s to %s.",
	"Order %02d needs a replacement batch.",
	"Rush order received: %s. Due at %dm.",
	"%s pallet could not be scheduled: %s",
	"Pallet move %d (%d kg, %s to %s) waits. %s",
	"%s: %s repair takes %dm instead of %dm.",
	"%s: repair takes %dm instead of %dm.",
	"Rush order accepted. Due at %dm.",
	"Repaid %s of emergency funding.",
	"%s stopped: %s left the controls.",
	"%s reinstated (%d crew minutes).",
	"%s begins 30-minute %s training.",
	"Return accepted for order %02d.",
	"%s is waiting for %s operator.",
	"Power loss %d: %s lost power.",
	"%s has no legal route to %s. %s",
	"%s reached the break room.",
	"%s now measures %d × %d tiles.",
	"%s now measures %d × %d tiles.%s",
	"%s is now %s and open again.",
	"%s took the controls of %s.",
	"%s disruption %d began · %s.",
	"Relocated station (%s).",
	"%s sent to %s for a %d kg %s.",
	"%s %s is charging for %dm.",
	"Placed %s (%d machines).",
	"Business opened in %s.",
	"Undid site change: %s.",
	"Redid site change: %s.",
	"%s truck backed onto %s.",
	"%s door assigned to %s.",
	"Lot %d put away in %s.",
	"Order %02d delivered %s.",
	"%s will be made at %s.",
	"Objective %s set: %s.",
	"%s docked with %d %s. %s",
	"%s repair started.",
	"%s installed at %s.",
	"Material lot %d %s.",
	"Order %02d shipped%s.",
	"%s carried out %s.",
	"%s assigned to %s.",
	"Commissioned %s.",
	"Review of %s: %s.",
	"Switched to %s.",
	"%d %s received.",
	"%s now uses %s.",
	"Moved %s ($%d).",
]

static var compiled: Array=[]

## The placeholders of a template, in order: "s" or "d".
static func kinds(template: String) -> Array[String]:
	template=template.replace("%02d","%d")
	var result: Array[String]=[]
	var index: int=0
	while index<template.length()-1:
		if template[index]=="%":
			var next: String=template[index+1]
			if next in ["s","d"]: result.append(next)
			index+=2
			continue
		index+=1
	return result

## An anchored regex that matches the English line a template produces.
static func pattern(template: String) -> String:
	template=template.replace("%02d","%d")
	var out: String="^"
	var index: int=0
	while index<template.length():
		var c: String=template[index]
		if c=="%" and index+1<template.length():
			var next: String=template[index+1]
			out+="(.+?)" if next=="s" else ("(-?\\d+)" if next=="d" else "%")
			index+=2
			continue
		out+=("\\"+c) if c in ".^$*+?()[]{}|\\" else c
		index+=1
	return out+"$"

## [template, values] for a logged English line, or [] when no template produced it.
static func parse(text: String) -> Array:
	if compiled.is_empty():
		for template in TEMPLATES: compiled.append([RegEx.create_from_string(pattern(template)),template])
	for entry in compiled:
		var found: RegExMatch=entry[0].search(text)
		if found==null: continue
		var values: Array=[]
		var types: Array[String]=kinds(entry[1])
		for group in range(1,found.get_group_count()+1):
			values.append(int(found.get_string(group)) if types[group-1]=="d" else found.get_string(group))
		return [entry[1],values]
	return []
