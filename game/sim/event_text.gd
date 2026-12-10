extends RefCounted
## E5: structured event text. An event logged with Simulation.log_f(template, args) uses one of these
## templates; the localiser matches the logged English line against them and fills the Spanish template
## with the same values (string values are translated in turn), so a new event needs a Spanish entry for
## its template and no hand-written regex. Saved logs keep plain English text and translate the same way.

const TEMPLATES=[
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
	"Report %d correction verified by %s: %s",
	"Report %d correction did not hold: %s Work stopped again at %s.",
]

static var compiled: Array=[]

## The placeholders of a template, in order: "s" or "d".
static func kinds(template: String) -> Array[String]:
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
