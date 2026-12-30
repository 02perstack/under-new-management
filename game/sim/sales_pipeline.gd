extends RefCounted
## #1272: enquiries before the offer stage, and the sales time each shift that moves them. Nothing exists until the
## page is first opened. Won offers become orders at the next shift; unattended enquiries are lost and post nothing.
const Draws=preload("res://game/sim/draws.gd")
const Units=preload("res://game/sim/units.gd")
const Catalog=preload("res://game/sim/product_catalog.gd")
const QuoteModel=preload("res://game/sim/quote_model.gd")

const SALES_MINUTES=60
const FOLLOW_MINUTES=20
const SEARCH_MINUTES=30
## Shifts without a follow-up before an enquiry is lost.
const PATIENCE=2
const MAX_OPEN=12
const STAGES=["Enquiry","Qualified","Offer","Won · starts next shift"]
const OFFER=2
const WON=3
const ADVANCE=[0.8,0.7]
const FIND_CHANCE=0.75
## #196: what kind of customer each name is, and what that kind asks for: units, price of a unit in $50, spare time in
## 5 minutes, minutes until it pays, and the modules it would buy as a product of your own (product_catalog.gd).
const GROUPS=[
	{"name":"Repair shops","about":"One unit, urgent and well paid. They pay soon.","customers":["Harbor Tools","Quay Marine"],"units":[1,1],"price":[14,18],"lead":[8,14],"term":10,"wants":[3,1,2]},
	{"name":"Equipment makers","about":"Two or three units at the usual price and in the usual time.","customers":["Alder Works","Peak Fittings"],"units":[2,3],"price":[10,16],"lead":[12,24],"term":25,"wants":[6,7,2,4]},
	{"name":"Public buyers","about":"Three units at a low price, with time to spare. They pay late.","customers":["Birch Rail"],"units":[3,3],"price":[9,12],"lead":[30,44],"term":45,"wants":[8,5,1]}]
const NAMES=["Harbor Tools","Alder Works","Peak Fittings","Quay Marine","Birch Rail"]

## The pipeline, created with two enquiries on first use. Empty outside a campaign.
static func open(model) -> Dictionary:
	if not model.campaign_bids_available(): return {}
	if not model.s.business.has("pipeline"):
		model.s.business.pipeline={"seed":int(model.s.get("class_seed",1)),"next":0,"searches":0,"follow":0,"search":0,"lost":0,"enquiries":[]}
		for i in 2: add(model.s.business.pipeline)
	return model.s.business.pipeline

static func add(book: Dictionary, group: int=-1) -> Dictionary:
	var id: int=int(book.next)
	var roll=func(part: String, low: int, high: int) -> int:
		return low+int(Draws.unit(int(book.seed),"pipeline "+part,"enquiry",id)*(high-low+1))
	var units: int=roll.call("units",1,3)
	var enquiry: Dictionary={"id":id,"name":NAMES[roll.call("name",0,NAMES.size()-1)],"units":units,"price":units*roll.call("price",10,16)*50,
		"lead":units*40+roll.call("lead",12,24)*5,"term":[10,25,45][roll.call("term",0,2)],"stage":0,"idle":0,"touched":false}
	if group>=0: # the same draws, read in the group's own ranges
		var kind: Dictionary=GROUPS[group]
		units=roll.call("units",kind.units[0],kind.units[1])
		enquiry.merge({"name":kind.customers[roll.call("name",0,kind.customers.size()-1)],"units":units,"price":units*roll.call("price",kind.price[0],kind.price[1])*50,
			"lead":units*40+roll.call("lead",kind.lead[0],kind.lead[1])*5,"term":kind.term},true)
	book.next=id+1
	book.enquiries.append(enquiry)
	return enquiry

static func minutes_left(book: Dictionary) -> int:
	return SALES_MINUTES-int(book.follow)-int(book.search)

static func _find(book: Dictionary, id: int) -> Dictionary:
	for enquiry in book.enquiries:
		if int(enquiry.id)==id: return enquiry
	return {}

static func follow_up(model, id: int) -> String:
	var book: Dictionary=open(model)
	var enquiry: Dictionary=_find(book,id) if not book.is_empty() else {}
	if enquiry.is_empty() or int(enquiry.stage)>=OFFER: return "That enquiry needs no follow-up."
	if enquiry.touched: return "That enquiry was already followed up this shift."
	if minutes_left(book)<FOLLOW_MINUTES: return "Not enough sales time left this shift."
	book.follow=int(book.follow)+FOLLOW_MINUTES
	enquiry.touched=true
	if not Draws.chance(ADVANCE[int(enquiry.stage)],int(book.seed),"pipeline follow",str(id),int(model.s.business.shift)):
		return "%s is not ready to move yet." % enquiry.name
	enquiry.stage=int(enquiry.stage)+1
	return "Enquiry from %s moved to %s." % [enquiry.name,STAGES[enquiry.stage]]

static func search(model) -> String:
	var book: Dictionary=open(model)
	if book.is_empty(): return "Campaign businesses only."
	if book.enquiries.size()>=MAX_OPEN: return "The pipeline is full."
	if minutes_left(book)<SEARCH_MINUTES: return "Not enough sales time left this shift."
	book.search=int(book.search)+SEARCH_MINUTES
	book.searches=int(book.searches)+1
	if not Draws.chance(FIND_CHANCE,int(book.seed),"pipeline search","search",int(book.searches)): return "No new enquiry found this time."
	var found: Dictionary=add(book,int(model.s.business.get("market_plan",{}).get("aim",-1)))
	found.price=roundi(int(found.price)*(100+model.Wellbeing.GOODWILL_PERCENT*model.LatePayers.goodwill(model,found.name))/100.0)
	return "Found a new enquiry from %s." % found.name

