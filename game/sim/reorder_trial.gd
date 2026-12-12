extends RefCounted
## SU1 consequence: replays a day-by-day demand list against a reorder point and order quantity, with no random draws, so the
## same policy on the same demand always gives the same stock-outs and stock held. Whole units, whole days. An order is placed
## at the end of a day when stock on hand plus stock on order is at or under the reorder point; it arrives at the start of the
## day `lead` days later (leads are read in order and repeat). Sales that cannot be filled are lost, not back-ordered.
## This is a teaching replay for method modules, not the warehouse ledger (inventory_policy.gd).

## {stockout_units, stockout_days, avg_on_hand, orders} or {"error": text}.
static func run(demand: Array, leads: Array, reorder_point: int, quantity: int, start_stock: int) -> Dictionary:
	if demand.is_empty() or leads.is_empty() or quantity<=0 or start_stock<0 or reorder_point<0: return {"error":"Give demand, lead times, a positive order quantity and non-negative stock."}
	var on_hand: int=start_stock
	var pipeline: Array=[]
	var short: int=0
	var short_days: int=0
	var held: int=0
	var orders: int=0
	for day in demand.size():
		var later: Array=[]
		for p in pipeline:
			if int(p.day)<=day: on_hand+=int(p.qty)
			else: later.append(p)
		pipeline=later
		var want: int=int(demand[day])
		var sold: int=mini(on_hand,want)
		if sold<want:
			short+=want-sold
			short_days+=1
		on_hand-=sold
		var position: int=on_hand
		for p in pipeline: position+=int(p.qty)
		if position<=reorder_point:
			pipeline.append({"day":day+1+int(leads[orders%leads.size()]),"qty":quantity})
			orders+=1
		held+=on_hand
	return {"stockout_units":short,"stockout_days":short_days,"avg_on_hand":float(held)/demand.size(),"orders":orders}
