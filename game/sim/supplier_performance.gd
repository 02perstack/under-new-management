extends RefCounted

## MF-034 (sweep, roadmap 18A): supplier performance from observed deliveries.
## Every purchase is logged in s.supply.purchases with its promised and actual arrival, units
## ordered and received, held and rejected units and cost. Optional supplier_profiles (scenario
## field) make a supplier unreliable in a reproducible way: a seeded share of orders arrive late or
## short. observed() summarises each supplier's lead time, lateness, short and rejected units, lot
## sample failures and cost per good unit; compare() puts two suppliers side by side under the same
## demand, including the safety stock the observed lead-time spread needs.

const MAX_PURCHASES := 128
const PROFILE_KEYS := ["late_percent","late_minutes","short_percent","short_units"]

static func whole(value, low: int, high: int) -> bool:
	return (value is int or value is float) and value>=low and value<=high and floor(value)==value

## Deterministic 0–99 roll from the purchase number, supplier and a salt.
static func roll(index: int, supplier: String, salt: String) -> int:
	return absi(hash("%d|%s|%s" % [index,supplier,salt]))%100

static func configure(model, spec) -> String:
	if not model.s.has("supply"): return "Supplier profiles need a business with inventory."
	if not spec is Dictionary or spec.is_empty() or spec.size()>8: return "Provide one to eight supplier profiles by supplier name."
	var profiles: Dictionary={}
	for name in spec:
		var row=spec[name]
		if not name is String or name.strip_edges().is_empty() or name.length()>60 or not row is Dictionary: return "Each supplier profile is keyed by supplier name."
		for key in PROFILE_KEYS:
			if not whole(row.get(key,0),0,100 if key.ends_with("percent") else 10080): return "Supplier %s %s must be a whole number." % [name,key]
		profiles[name]={}
		for key in PROFILE_KEYS: profiles[name][key]=int(row.get(key,0))
	model.s.supply.supplier_profiles=profiles
	return ""

## Called by simulation.buy_material before the delivery is queued. Applies any profile and logs the
## purchase; returns the (possibly late or short) delivery.
static func place(model, delivery: Dictionary, promised: int) -> Dictionary:
	var supply: Dictionary=model.s.supply
	var purchases: Array=supply.get("purchases",[])
	var index: int=int(supply.get("purchase_count",0))
	var name: String=str(delivery.get("supplier",""))
	var profile: Dictionary=supply.get("supplier_profiles",{}).get(name,{})
	if not profile.is_empty():
		if roll(index,name,"late")<int(profile.late_percent): delivery.arrival=int(delivery.arrival)+int(profile.late_minutes)
		if roll(index,name,"short")<int(profile.short_percent) and int(profile.short_units)>0:
			delivery.expected_units=int(delivery.units)
			delivery.units=maxi(1,int(delivery.units)-int(profile.short_units))
	delivery.po=index
	purchases.append({"po":index,"supplier":name,"kind":int(delivery.kind),"ordered":int(model.s.minute),"promised":promised,
		"expected_arrival":int(delivery.arrival),"ordered_units":int(delivery.get("expected_units",delivery.units)),"cost":int(delivery.get("cost",0)),
		"arrived":-1,"received":0,"held":0,"rejected":0})
	while purchases.size()>MAX_PURCHASES: purchases.pop_front()
	supply.purchases=purchases
	supply.purchase_count=index+1
	return delivery

static func record(model, delivery: Dictionary, minute: int, received: int, held: int, rejected: int) -> void:
	if not delivery.has("po"): return
	for purchase in model.s.supply.get("purchases",[]):
		if int(purchase.po)==int(delivery.po):
			if int(purchase.arrived)<0: purchase.arrived=minute
			purchase.received=int(purchase.received)+received
			purchase.held=int(purchase.held)+held
			purchase.rejected=int(purchase.rejected)+rejected
			return

## Per supplier: orders, arrived, mean and worst lead, late orders against the promise, short,
## held and rejected units, lot sample failure share and cost per good unit.
static func observed(model) -> Dictionary:
	var out: Dictionary={}
	var supply: Dictionary=model.s.get("supply",{})
	for purchase in supply.get("purchases",[]):
		var row: Dictionary=out.get(purchase.supplier,{"supplier":purchase.supplier,"orders":0,"arrived":0,"lead_total":0,"lead_max":0,"lead_min":2147483647,
			"late":0,"late_minutes":0,"ordered_units":0,"received":0,"held":0,"rejected":0,"short":0,"cost":0,"checked":0,"failed":0})
		row.orders+=1
		row.cost+=int(purchase.cost)
		row.ordered_units+=int(purchase.ordered_units)
		if int(purchase.arrived)>=0:
			row.arrived+=1
			var lead: int=int(purchase.arrived)-int(purchase.ordered)
			row.lead_total+=lead
			row.lead_max=maxi(int(row.lead_max),lead)
			row.lead_min=mini(int(row.lead_min),lead)
			var late: int=int(purchase.arrived)-(int(purchase.ordered)+int(purchase.promised))
			if late>0:
				row.late+=1
				row.late_minutes+=late
			row.received+=int(purchase.received)
			row.held+=int(purchase.held)
			row.rejected+=int(purchase.rejected)
			row.short+=maxi(0,int(purchase.ordered_units)-int(purchase.received)-int(purchase.held)-int(purchase.rejected))
		out[purchase.supplier]=row
	for lot in supply.get("lots",[]):
		var review: Dictionary=lot.get("sample_review",{})
		if review.is_empty() or not out.has(lot.get("supplier","")): continue
		out[lot.supplier].checked+=int(review.get("checked",0))
		out[lot.supplier].failed+=int(review.get("failures",0))
	for name in out:
		var row: Dictionary=out[name]
		row.mean_lead=float(row.lead_total)/row.arrived if row.arrived>0 else -1.0
		if row.arrived==0: row.lead_min=-1
		row.on_time_share=float(row.arrived-row.late)/row.arrived if row.arrived>0 else -1.0
		var good: int=int(row.received)-int(roundf(float(row.received)*(float(row.failed)/row.checked if row.checked>0 else 0.0)))
		row.good_units=good
		row.cost_per_good_unit=float(row.cost)/good if good>0 else -1.0
	return out

