extends RefCounted
## #127 (ACC-317 rollup): energy used by equipment, rolled up by quarter from the minutes each unit actually worked
## (equipment_profiles.gd advance records every working minute), never from averaged site percentages. Energy is stored
## as watt-hour-sixtieths (Wh/h x minutes) so a sum over any partition is exact. Carbon is a PARTIAL figure: only this
## electricity, at the stated assumed factor below, not a full footprint (no fuel, transport, materials or scope 3).
## Scrap value is read from the ledger by board_pack.gd. Optional section `state.environment`; each row names the site
## it happened at (site_market.gd ids; a row without one is the main site), so site figures add up to the total.
const Units=preload("res://game/sim/units.gd")
const KEY="environment"
const QUARTER_MINUTES=880 ## four 220-minute shifts: a named game-time assumption shared with board_pack.gd
## The game adds a row itself every quarter, so the limit must outlast any real game: 1,024 quarters at 4 sites.
const MAX_SITE_ROWS=4096
const HOME_SITE="hq"
## Assumed common emission factor, grams CO2e per kWh (a teaching value, not a measured grid factor).
const GRAMS_PER_KWH=500
## Assumed draw of a floor machine while it processes work (a teaching value; machines have no rated power yet).
const MACHINE_KW=3.0

## The row for this quarter at the site now running (parked sites do not run).
static func current_row(model) -> Dictionary:
	var quarter: int=int(model.s.minute)/QUARTER_MINUTES
	var site: String=str(model.s.get("sites",{}).get("current",HOME_SITE))
	if not model.s.has(KEY): model.s[KEY]={"quarters":[]}
	var rows: Array=model.s[KEY].quarters
	for index in range(rows.size()-1,-1,-1): # newest first: this runs every working minute
		var row: Dictionary=rows[index]
		if int(row.quarter)==quarter and row.get("site",HOME_SITE)==site: return row
	var made: Dictionary={"quarter":quarter,"minutes":0,"wh60":0}
	if site!=HOME_SITE: made.site=site
	model.s[KEY].quarters.append(made)
	return made

## One working minute of a unit that draws `kw` kilowatts.
static func record(model, kw: float) -> void:
	var row: Dictionary=current_row(model)
	row.minutes=int(row.minutes)+1
	row.wh60=int(row.wh60)+roundi(kw*1000.0)

## One processing minute of a floor machine, kept apart from the equipment units' own metering.
static func record_machine(model) -> void:
	var row: Dictionary=current_row(model)
	row.machine_wh60=int(row.get("machine_wh60",0))+roundi(MACHINE_KW*1000.0)

## Material value written off (the ledger's "scrap" entries), so it carries a site as well.
static func record_scrap(model, cents: int) -> void:
	var row: Dictionary=current_row(model)
	row.scrap_cents=int(row.get("scrap_cents",0))+cents

## The raw integers of one quarter across sites.
static func quarter_row(model, quarter: int) -> Dictionary:
	var out: Dictionary={"quarter":quarter,"minutes":0,"wh60":0}
	for row in model.s.get(KEY,{}).get("quarters",[]):
		if int(row.quarter)==quarter:
			out.minutes+=int(row.minutes)
			out.wh60+=int(row.wh60)
	return out

## {minutes, energy_kwh, carbon_kg, scrap_cents}: electricity only. quarter -1 is every quarter, site "" every site.
static func totals(model, quarter: int=-1, site: String="") -> Dictionary:
	var minutes: int=0
	var wh60: int=0
	var scrap: int=0
	for row in model.s.get(KEY,{}).get("quarters",[]):
		if (quarter>=0 and int(row.quarter)!=quarter) or (not site.is_empty() and row.get("site",HOME_SITE)!=site): continue
		minutes+=int(row.minutes)
		wh60+=int(row.wh60)+int(row.get("machine_wh60",0))
		scrap+=int(row.get("scrap_cents",0))
	var kwh: float=float(wh60)/60000.0
	return {"minutes":minutes,"energy_kwh":kwh,"carbon_kg":kwh*GRAMS_PER_KWH/1000.0,"scrap_cents":scrap}

static func sites(model) -> Array:
	var found: Array=[]
	for row in model.s.get(KEY,{}).get("quarters",[]):
		if row.get("site",HOME_SITE) not in found: found.append(row.get("site",HOME_SITE))
	return found

## #26: the same orders and starting state run forward under the current floor and under another plan. Waste is
## scrap written off and rework minutes.
static func compare(current, option, minutes: int) -> Dictionary:
	return {"current":measure(current,minutes),"option":measure(option,minutes),"minutes":minutes}

static func measure(model, minutes: int) -> Dictionary:
	var sample=model.copy_model()
	var before: Dictionary=totals(sample)
	var cash: float=float(sample.s.cash)
	var completed: int=int(sample.s.completed)
	var on_time: int=sample.on_time()
	var rework: int=int(sample.s.get("quality",{}).get("rework_minutes",0))
	var worked: int=sample.s.stations.reduce(func(sum, machine): return sum+int(machine.worked),0)
	var ran: int=0
	for minute in minutes:
		if sample.shift_ended(): break
		sample.tick()
		ran+=1
	var out: Dictionary=totals(sample)
	for key in out: out[key]-=before[key]
	out.merge({"ran":ran,"cash":float(sample.s.cash)-cash,"delivered":int(sample.s.completed)-completed,"on_time":sample.on_time()-on_time,
		"rework_minutes":int(sample.s.get("quality",{}).get("rework_minutes",0))-rework,
		"machine_minutes":sample.s.stations.reduce(func(sum, machine): return sum+int(machine.worked),0)-worked},true)
	return out

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var book=state[KEY]
	if not book is Dictionary or not book.get("quarters") is Array or book.quarters.size()>MAX_SITE_ROWS: return false
	var seen: Dictionary={}
	for row in book.quarters:
		if not row is Dictionary or not Units.whole(row.get("quarter"),0,2147483647) or not row.get("site",HOME_SITE) is String: return false
		var key: String="%d/%s" % [int(row.quarter),row.get("site",HOME_SITE)]
		if seen.has(key): return false
		seen[key]=true
		if not Units.whole(row.get("minutes"),0,2147483647) or not Units.whole(row.get("wh60"),0,2147483647) or not Units.whole(row.get("machine_wh60",0),0,2147483647) or not Units.whole(row.get("scrap_cents",0),-2147483647,2147483647): return false
	return true
