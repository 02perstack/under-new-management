extends RefCounted
## #127 (ACC-317 rollup): energy used by equipment, rolled up by quarter from the minutes each unit actually worked
## (equipment_profiles.gd advance records every working minute), never from averaged site percentages. Energy is stored
## as watt-hour-sixtieths (Wh/h x minutes) so a sum over any partition is exact. Carbon is a PARTIAL figure: only this
## electricity, at the stated assumed factor below, not a full footprint (no fuel, transport, materials or scope 3).
## Scrap value is read from the ledger by board_pack.gd. Optional section `state.environment`.
const Units=preload("res://game/sim/units.gd")
const KEY="environment"
const QUARTER_MINUTES=880 ## four 220-minute shifts: a named game-time assumption shared with board_pack.gd
const MAX_QUARTERS=16
## Assumed common emission factor, grams CO2e per kWh (a teaching value, not a measured grid factor).
const GRAMS_PER_KWH=500

## One working minute of a unit that draws `kw` kilowatts.
static func record(model, kw: float) -> void:
	var quarter: int=int(model.s.minute)/QUARTER_MINUTES
	if not model.s.has(KEY): model.s[KEY]={"quarters":[]}
	var rows: Array=model.s[KEY].quarters
	for row in rows:
		if int(row.quarter)==quarter:
			row.minutes=int(row.minutes)+1
			row.wh60=int(row.wh60)+roundi(kw*1000.0)
			return
	rows.append({"quarter":quarter,"minutes":1,"wh60":roundi(kw*1000.0)})

static func quarter_row(model, quarter: int) -> Dictionary:
	for row in model.s.get(KEY,{}).get("quarters",[]):
		if int(row.quarter)==quarter: return row
	return {"quarter":quarter,"minutes":0,"wh60":0}

## {minutes, energy_kwh, carbon_kg}: electricity only.
static func totals(model, quarter: int) -> Dictionary:
	var row: Dictionary=quarter_row(model,quarter)
	var kwh: float=float(row.wh60)/60000.0
	return {"minutes":int(row.minutes),"energy_kwh":kwh,"carbon_kg":kwh*GRAMS_PER_KWH/1000.0}

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var book=state[KEY]
	if not book is Dictionary or not book.get("quarters") is Array or book.quarters.size()>MAX_QUARTERS: return false
	var seen: Array=[]
	for row in book.quarters:
		if not row is Dictionary or not Units.whole(row.get("quarter"),0,MAX_QUARTERS-1) or row.quarter in seen: return false
		seen.append(row.quarter)
		if not Units.whole(row.get("minutes"),0,2147483647) or not Units.whole(row.get("wh60"),0,2147483647): return false
	return true
