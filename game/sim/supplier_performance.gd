extends RefCounted
const L=preload("res://game/ui/localization.gd")
const Units=preload("res://game/sim/units.gd")

## MF-034: supplier performance from observed deliveries.
## Every purchase is logged in s.supply.purchases with its promised and actual arrival, units
## ordered and received, held and rejected units and cost. Optional supplier_profiles (scenario
## field) make a supplier unreliable in a reproducible way: a seeded share of orders arrive late or
## short. observed() summarises each supplier's lead time, lateness, short, rejected and pending
## units, committed spend and cost per good unit; compare() puts two suppliers side by side under the same
## demand, including the safety stock the observed lead-time spread needs.

const MAX_PURCHASES := 128
const MAX_DISCOUNT_POINTS := 10
const MAX_LEAD_CUT_PERCENT := 30
const SHORTFALL_PER_LOT := 40 ## dollars charged for each lot a week falls short of the agreed minimum
const WEEK_MINUTES := 10080
const PROFILE_KEYS := ["late_percent","late_minutes","short_percent","short_units"]

## Agreed terms (#1269): s.supply.agreements {supplier: {percent, lead, min_lots, from, period, lots}}. They apply to
## orders placed after the agreement; an order already placed keeps the price, lead and arrival it was placed with.
static func agreed(model, supplier: int) -> Dictionary:
	return model.s.get("supply",{}).get("agreements",{}).get(model.SUPPLIERS[supplier].name,{})

## The supplier accepts, counters or declines a proposal of price (percent of list), lead minutes and a weekly minimum
## in lots. A bigger minimum earns up to 10 points off the price and a 30% shorter lead; asking for more than 20% off
## the price or less than half the lead is declined. A counter holds the nearest terms the supplier would accept.
static func negotiate(model, supplier: int, percent: int, lead: int, min_lots: int) -> Dictionary:
	if not model.s.has("supply") or supplier<0 or supplier>=model.SUPPLIERS.size(): return {"error":"Choose a valid supplier."}
	if not Units.whole(percent,1,200) or not Units.whole(lead,1,10080) or not Units.whole(min_lots,0,20): return {"error":"Propose a price of 1 to 200 percent, a lead time and a minimum of 0 to 20 lots."}
	var list: Dictionary=model.SUPPLIERS[supplier]
	var asked: Dictionary={"percent":percent,"lead":lead,"min_lots":min_lots}
	var floor_percent: int=int(list.percent)-mini(MAX_DISCOUNT_POINTS,2*min_lots)
	var floor_lead: int=int(list.lead)-int(list.lead)*mini(MAX_LEAD_CUT_PERCENT,5*min_lots)/100
	if percent*100<int(list.percent)*80 or lead*2<int(list.lead):
		return {"outcome":"decline","asked":asked,"terms":{},"reason":"price" if percent*100<int(list.percent)*80 else "lead","floor_percent":floor_percent,"floor_lead":floor_lead}
	if percent>=floor_percent and lead>=floor_lead:
		var agreements: Dictionary=model.s.supply.get("agreements",{})
		agreements[list.name]=asked.merged({"from":int(model.s.minute),"period":0,"lots":0})
		model.s.supply.agreements=agreements
		return {"outcome":"accept","asked":asked,"terms":asked,"reason":"","floor_percent":floor_percent,"floor_lead":floor_lead}
	var counter: Dictionary={"percent":maxi(percent,floor_percent),"lead":maxi(lead,floor_lead),"min_lots":min_lots}
	return {"outcome":"counter","asked":asked,"terms":counter,"reason":"price" if percent<floor_percent else "lead","floor_percent":floor_percent,"floor_lead":floor_lead}

static func count_lot(model, name: String) -> void:
	var agreements: Dictionary=model.s.supply.get("agreements",{})
	if agreements.has(name): agreements[name].lots=int(agreements[name].lots)+1

