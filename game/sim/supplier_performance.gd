extends RefCounted
const Units=preload("res://game/sim/units.gd")

## MF-034 (sweep, roadmap 18A): supplier performance from observed deliveries.
## Every purchase is logged in s.supply.purchases with its promised and actual arrival, units
## ordered and received, held and rejected units and cost. Optional supplier_profiles (scenario
## field) make a supplier unreliable in a reproducible way: a seeded share of orders arrive late or
## short. observed() summarises each supplier's lead time, lateness, short and rejected units, lot
## sample failures and cost per good unit; compare() puts two suppliers side by side under the same
## demand, including the safety stock the observed lead-time spread needs.

const MAX_PURCHASES := 128
const PROFILE_KEYS := ["late_percent","late_minutes","short_percent","short_units"]

## Deterministic 0–99 roll from the order number for that supplier and material, the supplier key and a salt.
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
			if not Units.whole(row.get(key,0),0,100 if key.ends_with("percent") else 10080): return "Supplier %s %s must be a whole number." % [name,key]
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
		# #31: keyed to this supplier and material, so an unrelated extra purchase cannot move a later order's draw.
		var counts: Dictionary=supply.get("supplier_orders",{})
		var key: String="%s|%d" % [name,int(delivery.kind)]
		var nth: int=int(counts.get(key,0))
		counts[key]=nth+1
		supply.supplier_orders=counts
		if roll(nth,key,"late")<int(profile.late_percent): delivery.arrival=int(delivery.arrival)+int(profile.late_minutes)
		if roll(nth,key,"short")<int(profile.short_percent) and int(profile.short_units)>0:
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

## What each supplier actually delivered: orders, arrivals, mean and worst lead, late orders, units
## short and rejected, and cost per good unit. Only arrived purchases count towards lead and quality.
static func observed(model) -> Dictionary:
	var by_supplier: Dictionary={}
	for purchase in model.s.get("supply",{}).get("purchases",[]):
		var row: Dictionary=by_supplier.get(purchase.supplier,{"orders":0,"arrived":0,"lead_total":0,"worst_lead":0,"late":0,
			"ordered_units":0,"received":0,"short":0,"rejected":0,"cost":0})
		row.orders+=1
		row.cost+=int(purchase.cost)
		row.ordered_units+=int(purchase.ordered_units)
		if int(purchase.arrived)>=0:
			var lead: int=int(purchase.arrived)-int(purchase.ordered)
			row.arrived+=1
			row.lead_total+=lead
			row.worst_lead=maxi(int(row.worst_lead),lead)
			if lead>int(purchase.promised): row.late+=1
			row.received+=int(purchase.received)
			row.rejected+=int(purchase.rejected)
			# A docked delivery counts as short only once it has been checked in.
			if int(purchase.received)>0: row.short+=maxi(0,int(purchase.ordered_units)-int(purchase.received))
		by_supplier[purchase.supplier]=row
	for name in by_supplier:
		var row: Dictionary=by_supplier[name]
		row.mean_lead=float(row.lead_total)/row.arrived if row.arrived>0 else -1.0
		var good: int=int(row.received)-int(row.rejected)
		row.good_units=good
		row.cost_per_good=float(row.cost)/good if good>0 else -1.0
	return by_supplier

