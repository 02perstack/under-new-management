extends RefCounted
## #196: whom the company sells to. The player picks a customer group for the sales search, pays for marketing to one
## group and develops one product of their own, which grows, ages and is renewed or withdrawn. Everything arrives as
## enquiries in the sales pipeline (sales_pipeline.gd). Nothing exists until the first choice. Fictional balance.
const Draws=preload("res://game/sim/draws.gd")
const Units=preload("res://game/sim/units.gd")
const Pipeline=preload("res://game/sim/sales_pipeline.gd")
const Catalog=preload("res://game/sim/product_catalog.gd")

## One charge, and the chance of each enquiry it may bring. The dearer one brings less for each dollar.
const MARKETING=[{"name":"Small campaign","cost":120,"chances":[0.8]},{"name":"Large campaign","cost":300,"chances":[0.8,0.6,0.4]}]
## The same group again right away: every campaign it has just seen takes this off each chance.
const TIRED=0.2
const DEVELOP_COST=600
const SUPPORT_COST=60
const RENEW_COST=300
const RENEWED_AGE=1 # it grows again from the next shift
## The life of a product: from which shift after its launch, the chance of an enquiry each shift, and the price paid.
const PHASES=[{"name":"In development","from":0,"chance":0.0,"price":100},{"name":"New","from":1,"chance":0.5,"price":100},
	{"name":"Growing","from":2,"chance":0.9,"price":115},{"name":"Mature","from":4,"chance":0.6,"price":100},{"name":"Declining","from":6,"chance":0.25,"price":75}]

static func plan(model) -> Dictionary: return model.s.get("business",{}).get("market_plan",{})

static func _open(model) -> Dictionary:
	if Pipeline.open(model).is_empty(): return {}
	if not model.s.business.has("market_plan"):
		model.s.business.market_plan={"aim":-1,"paid":0,"group":0,"tired":[0,0,0],"spent":[0,0,0],"found":[0,0,0],"product":{}}
	return model.s.business.market_plan

static func aim(model, group: int) -> String:
	var book: Dictionary=_open(model)
	if book.is_empty(): return "Campaign businesses only."
	book.aim=group
	return "Your sales search now looks for: %s." % Pipeline.GROUPS[group].name if group>=0 else "Your sales search looks for every customer again."

static func advertise(model, group: int, level: int) -> String:
	var book: Dictionary=_open(model)
	if book.is_empty(): return "Campaign businesses only."
	if int(book.paid)>0: return "This shift's marketing is paid already. See tomorrow what it brings."
	var cost: int=MARKETING[level].cost
	if model.s.cash<cost: return "Not enough cash for this."
	model.spend(cost,"upkeep")
	book.paid=level+1
	book.group=group
	book.spent[group]=int(book.spent[group])+cost
	return "Marketing to %s paid. Enquiries arrive with the next shift." % Pipeline.GROUPS[group].name

## What the group asks for and the present sector can make.
static func ideas(model, group: int) -> Array:
	return Pipeline.GROUPS[group].wants.filter(func(module): return Catalog.compatible(int(model.s.business.sector),module,Catalog.chapter_steps(model.s)))

static func develop(model, group: int, module: int) -> String:
	var book: Dictionary=_open(model)
	if book.is_empty(): return "Campaign businesses only."
	if not book.product.is_empty(): return "Withdraw your present product first."
	if module not in ideas(model,group): return "These customers do not ask for that."
	if model.s.cash<DEVELOP_COST: return "Not enough cash for this."
	model.spend(DEVELOP_COST,"upkeep")
	book.product={"group":group,"module":module,"sector":int(model.s.business.sector),"age":0,"renewed":false}
	return "Development paid. The product is on sale from the next shift."

static func phase(product: Dictionary) -> Dictionary:
	return PHASES.filter(func(entry): return int(product.age)>=entry.from).back()

static func can_renew(product: Dictionary) -> bool:
	return not product.is_empty() and not product.renewed and phase(product).name in ["Mature","Declining"]