## Two suppliers under the same demand (units per shift). Uses observed figures where a supplier has
## arrivals, else its quoted terms, and says which figures are observed.
static func compare(model, first: String, second: String, demand_per_shift: int) -> Dictionary:
	var seen: Dictionary=observed(model)
	var rows: Array=[]
	for name in [first,second]:
		var terms: Dictionary={}
		for supplier in model.SUPPLIERS:
			if supplier.name==name: terms=supplier
		var obs: Dictionary=seen.get(name,{})
		var have: bool=int(obs.get("arrived",0))>0
		var quoted_lead: int=int(terms.get("lead",model.SUPPLY_LEAD))
		var mean_lead: float=float(obs.mean_lead) if have else float(quoted_lead)
		var worst_lead: int=int(obs.lead_max) if have else quoted_lead
		var unit_price: float=float(obs.cost)/maxi(1,int(obs.ordered_units)) if have else float(model.MATERIAL_PRICES[0])*float(terms.get("percent",100))/100.0
		var fill: float=float(obs.received)/maxi(1,int(obs.ordered_units)) if have else 1.0
		var fail: float=float(obs.failed)/obs.checked if have and int(obs.checked)>0 else 0.0
		var good_share: float=maxf(0.01,fill*(1.0-fail))
		var usage_per_minute: float=float(demand_per_shift)/float(model.SHIFT_LENGTH)
		var safety_stock: int=ceili(usage_per_minute*maxf(0.0,float(worst_lead)-mean_lead))
		rows.append({"supplier":name,"observed":have,"orders":int(obs.get("orders",0)),"mean_lead":snappedf(mean_lead,0.1),"worst_lead":worst_lead,
			"on_time_share":float(obs.on_time_share) if have else -1.0,"fill_rate":snappedf(fill,0.01),"sample_failure":snappedf(fail,0.01),
			"cost_per_shift":roundi(unit_price*demand_per_shift),"cost_per_good_unit":snappedf(unit_price/good_share,0.01),
			"safety_stock":safety_stock,"cash_tied_in_safety_stock":roundi(unit_price*safety_stock)})
	var a: Dictionary=rows[0]
	var b: Dictionary=rows[1]
	var cheaper: String=a.supplier if a.cost_per_shift<=b.cost_per_shift else b.supplier
	var better: String=a.supplier if a.cost_per_good_unit+a.cash_tied_in_safety_stock/maxf(1.0,demand_per_shift)<=b.cost_per_good_unit+b.cash_tied_in_safety_stock/maxf(1.0,demand_per_shift) else b.supplier
	return {"rows":rows,"cheaper_quote":cheaper,"better_value":better,
		"text":"%s quotes less; %s costs less per good unit once late, short and failed deliveries and safety stock are counted." % [cheaper,better]}

static func lines(result: Dictionary) -> PackedStringArray:
	var out: PackedStringArray=[]
	for row in result.rows:
		out.append("%s · %s · lead %.1fm (worst %dm) · on time %s · fill %d%% · sample fail %d%% · $%d/shift · $%.2f per good unit · safety stock %d" % [
			row.supplier,"observed %d orders" % row.orders if row.observed else "quoted terms",row.mean_lead,row.worst_lead,
			"%d%%" % roundi(row.on_time_share*100) if row.on_time_share>=0 else "n/a",roundi(row.fill_rate*100),roundi(row.sample_failure*100),
			row.cost_per_shift,row.cost_per_good_unit,row.safety_stock])
	out.append(result.text)
	return out

static func valid_supply(supply: Dictionary, minute: int) -> bool:
	if supply.has("supplier_profiles"):
		var profiles=supply.supplier_profiles
		if not profiles is Dictionary or profiles.size()>8: return false
		for name in profiles:
			var row=profiles[name]
			if not name is String or not row is Dictionary: return false
			for key in PROFILE_KEYS:
				if not whole(row.get(key),0,100 if key.ends_with("percent") else 10080): return false
	if supply.has("purchase_count") and not whole(supply.purchase_count,0,2147483647): return false
	if not supply.has("purchases"): return true
	var purchases=supply.purchases
	if not purchases is Array or purchases.size()>MAX_PURCHASES: return false
	var last: int=-1
	for purchase in purchases:
		if not purchase is Dictionary or not whole(purchase.get("po"),last+1,int(supply.get("purchase_count",0))-1): return false
		last=int(purchase.po)
		if not purchase.get("supplier") is String or not whole(purchase.get("kind"),0,63): return false
		if not whole(purchase.get("ordered"),0,minute) or not whole(purchase.get("promised"),0,10080) or not whole(purchase.get("expected_arrival"),int(purchase.ordered),2147483647): return false
		if not whole(purchase.get("arrived"),-1,minute) or (int(purchase.arrived)>=0 and int(purchase.arrived)<int(purchase.ordered)): return false
		for key in ["ordered_units","cost","received","held","rejected"]:
			if not whole(purchase.get(key),0,10000000): return false
	return true