## Two suppliers side by side under the same demand (units per shift of one material): the quoted
## price, then what was observed. Observed figures replace quoted terms once a supplier has deliveries.
static func compare(model, first: int, second: int, kind: int, demand: int) -> Dictionary:
	if first<0 or second<0 or first>=model.SUPPLIERS.size() or second>=model.SUPPLIERS.size() or first==second: return {"error":"Choose two different suppliers."}
	if kind<0 or kind>=model.MATERIALS.size() or demand<1 or demand>10000: return {"error":"Choose a material and a demand of 1 to 10,000 units per shift."}
	var seen: Dictionary=observed(model)
	var rows: Array=[]
	for index in [first,second]:
		var terms: Dictionary=model.SUPPLIERS[index]
		var quoted: float=float(model.material_quote(kind,index))/model.SUPPLY_LOT
		var row: Dictionary=seen.get(terms.name,{})
		var measured: bool=int(row.get("arrived",0))>0 and float(row.get("cost_per_good",-1.0))>0.0
		var per_good: float=float(row.cost_per_good) if measured else quoted
		var lead: float=float(row.mean_lead) if measured else float(terms.lead)
		var spread: int=maxi(0,int(row.worst_lead)-int(terms.lead)) if measured else 0
		rows.append({"supplier":terms.name,"quoted_unit":quoted,"cost_per_good":per_good,"observed":measured,"mean_lead":lead,
			"late":int(row.get("late",0)),"orders":int(row.get("orders",0)),"short":int(row.get("short",0)),"rejected":int(row.get("rejected",0)),
			"shift_cost":roundi(per_good*demand),"safety_stock":ceili(float(demand)*spread/model.SHIFT_LENGTH)})
	return {"rows":rows,"kind":kind,"demand":demand,
		"cheaper_quote":rows[0].supplier if rows[0].quoted_unit<=rows[1].quoted_unit else rows[1].supplier,
		"cheaper_per_good":rows[0].supplier if rows[0].cost_per_good<=rows[1].cost_per_good else rows[1].supplier}

static func lines(model, comparison: Dictionary) -> Array[String]:
	var out: Array[String]=[]
	if comparison.has("error"):
		out.append(comparison.error)
		return out
	out.append("%s · %d units per shift" % [model.MATERIALS[int(comparison.kind)],int(comparison.demand)])
	for row in comparison.rows:
		var basis: String="observed over %d order(s)" % row.orders if row.observed else "quoted terms, no deliveries yet"
		out.append("%s: quoted %s a unit · %s per good unit · lead %.0fm · %d late · %d short · %d rejected · %s a shift · safety stock %d · %s" % [
			row.supplier,model.dollars(roundi(row.quoted_unit)),model.dollars(roundi(row.cost_per_good)),row.mean_lead,row.late,row.short,row.rejected,
			model.dollars(row.shift_cost),row.safety_stock,basis])
	out.append("Cheaper quote: %s · cheaper per good unit: %s" % [comparison.cheaper_quote,comparison.cheaper_per_good])
	return out

static func valid_supply(supply: Dictionary, minute: int) -> bool:
	if supply.has("supplier_profiles"):
		var profiles=supply.supplier_profiles
		if not profiles is Dictionary or profiles.size()>8: return false
		for name in profiles:
			var row=profiles[name]
			if not name is String or not row is Dictionary: return false
			for key in PROFILE_KEYS:
				if not Units.whole(row.get(key),0,100 if key.ends_with("percent") else 10080): return false
	if supply.has("purchase_count") and not Units.whole(supply.purchase_count,0,2147483647): return false
	if not supply.has("purchases"): return true
	var purchases=supply.purchases
	if not purchases is Array or purchases.size()>MAX_PURCHASES: return false
	var last: int=-1
	for purchase in purchases:
		if not purchase is Dictionary or not Units.whole(purchase.get("po"),last+1,int(supply.get("purchase_count",0))-1): return false
		last=int(purchase.po)
		if not purchase.get("supplier") is String or not Units.whole(purchase.get("kind"),0,63): return false
		if not Units.whole(purchase.get("ordered"),0,minute) or not Units.whole(purchase.get("promised"),0,10080) or not Units.whole(purchase.get("expected_arrival"),int(purchase.ordered),2147483647): return false
		if not Units.whole(purchase.get("arrived"),-1,minute) or (int(purchase.arrived)>=0 and int(purchase.arrived)<int(purchase.ordered)): return false
		for key in ["ordered_units","cost","received","held","rejected"]:
			if not Units.whole(purchase.get(key),0,10000000): return false
	return true