static func accept(model, id: int) -> String:
	var book: Dictionary=open(model)
	var enquiry: Dictionary=_find(book,id) if not book.is_empty() else {}
	if enquiry.is_empty() or int(enquiry.stage)!=OFFER: return "Only an offer can be accepted."
	enquiry.stage=WON
	var message: String="Accepted the offer from %s. The order starts next shift." % enquiry.name
	model.log_event(message)
	return message

## The order a won enquiry would create (not appended).
static func job_for(model, enquiry: Dictionary) -> Dictionary:
	var job: Dictionary=model.new_order(model.s.jobs.size(),0)
	job.merge({"name":str(enquiry.name)+" service batch","customer":enquiry.name,"sector":int(model.s.business.sector),"units":int(enquiry.units),
		"due":model.shift_start()+int(enquiry.lead),"price":int(enquiry.price),"payment_term":int(enquiry.term)},true)
	if enquiry.has("module"): # an order for the player's own product, at the price of the offer
		job.sector=int(enquiry.sector)
		model.configure_product(job,{"sector":job.sector,"module":int(enquiry.module),"quantity":1,"revision":1})
		job.price=int(enquiry.price)
	return job

## The most loaded stage with these enquiries added to open work: {"stage","percent"}.
static func constraint(model, extra: Array) -> Dictionary:
	var load: Dictionary=QuoteModel.committed_load(model)
	for enquiry in extra:
		for row in QuoteModel.operation_minutes(model,job_for(model,enquiry)):
			load[row.kind]=int(load.get(row.kind,0))+int(row.minutes)+model.CHANGEOVER_TIME
	var worst: Dictionary={"stage":"","percent":0}
	for kind in load:
		var machines: int=model.s.stations.filter(func(station): return int(station.kind)==int(kind) and not station.get("broken",false)).size()
		var percent: int=100*int(load[kind])/(machines*model.SHIFT_LENGTH) if machines>0 else 999
		if percent>int(worst.percent) or worst.stage=="": worst={"stage":model.TYPES[int(kind)],"percent":percent}
	return worst

static func time_line(book: Dictionary) -> String:
	return "Sales time this shift: %d of %d minutes left · %d on follow-up · %d on finding new enquiries" % [
		minutes_left(book),SALES_MINUTES,int(book.follow),int(book.search)]

static func load_line(model) -> String:
	var book: Dictionary=open(model)
	var won: Array=book.enquiries.filter(func(enquiry): return int(enquiry.stage)==WON)
	var now: Dictionary=constraint(model,won)
	var all: Dictionary=constraint(model,book.enquiries)
	return "Projected constraint load: %s %d%% of next shift · %d%% if every open enquiry is won" % [now.stage if now.stage!="" else all.stage,now.percent,all.percent]

static func enquiry_line(model, enquiry: Dictionary) -> String:
	var load: Dictionary=constraint(model,[enquiry])
	return "%s · %s · %d unit(s) · %s · due %dm into the shift\nLoad: %s %d%% of next shift with this order" % [
		enquiry.name,STAGES[int(enquiry.stage)],int(enquiry.units),model.dollars(int(enquiry.price)),int(enquiry.lead),load.stage,load.percent]

## Called when a new shift starts: won offers become orders, unattended enquiries age and are lost, sales time returns.
static func next_shift(model) -> void:
	if not model.s.get("business",{}).has("pipeline"): return
	var book: Dictionary=model.s.business.pipeline
	var keep: Array=[]
	for enquiry in book.enquiries:
		if int(enquiry.stage)==WON:
			model.s.jobs.append(job_for(model,enquiry))
			continue
		enquiry.idle=0 if enquiry.touched else int(enquiry.idle)+1
		enquiry.touched=false
		if int(enquiry.idle)>=PATIENCE:
			book.lost=int(book.lost)+1
			model.log_event("%s went elsewhere: not followed up for two shifts." % enquiry.name)
		else: keep.append(enquiry)
	book.enquiries=keep
	book.follow=0
	book.search=0

static func valid(state: Dictionary) -> bool:
	var business: Dictionary=state.get("business",{})
	if not business.has("pipeline"): return true
	var book=business.pipeline
	if not book is Dictionary or book.size()!=7 or not book.get("enquiries") is Array or book.enquiries.size()>MAX_OPEN: return false
	for field in ["seed","next","searches","follow","search","lost"]:
		if not Units.whole(book.get(field),0,2147483647): return false
	for enquiry in book.enquiries:
		if not enquiry is Dictionary or enquiry.size()!=(11 if enquiry.has("module") else 9) or enquiry.get("name") not in NAMES or not enquiry.get("touched") is bool: return false
		for field in ["id","units","price","lead","term","stage","idle"]:
			if not Units.whole(enquiry.get(field),0,10000000): return false
		if enquiry.has("module") and (not Units.whole(enquiry.module,1,Catalog.MODULES.size()-1) or not Units.whole(enquiry.get("sector"),0,2) or int(enquiry.sector) not in Catalog.MODULES[int(enquiry.module)].sectors): return false
		if int(enquiry.stage)>WON or int(enquiry.units)<1: return false
	return true
