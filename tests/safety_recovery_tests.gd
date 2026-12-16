extends "res://tests/test_case.gd"
## #449: resource recovery. The stream is the scrap the environmental measures already record; each option
## shows cost, value back, labour, landfill and carbon side by side; choosing changes no money.
const Model=preload("res://game/sim/simulation.gd")
const Recovery=preload("res://game/sim/safety_recovery.gd")
const EnvRollup=preload("res://game/sim/environment_rollup.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	var m=Model.new()
	m.start_business(1)
	check(Recovery.stream_kg(m)==0 and Recovery.choose(m,"recycle").contains("nothing to recover"),"no recorded scrap, no stream")
	EnvRollup.record_scrap(m,300000)
	check(Recovery.stream_kg(m)==1000,"the stream comes from the recorded scrap value")
	var rows: Dictionary={}
	for row in Recovery.trade_offs(m): rows[row.option]=row
	check(rows.size()==4 and rows.values().all(func(r): return r.landfill_kg+r.kg*Recovery.OPTIONS[r.option].reuse/100+r.kg*Recovery.OPTIONS[r.option].recycle/100==r.kg),"every kilogram goes somewhere")
	check(rows.landfill.landfill_kg==1000 and rows.landfill.net_cents<0 and rows.landfill.co2e_avoided_kg==0,"landfill: all to landfill, costs money, avoids nothing")
	check(rows.reuse.landfill_kg==0 and rows.reuse.net_cents>rows.segregate.net_cents and rows.reuse.minutes>rows.segregate.minutes,"reuse recovers most value but takes most labour")
	check(rows.segregate.net_cents>rows.recycle.net_cents and rows.segregate.minutes>rows.recycle.minutes,"sorting pays more and costs time: a real trade-off")
	var quarter: int=int(m.s.minute)/EnvRollup.QUARTER_MINUTES
	check(Recovery.stream_kg(m,quarter+1)==0 and Recovery.stream_kg(m,quarter)==1000,"the stream follows the quarter it was recorded in")
	var cash: String=JSON.stringify([m.s.cash,m.s.get("ledger",{})])
	check(Recovery.choose(m,"magic").contains("Choose") and Recovery.choose(m,"segregate").contains("Sort at source"),"a strategy is chosen")
	check(JSON.stringify([m.s.cash,m.s.get("ledger",{})])==cash,"choosing posts no money")
	check(Recovery.chosen(m)=="segregate" and Recovery.valid_state(m.s) and Model.valid_systems(m.s),"state valid and registered")
	var copy=Model.new()
	copy.s=JSON.parse_string(JSON.stringify(m.s))
	check(Model.valid_systems(copy.s) and Recovery.chosen(copy)=="segregate","survives save and load")
	copy.s[Recovery.KEY].option="burn"
	check(not Model.valid_systems(copy.s),"unknown option rejected on load")
	var source: String=FileAccess.get_file_as_string("res://game/sim/safety_recovery.gd")
	for banned in ["randf","randi","RandomNumberGenerator","shuffle"]: check(not source.contains(banned),"no random source: "+banned)
	for text in english(source): check(L.TABLES.any(func(t): return t.has(text)),"Spanish: "+text)
	if failures.is_empty(): print("Safety recovery: %d checks, 0 failures." % checks)
	quit(1 if not failures.is_empty() else 0)

## Player-visible sentences in a source: double-quoted literals that start with a capital or %s and hold a space.
static func english(source: String) -> Array:
	var found: Array=[]
	var re:=RegEx.create_from_string("\"([A-Z%][^\"]* [^\"]*)\"")
	for hit in re.search_all(source):
		var text: String=hit.get_string(1)
		if not text.begins_with("res://") and text not in found: found.append(text)
	return found
