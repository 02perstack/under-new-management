extends RefCounted
## #207: a product a scenario's author defines: what one of it needs, under the same names an opening order uses. An
## order made from it carries "product":{"id","quantity"} beside the amounts for that quantity, so everything that reads
## orders works as before and a changed product can bring its orders along.

const Units=preload("res://game/sim/units.gd")
const MAX_PRODUCTS=16
const MAX_NAME=50
## What an order takes from its product. Its due minute, package and components stay its own.
const SHARED=["name","material","units","price","setup","route","operation_minutes","workpiece"]

static func order_fields(product: Dictionary, quantity: int) -> Dictionary:
	var fields: Dictionary={"name":product.name if quantity==1 else "%s × %d" % [product.name,quantity],"material":int(product.material),
		"units":int(product.units)*quantity,"price":int(product.price)*quantity,"setup":int(product.get("setup",0)),
		"route":product.route.duplicate(),"operation_minutes":product.operation_minutes.map(func(minutes): return int(minutes)*quantity)}
	if product.has("workpiece"): fields.workpiece=product.workpiece.duplicate(true)
	return fields

## The most of a product one order can hold: 100 material units, 220 minutes in one step and $100,000.
static func most(product: Dictionary) -> int:
	var limit: int=mini(100/int(product.units),220/int(product.operation_minutes.max()))
	return limit if int(product.price)==0 else mini(limit,100000/int(product.price))

static func find(products: Array, id) -> Dictionary:
	for product in products:
		if product.id==id: return product
	return {}

static func fill(order: Dictionary, product: Dictionary) -> void:
	for key in SHARED: order.erase(key)
	order.merge(order_fields(product,int(order.product.quantity)))

## Forgets the product of every order that was changed on its own, so the change is never overwritten later.
static func keep_links(draft: Dictionary) -> void:
	for order in draft.get("orders",[]):
		if not order.has("product"): continue
		var product: Dictionary=find(draft.get("products",[]),order.product.id)
		if product.is_empty() or _shared(order)!=_shared(order_fields(product,int(order.product.quantity))): order.erase("product")

# Through JSON, because a loaded draft holds 2.0 where an edited one holds 2.
static func _shared(order: Dictionary) -> Dictionary:
	var fields: Dictionary={"setup":0}
	for key in SHARED:
		if order.has(key): fields[key]=order[key]
	return JSON.parse_string(JSON.stringify(fields))

## Why the products, or the orders made from them, are refused, or "". `check_order` applies the limits of an opening order.
static func problem(products, orders: Array, check_order: Callable) -> String:
	if not products is Array or products.size()>MAX_PRODUCTS: return "Provide at most %d products." % MAX_PRODUCTS
	var ids: Array=[]
	for product in products:
		var place: int=ids.size()+1
		if not product is Dictionary or not product.keys().all(func(key): return key=="id" or key in SHARED) or not product.get("id") is String \
			or product.id.is_empty() or product.id.length()>MAX_NAME or product.id in ids or not product.has("route") or not product.has("operation_minutes"):
			return "Product %d needs its own id, a name, material, units, price, route and operation minutes, and nothing else." % place
		if not product.get("name") is String or product.name.strip_edges().is_empty() or product.name.length()>MAX_NAME:
			return "Product %d needs a name of 1–%d characters." % [place,MAX_NAME]
		var one: Dictionary=product.duplicate()
		one.due=1
		var error: String=check_order.call(one)
		if not error.is_empty(): return "Product %d cannot be made as set: %s" % [place,error]
		ids.append(product.id)
	for index in orders.size():
		if not orders[index] is Dictionary: return "Check order %d. Supply a name, material (0–2), units, due minute after arrival, price and setup (0–2)." % (index+1)
		if not orders[index].has("product"): continue
		var link=orders[index].product
		if not link is Dictionary or link.size()!=2 or not link.get("id") in ids or not Units.whole(link.get("quantity"),1,100):
			return "Order %d names a product this scenario does not have." % (index+1)
		var limit: int=most(find(products,link.id))
		if link.quantity>limit: return "Order %d asks for %d of a product. One order holds at most %d of it." % [index+1,int(link.quantity),limit]
	return ""
