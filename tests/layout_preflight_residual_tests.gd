extends "res://tests/test_case.gd"
## #1044 Stage 58 residuals: a decimal comma is refused rather than read as a larger length, a route step with
## no machine of its kind is reported as missing equipment, and the pickup warning follows the run's horizon.

const Units=preload("res://game/sim/units.gd")
const Checks=preload("res://game/sim/scenario_preflight.gd")
const Model=preload("res://game/sim/simulation.gd")
const Layout=preload("res://game/sim/scenario_layout.gd")

func run() -> void:
	check(Units.parse_length("1,5 m").has("error"),"1,5 m is refused, not read as 15 m")
	check(Units.parse_length("1.5 m").get("tenths")==15000,"1.5 m is 1,500 mm")
	check(Units.parse_length("1,500 mm").get("tenths")==15000,"a thousands comma is still accepted")
	check(Units.parse_length("12,000.5 mm").get("tenths")==120005,"grouping and a decimal point together")
	check(Units.parse_length("1,50 m").has("error") and Units.parse_length("1,5000 mm").has("error"),"a comma not followed by exactly three digits is refused")

	var base: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/two-loads-one-dock.json"))
	var kinds: Array=base.stations.map(func(station): return int(station.kind))
	var absent: int=range(Model.CORE_STAGES,Model.TYPES.size()).filter(func(kind): return kind not in kinds and kind!=2)[0]
	var draft: Dictionary=base.duplicate(true)
	draft.orders[0].route=[absent,2]
	draft.workers=[{"name":"Mara","skills":[0,1,2,absent],"x":1,"y":8,"hourly_wage":30},{"name":"Ivo","skills":[0,1,2,absent],"x":2,"y":8,"hourly_wage":30}]
	var findings: Array[Dictionary]=Checks.inspect(JSON.stringify(draft))
	var missing: Array=findings.filter(func(item): return item.text.begins_with("No %s machine is on the floor" % Model.TYPES[absent]))
	check(missing.size()==1 and missing[0].group=="Machines" and not missing[0].blocking,"a route step with no machine of its kind is one Machines finding: %s" % str(findings.map(func(item): return item.text)))
	check(not findings.any(func(item): return item.text.contains("needs a %s machine that fits" % Model.TYPES[absent])),"missing equipment is not reported as a size mismatch")
	check(not findings.any(func(item): return item.text.contains("qualified for %s" % Model.TYPES[absent])),"qualified crew for the missing kind raises no crew finding")

	draft=base.duplicate(true)
	draft.run_minutes=300
	draft.shipping.cancelled_pickups=[55,90,125,160,195]
	findings=Checks.inspect(JSON.stringify(draft))
	var texts: Array=findings.map(func(item): return item.text)
	check(texts.has("No carrier pickup in the first shift. The first available pickup is minute 230."),"a 300-minute run names the first later pickup: %s" % str(texts))
	check(not texts.any(func(text): return text.begins_with("Every carrier pickup")),"no false all-cancelled label while a pickup remains in the run")
	draft.erase("run_minutes") # cancellations are limited to the first shift, so a one-shift run can lose them all
	texts=Checks.inspect(JSON.stringify(draft)).map(func(item): return item.text)
	check(texts.has("Every carrier pickup in this run is cancelled."),"every pickup within a one-shift run cancelled: %s" % str(texts))

	# Stage 58 layout exchange: an incident on B follows B when the order changes; two machines named B are refused.
	var before: String=JSON.stringify(base)
	var layout: Dictionary=Layout.decode(Layout.export_layout(base).text).layout
	var swapped: Dictionary=layout.duplicate(true)
	swapped.stations=[layout.stations[1],layout.stations[0],layout.stations[2]]
	var applied: Dictionary=Layout.apply_layout(base,swapped)
	check(applied.has("draft") and applied.draft.safety_incidents[0].station==0,"the incident on the uniquely named machine is remapped to its new index")
	var twin: Dictionary=layout.duplicate(true)
	var copy: Dictionary=layout.stations[1].duplicate(true)
	copy.y=6
	twin.stations.append(copy)
	applied=Layout.apply_layout(base,twin)
	check(applied.has("error") and applied.error.contains("Assembly bench"),"a duplicate machine name is refused: %s" % str(applied.get("error","")))
	check(JSON.stringify(base)==before,"a refused or applied import leaves the draft byte for byte unchanged")

	if failures.is_empty():
		print("PASS: layout preflight residuals: decimal comma refused, missing machine reported, pickup warning follows the run (%d checks)." % checks)
	quit(0 if failures.is_empty() else 1)