## Each finished week of an agreement that bought fewer lots than its minimum is charged once, per lot short.
static func settle(model) -> void:
	var agreements: Dictionary=model.s.get("supply",{}).get("agreements",{})
	for name in agreements:
		var row: Dictionary=agreements[name]
		while int(model.s.minute)>=int(row.from)+(int(row.period)+1)*WEEK_MINUTES:
			var short: int=maxi(0,int(row.min_lots)-int(row.lots))
			if short>0 and model.s.has("finance"):
				var fee: int=short*SHORTFALL_PER_LOT
				if model.Ledger.move(model,fee,"materials","cash","agreement_shortfall","%s:%d" % [name,int(row.period)]).is_empty(): model.s.finance.expenses+=fee
			row.period=int(row.period)+1
			row.lots=0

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
	# A02: an order still on the way is committed spend, so finished history is dropped first.
	while purchases.size()>MAX_PURCHASES:
		var oldest: int=0
		for i in purchases.size():
			if int(purchases[i].arrived)>=0:
				oldest=i
				break
		purchases.remove_at(oldest)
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

## Units of each purchase still on inspection hold, and units later scrapped or sent back (with their
## credit). Read from the material lots, so releasing, scrapping or returning a lot needs no extra record.
static func dispositions(supply: Dictionary) -> Dictionary:
	var by_po: Dictionary={}
	var lots: Array=supply.get("lots",[])
	for lot in lots:
		var root: Dictionary=lot
		while root.has("split_from"): root=lots[int(root.split_from)]
		if not root.has("po"): continue
		var row: Dictionary=by_po.get(int(root.po),{"pending":0,"lost":0,"credit":0})
		if lot.get("held",false):
			row.pending+=int(lot.remaining)
		row.lost+=int(lot.get("scrapped",0))+int(lot.get("returned",0))
		row.credit+=int(lot.get("credited",0))
		by_po[int(root.po)]=row
	return by_po

## What each supplier actually delivered of one material (all materials when kind is -1). Cost and
## quality come from one cohort: purchases checked in with nothing left on hold. Orders not yet checked
## in are committed spend; held units are pending inspection. Lead time counts every arrival.
static func observed(model, kind: int=-1) -> Dictionary:
	var by_supplier: Dictionary={}
	var supply: Dictionary=model.s.get("supply",{})
	var states: Dictionary=dispositions(supply)
	for purchase in supply.get("purchases",[]):
		if kind>=0 and int(purchase.kind)!=kind: continue
		var row: Dictionary=by_supplier.get(purchase.supplier,{"orders":0,"arrived":0,"lead_total":0,"worst_lead":0,"late":0,"checked":0,
			"ordered_units":0,"good_units":0,"short":0,"rejected":0,"cost":0,"open_orders":0,"committed":0,"pending_units":0})
		row.orders+=1
		var physical: int=int(purchase.received)+int(purchase.held)+int(purchase.rejected)
		if int(purchase.arrived)>=0:
			var lead: int=int(purchase.arrived)-int(purchase.ordered)
			row.arrived+=1
			row.lead_total+=lead
			row.worst_lead=maxi(int(row.worst_lead),lead)
			if lead>int(purchase.promised): row.late+=1
		if physical==0:
			row.open_orders+=1
			row.committed+=int(purchase.cost)
		else:
			row.short+=maxi(0,int(purchase.ordered_units)-physical)
			# Held units with no linked lot (an older save) are unknown, so they stay pending.
			var state: Dictionary=states.get(int(purchase.po),{})
			var pending: int=int(state.get("pending",purchase.held))
			if pending>0: row.pending_units+=pending
			else:
				var lost: int=int(state.get("lost",0))
				row.checked+=1
				row.ordered_units+=int(purchase.ordered_units)
				row.good_units+=maxi(0,int(purchase.received)+int(purchase.held)-lost)
				row.rejected+=int(purchase.rejected)+lost
				row.cost+=int(purchase.cost)-int(state.get("credit",0))
		by_supplier[purchase.supplier]=row
	for name in by_supplier:
		var row: Dictionary=by_supplier[name]
		row.mean_lead=float(row.lead_total)/row.arrived if row.arrived>0 else -1.0
		row.cost_per_good=float(row.cost)/row.good_units if row.good_units>0 else -1.0
	return by_supplier

