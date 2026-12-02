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