static func renew(model) -> String:
	var product: Dictionary=plan(model).get("product",{})
	if not can_renew(product): return "A product can be renewed once, when it is mature or declining."
	if model.s.cash<RENEW_COST: return "Not enough cash for this."
	model.spend(RENEW_COST,"upkeep")
	product.age=RENEWED_AGE
	product.renewed=true
	return "Renewal paid. The product grows again from the next shift."

static func withdraw(model) -> String:
	var book: Dictionary=plan(model)
	if book.get("product",{}).is_empty(): return "You have no product of your own."
	book.product={}
	return "Product withdrawn. Accepted orders for it are still made."

## Called when a new shift starts, after the pipeline: what the marketing and the product bring.
static func next_shift(model) -> void:
	var book: Dictionary=plan(model)
	if book.is_empty(): return
	var pipeline: Dictionary=Pipeline.open(model)
	var shift: int=int(model.s.business.shift)
	var came: int=0
	if int(book.paid)>0:
		var group: int=int(book.group)
		var chances: Array=MARKETING[int(book.paid)-1].chances
		for i in chances.size():
			if pipeline.enquiries.size()<Pipeline.MAX_OPEN and Draws.chance(chances[i]-TIRED*int(book.tired[group]),int(pipeline.seed),"marketing",str(group),shift*10+i):
				Pipeline.add(pipeline,group)
				came+=1
		book.found[group]=int(book.found[group])+came
		model.log_event("Marketing to %s brought %d enquiries." % [Pipeline.GROUPS[group].name,came])
	for group in 3: book.tired[group]=int(book.tired[group])+1 if int(book.paid)>0 and int(book.group)==group else maxi(0,int(book.tired[group])-1)
	book.paid=0
	var product: Dictionary=book.product
	if product.is_empty(): return
	model.spend(SUPPORT_COST,"upkeep")
	var before: String=phase(product).name
	product.age=int(product.age)+1
	var now: Dictionary=phase(product)
	if now.name!=before: model.log_event("Your product for %s is now: %s." % [Pipeline.GROUPS[int(product.group)].name,now.name])
	if pipeline.enquiries.size()<Pipeline.MAX_OPEN and Draws.chance(now.chance,int(pipeline.seed),"own product",str(int(product.group)),shift):
		var enquiry: Dictionary=Pipeline.add(pipeline,int(product.group))
		enquiry.merge({"module":int(product.module),"sector":int(product.sector)})
		enquiry.price=roundi((int(enquiry.price)+int(enquiry.units)*Catalog.MODULES[int(product.module)].premium)*now.price/100.0)
		book.found[int(product.group)]=int(book.found[int(product.group)])+1

## What a group has brought so far, from the order book.
static func result(model, group: int) -> Dictionary:
	var out: Dictionary={"revenue":0,"delivered":0,"on_time":0}
	for customer in Pipeline.GROUPS[group].customers:
		var account: Dictionary=preload("res://game/sim/customer_account.gd").summary(model,customer)
		out.revenue+=int(account.revenue)
		out.delivered+=int(account.delivered)
		out.on_time+=int(account.delivered_on_time)
	return out

static func valid(state: Dictionary) -> bool:
	var business: Dictionary=state.get("business",{})
	if not business.has("market_plan"): return true
	var book=business.market_plan
	if not book is Dictionary or book.size()!=7 or not business.has("pipeline") or not Units.whole(book.get("aim"),-1,2) or not Units.whole(book.get("group"),0,2) or not Units.whole(book.get("paid"),0,MARKETING.size()): return false
	for field in ["tired","spent","found"]:
		if not book.get(field) is Array or book[field].size()!=3 or not book[field].all(func(value): return Units.whole(value,0,2147483647)): return false
	var product=book.get("product")
	if not product is Dictionary: return false
	return product.is_empty() or product.size()==5 and Units.whole(product.get("group"),0,2) and Units.whole(product.get("age"),0,100000) and product.get("renewed") is bool \
		and Units.whole(product.get("sector"),0,2) and Units.whole(product.get("module"),1,Catalog.MODULES.size()-1) and int(product.sector) in Catalog.MODULES[int(product.module)].sectors
