extends RefCounted
## #121 (ACC-1265): each of the firm's other premises (site_market.gd: Canal Road, Mill Lane, Dockside) holds its own
## material store, and stock moves between those stores and the central store. One order book (state.jobs) is read
## against every store. A transfer is internal: its carrying value stays in raw_inventory (ledger.gd:custody), with no
## cash, revenue or payable. Whole units; optional state.site_stock section. This is separate from the regional supplier
## depot. The central store is the supply lots. A floor issues its own site's store first and the central store makes up
## the rest (the main site's store is the central one).
## shortcut: not offered with a located warehouse (lots there need a rack); no partial receipts.
const Units=preload("res://game/sim/units.gd")
const SiteMarket=preload("res://game/sim/site_market.gd")
const KEY="site_stock"
const CENTRAL="central"
const KINDS=3
const STEP=4
const LEAD=30
const MAX_TRANSFERS=24
const MAX_UNITS=100000
const MAX_CENTS=100000000000000

static func available(model) -> bool:
	return model.is_business() and model.s.has("finance") and model.s.has("supply") and not model.s.supply.has("warehouse")

## Store ids: the central store, then every premises besides the main site, then any other that still holds stock.
static func ids(model) -> Array:
	var out: Array=[CENTRAL]
	for entry in SiteMarket.data(model.s).get("list",[]):
		if str(entry.id)!=SiteMarket.HOME: out.append(str(entry.id))
	for id in book(model).stock:
		if id not in out: out.append(id)
	return out

static func title(id: String) -> String:
	return "Central store" if id==CENTRAL else str(SiteMarket.offer(id).get("name",id))

static func empty() -> Dictionary:
	return {"stock":{},"value":{},"transfers":[],"next":1}

static func book(model) -> Dictionary:
	return model.s.get(KEY,empty())

## Units of `kind` the store can use now.
static func on_hand(model, site: String, kind: int) -> int:
	if site==CENTRAL: return model.usable_stock(kind) if model.s.has("supply") else 0
	return int(book(model).stock.get(site,[0,0,0])[kind])

## #121 (ACC-1381): what the floor in view can issue from its own site's store.
static func own(model, kind: int) -> int:
	if not model.s.has(KEY): return 0 # asked for every waiting order each minute
	return int(book(model).stock.get(SiteMarket.current(model.s),[0,0,0])[kind])

## Brings the units an order is about to issue from this site's store into the lots, value and all.
static func draw_own(model, bill: Array) -> void:
	var site: String=SiteMarket.current(model.s)
	for kind in mini(bill.size(),KINDS):
		var units: int=mini(int(bill[kind]),own(model,kind))
		if units>0: deposit(model,CENTRAL,kind,units,withdraw(model,site,kind,units),title(site))

## Units travelling to or waiting for inspection at a store.
static func pending(model, site: String, kind: int, status: String) -> int:
	var total: int=0
	for t in book(model).transfers:
		if t.status==status and t.to==site and int(t.kind)==kind: total+=int(t.units)
	return total

## Everything the firm owns of a material, wherever it is; a transfer never changes it.
static func total(model, kind: int) -> int:
	var units: int=int(model.s.supply.stock[kind])
	for row in book(model).stock.values(): units+=int(row[kind])
	for t in book(model).transfers:
		if t.status in ["transit","held"] and int(t.kind)==kind: units+=int(t.units)
	return units

## Material the open order book still has to issue.
static func demand(model, kind: int) -> int:
	var units: int=0
	for job in model.s.jobs:
		if job.status not in ["Delivered","Consumed"] and job.get("material_lots",[]).is_empty(): units+=int(model.order_bill(job)[kind])
	return units

## Takes units out of a store and returns their carrying value in cents.
static func withdraw(model, site: String, kind: int, units: int) -> int:
	var value: int=0
	if site==CENTRAL:
		var left: int=units
		for lot in model.s.supply.lots:
			if left==0: break
			if lot.kind!=kind or lot.remaining<=0 or not model.lot_can_issue(lot): continue
			var taken: int=mini(left,int(lot.remaining))
			if lot.has("value_cents"):
				var part: int=int(lot.value_cents) if taken==lot.remaining else int(lot.value_cents)*taken/int(lot.remaining)
				lot.value_cents=int(lot.value_cents)-part
				value+=part
			lot.remaining-=taken
			lot.sent=int(lot.get("sent",0))+taken
			left-=taken
		model.s.supply.stock[kind]-=units
		return value
	var b: Dictionary=model.s[KEY]
	var held: int=int(b.stock[site][kind])
	value=int(b.value[site][kind]) if units==held else int(b.value[site][kind])*units/held
	b.stock[site][kind]=held-units
	b.value[site][kind]=int(b.value[site][kind])-value
	return value