## Two suppliers side by side under the same demand (units per shift of one material): the quoted
## price, then what was observed. Observed figures replace quoted terms once a supplier has deliveries;
## deliveries with no usable unit leave no cost per good unit (-1), never the quoted price.
static func compare(model, first: int, second: int, kind: int, demand: int) -> Dictionary:
	if first<0 or second<0 or first>=model.SUPPLIERS.size() or second>=model.SUPPLIERS.size() or first==second: return {"error":"Choose two different suppliers."}
	if kind<0 or kind>=model.MATERIALS.size() or demand<1 or demand>10000: return {"error":"Choose a material and a demand of 1 to 10,000 units per shift."}
	var seen: Dictionary=observed(model,kind)
	var rows: Array=[]
	for index in [first,second]:
		var terms: Dictionary=model.SUPPLIERS[index]
		var quoted: float=float(model.material_quote(kind,index))/model.SUPPLY_LOT
		var row: Dictionary=seen.get(terms.name,{})
		var measured: bool=int(row.get("checked",0))>0
		var arrived: bool=int(row.get("arrived",0))>0
		var per_good: float=float(row.cost_per_good) if measured else quoted
		var lead: float=float(row.mean_lead) if arrived else float(terms.lead)
		var spread: int=maxi(0,int(row.worst_lead)-int(terms.lead)) if arrived else 0
		rows.append({"supplier":terms.name,"quoted_unit":quoted,"cost_per_good":per_good,"observed":measured,"mean_lead":lead,
			"late":int(row.get("late",0)),"orders":int(row.get("orders",0)),"checked":int(row.get("checked",0)),"short":int(row.get("short",0)),"rejected":int(row.get("rejected",0)),
			"committed":int(row.get("committed",0)),"open_orders":int(row.get("open_orders",0)),"pending_units":int(row.get("pending_units",0)),
			"shift_cost":roundi(per_good*demand) if per_good>=0 else -1,"safety_stock":ceili(float(demand)*spread/model.SHIFT_LENGTH)})
	var better: int=0 if rows[1].cost_per_good<0 or (rows[0].cost_per_good>=0 and rows[0].cost_per_good<=rows[1].cost_per_good) else 1
	return {"rows":rows,"kind":kind,"demand":demand,
		"cheaper_quote":rows[0].supplier if rows[0].quoted_unit<=rows[1].quoted_unit else rows[1].supplier,
		"cheaper_per_good":rows[better].supplier if rows[better].cost_per_good>=0 else "neither"}

static func lines(model, comparison: Dictionary) -> Array[String]:
	var out: Array[String]=[]
	if comparison.has("error"):
		out.append(comparison.error)
		return out
	out.append("%s · %d units per shift" % [model.MATERIALS[int(comparison.kind)],int(comparison.demand)])
	for row in comparison.rows:
		var basis: String="observed over %d order(s)" % row.checked if row.observed else "quoted terms, no deliveries yet"
		var usable: bool=row.cost_per_good>=0
		out.append("%s: quoted %s a unit · %s per good unit · lead %.0fm · %d late · %d short · %d rejected · %s a shift · safety stock %d · %s" % [
			row.supplier,model.dollars(roundi(row.quoted_unit)),model.dollars(roundi(row.cost_per_good)) if usable else L.t("no usable units"),row.mean_lead,row.late,row.short,row.rejected,
			model.dollars(row.shift_cost) if usable else "—",row.safety_stock,basis]
			+"\n"+L.f("   Committed: %s on %d order(s) not checked in · Pending inspection: %d units",[model.dollars(row.committed),row.open_orders,row.pending_units]))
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
	var agreements=supply.get("agreements",{})
	if not agreements is Dictionary or agreements.size()>8: return false
	for name in agreements:
		var row=agreements[name]
		if not name is String or not row is Dictionary or not Units.whole(row.get("percent"),1,200) or not Units.whole(row.get("lead"),1,10080) or not Units.whole(row.get("min_lots"),0,20): return false
		if not Units.whole(row.get("from"),0,minute) or not Units.whole(row.get("period"),0,2147483647) or not Units.whole(row.get("lots"),0,2147483647): return false
	if supply.has("purchase_count") and not Units.whole(supply.purchase_count,0,2147483647): return false
	var chosen=supply.get("chosen",{})
	if not chosen is Dictionary or chosen.size()>64: return false
	for kind in chosen:
		if not Units.whole(chosen[kind],0,2): return false # index into the simulation's three SUPPLIERS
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
