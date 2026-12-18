extends RefCounted
## #449: resource recovery. The waste stream is the material the site has already written off as scrap,
## read from the delivered environmental measures (EnvironmentRollup.totals: scrap value by quarter and site).
## Each recovery option turns that stream into a cost, the value recovered, labour minutes, mass sent to
## landfill and an avoided-carbon estimate, side by side. Choosing a strategy records it; it posts nothing
## to the ledger and changes no money rule. Every rate below is a named teaching assumption, not a
## market price or a measured emission factor. Draft, not reviewed.

const EnvRollup=preload("res://game/sim/environment_rollup.gd")

const KEY="safety_recovery"
const CENTS_PER_KG=300        ## assumed material value of scrap, cents per kg
const CO2E_GRAMS_PER_KG=1500  ## assumed carbon avoided per kg kept out of landfill and recycled
## Shares are percent of the stream's mass; costs are cents per kg; minutes are labour per 100 kg.
const OPTIONS={
	"landfill":{"title":"Send everything to landfill","reuse":0,"recycle":0,"value":0,"cost":40,"minutes":0},
	"recycle":{"title":"Mixed recycling collection","reuse":0,"recycle":100,"value":15,"cost":20,"minutes":0},
	"segregate":{"title":"Sort at source, then recycle","reuse":0,"recycle":100,"value":25,"cost":20,"minutes":30},
	"reuse":{"title":"Reuse offcuts in house, recycle the rest","reuse":30,"recycle":70,"value":25,"cost":20,"minutes":60},
}

## Mass of the written-off stream for a quarter (-1 every quarter) at a site ("" every site).
static func stream_kg(model, quarter: int=-1, site: String="") -> int:
	return int(EnvRollup.totals(model,quarter,site).scrap_cents)/CENTS_PER_KG

## One row per option: cost, value back, net (value minus cost), labour, landfill and carbon avoided.
## `kg` >= 0 compares the options on that mass instead of the recorded stream.
static func trade_offs(model, quarter: int=-1, site: String="", kg: int=-1) -> Array:
	if kg<0: kg=stream_kg(model,quarter,site)
	var rows: Array=[]
	for key in OPTIONS:
		var o: Dictionary=OPTIONS[key]
		var reused: int=kg*int(o.reuse)/100
		var recycled: int=kg*int(o.recycle)/100
		var landfill: int=kg-reused-recycled
		var value: int=reused*CENTS_PER_KG+recycled*CENTS_PER_KG*int(o.value)/100
		var cost: int=(kg-reused)*int(o.cost)
		rows.append({"option":key,"title":o.title,"kg":kg,"cost_cents":cost,"value_cents":value,"net_cents":value-cost,
			"minutes":kg*int(o.minutes)/100,"landfill_kg":landfill,"co2e_avoided_kg":(reused+recycled)*CO2E_GRAMS_PER_KG/1000})
	return rows

static func choose(model, option: String) -> String:
	if option not in OPTIONS: return "Choose a recovery option."
	if stream_kg(model)==0: return "No written-off material is recorded yet, so there is nothing to recover."
	model.s[KEY]={"option":option,"minute":int(model.s.minute)}
	return "Recovery strategy chosen: %s." % OPTIONS[option].title

static func chosen(model) -> String:
	return str(model.s.get(KEY,{}).get("option",""))

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var d=state[KEY]
	return d is Dictionary and d.size()==2 and d.get("option") in OPTIONS and (d.get("minute") is int or d.get("minute") is float) and int(d.minute)>=0 and int(d.minute)<=int(state.minute)