static func deposit(model, site: String, kind: int, units: int, value: int, source: String) -> void:
	if site==CENTRAL:
		model.append_material_lot(kind,units,source,int(model.s.minute))
		model.s.supply.lots[-1].value_cents=value
		model.s.supply.stock[kind]+=units
		model.s.supply.received[kind]+=units
		return
	var b: Dictionary=model.s[KEY]
	if not b.stock.has(site):
		b.stock[site]=[0,0,0]
		b.value[site]=[0,0,0]
	b.stock[site][kind]=int(b.stock[site][kind])+units
	b.value[site][kind]=int(b.value[site][kind])+value

## Stock leaves the source at once, so two requests can never share the same units.
static func send(model, from: String, to: String, kind: int, units: int) -> String:
	if not available(model): return "Site stores are not offered here."
	if from==to or from not in ids(model) or to not in ids(model) or kind<0 or kind>=KINDS: return "Choose two different stores."
	if units<=0 or units>on_hand(model,from,kind): return "The source store does not hold that much usable stock."
	model.ensure_material_lots()
	if not model.s.has(KEY): model.s[KEY]=empty()
	var b: Dictionary=model.s[KEY]
	if b.transfers.size()>=MAX_TRANSFERS:
		var done: Array=b.transfers.filter(func(t): return t.status not in ["transit","held"])
		if done.is_empty(): return "Release or cancel a transfer first."
		b.transfers.erase(done[0])
	var value: int=withdraw(model,from,kind,units)
	b.transfers.append({"id":int(b.next),"from":from,"to":to,"kind":kind,"units":units,"value":value,"arrival":int(model.s.minute)+LEAD,"status":"transit"})
	b.next=int(b.next)+1
	return "Transfer sent."

static func find(model, id: int) -> Dictionary:
	for t in book(model).transfers:
		if int(t.id)==id: return t
	return {}

## Inspection passed: the arrived units become usable at the destination.
static func release(model, id: int) -> String:
	var t: Dictionary=find(model,id)
	if t.is_empty() or t.status!="held": return "That transfer is not waiting for inspection."
	t.status="released"
	deposit(model,t.to,int(t.kind),int(t.units),int(t.value),title(t.from))
	return "Transfer released into stock."

static func cancel(model, id: int) -> String:
	var t: Dictionary=find(model,id)
	if t.is_empty() or t.status!="transit": return "Only a transfer still on the road can be cancelled."
	t.status="cancelled"
	deposit(model,t.from,int(t.kind),int(t.units),int(t.value),title(t.from))
	return "Transfer cancelled."

static func advance(model) -> void:
	for t in model.s[KEY].transfers:
		if t.status=="transit" and int(model.s.minute)>=int(t.arrival): t.status="held"

## Carrying value in cents held away from the home lots (remote stock and open transfers).
static func carried_cents(state: Dictionary) -> int:
	var cents: int=0
	var b: Dictionary=state.get(KEY,{})
	for row in b.get("value",{}).values():
		for value in row: cents+=int(value)
	for t in b.get("transfers",[]):
		if t.status in ["transit","held"]: cents+=int(t.value)
	return cents

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var b=state[KEY]
	if not b is Dictionary or not b.get("transfers") is Array or b.transfers.size()>MAX_TRANSFERS or not Units.whole(b.get("next"),1,2147483647): return false
	if not b.get("stock") is Dictionary or not b.get("value") is Dictionary or b.stock.size()!=b.value.size(): return false
	for field in [["stock",MAX_UNITS],["value",MAX_CENTS]]:
		for id in b[field[0]]:
			var row=b[field[0]][id]
			if SiteMarket.offer(str(id)).is_empty() or not b.stock.has(id) or not row is Array or row.size()!=KINDS or not row.all(func(v): return Units.whole(v,0,field[1])): return false
	var seen: Array=[]
	for t in b.transfers:
		if not t is Dictionary or not Units.whole(t.get("id"),1,int(b.next)-1) or int(t.id) in seen or t.get("status") not in ["transit","held","released","cancelled"]: return false
		for end in ["from","to"]:
			if not t.get(end) is String or (t[end]!=CENTRAL and SiteMarket.offer(t[end]).is_empty()): return false
		if t.from==t.to or not Units.whole(t.get("kind"),0,KINDS-1) or not Units.whole(t.get("units"),1,MAX_UNITS) or not Units.whole(t.get("value"),0,MAX_CENTS) or not Units.whole(t.get("arrival"),0,2147483647): return false
		seen.append(int(t.id))
	return true
