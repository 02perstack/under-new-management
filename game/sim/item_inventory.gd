extends RefCounted

const Receipt=preload("res://game/sim/receiving.gd")
const Units=preload("res://game/sim/units.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const MAX_COUNT=10000000
const LEAD=12 ## minutes from order to dock for a parts truck

static func valid_key(key) -> bool:
	return key is String and key.length()<=60 and "\n" not in key and "\r" not in key and key.contains("@") and key.get_slice_count("@")==2 and not key.get_slice("@",0).strip_edges().is_empty() and Units.whole(key.get_slice("@",1).to_int(),1,100000) and str(key.get_slice("@",1).to_int())==key.get_slice("@",1)

static func configure(model, spec) -> String:
	if not spec is Dictionary or spec.is_empty() or spec.size()>256: return "Provide between 1 and 256 item inventory records."
	var records: Dictionary={}
	for key in spec:
		var record=spec[key]
		if not valid_key(key) or not record is Dictionary or not Units.whole(record.get("stock"),0,MAX_COUNT) or not Units.whole(record.get("price"),1,100000): return "Each stocked item needs an ID@revision, starting stock and a unit price."
		records[key]={"opening":int(record.stock),"stock":int(record.stock),"price":int(record.price),"received":0}
		if not record.get("lots",false) is bool: return "Physical item lot tracking must be true or false."
		if not record.get("inspect",false) is bool: return "Item inspection must be true or false."
		if record.get("inspect",false):
			records[key].held=0
		if record.get("lots",false):
			records[key].lots=[]
			if int(record.stock)>0: new_lot(records[key],int(record.stock),0,"store","Opening stock")
	if model.s.has("finance"):
		var declared: int=0
		for key in records:
			records[key].value_cents=int(records[key].stock)*int(records[key].price)*100
			declared+=records[key].value_cents
		Ledger.declare_stock(model.s,declared,"opening","item-stock")
	model.s.item_inventory=records
	return ""

static func valid_bom(bom) -> bool:
	if not bom is Array or bom.is_empty() or bom.size()>32: return false
	var seen: Dictionary={}
	for line in bom:
		if not line is Dictionary or not Units.whole(line.get("units"),1,10000): return false
		var options=line.get("approved")
		if not options is Array or options.is_empty() or options.size()>8: return false
		for key in options:
			if not valid_key(key) or seen.has(key): return false
			seen[key]=true
	return true

static func quote(state: Dictionary, job: Dictionary) -> Dictionary:
	var inventory: Dictionary=state.item_inventory
	var allocations: Dictionary={}
	for line in job.recipe_snapshot.bom:
		var remaining: int=int(line.units)
		for key in line.approved:
			var units: int=mini(remaining,int(inventory.get(key,{}).get("stock",0)))
			if units>0: allocations[key]=units
			remaining-=units
			if remaining==0: break
		if remaining>0: return {"short":str(line.approved[0])}
	return {"allocations":allocations}

static func enabled(state: Dictionary, job: Dictionary) -> bool:
	return state.has("item_inventory") and job.get("recipe_snapshot",{}).has("bom")

## #169: units the record owns that are not yet issued (stock, quarantine and every lot still holding units).
static func owned_units(record: Dictionary) -> int:
	if not record.has("lots"): return int(record.stock)+int(record.get("held",0))
	var total: int=0
	for lot in record.lots: total+=int(lot.remaining)
	return total

## Carrying value of `units` leaving the record, from its pooled value_cents (cost paid, or the declared cost of opening stock).
## Remainder rule: each take is rounded up, so 10000 cents over 3 units issues 3334, 3333, 3333 and the last take
## empties the pool exactly. Call before the units are removed.
static func take_value(record: Dictionary, units: int) -> int:
	var owned: int=owned_units(record)
	var value: int=int(record.get("value_cents",0))
	var taken: int=value if units>=owned else (value*units+owned-1)/owned
	record.value_cents=value-taken
	return taken

static func issue(model, job: Dictionary) -> void:
	var allocations: Dictionary=quote(model.s,job).allocations
	var lots: Dictionary={}
	for key in allocations:
		var units: int=allocations[key]
		var record: Dictionary=model.s.item_inventory[key]
		model.book_cost(job,take_value(record,units),"raw_inventory","wip","issue")
		record.stock-=units
		if record.has("lots"):
			var remaining: int=units
			lots[key]=[]
			for lot in record.lots:
				if lot.stage!="store" or lot.remaining==0: continue
				var quantity: int=mini(remaining,lot.remaining)
				lot.remaining-=quantity
				lots[key].append({"id":lot.id,"units":quantity})
				model.trace_order(job,"%d × %s from lot %d, %s." % [quantity,key,lot.id+1,lot.source])
				remaining-=quantity
				if remaining==0: break
		model.trace_order(job,"%d × %s issued against recipe %s rev %d." % [units,key,job.recipe_snapshot.id,job.recipe_snapshot.revision])
	job.item_issues=allocations
	if not lots.is_empty(): job.item_lot_issues=lots

static func valid(state: Dictionary) -> bool:
	if not state.has("item_inventory"): return true
	var inventory=state.item_inventory
	if not inventory is Dictionary or inventory.is_empty() or inventory.size()>256 or not state.get("jobs") is Array: return false
	if not Units.whole(state.get("minute"),0,2147483647): return false
	if inventory.values().any(func(record): return record is Dictionary and record.has("lots")):
		var cell=state.get("item_store_cell")
		var site=state.get("site",{})
		if not site is Dictionary or not cell is Array or cell.size()!=2 or not Units.whole(cell[0],0,int(site.get("width",12))-1) or not Units.whole(cell[1],0,int(site.get("height",10))-1): return false
	var used: Dictionary={}
	var lot_usage: Dictionary={}
	for key in inventory:
		var record=inventory[key]
		if not valid_key(key) or not record is Dictionary: return false
		for field in ["opening","stock","received"]:
			if not Units.whole(record.get(field),0,MAX_COUNT): return false
		if not Units.whole(record.get("price"),1,100000): return false
		if not Units.whole(record.get("held",0),0,int(record.received)): return false
		if record.has("lots") and not valid_lots(record,int(state.minute)): return false
	for job in state.jobs:
		if not job is Dictionary or not job.get("recipe_snapshot",{}) is Dictionary: return false
		if not enabled(state,job):
			if job.has("item_issues") or job.has("item_lot_issues"): return false
			continue
		var bom=job.recipe_snapshot.bom
		if not valid_bom(bom): return false
		var issues=job.get("item_issues",{})
		var started=job.get("started")
		if not Units.whole(started,-1,2147483647) or not issues is Dictionary or (started>=0 and issues.is_empty()): return false
		var job_lots=job.get("item_lot_issues",{})
		if not job_lots is Dictionary: return false
		if issues.is_empty():
			if not job_lots.is_empty(): return false
			continue
		if started<0: return false
		var matched: int=0
		for line in bom:
			var quantity: int=0
			for key in line.approved:
				if not issues.has(key): continue
				if not inventory.has(key) or not Units.whole(issues[key],1,int(line.units)): return false
				quantity+=int(issues[key])
				used[key]=int(used.get(key,0))+int(issues[key])
				matched+=1
			if quantity!=int(line.units): return false
		if matched!=issues.size(): return false
		for key in issues:
			if inventory[key].has("lots")!=job_lots.has(key): return false
		for key in job_lots:
			if not issues.has(key) or not record_issue(inventory[key],job_lots[key],int(issues[key]),int(started),lot_usage,key): return false
	for key in inventory:
		var record: Dictionary=inventory[key]
		if record.has("lots"):
			for lot in record.lots:
				var depletion: int=int(lot.quantity)-int(lot.remaining)
				var issued: int=int(lot_usage.get(key,{}).get(int(lot.id),0))
				if depletion!=issued+int(lot.get("returned",0)): return false
		elif int(record.opening)+int(record.received)!=int(record.stock)+int(record.get("held",0))+int(used.get(key,0)): return false
	return valid_dock_receipts(state)

static func valid_dock_receipts(state: Dictionary) -> bool:
	var supply=state.get("supply",{})
	if not supply is Dictionary or not supply.get("incoming",[]) is Array: return false
	var receiving=supply.get("receiving",{})
	if not receiving is Dictionary or not receiving.get("receipts",[]) is Array: return false
	if not Units.whole(state.get("item_dock_sequence",0),0,MAX_COUNT): return false
	var custody: Array=supply.get("incoming",[]).duplicate()
	custody.append(receiving.get("dock",{}))
	custody.append_array(receiving.get("receipts",[]))
	var ids: Dictionary={}
	var referenced_lots: Dictionary={}
	for unit_load in custody:
		if not unit_load is Dictionary: return false
		if not unit_load.has("sku"): continue
		if not Receipt.valid_delivery(unit_load,3): return false
		if ids.has(unit_load.sku_order) or int(unit_load.sku_order)>int(state.get("item_dock_sequence",0)) or not state.item_inventory.has(unit_load.sku): return false
		ids[unit_load.sku_order]=true
		var record: Dictionary=state.item_inventory[unit_load.sku]
		if not record.has("lots") or unit_load.sku_price!=record.price: return false
		if not unit_load.has("checked_at"): continue
		if not Units.whole(unit_load.get("rejected"),0,int(unit_load.units)): return false
		var amount: int=int(unit_load.rejected)
		for field in ["sku_intake_lot","sku_held_lot"]:
			var raw_id=unit_load.get(field)
			if not Units.whole(raw_id,-1,record.lots.size()-1): return false
			var id: int=int(raw_id)
			if id<0: continue
			var lot: Dictionary=record.lots[id]
			if lot.get("dock_order")!=unit_load.sku_order or lot.get("received_at")!=unit_load.checked_at or lot.source!="Purchased delivery": return false
			var identity: String="%s:%d" % [unit_load.sku,id]
			if referenced_lots.has(identity): return false
			referenced_lots[identity]=true
			amount+=int(lot.quantity)
		if amount!=unit_load.units: return false
	for key in state.item_inventory:
		for lot in state.item_inventory[key].get("lots",[]):
			if lot.has("dock_order") and not referenced_lots.has("%s:%d" % [key,lot.id]): return false
	return ids.size()==int(state.get("item_dock_sequence",0))

static func receive(model,key: String,units: int) -> String:
	if model.shift_ended(): return "Start an open shift before receiving parts."
	var record: Dictionary=model.s.get("item_inventory",{}).get(key,{})
	if record.is_empty() or units<1 or units>1000 or int(record.received)+units>MAX_COUNT or int(record.stock)+units>MAX_COUNT:
		return "Select a stocked revision and a quantity from 1 to 1,000."
	if record.get("lots",[]).size()>=1000: return "The parts lot ledger is full."
	var cost: int=units*int(record.price)
	if model.s.cash<cost: return "Insufficient cash to receive these parts. Wait for customer payments or choose a cheaper option."
	if record.has("lots") and model.s.supply.has("receiving"):
		return schedule_delivery(model,key,units,record)
	model.spend_to(cost,"raw_inventory","item:%s:" % key)
	record.value_cents=int(record.get("value_cents",0))+cost*100
	model.s.supply.spend+=cost
	record.received+=units
	if record.has("lots"):
		new_lot(record,units,model.s.minute,"held" if record.has("held") else "intake","Purchased delivery")
		if record.has("held"): record.held+=units
	elif record.has("held"): record.held+=units
	else: record.stock+=units
	var message="%d × %s received into the parts store for $%d." % [units,key,cost]
	if record.has("held"): message="%d x %s received into quarantine for $%d." % [units,key,cost]
	if record.has("lots"):
		message="Lot %d: %d x %s received for $%d. %s" % [record.lots.size(),units,key,cost,"Inspect before putaway." if record.has("held") else "Awaiting putaway."]
	model.log_event(message)
	return message

static func schedule_delivery(model,key: String,units: int,record: Dictionary) -> String:
	var receiving: Dictionary=model.s.supply.receiving
	if units>receiving.capacity: return "That purchase exceeds receiving dock capacity."
	var arrival: int=model.s.minute+LEAD
	var horizon: int=model.s.get("workplace",{}).get("run_minutes",model.shift_start()+model.SHIFT_LENGTH)
	if arrival+int(receiving.unload_minutes)>=horizon: return "The earliest unload falls after shift close."
	var sequence: int=int(model.s.get("item_dock_sequence",0))+1
	if sequence>MAX_COUNT: return "The supplier order ledger is full."
	var cost: int=units*int(record.price)
	model.s.item_dock_sequence=sequence
	model.spend_to(cost,"raw_inventory","item:%s:" % key)
	model.s.supply.spend+=cost
	model.s.supply.incoming.append({"sku":key,"sku_price":record.price,"sku_order":sequence,"kind":1,"units":units,"expected_units":units,"arrival":arrival,"supplier":"Parts supplier","requires_inspection":record.has("held")})
	model.s.supply.incoming.sort_custom(func(a,b): return a.arrival<b.arrival)
	var message="Ordered %d × %s for $%d. Truck arrival minute %d." % [units,key,cost,arrival]
	model.log_event(message)
	return message

static func check_in(model,unit_load: Dictionary,held: int,rejected: int) -> String:
	var receiving: Dictionary=model.s.supply.receiving
	var record: Dictionary=model.s.item_inventory.get(unit_load.sku,{})
	var intake: int=int(unit_load.units)-held-rejected
	if record.is_empty() or not record.has("lots") or (held>0 and not record.has("held")):
		return "This item does not support that receiving disposition."
	if int(record.received)+held+intake>MAX_COUNT or record.lots.size()+int(held>0)+int(intake>0)>1000:
		return "The parts lot ledger is full. Adjust the quantities before check-in."
	var receipt: Dictionary=unit_load.duplicate()
	receipt.checked_at=model.s.minute
	receipt.rejected=rejected
	receipt.sku_intake_lot=-1
	receipt.sku_held_lot=-1
	for entry in [[intake,"intake","sku_intake_lot"],[held,"held","sku_held_lot"]]:
		if entry[0]==0: continue
		new_lot(record,entry[0],model.s.minute,entry[1],"Purchased delivery")
		record.lots.back().dock_order=unit_load.sku_order
		receipt[entry[2]]=record.lots.back().id
	record.received+=held+intake
	if held>0: record.held+=held
	# The paid load was in raw_inventory in transit: accepted units become record value, rejected units are credited back.
	record.value_cents=int(record.get("value_cents",0))+(held+intake)*int(unit_load.sku_price)*100
	if rejected>0: model.spend_to(-rejected*int(unit_load.sku_price),"raw_inventory","item:%s:" % unit_load.sku)
	receiving.receipts.append(receipt)
	receiving.dock={}
	var message="Checked in %d × %s: %d awaiting putaway, %d held, %d rejected." % [unit_load.units,unit_load.sku,intake,held,rejected]
	model.log_event(message)
	return message

static func release_inspected(model,key: String,units: int) -> String:
	var record: Dictionary=model.s.get("item_inventory",{}).get(key,{})
	if record.has("lots"): return "Select and release the inspected lot from the lot controls."
	if model.shift_ended() or units<1 or units>int(record.get("held",0)):
		return "Select a quantity available in quarantine during an open shift."
	if int(record.stock)+units>MAX_COUNT: return "Parts store capacity exceeded."
	record.held-=units
	record.stock+=units
	var message="%d x %s inspected and released to the parts store." % [units,key]
	model.log_event(message)
	return message

static func new_lot(record: Dictionary,units: int,minute: int,stage: String,source: String) -> void:
	var lot={"id":record.lots.size(),"quantity":units,"remaining":units,"received_at":minute,"stage":stage,"source":source}
	if stage=="store": lot.stored_at=minute
	record.lots.append(lot)

static func valid_lots(record: Dictionary,minute: int) -> bool:
	if not record.lots is Array or record.lots.size()>1000: return false
	var held: int=0
	var stored: int=0
	var received: int=0
	var opening: int=0
	for i in record.lots.size():
		var lot=record.lots[i]
		if not lot is Dictionary or lot.get("id")!=i or not Units.whole(lot.get("received_at"),0,minute): return false
		if not Units.whole(lot.get("quantity"),1,MAX_COUNT) or not Units.whole(lot.get("remaining"),0,int(lot.quantity)): return false
		if lot.get("source")=="Opening stock":
			if i!=0 or lot.received_at!=0 or lot.get("stage")!="store" or lot.get("stored_at")!=0: return false
			opening=int(lot.quantity)
		elif lot.get("source")=="Purchased delivery": received+=int(lot.quantity)
		else: return false
		if lot.get("stage")!="returned" and (lot.has("returned") or lot.has("returned_at") or lot.has("return_credit")): return false
		match lot.get("stage"):
			"held":
				if not record.has("held"): return false
				held+=int(lot.remaining)
			"intake": pass
			"moving":
				if not Units.whole(lot.get("ready"),minute+1,2147483647): return false
			"store":
				if not Units.whole(lot.get("stored_at"),int(lot.received_at),minute): return false
				stored+=int(lot.remaining)
			"returned":
				if not record.has("held") or lot.source!="Purchased delivery" or lot.remaining!=0 or lot.get("returned")!=lot.quantity: return false
				if lot.get("return_credit")!=int(lot.quantity)*int(record.price) or not Units.whole(lot.get("returned_at"),int(lot.received_at),minute): return false
			_: return false
		if lot.stage!="store" and (lot.has("stored_at") or (lot.stage!="returned" and lot.remaining!=lot.quantity)): return false
	if opening!=record.opening or received!=record.received: return false
	return held==int(record.get("held",0)) and stored==record.stock

static func record_issue(record: Dictionary,issues,expected: int,started: int,usage: Dictionary,key: String) -> bool:
	if not issues is Array or issues.is_empty() or not record.has("lots"): return false
	if not usage.has(key): usage[key]={}
	var total: int=0
	var last_id: int=-1
	for problem in issues:
		if not problem is Dictionary or not Units.whole(problem.get("id"),last_id+1,record.lots.size()-1): return false
		var lot: Dictionary=record.lots[int(problem.id)]
		if lot.stage!="store" or lot.stored_at>started or not Units.whole(problem.get("units"),1,int(lot.quantity)): return false
		total+=int(problem.units)
		last_id=int(problem.id)
		usage[key][last_id]=int(usage[key].get(last_id,0))+int(problem.units)
	return total==expected

static func release_lot(model,key: String,index: int) -> String:
	var lot=lot_at(model,key,index)
	if model.shift_ended() or lot.get("stage")!="held": return "Select a held lot in an open shift."
	lot.stage="intake"
	model.s.item_inventory[key].held-=int(lot.remaining)
	var message="Lot %d of %s inspected and released to intake." % [index+1,key]
	model.log_event(message)
	return message

static func return_credit(record: Dictionary,lot: Dictionary) -> int:
	if lot.get("stage")!="held" or lot.get("source")!="Purchased delivery" or lot.remaining!=lot.quantity:
		return 0
	return int(lot.quantity)*int(record.price)

static func return_lot(model,key: String,index: int) -> String:
	var lot=lot_at(model,key,index)
	var record: Dictionary=model.s.get("item_inventory",{}).get(key,{})
	var credit: int=return_credit(record,lot)
	if model.shift_ended() or credit<=0: return "Select a held, unissued purchase lot in an open shift."
	var quantity: int=int(lot.remaining)
	var value: int=take_value(record,quantity)
	lot.stage="returned"
	lot.returned=quantity
	lot.remaining=0
	lot.returned_at=model.s.minute
	lot.return_credit=credit
	record.held-=quantity
	model.spend_to(-credit,"raw_inventory","item:%s:" % key)
	if value!=credit*100: Ledger.move(model,(value-credit*100)/100.0,"materials","raw_inventory","scrap","item:%s:" % key)
	var message="Returned %d × %s from lot %d. Supplier credit: $%d." % [quantity,key,index+1,credit]
	model.log_event(message)
	return message

static func move_lot(model,key: String,index: int) -> String:
	var lot=lot_at(model,key,index)
	if model.shift_ended() or lot.get("stage")!="intake": return "Select a released lot waiting in intake."
	if model.s.item_inventory.values().any(func(record): return record.get("lots",[]).any(func(entry): return entry.stage=="moving")):
		return "Wait for the current parts putaway to finish."
	var receiving: Vector2i=model.receiving_cell()
	var storage: Vector2i=model.cell_vec(model.s.item_store_cell)
	var path: Array=model.operational_path(receiving,storage)
	if path.is_empty() and receiving!=storage: return "No open route leads from receiving to the parts store."
	lot.stage="moving"
	lot.ready=model.s.minute+maxi(1,path.size())
	var message="Lot %d of %s moving to the parts store. Ready at minute %d." % [index+1,key,lot.ready]
	model.log_event(message)
	return message

static func lot_at(model,key: String,index: int) -> Dictionary:
	var lots: Array=model.s.get("item_inventory",{}).get(key,{}).get("lots",[])
	return lots[index] if index>=0 and index<lots.size() else {}

static func advance(model) -> void:
	var inventory: Dictionary=model.s.item_inventory
	for key in inventory:
		var record: Dictionary=inventory[key]
		for lot in record.get("lots",[]):
			if lot.stage!="moving" or lot.ready>model.s.minute: continue
			var start: Vector2i=model.receiving_cell()
			var destination: Vector2i=model.cell_vec(model.s.item_store_cell)
			if start!=destination and model.operational_path(start,destination).is_empty():
				lot.ready+=1
				continue
			lot.stage="store"
			lot.stored_at=model.s.minute
			lot.erase("ready")
			record.stock+=int(lot.remaining)
			model.log_event("Lot %d of %s put away in the parts store." % [lot.id+1,key])
