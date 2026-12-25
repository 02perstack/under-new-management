extends RefCounted
## #430: one end-of-shift block that puts outcome, baseline, change, cost and an explanation side by side.
## It reads the live model and Ghost only; every figure is one `Insights`/model already reports.

const L=preload("res://game/ui/localization.gd")
const Insights=preload("res://game/ui/report_insights.gd")

## What the Ghost copy is: a snapshot taken at some minute, or a finished rerun of the same minutes.
static func baseline_kind(model, ghost, taken_at: int=0) -> String:
	if ghost==null: return "none"
	if ghost.s.stations.is_empty(): return "empty"
	if ghost.s.minute!=model.s.minute: return "unmatched"
	return "rerun" if taken_at==0 and model.shift_ended() else "snapshot"

static func changes(model, ghost) -> Dictionary:
	var edits: Array=model.layout_history
	var spent: int=0
	for edit in edits: spent+=int(edit.get("cost",0))
	# T-096: material is often the one decision of a case, so what each side bought counts as a change.
	var bought: Array=model.s.get("supply",{}).get("purchases",[])
	return {"bought":bought,"extra_material":int(model.s.get("supply",{}).get("spend",0))-int(ghost.s.get("supply",{}).get("spend",0)),
		"edits":edits.size(),"stations":model.s.stations.size()-ghost.s.stations.size(),
		"workers":model.s.workers.size()-ghost.s.workers.size(),"layout_cost":spent}

## The latest purchases by minute, supplier, amount and price, four at most.
static func purchases(model, bought: Array) -> String:
	if bought.is_empty(): return L.t("nothing")
	var told: Array=bought.slice(-4).map(func(row): return L.f("minute %d %s, %d %s for %s",[int(row.ordered),L.t(str(row.supplier)),int(row.ordered_units),L.t(model.MATERIALS[int(row.kind)]),L.money(int(row.cost))]))
	return "; ".join(told)

static func baseline_line(model, ghost, taken_at: int=0) -> String:
	match baseline_kind(model,ghost,taken_at):
		"none": return L.t("Baseline: none saved, so nothing is compared.")
		"empty": return L.t("Baseline: none yet. The saved copy (Ghost) has no machines, so nothing is compared.")
		"unmatched": return L.f("Baseline: Ghost stopped at minute %d and this plan at minute %d, so they are not compared.",[ghost.s.minute,model.s.minute])
		"rerun": return L.f("Baseline: Ghost, a completed rerun of minutes 0 to %d with the same orders.",[model.s.minute])
	return L.f("Baseline: Ghost, a snapshot saved at minute %d and played to minute %d. It is not a rerun, so it shows what happened, not what would have happened.",[taken_at,model.s.minute])

## Shipped, invoiced and collected are three different things and are never added together.
static func money_line(model) -> String:
	var delivered: int=model.s.jobs.filter(func(job): return not job.has("component_for") and job.status=="Delivered").size()
	return L.f("Shipped %d orders · invoiced %s · collected %s",[delivered,L.money(int(model.s.get("earned",0))),L.money(int(model.s.get("finance",{}).get("collected",0)))])

static func build(model, ghost, taken_at: int=0) -> Array[String]:
	var lines: Array[String]=[L.t("WHAT YOUR CHANGE ACHIEVED"),baseline_line(model,ghost,taken_at),money_line(model)]
	if model.s.get("business",{}).has("company"): lines.insert(0,str(model.s.business.company))
	if baseline_kind(model,ghost,taken_at) in ["none","empty","unmatched"]:
		lines.append(Insights.suggestion(model))
		return lines
	var delta: int=model.on_time()-ghost.on_time()
	var cash: int=int(model.s.cash-ghost.s.cash)
	var change: Dictionary=changes(model,ghost)
	lines.append(L.f("Changed since the baseline: %d layout edits, %+d stations, %+d people.",[change.edits,change.stations,change.workers]))
	lines.append(L.f("Cost: %s spent on layout edits; cash differs by %s.",[L.money(change.layout_cost),L.signed_money(cash)]))
	if change.extra_material!=0: lines.append(L.f("Material: %s spent, against %s by Ghost. Your purchases: %s.",[L.money(int(model.s.supply.spend)),L.money(int(ghost.s.supply.spend)),purchases(model,change.bought)]))
	lines.append(L.f("Observed: %+d orders on time against Ghost.",[delta]))
	if change.edits+absi(change.stations)+absi(change.workers)+absi(change.extra_material)==0:
		lines.append(L.t("No recorded change separates the two runs, so this result is not attributed to a decision."))
	else:
		lines.append(L.t("The record shows these changes and this result side by side. It does not prove that the changes caused it."))
	lines.append(Insights.suggestion(model))
	return lines

## True when the shift has its first order delivered on time and the player has not seen the celebration yet.
static func first_promise(model, seen: bool) -> bool:
	return not seen and model.on_time()>0

static func celebration_text() -> String:
	return L.t("First promise kept: an order reached its customer on time.")
