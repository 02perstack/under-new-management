extends RefCounted
const Company=preload("res://game/sim/company.gd")
const LotCorrectiveAction=preload("res://game/sim/lot_corrective_action.gd")
const SupplierPerformance=preload("res://game/sim/supplier_performance.gd")
const Items=preload("res://game/sim/item_master.gd")
const MachineServices=preload("res://game/sim/machine_services.gd")
const SiteAreas=preload("res://game/sim/site_areas.gd")
const Practice=preload("res://game/sim/supervised_practice.gd")
const Chapters=preload("res://game/sim/campaign_chapters.gd")
const ShiftProblems=preload("res://game/sim/shift_problems.gd")
const StandardsDrift=preload("res://game/sim/standards_drift.gd")
const FloorVisits=preload("res://game/sim/floor_visits.gd")
const MessageDesk=preload("res://game/sim/message_desk.gd")
const SlowChange=preload("res://game/sim/slow_change.gd")
const WaitCauses=preload("res://game/sim/wait_causes.gd")
const FlowMetrics=preload("res://game/sim/flow_metrics.gd")
const ScenarioTimeline=preload("res://game/sim/scenario_timeline.gd")
const Zones=preload("res://game/sim/planner_zones.gd")
const Receiving=preload("res://game/sim/receiving.gd")
const Warehouse=preload("res://game/sim/warehouse.gd")
const Shipping=preload("res://game/sim/shipping.gd")
const SafetyIncidents=preload("res://game/sim/safety_incidents.gd")
const SafetyWork=preload("res://game/sim/safety_work.gd")
const SafetyWalk=preload("res://game/sim/safety_walk.gd")
const ClaimWalk=preload("res://game/sim/claim_walk.gd")
const EnergyWalk=preload("res://game/sim/energy_walk.gd")
const Parts=preload("res://game/sim/production_parts.gd")
const RouteModel=preload("res://game/sim/route_model.gd")
const InventoryPolicy=preload("res://game/sim/inventory_policy.gd")
const StockTracking=preload("res://game/sim/stock_tracking.gd")
const OperatingRules=preload("res://game/sim/operating_rules.gd")
const TransferAdoption=preload("res://game/sim/transfer_adoption.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Scheduling=preload("res://game/sim/scheduling.gd")
const Packaging=preload("res://game/sim/packaging.gd")
const LoadPlan=preload("res://game/sim/load_plan.gd")
const ShiftEvents=preload("res://game/sim/shift_events.gd")
const CashOutlook=preload("res://game/sim/cash_outlook.gd")
const QuoteModel=preload("res://game/sim/quote_model.gd")
const CustomerAccount=preload("res://game/sim/customer_account.gd")
const ServiceAgreement=preload("res://game/sim/service_agreement.gd")
const SalesPipeline=preload("res://game/sim/sales_pipeline.gd")
const MarketPlan=preload("res://game/sim/market_plan.gd")
const CapacityPlan=preload("res://game/sim/capacity_plan.gd")
const CapitalPlan=preload("res://game/sim/capital_plan.gd")
const BudgetVariance=preload("res://game/sim/budget_variance.gd")
const StandardCost=preload("res://game/sim/standard_cost.gd")
const ActivityCosting=preload("res://game/sim/activity_costing.gd")
const BoardPack=preload("res://game/sim/board_pack.gd")
const TurnaroundPlan=preload("res://game/sim/turnaround_plan.gd")
const PublicCrisis=preload("res://game/sim/public_crisis.gd")
const ManualWork=preload("res://game/sim/manual_work.gd")
const SensorCheck=preload("res://game/sim/sensor_check.gd")
const InvestmentAppraisal=preload("res://game/sim/investment_appraisal.gd")
const SmallBets=preload("res://game/sim/small_bets.gd")
const RiskRegister=preload("res://game/sim/risk_register.gd")
const Financing=preload("res://game/sim/financing.gd")
const SiteStock=preload("res://game/sim/site_stock.gd")
const Organisation=preload("res://game/sim/organisation.gd")
const Culture=preload("res://game/sim/culture.gd")
const EnvironmentRollup=preload("res://game/sim/environment_rollup.gd")
const DailyManagement=preload("res://game/sim/daily_management.gd")
const Crew=preload("res://game/sim/people.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const PerformanceTrend=preload("res://game/sim/performance_trend.gd")
const RcaEvidence=preload("res://game/sim/rca_evidence.gd")
const Vehicles=preload("res://game/sim/vehicles.gd")
const IndustryCampaign=preload("res://game/sim/industry_campaign.gd")
const PlayerCampaign=preload("res://game/sim/player_campaign.gd")
const SitePlacement=preload("res://game/sim/site_placement.gd")
const CraneBay=preload("res://game/sim/crane_bay.gd")
const RoomWorks=preload("res://game/sim/room_works.gd")
const WorkshopGuideState=preload("res://game/sim/workshop_guide_state.gd")
const LiveExercise=preload("res://game/sim/live_exercise.gd")
const ShiftIntent=preload("res://game/sim/shift_intent.gd")
const WeeklyReview=preload("res://game/sim/weekly_review.gd")
const PassedOn=preload("res://game/sim/passed_on.gd")
const GuidanceLadder=preload("res://game/sim/guidance_ladder.gd")
const ShiftTrack=preload("res://game/sim/shift_track.gd")
const Rooms=preload("res://game/sim/room_abilities.gd")
const CrewLook=preload("res://game/sim/crew_profile.gd")
## Delegated roles and scripted site cases, equipment profiles and retained condition.
const Delegation=preload("res://game/sim/delegation.gd")
const Teaching=preload("res://game/sim/teaching.gd")
const DifficultConversation=preload("res://game/sim/difficult_conversation.gd")
const Huddle=preload("res://game/sim/huddle.gd")
const ShiftPreparation=preload("res://game/sim/shift_preparation.gd")
const Recognition=preload("res://game/sim/recognition.gd")
const Evenings=preload("res://game/sim/evenings.gd")
const HarmCheck=preload("res://game/sim/harm_check.gd")
const CrewStandards=preload("res://game/sim/crew_standards.gd")
const SpokeUp=preload("res://game/sim/spoke_up.gd")
const WeekPromises=preload("res://game/sim/week_promises.gd")
const Handover=preload("res://game/sim/handover.gd")
const SafetyAuthority=preload("res://game/sim/safety_authority.gd")
const SafetyErgonomics=preload("res://game/sim/safety_ergonomics.gd")
const UtilityInterruption=preload("res://game/sim/utility_interruption.gd")
const SiteMarket=preload("res://game/sim/site_market.gd")
const SiteSplit=preload("res://game/sim/site_split.gd")
const Equipment=preload("res://game/sim/equipment_profiles.gd")
# Hazards and obstructions, quality gates, maintenance work orders and continuity.
const Hazards=preload("res://game/sim/hazards.gd")
const QualityGates=preload("res://game/sim/quality_gates.gd")
const QualityCosts=preload("res://game/sim/quality_costs.gd")
const ProcessAudit=preload("res://game/sim/process_audit.gd")
const ProjectRecord=preload("res://game/sim/project_record.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")
const FiveS=preload("res://game/sim/five_s.gd")
const NameAfter=preload("res://game/sim/name_after_cases.gd")
const PokaYoke=preload("res://game/sim/poka_yoke.gd")
const KaizenEvent=preload("res://game/sim/kaizen_event.gd")
const GembaWalk=preload("res://game/sim/gemba_walk.gd")
const Hoshin=preload("res://game/sim/hoshin.gd")
const InheritedOpening=preload("res://game/sim/inherited_opening.gd")
const People=preload("res://game/sim/people.gd")
const MethodCases=preload("res://game/sim/method_cases.gd")
const MethodModules=preload("res://game/sim/method_modules.gd")
## All state is JSON-safe. One tick = one simulated minute; no rendering dependencies.
const W = 12
const H = 10
const MIN_SITE_SIZE = 4
const MAX_SITE_SIZE = 24
static var TYPES: Array=WorkplaceCatalogue.STAGE_NAMES
## Stages 0-2 keep their original meaning so older saves and scenarios stay valid.
const CORE_STAGES = 3
const ASSEMBLY = WorkplaceCatalogue.ASSEMBLY
const INSPECTION = WorkplaceCatalogue.INSPECTION
const ELECTRICAL = WorkplaceCatalogue.ELECTRICAL
const DONE_STAGE = 8
## Save format 3: eight stages (stage_count), per-machine station.cost and crew wellbeing records.
const SAVE_FORMAT = 4
## E6: the game mode is one explicit field. training: the first-shift tutorial floor; campaign: a business run;
## sandbox: a business without goals or failure; workplace: an authored one-shift scenario.
const MODES=["training","campaign","sandbox","workplace"]
const WorkplaceCatalogue=preload("res://game/sim/workplace_catalogue.gd")
static var DURATIONS: Array=WorkplaceCatalogue.stage_column("minutes")
static var PRICES: Array=WorkplaceCatalogue.stage_column("price")
# A suite sets this to check every state rule after each minute. It is off in play and by default, because the full
# check doubles tick cost on dense sites.
static var check_every_minute: bool=false
var s: Dictionary
## Transient lift count catches bookings that begin and end within one fast-forward frame.
var crane_lifts: int=0
const LAYOUT_HISTORY_LIMIT = 32
var layout_history: Array[Dictionary]=[]
var layout_redo: Array[Dictionary]=[]
var layout_joining: bool=false
const SERVICE_DIRECTIONS = [Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP,Vector2i.RIGHT]
const Handling=preload("res://game/sim/handling.gd")
const CraneZones=preload("res://game/sim/crane_zones.gd")
const RUSH_ARRIVAL = 42
const RUSH_CLOSE = 200
const RUSH_DUE = 160
const FRIDAY_ON_TIME_TARGET = 3
const FRIDAY_CASH_TARGET = 11900
const SECTORS = ["Metal fabrication", "Electrical assembly", "Industrial equipment"]
const RUSH_ORDER = 7
const SHIFT_LENGTH = 220
const MINUTES_PER_DAY = 1440
const MINUTES_PER_WEEK = 7*MINUTES_PER_DAY
const OPENING_CLOCK_MINUTE = 8*60
const WEEKDAYS = ["Monday","Tuesday","Wednesday","Thursday","Friday","Saturday","Sunday"]
const MATERIALS = ["Sheet stock","Electrical kits","Mechanical kits"]
const MATERIAL_PRICES = [80,105,130]
const SUPPLY_LEAD = 28
const SUPPLIERS = [
	{"name":"Standard","lead":SUPPLY_LEAD,"percent":100},
	{"name":"Express","lead":12,"percent":125},
	{"name":"Economy","lead":48,"percent":90}
]
const SUPPLY_LOT = 8
const LEAD_PURCHASE_LIMITS = [0, 800, 1600, 3200]
const SERVICE_INTERVAL = 100
const SERVICE_TIME = 16
const SERVICE_COST = 120
const FAILURE_WEAR = 165
const REPAIR_TIME = 26
# Authored: a broken machine costs the same $150 once as a part, once as haulage, or every shift it is left standing (G-093).
const DEAD_FLOOR_COST = 150
const REMOVAL_COST = 150
const SPARE_COST = 150 # authored: well below the cheapest new machine ($250), or a broken one is never worth repairing
const FIXTURE_COST = 450
const FIXTURE_INSTALL_TIME = 12
const QUALITY_REVIEW_TIME = 12
const DISPATCH_INTERVAL = 5
const TRANSIT_TIME = 8
const PAYMENT_TERM = 25
const CUSTOMER_TERMS = [
	{"label":"Standard · 25m at list price","minutes":PAYMENT_TERM,"percent":100},
	{"label":"Early payment · 10m with 6% discount","minutes":10,"percent":94},
	{"label":"Extended terms · 45m with 8% premium","minutes":45,"percent":108}
]
const BID_CUSTOMERS = [
	{"name":"Northline Service","due":120,"price":1550,"term":10},
	{"name":"Cedar Works","due":185,"price":1750,"term":45}
]
const Catalog=preload("res://game/sim/product_catalog.gd")
const ItemInventory=preload("res://game/sim/item_inventory.gd")
const PlannerRooms=preload("res://game/sim/planner_rooms.gd")
const DevelopmentChoice=preload("res://game/sim/development_choice.gd")
const PlanAdoption=preload("res://game/sim/plan_adoption.gd")
const RegionalNetwork=preload("res://game/sim/regional_network.gd")
const PlannerTerrain=preload("res://game/sim/planner_terrain.gd")
const Units=preload("res://game/sim/units.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const EventText=preload("res://game/sim/event_text.gd")
const LatePayers=preload("res://game/sim/late_payers.gd")
const DateTalk=preload("res://game/sim/date_talk.gd")
const WageTax=preload("res://game/sim/wage_tax.gd")
const PayPlan=preload("res://game/sim/pay_plan.gd")
const ForeignOrder=preload("res://game/sim/foreign_order.gd")
const Insurance=preload("res://game/sim/insurance.gd")
const Chances=preload("res://game/sim/chances.gd")
const SmallPurchases=preload("res://game/sim/small_purchases.gd")
const LosingOrder=preload("res://game/sim/losing_order.gd")
const IdleDuties=preload("res://game/sim/idle_duties.gd")
const CHANGEOVER_TIME=3

func _init() -> void:
	s = {"minute":0,"cash":12000.0,"earned":0.0,"travel":0,"completed":0,"late":0,"released":0,"cap":4,"policy":"Due date","stations":[],"workers":[],"jobs":[],"events":["First shift: four people, eight orders. Try shortening the hand-offs."],"training":0,"stage_count":TYPES.size(),"save_format":SAVE_FORMAT,"mode":"training"}
	for row in [[0,2,2],[1,8,2],[2,8,7]]:
		s.stations.append({"kind":row[0],"cell":[row[1],row[2]],"busy":-1,"worked":0})
	var names = ["Mara","Jules","Ren","Sam"]
	var skills = [[0],[0,1],[1,2],[2]]
	var notes = ["Craft specialist · wants to mentor","Adaptable maker · interested in assembly","Team lead · values clear priorities","Quality specialist · wants broader skills"]
	for i in range(4):
		s.workers.append({"name":names[i],"skills":skills[i],"cell":[1+i,8],"previous":[1+i,8],"path":[],"job":-1,"station":-1,"task":"Available","remaining":0,"training":0,"train_kind":-1,"worked":0,"note":notes[i]})
	CrewLook.ensure(self)
	for i in range(8):
		s.jobs.append(new_order(i,i))

func new_order(id: int, slot: int) -> Dictionary:
	var entry=receiving_cell()
	return {"id":id,"name":["Field enclosure","Workshop module","Sensor housing"][slot%3],"stage":0,"status":"Backlog","cell":[entry.x,entry.y],"due":65+slot*22,"price":740+slot%3*150,"material":160+slot%3*40,"started":-1,"finished":-1,"wait":0}

func start_friday() -> void:
	s.friday=true
	s.rework=0
	s.interventions=0
	for job in s.jobs:
		job.due+=40
	s.jobs[RUSH_ORDER].merge({"name":"Rush enclosure","status":"Scheduled","due":RUSH_DUE,"price":1600},true)
	for i in range(24):
		tick()
	log_event("Friday Rush: regular orders already on the floor.")

func on_time() -> int:
	return s.completed-s.late

const DIFFICULTIES = ["Supported","Standard","Hard"]
const DELIVERY_TARGETS = [3,4,5]
## Economy (ACC-016). Machines cost $150-$23,750 in the catalogue, so opening cash is
## derived from the catalogue's median machine for each core stage (Cutting $2,900, Assembly $2,400,
## Inspection $3,900 = $9,200) plus one shift of materials, wages and machine carrying cost.
## Empty site buys that line; a functioning shop owns its line and keeps one upgrade and a shift of
## running costs; a turnaround starts tight. Difficulty adds or removes a cushion.
const START_CASH = [12000,9000,7000]
const DIFFICULTY_CASH = [2000,0,-1000]
const SANDBOX_CASH = 1000000
## Owning a machine commits cash every shift: 3% of its purchase price (lease, power and depreciation),
## accrued in whole dollars minute by minute over the 220-minute shift, like wages (ledger: carrying). A $23,750 boring mill costs $713 a shift; a $1,800 stage
## station costs $54.
const CARRY_PERCENT = 3
## The one-time bridge covers replacing the dearest median core machine ($3,900) plus a shift of wages
## for a full crew; repayment leaves a reserve that covers one shift of materials, wages and carrying.
const BRIDGE_AMOUNT = 5000
const BRIDGE_RESERVE = 2500
const EXPANSION_COST = 4500
## Roles for imported rosters (ACC-019). Support roles keep their skills for cover but are not given
## production batches automatically; logistics staff drive the fleet, others are planning headcount.
const WORKER_ROLES = ["fabrication","assembly","quality","logistics","maintenance","office"]
const SUPPORT_ROLES = ["logistics","maintenance","office"]
const MAX_CRANE_ZONES = 8

static func format_money(amount: int) -> String:
	var digits: String=str(absi(amount))
	var grouped: String=""
	while digits.length()>3:
		grouped=","+digits.right(3)+grouped
		digits=digits.left(digits.length()-3)
	return ("-" if amount<0 else "")+digits+grouped

## Grouped dollar text for simulation-composed events and traces (ACC-139): "$1,250", "-$300".
## L.dynamic turns it into the locale form ("1250 $", "12.000 $") through Es.PATTERNS.
static func dollars(amount: int) -> String:
	return ("-" if amount<0 else "")+"$"+format_money(absi(amount))

func start_business(origin: int, difficulty: int=1, chapters_enabled: bool=false) -> void:
	difficulty=clampi(difficulty,0,DIFFICULTIES.size()-1)
	s.mode="campaign"
	s.business={"origin":origin,"shift":1,"sector":0,"trust":0,"lead":-1,"coach_until":0,"defects":0,"project":0,"contract":"Repeat","active_contract":"Repeat","history":[]}
	s.business.product_plan={"sector":0,"module":0,"quantity":1,"revision":1}
	s.business.check_commissioning=true
	s.business.difficulty=difficulty
	s.cash=START_CASH[origin]+DIFFICULTY_CASH[difficulty]
	s.finance={"opening_cash":s.cash,"receivables":0,"collected":0,"expenses":0,"recovery_funding":0,"next_dispatch":0}
	Ledger.open(s)
	begin_shift_finances()
	s.supply={"stock":[16,0,0],"received":[16,0,0],"used":[0,0,0],"incoming":[],"spend":0}
	declare_opening_stock()
	configure_contract(0)
	if chapters_enabled: Chapters.start(self,0)
	if origin==0: s.stations.clear()
	if origin==2:
		s.cap=6
		for i in range(24): tick()
		if chapters_enabled: # G-073: the shop is in trouble when you take it over; the part for the repair is on the shelf
			var idle: Array=range(s.stations.size()).filter(func(at): return not s.workers.any(func(worker): return int(worker.job)>=0 and int(worker.station)==at))
			if not idle.is_empty():
				s.stations[idle.back()].broken=true
				s.supply.spares=maxi(1,int(s.supply.get("spares",0)))
	log_event("Business opened in %s." % SECTORS[0])

## Customer demand follows reputation (ACC-075): customer trust and the last shift's on-time record.
## A strong standing (trust 4+, a full on-time book and nothing carried over) brings a ninth order,
## due at shift close, and 4% better prices on the shift's orders and bids; a weak one (the last shift
## missed the delivery target) brings only six orders and 4% lower bid prices. Fewer orders also let a
## late business clear its carryover: previously eight orders a shift against a line that makes
## about eight kept a missed shift's backlog, and every later delivery late, for the rest of the run. Demand is decided before the new orders are opened.
const DEMAND_LEVELS={"strong":{"orders":9,"order_percent":4,"bid_percent":4},
	"steady":{"orders":8,"order_percent":0,"bid_percent":0},
	"weak":{"orders":6,"order_percent":0,"bid_percent":-4},
	"leaving":{"orders":5,"order_percent":0,"bid_percent":-8}}
## G-090: this many shifts in a row below the delivery target and customers leave: fewer orders, and each order of such a
## shift that misses its promise costs a credit by difficulty (service_agreement.gd pays it once). One shift on target ends it.
const LEAVING_AFTER=3
const LEAVING_CREDIT=[100,150,400]

## Closed shifts in a row, the latest first, that missed the delivery target. The history keeps five.
func missed_in_a_row() -> int:
	var count: int=0
	for shift in s.get("business",{}).get("history",[]):
		if int(shift.get("on_time",0))>=delivery_target(): break
		count+=1
	return count

func leaving_credit() -> int: return LEAVING_CREDIT[int(s.get("business",{}).get("difficulty",1))]

## Orders the next shift brings at this level. There is always one to spare above the target, so that a bad run can end.
func demand_orders(level: String) -> int: return maxi(int(DEMAND_LEVELS[level].orders),delivery_target()+1)

func demand_level() -> String:
	if not is_business(): return "steady"
	var business: Dictionary=s.business
	var history: Array=business.get("history",[])
	if history.is_empty(): return "steady"
	var last: int=int(history[0].get("on_time",0))
	var trust: int=int(business.get("trust",0))
	if trust>=4 and last>=8 and open_orders()==0: return "strong"
	if last<delivery_target(): return "leaving" if is_campaign() and missed_in_a_row()>=LEAVING_AFTER else "weak"
	return "steady"

func configure_contract(first: int, count: int=8) -> void:
	var business: Dictionary=s.business
	business.active_contract=business.contract
	var order_percent: int=int(DEMAND_LEVELS[str(business.get("demand_level","steady"))].order_percent)
	for slot in range(count):
		var job: Dictionary=s.jobs[first+slot]
		var part: int=(slot+business.shift-1)%3
		job.sector=business.sector
		job.units=2+int(part==2 and business.contract=="Custom")
		job.name=Catalog.NAMES[business.sector][part]
		job.spec=part if business.contract=="Custom" else 0
		job.price=roundi((Catalog.unit_price(s,int(business.sector))+job.spec*130)*(100+order_percent)/100.0)
		job.material=160+business.sector*45+job.spec*35
		job.due=shift_start()+86+slot*20+business.sector*8 if slot<8 else shift_start()+SHIFT_LENGTH
		if business.get("demand_level","")=="leaving": job.breach_credit=leaving_credit()
		if business.has("product_plan"): configure_product(job)
		if s.has("finance"):
			var terms: Dictionary=CUSTOMER_TERMS[business.get("customer_terms",0)]
			job.payment_term=terms.minutes
			job.price=roundi(float(job.price*terms.percent)/100.0)

func customer_terms_label() -> String:
	if not s.has("finance") or is_workplace(): return ""
	return CUSTOMER_TERMS[s.business.get("customer_terms",0)].label

func rotate_customer_terms() -> String:
	if customer_terms_label().is_empty(): return "Payment terms can be negotiated in a campaign business."
	s.business.customer_terms=(int(s.business.get("customer_terms",0))+1)%CUSTOMER_TERMS.size()
	return "Next shift's new orders: "+customer_terms_label()+". Existing terms stay in effect."

func campaign_bids_available() -> bool:
	return s.has("finance") and is_campaign()

func quoted_bid(index: int, relaxed: bool) -> Dictionary:
	var offer: Dictionary=BID_CUSTOMERS[index]
	offer=offer.duplicate()
	var agreed: Dictionary=ServiceAgreement.terms(self,offer.name)
	if not agreed.is_empty():
		offer.merge({"due":int(agreed.lead),"term":int(agreed.term),"price":int(agreed.price),"credit":int(agreed.credit)},true)
		return offer
	var standing: Dictionary=Wellbeing.customer_standing(self,offer.name)
	var demand_percent: int=int(DEMAND_LEVELS[str(s.get("business",{}).get("demand_level","steady"))].bid_percent)
	if demand_percent!=0: offer.price=roundi(offer.price*(100+demand_percent)/100.0)
	if standing.price_percent!=0 or standing.due_change!=0:
		offer.price=roundi(offer.price*(100+standing.price_percent)/100.0)
		offer.due=maxi(30,int(offer.due)+standing.due_change)
	if relaxed:
		offer.due+=25
		offer.price=roundi(offer.price*0.95)
	# ACC-138: the floor caps the whole quoted cut, not only the relationship part. Weak
	# demand (-4%), the standing cut (down to -15%) and relaxed terms (-5%) stacked to 22.5% before.
	# A customer at the floor books only relaxed terms, so relaxed is not a free choice there and must
	# not stack past the floor. A post-booking renegotiation (revise_booked_bid) stays a separate deal.
	offer.price=maxi(int(offer.price),roundi(int(BID_CUSTOMERS[index].price)*(100+Wellbeing.PRICE_FLOOR_PERCENT)/100.0))
	return offer

func bid_summary(index: int, relaxed: bool=false) -> String:
	var offer: Dictionary=quoted_bid(index,relaxed)
	var heading="%s · %s · due %dm into next shift · paid %dm after delivery" % [offer.name,dollars(offer.price),offer.due,offer.term]
	heading+="\n"+customer_relationship_line(offer.name)+"\n"+CustomerAccount.lines(self,offer.name)
	if offer.has("credit"): heading+="\nService agreement: these terms are fixed · %s credit if late." % dollars(offer.credit)
	if Wellbeing.customer_standing(self,offer.name).relaxed_only and not relaxed and not offer.has("credit"):
		return heading+"\nThis customer will only book relaxed terms after repeated late deliveries."
	var estimate=bid_projection(index,relaxed)
	if estimate.has("error"): return heading+"\n"+estimate.error
	var delivery: int=estimate.delivery
	var result="No delivery projected by shift close." if delivery<0 else "Projected delivery %dm into next shift (%s)." % [
		delivery,"on time" if estimate.on_time else "late"]
	var impact="No other delivery delayed in the projected shift."
	if not estimate.delayed.is_empty():
		var labels: Array[String]=[]
		for id in estimate.delayed.slice(0,4): labels.append("#%02d" % (id+1))
		impact="%d other order(s) delayed · %d lose on-time delivery (%s%s)." % [
			estimate.delayed.size(),estimate.newly_late,", ".join(labels),", …" if estimate.delayed.size()>4 else ""]
	if not estimate.reason_at_due.is_empty(): result+=" At due time: "+estimate.reason_at_due
	return "\n".join([heading,result,impact,"Projection includes regular orders and carryover. Assumes current policies and scheduled events."])

func bid_projection(index: int, relaxed: bool=false) -> Dictionary:
	if not campaign_bids_available() or index<0 or index>=BID_CUSTOMERS.size():
		return {"error":"Capacity projection is available for campaign bids."}
	if s.business.has("booked_bid"):
		return {"error":"A bid is already booked for next shift."}
	var baseline=copy_model()
	while not baseline.shift_ended(): baseline.tick()
	var with_bid=baseline.copy_model()
	with_bid.s.business.booked_bid=quoted_bid(index,relaxed)
	baseline.next_business_shift()
	with_bid.next_business_shift()
	if baseline.shift_ended() or with_bid.shift_ended():
		return {"error":"Cannot project next shift. The current plan does not clear the campaign cash gate."}
	var job: Dictionary=with_bid.s.jobs.back()
	var reason_at_due=""
	while not with_bid.shift_ended():
		baseline.tick()
		with_bid.tick()
		if with_bid.s.minute==job.due and job.status!="Delivered":
			reason_at_due=with_bid.reason(job)
	var delayed: Array[int]=[]
	var newly_late=0
	for original in baseline.s.jobs:
		if original.finished<with_bid.shift_start(): continue
		var candidate: Dictionary=with_bid.s.jobs[original.id]
		if candidate.finished>=0 and candidate.finished<=original.finished: continue
		delayed.append(original.id)
		if original.finished<=original.due and (candidate.finished<0 or candidate.finished>candidate.due):
			newly_late+=1
	return {"delivery":job.finished-with_bid.shift_start() if job.finished>=0 else -1,
		"on_time":job.finished>=0 and job.finished<=job.due,"delayed":delayed,
		"newly_late":newly_late,"reason_at_due":reason_at_due}

func book_bid(index: int, relaxed: bool=false) -> String:
	if not campaign_bids_available() or index<0 or index>=BID_CUSTOMERS.size(): return "Choose a valid campaign bid."
	if s.business.has("booked_bid"): return "One bid is already booked for next shift."
	if Wellbeing.customer_standing(self,BID_CUSTOMERS[index].name).relaxed_only and not relaxed and ServiceAgreement.terms(self,BID_CUSTOMERS[index].name).is_empty():
		return "%s will only book relaxed terms after repeated late deliveries." % BID_CUSTOMERS[index].name
	s.business.booked_bid=quoted_bid(index,relaxed)
	log_event("Booked "+str(s.business.booked_bid.name)+" for next shift.")
	return "Customer commitment booked for next shift."

func revise_booked_bid() -> String:
	if not campaign_bids_available() or not s.business.has("booked_bid"): return "Book a customer bid first."
	var offer: Dictionary=s.business.booked_bid
	if offer.get("revised",false): return "The customer has already accepted one change."
	offer.revised=true
	offer.due+=15
	offer.price=roundi(offer.price*0.92)
	log_event(str(offer.name)+" accepted a 15m extension for an 8% discount.")
	return "Commitment revised: 15m later for an 8% discount."

func customer_relationship_line(customer: String) -> String:
	var standing: Dictionary=Wellbeing.customer_standing(self,customer)
	if standing.delivered==0 and standing.revised==0: return "Relationship: new customer · list terms."
	var effects: Array[String]=[]
	if standing.price_percent!=0: effects.append("price %+d%%" % standing.price_percent)
	if standing.due_change!=0: effects.append("due %dm earlier" % -standing.due_change)
	return "Relationship: %s · %d on time, %d late, %d renegotiated → %s." % [standing.label,standing.on_time,standing.late,standing.revised,
		", ".join(effects) if not effects.is_empty() else "list terms"]

func customer_delivery_summary() -> String:
	var records: Dictionary=s.get("business",{}).get("customer_delivery",{})
	var lines: Array[String]=[]
	for offer in BID_CUSTOMERS:
		if not records.has(offer.name): continue
		var record: Dictionary=records[offer.name]
		lines.append("%s: %d/%d on time" % [offer.name,record.on_time,record.delivered])
	return "\n".join(lines)

func release_booked_bid() -> void:
	if not s.business.has("booked_bid"): return
	var offer: Dictionary=s.business.booked_bid
	var sector: int=s.business.sector
	var job=new_order(s.jobs.size(),0)
	job.merge({"name":str(offer.name)+" service batch","customer":offer.name,"sector":sector,"units":2,
		"due":shift_start()+int(offer.due),"price":offer.price,"payment_term":offer.term},true)
	if offer.get("revised",false): job.renegotiated=true
	if offer.has("credit"): job.breach_credit=int(offer.credit)
	QuoteModel.on_release(self,offer,job)
	s.jobs.append(job)
	s.business.erase("booked_bid")
	log_event("Released the "+str(offer.name)+" commitment to the order book.")

func set_product_plan(module: int, quantity: int, simplified: bool=false) -> String:
	if not is_business(): return "Open a campaign business to configure products."
	var sector: int=s.business.sector
	if not Catalog.compatible(sector,module,Catalog.chapter_steps(s)): return "This module is incompatible with the current sector."
	if quantity<1 or quantity>3: return "Choose 1–3 units per order."
	var previous: Dictionary=s.business.get("product_plan",{})
	var revision: int=previous.get("revision",0)
	if previous.get("module",-1)==module and previous.get("quantity",0)==quantity and previous.get("sector",-1)==sector and previous.get("simplified",false)==simplified:
		return "This product plan is already selected."
	if simplified:
		if not Catalog.SIMPLIFICATIONS.has(module): return "This product has no simpler design."
		# Engineering is paid once per design; string keys survive a JSON save round trip.
		var engineered: Dictionary=s.business.get("engineered",{})
		if not engineered.has(str(module)):
			var cost: int=Catalog.SIMPLIFICATIONS[module].cost
			if s.cash<cost: return "Insufficient cash for this change. Wait for customer payments or choose a cheaper option."
			spend(cost,"upkeep")
			engineered[str(module)]=true
			s.business.engineered=engineered
	s.business.product_plan={"sector":sector,"module":module,"quantity":quantity,"revision":revision+1}
	if simplified: s.business.product_plan.simplified=true
	var message: String="%s revision %d saved for the next shift." % [Catalog.MODULES[module].name,revision+1]
	var missing: Array[String]=product_plan_blockers()
	if not missing.is_empty(): message+=" Before it runs: "+" ".join(missing)
	return message

## What the saved product plan still needs: a working machine and a qualified person for each added stage.
func product_plan_blockers() -> Array[String]:
	var missing: Array[String]=[]
	var plan: Dictionary=s.get("business",{}).get("product_plan",{})
	if not plan.has("module"): return missing
	for kind in extra_stages(plan):
		if not s.stations.any(func(station): return int(station.kind)==kind and not station.get("broken",false)):
			missing.append("Install a %s station." % TYPES[kind])
		if not s.workers.any(func(worker): return kind in worker.skills and not worker.has("departed")):
			missing.append("Qualify someone for %s." % TYPES[kind])
	return missing

## The stages the planned product runs through: the player's drawn route (#989), or the catalogue's.
func product_route(sector: int, module: int, simplified: bool) -> Array:
	var drawn: Array=Catalog.drawn_steps(s,sector,module,simplified,TYPES)
	return drawn if not drawn.is_empty() else Catalog.route_for(sector,module,simplified,Catalog.chapter_steps(s))

func extra_stages(plan: Dictionary) -> Array:
	var stages: Array=[]
	for kind in product_route(int(plan.get("sector",0)),int(plan.module),plan.get("simplified",false)):
		if kind>=CORE_STAGES and kind not in stages: stages.append(kind)
	return stages

func configure_product(job: Dictionary, plan: Dictionary=s.business.product_plan) -> void:
	var use_plan: bool=plan.sector==job.sector
	var module: int=plan.module if use_plan else 0
	var quantity: int=plan.quantity if use_plan else 1
	job.product={"catalog_version":Catalog.VERSION,"module":module,"quantity":quantity,"revision":plan.revision}
	job.bom=Catalog.bill(job.sector,module,quantity,job.units)
	var simplified: bool=use_plan and plan.get("simplified",false)
	if simplified: job.product.simplified=true
	job.route=product_route(job.sector,module,simplified)
	if use_plan and not Catalog.drawn_steps(s,job.sector,module,simplified,TYPES).is_empty(): job.product.drawn=true
	job.route_index=0
	job.stage=job.route[0]
	if module>0:
		job.name+=" · "+Catalog.MODULES[module].name
		job.price+=Catalog.MODULES[module].premium
		if simplified: job.price-=Catalog.SIMPLIFICATIONS[module].penalty
	job.price*=quantity
	if quantity>1: job.name+=" ×%d" % quantity

## Steps taken on each tile, kept for the life of the site: the floor shows them as worn walking lines.
func tread(cell: Array) -> void:
	var steps: Dictionary=s.get_or_add("footfall",{})
	var tile: String="%d,%d" % [cell[0],cell[1]]
	steps[tile]=int(steps.get(tile,0))+1

func advance_operation(job: Dictionary) -> void:
	var module: int=job.get("product",{}).get("module",0)
	var components: Array=Catalog.MODULES[module].get("components",[]) if module>=0 and module<Catalog.MODULES.size() else []
	var step: int=job.get("route_index",0)
	if not components.is_empty() and step in [1,3]:
		trace_order(job,"%s subassembly completed." % components[step/2])
	elif not components.is_empty() and step==4:
		trace_order(job,"Frame and controls joined for final inspection.")
	if not job.has("route"):
		job.stage=job.stage+1 if job.stage<CORE_STAGES-1 else DONE_STAGE
		return
	job.route_index+=1
	job.stage=job.route[job.route_index] if job.route_index<job.route.size() else TYPES.size()

func start_rework(job: Dictionary) -> void:
	job.stage=ASSEMBLY
	if job.has("route"):
		job.route_index=job.route.rfind(ASSEMBLY,maxi(0,int(job.route_index)-1)) # the last Assembly before the check that failed it
		if int(job.route_index)<0: job.route_index=job.route.rfind(ASSEMBLY) # stopped at a gate before its first Assembly

func order_bill(job: Dictionary) -> Array:
	if job.has("bom"): return job.bom
	var units=[0,0,0]
	units[material_kind(job)]=job.get("units",2)
	return units

func held_material_lots(job: Dictionary) -> Array[int]:
	var result: Array[int]=[]
	var lots: Array=s.get("supply",{}).get("lots",[])
	for allocation in job.get("material_lots",[]):
		var held_id: int=held_lot_ancestor(lots[allocation.id])
		if held_id>=0 and held_id not in result: result.append(held_id)
	if not OrderStatus.is_unreleased(job):
		for child in job.get("components",[]):
			for lot_id in held_material_lots(s.jobs[child]):
				if lot_id not in result: result.append(lot_id)
	return result

func remake_held_batch(id: int) -> String:
	if id<0 or id>=s.jobs.size(): return "Select a recorded order."
	var job: Dictionary=s.jobs[id]
	if not job.get("partial_departures",[]).is_empty(): return "Some packages have already left. Resolve the shipped units before remaking the batch."
	if not OrderStatus.is_resting(job) or held_material_lots(job).is_empty():
		return "Remake requires a held batch at a production stopping point."
	if job.has("components"): return "This assembly includes issued components. Keep it on hold until its linked lots are reviewed."
	write_off_order_cost(job)
	var scrapped: Array=job.get("discarded_batches",[])
	if job.has("outbound_cart_progress"): Shipping.release_load_operator(self,job)
	scrapped.append({"minute":s.minute,"allocations":job.material_lots})
	job.discarded_batches=scrapped
	for station in s.stations:
		if station.get("blocked_job",-1)==id: station.erase("blocked_job")
	for key in ["material_lots","warehouse_pickups","warehouse_next","packing_ready_at","packed_at","carrier_loading","outbound_cart_progress","outbound_cart_empty","outbound_unit","output_slot","automated_this_step","inspected_at","outbound_handed","setup_checked","worn_tooling","reworked","fit_failure_cause","gate_defect","drift_defect"]:
		job.erase(key)
	var entry=receiving_cell()
	job.cell=[entry.x,entry.y]
	job.status="Backlog"
	job.started=-1
	if job.has("route"): job.route_index=0
	job.stage=job.route[0] if job.has("route") else 0
	trace_order(job,"Held batch scrapped. Replacement requires a fresh material issue; customer due time unchanged.")
	log_event("Order %02d needs a replacement batch." % (id+1))
	return "Held batch scrapped. Its replacement will use available material."

func set_material_lot_hold(id: int, held: bool) -> String:
	var lots: Array=s.get("supply",{}).get("lots",[])
	if id<0 or id>=lots.size(): return "Select a recorded lot."
	if lots[id].get("held",false)==held: return "Lot status is unchanged."
	if not held and lots[id].get("simulated_sample_failed",false):
		return "A simulated check found an out-of-tolerance unit. Scrap unissued stock and remake affected batches."
	var review: Dictionary=lots[id].get("sample_review",{})
	if not held and lots[id].get("inspection_required",false) and review.is_empty():
		return "Record an incoming inspection before releasing this lot."
	if not held and not review.is_empty() and review.failures>0:
		return "The recorded sample failed. Keep this lot on hold until a follow-up sample passes."
	lots[id].held=held
	var change="placed on hold" if held else "released by the owner"
	for order in orders_for_material_lot(id):
		trace_order(s.jobs[order],"Material lot %d %s." % [id+1,change])
	log_event("Material lot %d %s." % [id+1,change])
	return "Lot %d %s. %d linked orders." % [id+1,change,orders_for_material_lot(id).size()]

func record_lot_sample(id: int, checked: int, failures: int, evidence: String) -> String:
	var lots: Array=s.get("supply",{}).get("lots",[])
	if id<0 or id>=lots.size(): return "Select a recorded lot."
	var lot: Dictionary=lots[id]
	if not lot.get("held",false): return "Place the lot on hold before recording a sample."
	if checked<1 or checked>lot.received-lot.get("scrapped",0) or failures<0 or failures>checked:
		return "Enter a valid sample size and failure count."
	evidence=evidence.strip_edges()
	if evidence.is_empty() or evidence.length()>160: return "Record what was checked in 1–160 characters."
	var previous: Dictionary=lot.get("sample_review",{})
	var follow_up: bool=not previous.is_empty() and previous.failures>0
	lot.sample_review={"checked":checked,"failures":failures,"evidence":evidence,"minute":s.minute}
	var detail="Lot %d %s: %d of %d failed. %s" % [
		id+1,"follow-up" if follow_up else "sample",failures,checked,evidence]
	log_event(detail)
	for order in orders_for_material_lot(id):
		trace_order(s.jobs[order],detail)
	return detail

func supports_lot_follow_up() -> bool:
	return is_campaign()

func record_lot_corrective_action(id: int, note: String, review: bool=false, effective: bool=false, owner: String="", measure: String="") -> String:
	var lot=follow_up_lot(id)
	if lot is String: return lot
	var error=LotCorrectiveAction.review(lot,note,effective,s.minute) if review else LotCorrectiveAction.start(lot,note,s.minute,next_shift_start(),owner,measure)
	if not error.is_empty(): return error
	var result="Corrective action opened for lot %d." % (id+1)
	if review: result="Lot %d corrective action %s." % [id+1,"verified" if effective else "needs further work"]
	return trace_lot(id,result)

## PX-076: change who owns an open action and how its effect will be measured.
func assign_lot_corrective_action(id: int, owner: String, measure: String) -> String:
	var lot=follow_up_lot(id)
	if lot is String: return lot
	var error: String=LotCorrectiveAction.assign(lot,owner,measure)
	if not error.is_empty(): return error
	return trace_lot(id,"Lot %d corrective action owned by %s; measure: %s." % [id+1,owner.strip_edges(),measure.strip_edges()])

## PX-076: later evidence reopens a verified action; it is reviewed again from the next shift.
func reopen_lot_corrective_action(id: int, evidence: String) -> String:
	var lot=follow_up_lot(id)
	if lot is String: return lot
	var error: String=LotCorrectiveAction.reopen(lot,evidence,s.minute,next_shift_start())
	if not error.is_empty(): return error
	return trace_lot(id,"Lot %d corrective action reopened: %s" % [id+1,evidence.strip_edges()])

func next_shift_start() -> int:
	return maxi(s.minute+1,shift_start()+SHIFT_LENGTH)

## The lot a follow-up action applies to, or the reason there is none.
func follow_up_lot(id: int):
	if not supports_lot_follow_up(): return "Cross-shift corrective actions are available in Campaign."
	var lots: Array=s.get("supply",{}).get("lots",[])
	if id<0 or id>=lots.size(): return "Select a recorded lot."
	return lots[id]

func trace_lot(id: int, result: String) -> String:
	log_event(result)
	for order in orders_for_material_lot(id): trace_order(s.jobs[order],result)
	return result

## PX-011 (sweep): the commitment an authored scenario designated, while that order is open; -1 otherwise.
func authored_commitment() -> int:
	var record=s.get("workplace",{}).get("commitment",{})
	if not record is Dictionary or not record.has("job"): return -1
	var id: int=int(record.job)
	if id<0 or id>=s.jobs.size() or s.jobs[id].status in ["Delivered","Consumed"]: return -1
	return id

func simulate_lot_sample(id: int, checked: int) -> String:
	var lots: Array=s.get("supply",{}).get("lots",[])
	if id<0 or id>=lots.size(): return "Select a recorded lot."
	var lot: Dictionary=lots[id]
	if not lot.has("inspection_seed"): return "No simulated measurements are defined for this lot."
	if not lot.get("held",false) or checked<1 or checked>lot.remaining:
		return "Hold the lot and choose a sample no larger than the unissued stock."
	var offset: int=lot.get("sample_cursor",0)
	if offset+checked>lot.remaining: return "All available units have been sampled."
	var failures=0
	for unit in range(offset,offset+checked):
		var reading: int=posmod(lot.inspection_seed*31+unit*37,101)-50
		if absi(reading)>lot.inspection_tolerance: failures+=1
	var detail=record_lot_sample(id,checked,failures,"Simulated dimensional check. Tolerance ±%d µm." % lot.inspection_tolerance)
	lot.sample_cursor=offset+checked
	if failures>0: lot.simulated_sample_failed=true
	return detail

func valid_lot_sample(review, received: int) -> bool:
	if not review is Dictionary: return false
	if review.is_empty(): return true
	var checked=review.get("checked")
	var failures=review.get("failures")
	var minute=review.get("minute")
	var evidence=review.get("evidence")
	return checked is int and checked>=1 and checked<=received and failures is int and failures>=0 and failures<=checked \
		and minute is int and minute>=0 and minute<=s.minute and evidence is String and not evidence.strip_edges().is_empty() and evidence.length()<=160

## Writes the lot's remaining carrying value off to the materials expense.
func write_off_lot_value(lot: Dictionary, cents: int) -> void:
	if not lot.has("value_cents"): return
	lot.value_cents=int(lot.value_cents)-cents
	if cents!=0: Ledger.move(self,cents/100.0,"materials","raw_inventory","scrap","lot:%d:" % int(lot.id))

func scrap_held_stock(id: int) -> String:
	var lots: Array=s.get("supply",{}).get("lots",[])
	if id<0 or id>=lots.size(): return "Select a recorded lot."
	var lot: Dictionary=lots[id]
	if not lot.get("held",false) or lot.remaining<=0: return "Only remaining stock on hold can be scrapped."
	if s.supply.get("warehouse",{}).get("move",{}).get("lot",-1)==id: return "Wait for the warehouse transfer to finish before scrapping."
	var units: int=lot.remaining
	lot.scrapped=int(lot.get("scrapped",0))+units
	lot.remaining=0
	write_off_lot_value(lot,int(lot.get("value_cents",0)))
	s.supply.stock[lot.kind]-=units
	var message="Scrapped %d unissued units from lot %d. Standard material value: %s." % [units,id+1,dollars(units*MATERIAL_PRICES[lot.kind])]
	log_event(message)
	return message

func supplier_return_quote(id: int) -> int:
	var lots: Array=s.get("supply",{}).get("lots",[])
	if id<0 or id>=lots.size(): return -1
	var lot: Dictionary=lots[id]
	if not lot.get("held",false) or not lot.has("return_credit") or lot.remaining<=0: return -1
	return prorated_supplier_credit(lot,lot.remaining)

func prorated_supplier_credit(lot: Dictionary, units: int) -> int:
	return int(float(lot.return_credit)*units/int(lot.get("return_basis_units",lot.received)))

func return_held_stock(id: int) -> String:
	if shift_ended(): return "Start an open shift to return material."
	var credit: int=supplier_return_quote(id)
	if credit<0: return "Choose held, unissued stock with supplier return terms."
	if s.supply.get("warehouse",{}).get("move",{}).get("lot",-1)==id:
		return "Wait for the warehouse transfer to finish before returning stock."
	var lot: Dictionary=s.supply.lots[id]
	var units: int=lot.remaining
	lot.returned=units
	lot.returned_at=s.minute
	lot.credited=credit
	lot.remaining=0
	s.supply.stock[lot.kind]-=units
	if lot.has("value_cents"):
		# The credit comes off raw_inventory; any value above the credit is a loss.
		if s.has("finance"): s.finance.expenses-=credit
		Ledger.move(self,-credit,"raw_inventory","cash","buy","lot:%d:" % int(lot.id))
		write_off_lot_value(lot,int(lot.value_cents)-credit*100)
		lot.value_cents=0
	else: spend(-credit)
	var result="Returned %d units from lot %d to %s. Supplier credit: %s." % [units,id+1,lot.supplier,dollars(credit)]
	log_event(result)
	for order in orders_for_material_lot(id): trace_order(s.jobs[order],result)
	return result

func material_shortage(job: Dictionary) -> String:
	var item_inventory=ItemInventory
	if item_inventory.enabled(s,job): return item_inventory.quote(s,job).get("short","")
	var bill=order_bill(job)
	for kind in bill.size():
		if bill[kind]>0 and usable_stock(kind)+SiteStock.own(self,kind)<bill[kind]: return MATERIALS[kind]
	return ""

func usable_stock(kind: int) -> int:
	var available: int=s.supply.stock[kind]
	for lot in s.supply.get("lots",[]):
		if lot.remaining>0 and lot.kind==kind and not lot_can_issue(lot): available-=lot.remaining
	return available

func lot_can_issue(lot: Dictionary) -> bool:
	if held_lot_ancestor(lot)>=0: return false
	var warehouse: Dictionary=s.supply.get("warehouse",{})
	return warehouse.is_empty() or (lot.location>=0 and warehouse.move.get("lot",-1)!=lot.id)

func held_lot_ancestor(lot: Dictionary) -> int:
	while not lot.get("held",false):
		if not lot.has("split_from"): return -1
		lot=s.supply.lots[lot.split_from]
	return lot.id

func warehouse_location_cell(location: int) -> Vector2i:
	return receiving_cell() if location<0 else cell_vec(s.supply.warehouse.locations[location].cell)

func warehouse_location_name(location: int) -> String:
	return "Receiving" if location<0 else s.supply.warehouse.locations[location].name

func warehouse_capacity(location: int) -> int:
	var warehouse: Dictionary=s.supply.warehouse
	return warehouse.intake_capacity if location<0 else warehouse.locations[location].capacity

func warehouse_load(location: int) -> int:
	var units: int=0
	for lot in s.supply.lots:
		if lot.location==location: units+=lot.remaining
	if location>=0:
		for job in live_jobs(): # #1034: drawn every frame; a settled order holds no warehouse stock
			units+=Warehouse.reserved_at(job,location)
	return units

func warehouse_free_space(location: int) -> int:
	var transfer: Dictionary=s.supply.warehouse.move
	var reserved: int=transfer.units if transfer.get("to",-2)==location else 0
	return warehouse_capacity(location)-warehouse_load(location)-reserved

func move_stock_lot(id: int, destination: int, units: int=-1) -> String:
	var warehouse: Dictionary=s.get("supply",{}).get("warehouse",{})
	if warehouse.is_empty(): return "This site has no warehouse."
	if shift_ended(): return "Start a new shift before moving stock."
	if not warehouse.move.is_empty(): return "Wait for the current stock transfer to finish."
	if id<0 or id>=s.supply.lots.size() or destination<-1 or destination>=warehouse.locations.size():
		return "Choose a valid lot and destination."
	var lot: Dictionary=s.supply.lots[id]
	if lot.remaining<=0 or lot.location==destination: return "Choose a different location for stock with units remaining."
	if units==-1: units=lot.remaining
	if units<1 or units>lot.remaining: return "Choose a quantity between 1 and %d units." % lot.remaining
	if units<lot.remaining and held_lot_ancestor(lot)>=0:
		return "Move the whole held lot, or resolve its hold before splitting it."
	if warehouse_free_space(destination)<units:
		return "%s does not have room for %d units." % [warehouse_location_name(destination),units]
	var path: Array=operational_path(warehouse_location_cell(lot.location),warehouse_location_cell(destination))
	if path.is_empty(): return "There is no path to that stock location. Clear a walkway to it first."
	var ready: int=s.minute+warehouse.transfer_minutes+path.size()
	warehouse.move={"lot":id,"from":lot.location,"to":destination,"ready_at":ready,"units":units}
	var result="Moving lot %d to %s · ready at minute %d." % [id+1,warehouse_location_name(destination),ready]
	if units<lot.remaining:
		result="Moving lot %d · %d units to %s · ready at minute %d." % [id+1,units,warehouse_location_name(destination),ready]
	log_event(result)
	return result

func advance_stock_transfer() -> void:
	var warehouse: Dictionary=s.supply.get("warehouse",{})
	var transfer: Dictionary=warehouse.get("move",{})
	if transfer.is_empty(): return
	var source: Dictionary=s.supply.lots[transfer.lot]
	if transfer.units<source.remaining and held_lot_ancestor(source)>=0:
		warehouse.move={}
		log_event("Partial move of lot %d cancelled after a quality hold." % (source.id+1))
		return
	var restrictions=SafetyIncidents.restricted_tiles(s)
	if not restrictions.is_empty() and operational_path(warehouse_location_cell(transfer.from),warehouse_location_cell(transfer.to)).is_empty():
		transfer.ready_at+=1
		return
	if transfer.ready_at>s.minute: return
	if transfer.units==source.remaining:
		source.location=transfer.to
		log_event("Lot %d put away in %s." % [source.id+1,warehouse_location_name(transfer.to)])
	else:
		var portion: Dictionary={"id":s.supply.lots.size(),"kind":source.kind,"received":transfer.units,
			"remaining":transfer.units,"supplier":source.supplier,"minute":source.minute,"location":transfer.to,
			"split_from":source.id,"split_at":s.minute}
		if source.has("value_cents"):
			portion.value_cents=int(source.value_cents)*transfer.units/source.remaining
			source.value_cents-=portion.value_cents
		if source.has("return_credit"):
			portion.return_credit=source.return_credit
			portion.return_basis_units=source.get("return_basis_units",source.received)
		source.remaining-=transfer.units
		source.split_out=int(source.get("split_out",0))+transfer.units
		s.supply.lots.append(portion)
		log_event("Split lot %d: %d units put away as lot %d in %s." % [
			source.id+1,transfer.units,portion.id+1,warehouse_location_name(transfer.to)])
	warehouse.move={}

func shift_start() -> int:
	return s.business.get("shift_start",0) if s.has("business") else 0

func shift_limit() -> int:
	return maxi(shift_start()+int(s.get("workplace",{}).get("run_minutes",SHIFT_LENGTH)),int(s.get("business",{}).get("night",{}).get("until",0)))

## HF-18 (#28): after a finished shift the owner leaves the floor to the appointed leads and their backups until
## 08:00. It is the same shift on the same clock, so cash, custody, assignments and lead budgets carry over midnight.
## Everyone else finishes the job in hand and goes home.
func start_night() -> String:
	if not is_campaign() or s.get("friday",false): return "Unattended nights are part of the campaign."
	if not shift_ended(): return "Finish the current shift first."
	if s.business.has("night"): return "This shift has already had its night run. Advance to the next shift."
	if open_orders()==0: return "No order is open to work on overnight."
	ShiftIntent.resume(self)
	if Delegation.acting(self,"floor").is_empty() and Delegation.acting(self,"gm").is_empty():
		ShiftIntent.end(self)
		return "Appoint a floor lead or general manager on the People desk before leaving the floor."
	var crew: Array=[]
	for entry in s[Delegation.KEY].roles.values():
		for index in [int(entry.holder),int(entry.backup)]:
			if index not in crew: crew.append(index)
	var morning: int=(s.minute+OPENING_CLOCK_MINUTE)/MINUTES_PER_DAY*MINUTES_PER_DAY
	if morning<=s.minute: morning+=MINUTES_PER_DAY
	s.business.night={"from":s.minute,"until":morning,"crew":crew}
	for index in s.workers.size():
		if index in crew or s.workers[index].has("departed"): continue
		s.workers[index].night_off=true
		log_event("%s goes home for the night after the job in hand." % s.workers[index].name)
	for site in SiteMarket.data(s).get("parked",{}).values(): for worker in site.floor.workers: if not worker.has("departed"): worker.night_off=true # nobody leads a night there
	log_event("The floor runs unattended until the morning.")
	return ""

func night_over() -> bool:
	return s.get("business",{}).has("night") and s.minute>=int(s.business.night.until)

func gone_home(worker: Dictionary) -> bool:
	return worker.get("night_off",false) and int(worker.get("job",-1))<0

## The wall clock at a minute of the game, "10:30": the one way a promise's time is written (G-037).
static func clock_at(at_minute: int) -> String:
	var time: int=posmod(at_minute+OPENING_CLOCK_MINUTE,MINUTES_PER_DAY)
	return "%02d:%02d" % [time/60,time%60]

func calendar_snapshot() -> Dictionary:
	var clock: int=s.minute+OPENING_CLOCK_MINUTE
	var day: int=floori(float(clock)/MINUTES_PER_DAY)
	var time: int=clock%MINUTES_PER_DAY
	return {"day":day+1,"weekday":WEEKDAYS[day%7],"weekend":day%7>=5,
		"hour":floori(float(time)/60),"minute":time%60}

func open_orders() -> int:
	var count: int=0
	# #1034: stays a whole-history scan; live_jobs() caches the settled prefix, and a reopened order would be missed.
	for job in s.jobs:
		if not job.has("component_for") and job.status!="Delivered": count+=1
	return count

func begin_shift_finances() -> void:
	if not s.has("finance"): return
	s.finance.shift={"cash_open":s.cash,"collected_open":s.finance.collected,"spent_open":s.finance.expenses,"funding_open":s.finance.get("recovery_funding",0),"labor":0.0,"upkeep":0.0,"materials_delivered":0}
	if s.has(SmallBets.KEY): SmallBets.open_date(self) # #1588: after the opening figures, so the money counts for the new shift

func shift_finances() -> Dictionary:
	if not s.has("finance") or not s.finance.has("shift"): return {}
	var ledger: Dictionary=s.finance.shift
	return {"invoiced":s.earned,"materials":ledger.materials_delivered,"labor":ledger.labor,"upkeep":ledger.upkeep,
		"carrying":ledger.get("carrying",0),"site_items":ledger.get("site_items",0),
		"operating_result":s.earned-ledger.materials_delivered-ledger.labor-ledger.upkeep-ledger.get("carrying",0),
		"collections":s.finance.collected-ledger.collected_open,"spending":s.finance.expenses-ledger.spent_open,
		"funding":s.finance.get("recovery_funding",0)-ledger.get("funding_open",0),
		"cash_change":s.cash-ledger.cash_open}

func cash_outlook() -> Dictionary:
	return CashOutlook.project(self)

func wage_per_minute(at_minute: int=-1) -> float:
	var wages: float=0.0
	for worker in s.workers:
		if worker.has("departed") or gone_home(worker) or window_active(worker.get("personal_leave",[]),at_minute): continue
		if worker.has("temporary") and not window_active(worker.availability,at_minute): continue # paid only for the shift it covers
		if (not worker.has("weekly_availability") or roster_window_active(worker,at_minute)) and not unpaid_calendar_break_active(worker,at_minute):
			wages+=worker_wage(worker)
	return wages

func worker_wage(worker: Dictionary) -> float:
	var wage: float=float(worker.get("wage",0.0 if s.get("workplace",{}).get("custom_roster",false) else 0.5))
	return wage if worker.has("temporary") or PayPlan.percent(self)==100 else wage*PayPlan.percent(self)/100.0 # somebody hired for one shift has an own price

## #168: the wage of every worker who processed an order during `minute`; it is capitalised to work in progress.
## Station processing and routed-task minutes count; external changeover preparation stays in wages.
func direct_wage_at(minute: int) -> float:
	var wages: float=0.0
	for worker in s.workers:
		if int(worker.get("direct_paid",-1))==minute: wages+=worker_wage(worker)
	return wages

func finance_summary() -> String:
	if not s.has("finance"): return ""
	var finished_goods: int=0
	var in_transit: int=0
	for job in s.jobs:
		if job.status=="Ready to dispatch": finished_goods+=1
		elif job.status=="In transit": in_transit+=1
	var returned: int=s.jobs.filter(func(job): return job.get("returned_at",-1)>=shift_start()).size()
	var summary="%d ready to dispatch · %d in transit · $%d receivable" % [finished_goods,in_transit,s.finance.receivables]
	if returned>0: summary+=" · %d customer returns this shift" % returned
	var ledger=shift_finances()
	if ledger.is_empty(): return summary+"\n$%d invoiced this shift · $%d collected to date" % [s.earned,s.finance.collected]
	return summary+"\nShift: $%d invoiced · $%d materials · $%d wages · $%d upkeep\nEstimated operating result $%+d · Cash movement $%+d\nCash: $%d collected · $%d net spending · $%+d funding" % [
		ledger.invoiced,ledger.materials,ledger.labor,ledger.upkeep,ledger.operating_result,ledger.cash_change,ledger.collections,ledger.spending,ledger.funding]

func spend(amount: float, category: String="") -> void:
	Ledger.move(self,amount,Ledger.SPEND_ACCOUNT.get(category,"upkeep"),"cash","spend")
	if s.has("finance"): s.finance.expenses+=amount
	if category=="direct_labor": category="labor"
	if s.has("finance") and s.finance.has("shift") and category in ["labor","upkeep","carrying","site_items"]:
		s.finance.shift[category]=s.finance.shift.get(category,0)+amount

## The outside-processing fee, posted once at dispatch (the ledger refuses a repeated ref).
func post_outside_fee(fee_cents: int, task_id: int) -> void:
	Ledger.move(self,fee_cents/100.0,"materials","cash","outside_fee","outside:%d" % task_id)
	if s.has("finance"): s.finance.expenses+=fee_cents/100.0

## Spending that is capitalised: it posts at once (no accrual lag), so the asset account never trails the work using it.
func spend_to(amount: int, account: String, ref: String="") -> void:
	if s.has("finance"): s.finance.expenses+=amount
	Ledger.move(self,amount,account,"cash","buy",ref)

## Late payment: an invoice raised after the order's due minute bills this share of its price. Market orders
## (Market.RULES 2) and campaign orders (owner rule) use it; other modes bill in full. Invoices keep the percent they were raised at.
const MARKET_LATE_PERCENT=70

func payment_percent(job: Dictionary, minute: int) -> int:
	if minute<=int(job.due) or not (job.has("market") or is_campaign()): return 100
	return MARKET_LATE_PERCENT

## G-103: what asking the customer for a later date would give: {due, discount, customer} or {error}. Only for an order that
## is going to be late, once, and before its date: a promise already broken stays broken in every count.
func later_date(id: int) -> Dictionary:
	if not is_campaign() or id<0 or id>=s.jobs.size(): return {"error":"Dates are agreed with campaign customers."}
	var job: Dictionary=s.jobs[id]
	if job.has("component_for") or OrderStatus.is_finished(job) or job.status=="Scheduled" or not job.get("shipments",[]).is_empty(): return {"error":"This order has no date to move."}
	if Chapters.enabled(self):
		var current: Dictionary=s.business.chapters.current
		if id in [int(current.first_order),int(current.first_order)+1,int(current.get("regular",-1))]: return {"error":"The chapter depends on this date. The customer will not move it."}
	if str(job.get("customer","")).is_empty(): return {"error":"This order has no date to move."}
	if job.get("renegotiated",false): return {"error":"The customer has moved this date once and will not do it again."}
	if DateTalk.of(job).end=="broken": return {"error":"The customer broke off the talk about this date. The date stays."}
	if s.minute>=int(job.due): return {"error":"The promised time has passed. Deliver as soon as you can."}
	for row in DailyManagement.estimate(self):
		if int(row.id)!=id: continue
		if not row.late: return {"error":"This order is expected on time."}
		return {"due":ceili((int(row.finish)+15)/5.0)*5,"discount":roundi(int(job.price)*DailyManagement.RENEGOTIATE_PERCENT/100.0),"customer":str(job.customer)}
	return {"error":"This order has no date to move."}

func ask_later_date(id: int) -> String:
	var terms: Dictionary=later_date(id)
	if terms.has("error"): return terms.error
	var job: Dictionary=s.jobs[id]
	job.due=terms.due
	job.price-=terms.discount
	job.renegotiated=true
	var message: String="%s accepts a later date for order %02d, for %s less." % [terms.customer,id+1,dollars(terms.discount)]
	trace_order(job,message)
	log_event(message)
	return message

func deliver_order(job: Dictionary) -> void:
	# A delivered order is never delivered again, so a repeated call cannot invoice or count it twice.
	if job.status=="Delivered": return
	# Cost of sales is recognised once, at the delivery boundary, from whatever the order carries.
	recognise_sale(job)
	job.status="Delivered"
	job.finished=s.minute
	s.completed+=1
	var late: bool=s.minute>job.due
	if job.has("customer") and s.has("business"):
		var records: Dictionary=s.business.get("customer_delivery",{})
		var record: Dictionary=records.get(job.customer,{"on_time":0,"delivered":0})
		record.delivered+=1
		if not late: record.on_time+=1
		if job.get("renegotiated",false): record.revised=int(record.get("revised",0))+1
		records[job.customer]=record
		s.business.customer_delivery=records
	if late: s.late+=1
	if s.has("finance"):
		if s.finance.has("shift"):
			var bill: Array=order_bill(job)
			for kind in bill.size():
				s.finance.shift.materials_delivered+=bill[kind]*MATERIAL_PRICES[kind]
			for id in job.get("components",[]):
				var component_bill: Array=order_bill(s.jobs[id])
				for kind in component_bill.size():
					s.finance.shift.materials_delivered+=component_bill[kind]*MATERIAL_PRICES[kind]
		if job.has("shipments"):
			# A split order bills its unshipped remainder as one last shipment, never the whole price again.
			var left: int=int(job.ordered_units)-shipped_units(job)
			var n: int=job.shipments.size()
			while job.shipments.any(func(x): return x.id=="final-%d" % n): n+=1
			var final_id: String="final-%d" % n
			# The whole-order delivery is the remainder's evidence; it has no ledger shipment of its own.
			if left>0: add_shipment_invoice(job,final_id,left,int(job.ordered_units),job.ledger_item)
			# job.price was the contract price until now; the order's price is what its shipments billed.
			var billed: int=0
			for shipment in job.shipments: billed+=int(shipment.amount)
			job.price=billed
			s.earned+=job.price
			log_event("Order %02d delivered %s." % [job.id+1,"late" if late else "on time"])
			return
		var pct: int=payment_percent(job,s.minute)
		if pct<100: job.price=roundi(float(job.price)*pct/100.0)
		s.earned+=job.price
		job.payment_due=s.minute+int(job.get("payment_term",PAYMENT_TERM))
		Ledger.move(self,job.price,"receivables","revenue","invoice","order:%d" % job.id)
		s.finance.receivables+=job.price
		if pct<100: trace_order(job,"Delivered late. Invoiced %s at %s of its price, payable at %dm." % [dollars(job.price),"%d%%" % pct,job.payment_due])
		else: trace_order(job,"Delivered %s. Invoiced %s, payable at %dm." % ["late" if late else "on time",dollars(job.price),job.payment_due])
		log_event("Order %02d delivered %s." % [job.id+1,"late" if late else "on time"])
	else:
		var cash_pct: int=payment_percent(job,s.minute)
		if cash_pct<100: job.price=roundi(float(job.price)*cash_pct/100.0)
		s.earned+=job.price
		Ledger.move(self,job.price,"cash","revenue","sale","order:%d" % job.id)
		trace_order(job,"Shipped %s." % ("late" if late else "on time"))
		log_event("Order %02d shipped%s." % [job.id+1," late" if late else " on time"])

static func shipped_units(job: Dictionary) -> int:
	var total: int=0
	for shipment in job.get("shipments",[]): total+=int(shipment.units)
	return total

## Units of `item` the inventory ledger shipped as `shipment` that no order has invoiced yet; with `id`, only those that
## order may bill. Units shipped for a named order are that order's alone; other units belong to the first order that
## invoices the shipment (#21 Stage 51), so once invoiced none of them can bill another order.
func uninvoiced_shipped(shipment: String, item: String, id: int=-1) -> int:
	var billed: Array=s.jobs.filter(func(job): return job.get("ledger_item","")==item and job.get("shipments",[]).any(func(invoiced): return invoiced.id==shipment)).map(func(job): return int(job.id))
	var total: int=0
	for record in s.get(InventoryPolicy.KEY,{}).get("lots",[]):
		if record.state!="shipped" or record.shipment!=shipment or record.item!=item or record.has("replaces"): continue
		var owner: int=int(record.get("order",-1))
		# A packed lot without a floor order belongs to an order that only the outbound desk bills.
		if (owner<0 and record.has("load")) or (id>=0 and owner>=0 and owner!=id): continue
		if billed.is_empty() if owner<0 else owner not in billed: total+=int(record.quantity)
	return total

## Invoices one delivered ledger shipment of an order split into `ordered` units of `item`. Amounts are cumulative
## floors of the price, so a fully shipped order totals its price to the cent and is delivered. Refusals change nothing.
func invoice_shipment(id: int, shipment: String, units: int, ordered: int, item: String) -> String:
	if not s.has("finance") or id<0 or id>=s.jobs.size(): return "Select an order to invoice."
	var job: Dictionary=s.jobs[id]
	if job.has("payment_due") or job.status=="Delivered": return "Order %02d is already invoiced in full." % (id+1)
	var desk_order: Dictionary=LoadPlan.find(s.get(LoadPlan.KEY,{}).get("orders",[]),str(job.get("outbound_order",""))) if LoadPlan.from_stock(self,str(job.get("outbound_order",""))) else {}
	var expected: String=str(job.get("ledger_item",desk_order.get("item",item)))
	if item!=expected: return "Order %02d ships %s." % [id+1,expected]
	var lots: Array=s.get(InventoryPolicy.KEY,{}).get("lots",[]).filter(func(record): return record.state=="shipped" and record.shipment==shipment and record.item==item)
	if not lots.is_empty() and lots.all(func(record): return int(record.get("order",id))!=id): return "Shipment %s is for order %02d." % [shipment,int(lots[0].order)+1]
	# An order the outbound desk ships is billed for what a delivered truck's proof of delivery says, never earlier.
	if not desk_order.is_empty() and int(LoadPlan.find(s[LoadPlan.KEY].shipments,shipment).get("pod",{}).get("received",{}).get(desk_order.id,0))<units:
		return "Shipment %s has not been delivered for order %02d." % [shipment,id+1]
	if not Items.valid_id(shipment) or units<1 or uninvoiced_shipped(shipment,item,id)<units: return "Shipment %s has not shipped %d uninvoiced units of %s." % [shipment,units,item]
	return add_shipment_invoice(job,shipment,units,ordered,item)

func add_shipment_invoice(job: Dictionary, shipment: String, units: int, ordered: int, item: String) -> String:
	var before: int=shipped_units(job)
	if ordered<1 or ordered!=int(job.get("ordered_units",ordered)) or units<1 or before+units>ordered or job.get("shipments",[]).any(func(x): return x.id==shipment):
		return "A shipment invoices 1 to the order's unshipped units once."
	# job.price is still the contract price here: each shipment bills its share at the percent its own invoice date earns.
	var amount: int=int(job.price)*(before+units)/ordered-int(job.price)*before/ordered
	var pct: int=payment_percent(job,s.minute)
	if pct<100: amount=roundi(float(amount)*pct/100.0)
	job.ordered_units=ordered
	job.ledger_item=item
	job.shipments=job.get("shipments",[])+[{"id":shipment,"units":units,"amount":amount,"invoiced_at":s.minute,"payment_due":s.minute+int(job.get("payment_term",PAYMENT_TERM))}]
	Ledger.move(self,amount,"receivables","revenue","invoice","order:%d:%s" % [job.id,shipment])
	s.finance.receivables+=amount
	if pct<100: trace_order(job,"Shipment %s delivered: %d of %d units. Invoiced %s at %s of its price." % [shipment,units,ordered,dollars(amount),"%d%%" % pct])
	else: trace_order(job,"Shipment %s delivered: %d of %d units. Invoiced %s." % [shipment,units,ordered,dollars(amount)])
	# deliver_order sets Delivered first, so a remainder billed from inside it does not deliver twice.
	if before+units==ordered and job.status!="Delivered": deliver_order(job)
	return ""

## Credits the invoice of a ledger shipment for returned units at its unit price (ACC-3452); returns the dollars.
## An unpaid invoice shrinks; a paid one is refunded. A shipment not yet invoiced has nothing to credit.
## `order` is the order the returned lot was shipped for (-1: the only one that invoiced the shipment).
func credit_shipment_return(shipment_id: String, item: String, units: int, order: int=-1) -> int:
	for job in s.jobs:
		if job.get("ledger_item","")!=item or (order>=0 and int(job.id)!=order): continue
		for shipment in job.get("shipments",[]):
			if shipment.id!=shipment_id: continue
			var done: int=int(shipment.get("credited_units",0))
			var more: int=mini(units,int(shipment.units)-done)
			var value: int=int(shipment.get("value",shipment.amount))
			var credit: int=value*(done+more)/int(shipment.units)-value*done/int(shipment.units)
			if credit<=0: return 0
			shipment.value=value
			shipment.credited_units=done+more
			if shipment.has("paid_at"): spend(credit,"refund")
			else:
				shipment.amount=int(shipment.amount)-credit
				s.finance.receivables-=credit
				Ledger.move(self,credit,"revenue","receivables","return","order:%d:%s:%d" % [job.id,shipment.id,done+more])
			trace_order(job,"Return credit %s on shipment %s for %d units." % [dollars(credit),shipment.id,more])
			return credit
	return 0

func accept_customer_return(id: int) -> String:
	if not s.has("finance") or id<0 or id>=s.jobs.size(): return "Select a delivered order with an invoice."
	var job: Dictionary=s.jobs[id]
	if job.status!="Delivered" or not job.has("payment_due") or job.has("returned_at"):
		return "A return requires a delivered order with an invoice and can be accepted once."
	if job.has("replaced_by"): return "Order %02d is being replaced at no charge, so it cannot be refunded too." % (id+1)
	if job.has("outbound_order") and s.has(LoadPlan.KEY):
		var issue: String=LoadPlan.Returns.floor_return_issue(s[LoadPlan.KEY],job.outbound_order)
		if not issue.is_empty(): return issue
		LoadPlan.Returns.mark_floor_return(s[LoadPlan.KEY],job.outbound_order)
	job.returned_at=s.minute
	if job.has("paid_at"):
		spend(job.price,"refund")
		trace_order(job,"Customer return accepted. Refunded %s. Returned goods are written off." % dollars(job.price))
	else:
		var owed: int=LatePayers.owed(job)
		if owed<int(job.price): spend(int(job.price)-owed,"refund") # the instalments that had come in
		Ledger.move(self,owed,"revenue","receivables","return","order:%d" % job.id)
		s.finance.receivables-=owed
		trace_order(job,"Customer return accepted. Cancelled %s receivable. Returned goods are written off." % dollars(owed))
	log_event("Return accepted for order %02d." % (id+1))
	return "Return accepted. The delivery record and material trace are retained."

func advance_logistics() -> void:
	ServiceAgreement.pay_breaches(self)
	var next_job: Dictionary={}
	for job in live_jobs():
		if job.status=="In transit" and job.delivery_due<=s.minute:
			deliver_order(job)
		elif job.status=="Ready to dispatch" and SiteMarket.takes(s,job) and not job.has("outbound_handed") and held_material_lots(job).is_empty() and not PublicCrisis.dispatch_waits(s,job) and not CraneBay.waits(s,job) and (next_job.is_empty() or job.due<next_job.due):
			next_job=job
		if job.status=="Delivered" and job.has("payment_due") and not job.has("paid_at") and not job.has("returned_at") and job.payment_due<=s.minute and not LatePayers.holds(self,job):
			ForeignOrder.settle(self,job)
			var owed: int=LatePayers.owed(job)
			job.paid_at=s.minute
			s.finance.receivables-=owed
			s.finance.collected+=owed
			Ledger.move(self,owed,"cash","receivables","collect","order:%d" % job.id)
			trace_order(job,"Customer paid %s." % dollars(owed))
		for shipment in job.get("shipments",[]):
			if not shipment.has("paid_at") and int(shipment.payment_due)<=s.minute:
				shipment.paid_at=s.minute
				s.finance.receivables-=int(shipment.amount)
				s.finance.collected+=int(shipment.amount)
				Ledger.move(self,int(shipment.amount),"cash","receivables","collect","order:%d:%s" % [job.id,shipment.id])
				trace_order(job,"Customer paid %s for shipment %s." % [dollars(int(shipment.amount)),shipment.id])
				LoadPlan.collected(self,job,str(shipment.id))
	if s.has("shipping"):
		Shipping.advance(self)
	elif not next_job.is_empty() and s.finance.next_dispatch<=s.minute and not Maintenance.dispatch_blocked(self):
		var transfer: int=dispatch_order(next_job)
		var lift: int=CraneBay.lift_minutes(s,next_job)
		if transfer>=0 and lift>0:
			CraneBay.record(s).free_at=s.minute+transfer+lift
			s.finance.next_dispatch=s.minute+DISPATCH_INTERVAL # what needs no crane may pass
		elif transfer>=0: s.finance.next_dispatch=s.minute+transfer+DISPATCH_INTERVAL

func dispatch_order(job: Dictionary) -> int:
	var route: Array=[]
	if s.get("site",{}).has("dispatch"):
		route=path_between(cell_vec(job.cell),dispatch_cell())
		if route.is_empty() and cell_vec(job.cell)!=dispatch_cell(): return -1
	job.erase("output_slot")
	job.status="In transit"
	job.dispatched_at=s.minute
	PublicCrisis.write_slip(self,job)
	var transfer: int=0
	if s.get("site",{}).has("dispatch"):
		transfer=route.size()
		if transfer>0: job.dispatch_route=[job.cell.duplicate()]+route
		trace_order(job,"Internal dispatch transfer requires %dm." % transfer)
	var lift: int=CraneBay.lift_minutes(s,job)
	if lift>0:
		job.lift=lift
		trace_order(job,"Crane lift takes %dm." % lift)
	job.delivery_due=s.minute+transfer+lift+TRANSIT_TIME
	trace_order(job,"Dispatched. Delivery scheduled at %dm." % job.delivery_due)
	return transfer

func trace_order(job: Dictionary, detail: String) -> void:
	if not job.has("trace"): job.trace=[]
	job.trace.append("%dm   %s" % [s.minute,detail])
	ShiftEvents.append(s,detail,int(job.id))

func material_kind(job: Dictionary) -> int:
	return job.get("sector",0)

func material_quote(kind: int, supplier: int) -> int:
	var agreed: Dictionary=SupplierPerformance.agreed(self,supplier)
	return int(MATERIAL_PRICES[kind]*SUPPLY_LOT*int(agreed.get("percent",SUPPLIERS[supplier].percent))/100)

func supplier_lead(supplier: int) -> int:
	return int(SupplierPerformance.agreed(self,supplier).get("lead",SUPPLIERS[supplier].lead))+ShiftProblems.extra_lead(self,supplier)

## The supplier the player set for this material from the comparison; Standard until then.
func supplier_for(kind: int) -> int:
	return int(s.get("supply",{}).get("chosen",{}).get(str(kind),0))

func choose_supplier(kind: int, supplier: int) -> String:
	if not s.has("supply") or kind<0 or kind>=MATERIALS.size() or supplier<0 or supplier>=SUPPLIERS.size():
		return "Choose a valid material and supplier."
	var chosen: Dictionary=s.supply.get("chosen",{})
	chosen[str(kind)]=supplier
	s.supply.chosen=chosen
	var message: String="%s now supplies %s." % [SUPPLIERS[supplier].name,MATERIALS[kind]]
	log_event(message)
	return message

func buy_material(kind: int, supplier: int=-1) -> String:
	if supplier==-1: supplier=supplier_for(kind)
	if not s.has("supply") or kind<0 or kind>=MATERIALS.size() or supplier<0 or supplier>=SUPPLIERS.size():
		return "Choose a valid material and supplier."
	var terms: Dictionary=SUPPLIERS[supplier].merged({"lead":supplier_lead(supplier)},true)
	var cost: int=material_quote(kind,supplier)
	if s.cash<cost: return "Insufficient cash for this delivery. Wait for customer payments or choose a cheaper option."
	spend_to(cost,"raw_inventory","po:%d:" % int(s.supply.get("purchase_count",0)))
	s.supply.spend+=cost
	# MF-034 (sweep): log the purchase for observed supplier performance; a configured profile may
	# make it late or short in a reproducible way.
	s.supply.incoming.append(SupplierPerformance.place(self,{"kind":kind,"units":SUPPLY_LOT,"arrival":s.minute+terms.lead,"supplier":terms.name,"cost":cost,
		"return_credit":cost},terms.lead))
	SupplierPerformance.count_lot(self,terms.name)
	s.supply.incoming.sort_custom(func(a,b): return a.arrival<b.arrival)
	var message="%s: %d %s for %s. %s" % [terms.name,SUPPLY_LOT,MATERIALS[kind],dollars(cost),arrival_text(terms.lead)]
	log_event(message)
	return message

func receive_material() -> void:
	var incoming: Array=s.supply.incoming
	if s.supply.has("receiving"):
		var receiving: Dictionary=s.supply.receiving
		if receiving.dock.is_empty() and Receiving.approach_ready(self,receiving,incoming) and not incoming.is_empty() and incoming[0].arrival<=s.minute:
			var delivery: Dictionary=incoming.pop_front()
			SupplierPerformance.record(self,delivery,s.minute,0,0,0)
			if receiving.has("dock_skill"):
				delivery.unload_left=receiving.unload_minutes
				delivery.unloaded_at=-1
			else: delivery.unloaded_at=s.minute+receiving.unload_minutes
			receiving.dock=delivery
			var detail: String="Waiting for qualified unload crew." if receiving.has("dock_skill") else "Unload ready at %dm." % delivery.unloaded_at
			log_event("%s docked with %d %s. %s" % [delivery.supplier,delivery.units,MATERIALS[delivery.kind],detail])
		if receiving.has("dock_skill") and not receiving.dock.is_empty(): Receiving.advance_unload(self,receiving)
		return
	while not incoming.is_empty() and incoming[0].arrival<=s.minute:
		var delivery: Dictionary=incoming.pop_front()
		SupplierPerformance.record(self,delivery,s.minute,int(delivery.units),0,0)
		write_off_receipt_gap(delivery,[receive_stock(delivery,delivery.units,false)])
		log_event("%d %s received." % [delivery.units,MATERIALS[delivery.kind]])

func receive_stock(delivery: Dictionary, units: int, held: bool) -> int:
	if units==0: return -1
	ensure_material_lots()
	append_material_lot(delivery.kind,units,str(delivery.get("supplier","Unrecorded supplier")),s.minute)
	var lot: Dictionary=s.supply.lots[-1]
	if delivery.has("po"): lot.po=int(delivery.po)
	var return_credit: int=delivery.get("return_credit",0)
	if return_credit>0:
		lot.return_credit=int(float(return_credit)*units/delivery.units)
	if s.supply.has("warehouse"): lot.location=-1
	# #169 slice 1: a lot carries the cost paid for its units, in whole cents, so issue can move that value.
	if delivery.has("cost") and not delivery.has("sku"): lot.value_cents=int(delivery.cost)*100*units/int(delivery.get("expected_units",delivery.units))
	if held:
		lot.held=true
		if delivery.get("requires_inspection",false): lot.inspection_required=true
	s.supply.stock[delivery.kind]+=units
	s.supply.received[delivery.kind]+=units
	return lot.id

## #169: what was paid for a delivery but is in no lot (rejected or short units) is written off to materials expense.
## shortcut: no supplier-claim receivable exists, so the loss is taken at receipt; add a claim account when claims are modelled.
func write_off_receipt_gap(delivery: Dictionary, lot_ids: Array) -> void:
	if not delivery.has("cost") or delivery.has("sku"): return
	var gap: int=int(delivery.cost)*100
	for id in lot_ids:
		if id>=0: gap-=int(s.supply.lots[id].get("value_cents",0))
	if gap!=0: Ledger.move(self,gap/100.0,"materials","raw_inventory","scrap","po:%d:" % int(delivery.po) if delivery.has("po") else "")

func check_in_delivery(held: int, rejected: int) -> String:
	var receiving: Dictionary=s.get("supply",{}).get("receiving",{})
	var delivery: Dictionary=receiving.get("dock",{})
	if not Receiving.ready(delivery,s.minute): return "Wait for the load to finish unloading."
	if held<0 or rejected<0 or held+rejected>delivery.units: return "Held and rejected quantities must fit the unloaded quantity."
	var available: int=delivery.units-held-rejected
	if available>0 and delivery.get("requires_inspection",false): return "Hold or reject all units on a load that requires incoming inspection."
	if delivery.has("sku"):
		var sku_result: String=ItemInventory.check_in(self,delivery,held,rejected)
		if receiving.dock.is_empty(): Receiving.begin_yard_departure(receiving)
		return sku_result
	if s.supply.has("warehouse") and available+held>warehouse_free_space(-1):
		return "Receiving staging is full. Move a lot to a rack before checking in this load."
	SupplierPerformance.record(self,delivery,s.minute,available,held,rejected)
	var receipt: Dictionary=delivery.duplicate()
	receipt.checked_at=s.minute
	receipt.rejected=rejected
	receipt.available_lot=receive_stock(delivery,available,false)
	receipt.held_lot=receive_stock(delivery,held,true)
	write_off_receipt_gap(delivery,[receipt.available_lot,receipt.held_lot])
	receiving.receipts.append(receipt)
	receiving.dock={}
	Receiving.begin_yard_departure(receiving)
	var result="Checked in %d of %d expected %s: %d %s, %d held, %d rejected." % [
		delivery.units,delivery.get("expected_units",delivery.units),MATERIALS[delivery.kind],available,
		"awaiting putaway" if s.supply.has("warehouse") else "available",held,rejected]
	log_event(result)
	if available<int(delivery.get("expected_units",delivery.units)):
		var impact: Dictionary=receipt_schedule_impact(int(delivery.kind))
		receipt.schedule_impact=impact.affected.map(func(row): return int(row.job))
		for row in impact.affected:
			trace_order(s.jobs[int(row.job)],row.text)
		if not impact.affected.is_empty():
			var detail="Receipt shortfall moves %d order(s): %s" % [impact.affected.size(),impact.affected[0].text]
			log_event(detail)
	return result

## HF-09 (sweep): the downstream schedule effect of usable stock for one material. Walks open,
## not-yet-released (Backlog or Scheduled) orders in due order, consumes usable stock, and for each order that is no longer
## covered names the next incoming delivery that could cover it (or none) and whether its due time
## is now at risk. Read-only: check_in_delivery records the affected order ids on the receipt and
## traces each order.
func receipt_schedule_impact(kind: int) -> Dictionary:
	var remaining: int=usable_stock(kind) if s.has("supply") else 0
	var arrivals: Array=s.get("supply",{}).get("incoming",[]).filter(func(d): return int(d.kind)==kind)
	var arrival_index: int=0
	var pipeline: int=0
	var affected: Array=[]
	var open: Array=s.jobs.filter(func(job): return OrderStatus.is_unreleased(job))
	open.sort_custom(func(a,b): return a.due<b.due if a.due!=b.due else a.id<b.id)
	for job in open:
		var bill: Array=order_bill(job)
		if kind>=bill.size() or bill[kind]<=0: continue
		var need: int=bill[kind]
		if remaining>=need:
			remaining-=need
			continue
		var covered_at: int=-1
		while remaining+pipeline<need and arrival_index<arrivals.size():
			pipeline+=int(arrivals[arrival_index].units)
			covered_at=int(arrivals[arrival_index].arrival)
			arrival_index+=1
		if remaining+pipeline>=need:
			if covered_at<0 and arrival_index>0: covered_at=int(arrivals[arrival_index-1].arrival)
			var take: int=need-remaining
			remaining=0
			pipeline-=take
		else: covered_at=-1
		var at_risk: bool=covered_at<0 or covered_at>=int(job.due)
		var text: String
		if covered_at<0: text="#%02d %s has no %s until a new order is placed; due %dm at risk." % [int(job.id)+1,job.get("name","order"),MATERIALS[kind],int(job.due)]
		else: text="#%02d %s waits for %s arriving at %dm%s." % [int(job.id)+1,job.get("name","order"),MATERIALS[kind],covered_at,"; due %dm at risk" % int(job.due) if at_risk else ""]
		affected.append({"job":int(job.id),"due":int(job.due),"earliest_start":covered_at,"at_risk":at_risk,"text":text})
	return {"material":MATERIALS[kind],"usable":usable_stock(kind) if s.has("supply") else 0,"affected":affected}

func change_purchase_limit() -> String:
	if not s.has("business") or not s.has("supply"): return "Purchasing requires a business with inventory."
	if s.business.lead<0: return "Appoint a dispatch lead first."
	var current: int=s.business.get("purchase_limit",0)
	s.business.purchase_limit=LEAD_PURCHASE_LIMITS[(LEAD_PURCHASE_LIMITS.find(current)+1)%LEAD_PURCHASE_LIMITS.size()]
	return "Lead purchasing limit: %s per shift." % dollars(s.business.purchase_limit)

func lead_replenish() -> void:
	var business: Dictionary=s.business
	var limit: int=ShiftIntent.cap(self,int(business.get("purchase_limit",0)))
	if limit==0 or business.lead<0 or release_paused(): return
	var delegate: int=business.lead
	if not delegation_available(s.workers[delegate]): delegate=business.get("purchasing_backup",-1)
	if delegate<0 or not delegation_available(s.workers[delegate]): return
	var lead: Dictionary=s.workers[delegate]
	var remaining: int=limit-int(business.get("lead_spend",0))
	var available: Array=s.supply.stock.duplicate()
	for kind in available.size(): available[kind]=usable_stock(kind)
	if s.supply.has("warehouse"):
		for lot in s.supply.lots:
			if held_lot_ancestor(lot)<0 and not lot_can_issue(lot): available[lot.kind]+=lot.remaining
	for delivery in s.supply.incoming:
		if not delivery.get("requires_inspection",false): available[delivery.kind]+=delivery.units
	var dock: Dictionary=s.supply.get("receiving",{}).get("dock",{})
	if not dock.is_empty() and not dock.get("requires_inspection",false):
		available[dock.kind]+=dock.units
	for job in live_jobs():
		if job.status!="Backlog": continue
		var bill: Array=order_bill(job)
		for kind in bill.size():
			if bill[kind]<=0: continue
			var cost: int=material_quote(kind,supplier_for(kind))
			if available[kind]<bill[kind] and cost<=remaining and cost<=s.cash and ShiftIntent.asks(self,"buy"): ShiftIntent.ask(self,kind)
			elif available[kind]<bill[kind] and cost<=remaining and cost<=s.cash:
				var rooms=PlannerRooms
				if lead.job>=0 and rooms.has_office(s): return
				if not rooms.advance_office(self,lead): return
				buy_material(kind)
				business.lead_spend=int(business.get("lead_spend",0))+cost
				business.lead_decision="%s ordered %s for %s to cover booked work." % [lead.name,MATERIALS[kind],dollars(cost)]
				if delegate!=business.lead:
					business.lead_decision+=" Purchasing backup for %s." % s.workers[business.lead].name
				log_event(business.lead_decision)
				return
			available[kind]-=bill[kind]

func delegation_available(worker: Dictionary) -> bool:
	return not routed_worker_reserved(worker) and worker.task not in ["Dock duty","Inbound dock duty","Equipment duty"] and worker.training==0 and worker.get("break_until",0)<=s.minute and worker.get("trial_absence_until",0)<=s.minute and within_worker_calendar(worker)

func set_purchasing_backup(index: int) -> String:
	var business: Dictionary=s.get("business",{})
	if business.is_empty() or business.lead<0: return "Appoint a dispatch lead first."
	if index<-1 or index>=s.workers.size() or index==business.lead:
		return "Choose a different person as purchasing backup."
	business.purchasing_backup=index
	var result="Purchasing backup: "+(s.workers[index].name if index>=0 else "None")+"."
	log_event(result)
	return result

func material_ready(job: Dictionary) -> bool:
	if not s.has("supply"): return s.cash>=job.material
	return material_shortage(job).is_empty()

func issue_material(job: Dictionary) -> void:
	var item_inventory=ItemInventory
	if item_inventory.enabled(s,job):
		item_inventory.issue(self,job)
		return
	if not s.has("supply"):
		# No supply chain: the material is bought as it is issued, straight into the order's work in progress.
		var paid: int=int(job.material)
		spend_to(paid,"wip","order:%d:" % int(job.id))
		job.cost_cents=int(job.get("cost_cents",0))+paid*100
		job.material_cents=int(job.get("material_cents",0))+paid*100
		return
	ensure_material_lots()
	var bill=order_bill(job)
	SiteStock.draw_own(self,bill)
	for kind in bill.size():
		var units: int=bill[kind]
		if units==0: continue
		allocate_material_lots(job,kind,units)
		s.supply.stock[kind]-=units
		s.supply.used[kind]+=units
		trace_order(job,"%d %s issued from inventory." % [units,MATERIALS[kind]])
	if s.supply.has("warehouse") and not job.get("material_lots",[]).is_empty():
		var pickups: Array=[]
		for allocation in job.material_lots:
			if allocation.source_location not in pickups: pickups.append(allocation.source_location)
		job.warehouse_pickups=pickups
		job.warehouse_next=0
		job.cell=s.supply.warehouse.locations[pickups[0]].cell.duplicate()
		trace_order(job,"Stock reserved for pickup from %s." % ", ".join(pickups.map(warehouse_location_name)))

## #169 slice 1: moves `cents` of an order's cost between inventory accounts and keeps the order's own cost record.
## issue adds to the order; finish and sell move what the order already carries.
func book_cost(job: Dictionary, cents: int, from: String, to: String, kind: String) -> void:
	if cents==0: return
	if kind=="issue":
		job.cost_cents=int(job.get("cost_cents",0))+cents
		job.material_cents=int(job.get("material_cents",0))+cents # #137: actual material cost, for standard-cost variances
	Ledger.move(self,cents/100.0,to,from,kind,"order:%d:" % int(job.id))

func recognise_sale(job: Dictionary) -> void:
	book_finished_goods(job)
	var sold: int=int(job.get("fg_cents",0))-int(job.get("cogs_cents",0))
	if sold!=0:
		job.cogs_cents=int(job.get("cogs_cents",0))+sold
		book_cost(job,sold,"finished_goods","cost_of_sales","sell")

func book_finished_goods(job: Dictionary) -> void:
	release_direct_labor(job)
	var delta: int=int(job.get("cost_cents",0))-int(job.get("fg_cents",0))
	if delta==0: return
	job.fg_cents=int(job.get("fg_cents",0))+delta
	book_cost(job,delta,"wip","finished_goods","finish")

## #168: a worker's processing minute is paid to the order they worked. Cash moves now (exact, via the ledger's wip
## accrual); the whole cents post to wip and into job.cost_cents when the order's cost is next read (release_direct_labor),
## so wip never trails the transfers that follow it and the journal gets one entry per order, not one per minute.
func book_direct_labor(job: Dictionary, worker: Dictionary) -> void:
	var wage: float=worker_wage(worker)
	spend(wage,"direct_labor")
	job.labor_micro=int(job.get("labor_micro",0))+roundi(wage*100.0*Ledger.MICRO)
	job.direct_minutes=int(job.get("direct_minutes",0))+1 # #137: actual direct labour, for standard-cost variances
	job.labour_paid_micro=int(job.get("labour_paid_micro",0))+roundi(wage*100.0*Ledger.MICRO)
	if job.status=="Consumed":
		Parts.pass_labour(s.jobs,job)
		job=s.jobs[int(job.component_for)]
	settle_order_labor(job)

## The last minute is paid after the order finished (or was delivered): carry it on through the same boundaries.
func settle_order_labor(job: Dictionary) -> void:
	if job.status=="Delivered": recognise_sale(job)
	elif int(job.get("fg_cents",0))>0: book_finished_goods(job)

func release_direct_labor(job: Dictionary) -> void:
	var cents: int=int(job.get("labor_micro",0))/Ledger.MICRO
	if cents<=0: return
	job.labor_micro=int(job.labor_micro)-cents*Ledger.MICRO
	job.labor_posts=int(job.get("labor_posts",0))+1
	if Ledger.release(self,"wip",cents,"order:%d:%d" % [job.id,job.labor_posts]).is_empty(): job.cost_cents=int(job.get("cost_cents",0))+cents

## #101: a routed task's worked minute is paid to its work order. Labour is wip until the route completes, then finished goods.
func book_routed_labor(order: Dictionary, worker: Dictionary) -> void:
	var wage: float=worker_wage(worker)
	spend(wage,"direct_labor")
	var micro: int=roundi(wage*100.0*Ledger.MICRO)
	order.labor_micro=int(order.get("labor_micro",0))+micro
	order.labour_paid_micro=int(order.get("labour_paid_micro",0))+micro
	settle_work_order(order)

func settle_work_order(order: Dictionary) -> void:
	if not s.has("finance") or (order.status!="complete" and int(s.minute)%Ledger.WEEK_MINUTES!=Ledger.WEEK_MINUTES-1): return # a closing week keeps unfinished labour
	var cents: int=int(order.get("labor_micro",0))/Ledger.MICRO
	if cents>0:
		order.labor_posts=int(order.get("labor_posts",0))+1
		if Ledger.release(self,"wip",cents,"work_order:%d:%d" % [order.id,order.labor_posts]).is_empty():
			order.labor_micro=int(order.labor_micro)-cents*Ledger.MICRO
			order.cost_cents=int(order.get("cost_cents",0))+cents
	var delta: int=int(order.get("cost_cents",0))-int(order.get("fg_cents",0))
	if order.status=="complete" and delta!=0 and Ledger.move(self,delta/100.0,"finished_goods","wip","finish","work_order:%d:" % int(order.id)).is_empty(): order.fg_cents=int(order.get("fg_cents",0))+delta

## #169: a discarded batch's carried cost (wip, and finished goods if it had finished) is written off to materials expense.
func write_off_order_cost(job: Dictionary) -> void:
	release_direct_labor(job)
	var finished: int=int(job.get("fg_cents",0))-int(job.get("cogs_cents",0))
	if int(job.get("cost_cents",0))-int(job.get("fg_cents",0))>0: Ledger.move(self,(int(job.cost_cents)-int(job.get("fg_cents",0)))/100.0,"materials","wip","scrap","order:%d:" % int(job.id))
	if finished>0: Ledger.move(self,finished/100.0,"materials","finished_goods","scrap","order:%d:" % int(job.id))
	job.cost_cents=int(job.get("cogs_cents",0))
	job.fg_cents=int(job.get("cogs_cents",0))

## #101: opening material is valued at the standard material price. The value waits in supply.opening_cents until
## ensure_material_lots splits the stock into lots; the key also marks a save as already valued.
func declare_opening_stock() -> void:
	var cents: Array=[]
	var total: int=0
	for kind in MATERIALS.size():
		cents.append(int(s.supply.stock[kind])*MATERIAL_PRICES[kind]*100)
		total+=cents[-1]
	s.supply.opening_cents=cents
	Ledger.declare_stock(s,total,"opening","stock")

## A save from before #101: opening units still on hand get their declared cost in one migration entry. Runs once.
static func migrate_opening_stock(state: Dictionary) -> void:
	var supply=state.get("supply")
	if not state.has("finance") or not supply is Dictionary or supply.has("opening_cents") or not supply.get("stock") is Array or supply.stock.size()!=MATERIALS.size() or not Ledger.valid_snapshot(state): return
	var cents: Array=[0,0,0]
	var total: int=0
	if not supply.has("lots"):
		for kind in MATERIALS.size():
			if not Units.whole(supply.stock[kind],0,10000000): return
			cents[kind]=int(supply.stock[kind])*MATERIAL_PRICES[kind]*100
			total+=cents[kind]
	elif supply.lots is Array:
		for lot in supply.lots:
			if not lot is Dictionary or lot.has("value_cents") or not str(lot.get("supplier","")).begins_with("Opening inventory"): continue
			if not Units.whole(lot.get("kind"),0,MATERIALS.size()-1) or not Units.whole(lot.get("remaining"),0,10000000): return
			lot.value_cents=int(lot.remaining)*MATERIAL_PRICES[int(lot.kind)]*100
			total+=lot.value_cents
	supply.opening_cents=cents
	Ledger.declare_stock(state,total,"migration","opening-stock")

func ensure_material_lots() -> void:
	if s.supply.has("lots"): return
	s.supply.lots=[]
	for kind in MATERIALS.size():
		var units: int=s.supply.stock[kind]
		if units>0:
			append_material_lot(kind,units,"Opening inventory (origin unrecorded)",s.minute)
			if s.supply.has("opening_cents"):
				s.supply.lots[-1].value_cents=int(s.supply.opening_cents[kind])
				s.supply.opening_cents[kind]=0

func append_material_lot(kind: int, units: int, supplier: String, minute: int) -> void:
	s.supply.lots.append({"id":s.supply.lots.size(),"kind":kind,"received":units,"remaining":units,"supplier":supplier,"minute":minute})

func allocate_material_lots(job: Dictionary, kind: int, units: int) -> void:
	var allocations: Array=job.get("material_lots",[])
	var outstanding=units
	for lot in s.supply.lots:
		if lot.kind!=kind or lot.remaining<=0 or not lot_can_issue(lot): continue
		var taken: int=mini(outstanding,lot.remaining)
		if lot.has("value_cents"):
			# Remainder rule: the final take of a lot receives every remaining cent, so value is conserved exactly.
			var value: int=int(lot.value_cents) if taken==lot.remaining else int(lot.value_cents)*taken/lot.remaining
			lot.value_cents-=value
			book_cost(job,value,"raw_inventory","wip","issue")
		lot.remaining-=taken
		var allocation={"id":lot.id,"units":taken}
		if s.supply.has("warehouse"): allocation.source_location=lot.location
		allocations.append(allocation)
		outstanding-=taken
		if outstanding==0: break
	job.material_lots=allocations

func material_trace_summary(job: Dictionary) -> String:
	var allocations: Array=job.get("material_lots",[])
	var lines: Array[String]=["Material lots (issue order)"]
	if allocations.is_empty(): lines.append("No current material issue recorded.")
	for allocation in allocations:
		var lot: Dictionary=s.supply.lots[allocation.id]
		lines.append("Lot %d · %d %s · %s · recorded at %dm" % [lot.id+1,allocation.units,MATERIALS[lot.kind],lot.supplier,lot.minute])
		if lot.has("split_from"): lines[-1]+=" · split from lot %d" % [lot.split_from+1]
		if allocation.has("source_location"): lines[-1]+=" · "+warehouse_location_name(allocation.source_location)
		if held_lot_ancestor(lot)>=0: lines[-1]+=" · ON HOLD"
	for batch in job.get("discarded_batches",[]):
		var references: Array= batch.allocations.map(func(allocation): return "lot %d × %d" % [allocation.id+1,allocation.units])
		lines.append("Scrapped at %dm · %s" % [batch.minute,", ".join(references)])
	for id in job.get("components",[]):
		var component: Dictionary=s.jobs[id]
		lines.append("Component %02d · %s · %s" % [id+1,component.name,component.status])
	return "\n".join(lines)

func orders_for_material_lot(lot_id: int) -> Array[int]:
	var matches: Array[int]=[]
	for job in s.jobs:
		var allocations: Array=job.get("material_lots",[]).duplicate()
		for batch in job.get("discarded_batches",[]): allocations.append_array(batch.allocations)
		if not allocations.any(func(allocation): return lot_descends_from(allocation.id,lot_id)): continue
		if job.id not in matches: matches.append(job.id)
		if job.has("component_for"):
			var parent: int=job.component_for
			if parent not in matches and job.status=="Consumed": matches.append(parent)
	return matches

func lot_descends_from(lot_id: int, ancestor: int) -> bool:
	while lot_id>=ancestor and lot_id>=0:
		if lot_id==ancestor: return true
		lot_id=s.supply.lots[lot_id].get("split_from",-1)
	return false

func account_material_allocations(job: Dictionary, allocations, lots: Array, assigned: Array) -> bool:
	if not allocations is Array: return false
	var by_material=[0,0,0]
	for allocation in allocations:
		if not allocation is Dictionary or not allocation.get("id") is int or allocation.id<0 or allocation.id>=lots.size(): return false
		if not allocation.get("units") is int or allocation.units<=0: return false
		if s.supply.has("warehouse") and not Units.whole(allocation.get("source_location"),0,s.supply.warehouse.locations.size()-1): return false
		assigned[allocation.id]+=allocation.units
		by_material[lots[allocation.id].kind]+=allocation.units
	return allocations.is_empty() or by_material==order_bill(job)

func valid_material_lots() -> bool:
	var lots=s.supply.get("lots",[])
	if not lots is Array: return false
	var balances: Array=[0,0,0]
	var discarded: Array=[0,0,0]
	var assigned: Array=[]
	var split_totals: Array=[]
	split_totals.resize(lots.size())
	split_totals.fill(0)
	for index in lots.size():
		var lot=lots[index]
		if not lot is Dictionary or lot.get("id")!=index or not lot.get("held",false) is bool: return false
		if not lot.get("kind") is int or lot.kind<0 or lot.kind>=MATERIALS.size(): return false
		if not lot.get("received") is int or not lot.get("remaining") is int or lot.received<=0 or lot.remaining<0 or lot.remaining>lot.received: return false
		if not lot.get("supplier") is String or not lot.get("minute") is int or lot.minute<0 or lot.minute>s.minute: return false
		var scrap=lot.get("scrapped",0)
		if not scrap is int or scrap<0 or scrap>lot.received-lot.remaining: return false
		var returned=lot.get("returned",0)
		if not Units.whole(returned,0,lot.received-lot.remaining-int(scrap)): return false
		var split_out=lot.get("split_out",0)
		if not Units.whole(split_out,0,lot.received-lot.remaining-int(scrap)-int(returned)): return false
		var sent=lot.get("sent",0) # moved to another site (sites.gd)
		if not Units.whole(sent,0,lot.received-lot.remaining-int(scrap)-int(returned)-int(split_out)): return false
		if not Units.whole(lot.get("return_credit",0),0,1000000): return false
		if lot.has("split_from"):
			if not s.supply.has("warehouse") or not Units.whole(lot.split_from,0,index-1): return false
			var parent: Dictionary=lots[lot.split_from]
			if parent.kind!=lot.kind or parent.supplier!=lot.supplier or parent.minute!=lot.minute: return false
			if not Units.whole(lot.get("split_at"),parent.get("split_at",parent.minute),s.minute): return false
			if lot.get("return_credit")!=parent.get("return_credit"): return false
			if parent.has("return_credit") and lot.get("return_basis_units")!=parent.get("return_basis_units",parent.received): return false
			split_totals[lot.split_from]+=lot.received
		elif lot.has("split_at") or lot.has("return_basis_units"): return false
		if lot.has("return_basis_units") and not lot.has("return_credit"): return false
		if returned>0:
			if lot.remaining>0 or not lot.has("return_credit") or not Units.whole(lot.get("returned_at"),lot.minute,s.minute): return false
			if lot.get("credited",-1)!=prorated_supplier_credit(lot,returned): return false
		elif lot.has("returned_at") or lot.has("credited"): return false
		if not valid_lot_sample(lot.get("sample_review",{}),lot.received): return false
		if not lot.get("inspection_required",false) is bool: return false
		if lot.get("inspection_required",false) and not lot.get("held",false):
			var review: Dictionary=lot.get("sample_review",{})
			if review.is_empty() or review.failures>0: return false
		if lot.has("notices") and not InventoryPolicy.valid_notices(lot.notices,s.jobs.size(),s.minute): return false
		if lot.has("corrective_action") and not LotCorrectiveAction.valid(lot.corrective_action,s.minute): return false
		if lot.has("inspection_seed"):
			var name_seed_value=lot.inspection_seed
			var tolerance=lot.get("inspection_tolerance")
			var cursor=lot.get("sample_cursor",0)
			if not name_seed_value is int or name_seed_value<0 or name_seed_value>10000 or not tolerance is int or tolerance<1 or tolerance>50: return false
			if not cursor is int or cursor<0 or cursor>lot.received: return false
			if not lot.get("simulated_sample_failed",false) is bool: return false
			if lot.get("simulated_sample_failed",false) and (not lot.get("held",false) or cursor<1): return false
		discarded[lot.kind]+=scrap+returned+int(sent)
		balances[lot.kind]+=lot.remaining
		assigned.append(0)
	if s.supply.has("lots") and balances!=s.supply.stock: return false
	for job in s.jobs:
		if not account_material_allocations(job,job.get("material_lots",[]),lots,assigned): return false
		var discarded_batches=job.get("discarded_batches",[])
		if not discarded_batches is Array: return false
		for batch in discarded_batches:
			if not batch is Dictionary or not batch.get("minute") is int or batch.minute<0 or batch.minute>s.minute: return false
			var allocations=batch.get("allocations")
			if not allocations is Array or allocations.is_empty() or not account_material_allocations(job,allocations,lots,assigned): return false
	for index in lots.size():
		if split_totals[index]!=lots[index].get("split_out",0): return false
		if assigned[index]!=lots[index].received-lots[index].remaining-lots[index].get("scrapped",0)-lots[index].get("returned",0)-int(lots[index].get("sent",0))-split_totals[index]: return false
	for kind in MATERIALS.size():
		if s.supply.stock[kind]+s.supply.used[kind]+discarded[kind]!=s.supply.received[kind]: return false
	return true

func delivery_target() -> int:
	return DELIVERY_TARGETS[s.business.get("difficulty",1)]

func request_bridge_funding() -> String:
	if not s.has("finance") or not is_business() or not s.business.has("difficulty"):
		return "Bridge funding is available in new campaigns."
	var business: Dictionary=s.business
	if is_sandbox() or business.difficulty==2: return "Bridge funding is unavailable in this mode."
	if business.get("bridge_used",false): return "The one-time bridge has already been used."
	if s.cash>=BRIDGE_RESERVE: return "Bridge funding requires cash below %s." % dollars(BRIDGE_RESERVE)
	business.bridge_used=true
	business.bridge_due=BRIDGE_AMOUNT
	Ledger.move(self,BRIDGE_AMOUNT,"cash","loans","bridge","bridge")
	s.finance.recovery_funding+=BRIDGE_AMOUNT
	log_event("Received %s emergency funding. Surplus cash repays it at shift close." % dollars(BRIDGE_AMOUNT))
	return "Received %s. Repayment uses cash above %s when you advance shifts." % [dollars(BRIDGE_AMOUNT),dollars(BRIDGE_RESERVE)]

func campaign_cash_blocker() -> String:
	var business: Dictionary=s.get("business",{})
	if s.cash>=0 or is_workplace() or not business.has("difficulty") or is_sandbox(): return ""
	if business.difficulty<2 and not business.get("bridge_used",false): return "bridge"
	# HC-06 (ACC-227): Supported and Standard stay recoverable after the bridge; only Hard closes.
	if business.difficulty<2: return "recovery"
	return "closed"

## HC-06: the recovery modes for a negative balance. Recoverable by default; closure only in Hard.
func solvency() -> Dictionary:
	var business: Dictionary=s.get("business",{})
	var blocker: String=campaign_cash_blocker()
	var options: Array=[]
	match blocker:
		"bridge": options=["Request the one-time %s bridge." % dollars(BRIDGE_AMOUNT)]
		"recovery": options=["Agree a recovery plan: the lender covers the deficit plus a %s reserve, repaid from surplus cash; customer trust drops by 1." % dollars(BRIDGE_RESERVE)]
		"closed": options=["The business closes. Restore a save or replay the shift."]
	return {"mode":"closure" if int(business.get("difficulty",1))==2 else "recoverable","blocker":blocker,"options":options,
		"recovery_plans":int(business.get("recovery_plans",0))}

func agree_recovery_plan() -> String:
	if not s.has("finance") or not is_business() or not s.business.has("difficulty") or is_sandbox():
		return "Recovery plans are available in campaigns."
	if int(s.business.difficulty)==2: return "Hard play can close the business. Restore a save or replay the shift."
	if s.cash>=0: return "A recovery plan covers a negative cash balance."
	if not s.business.get("bridge_used",false): return "Request the one-time bridge first."
	var funding: int=ceili(-float(s.cash))+BRIDGE_RESERVE
	Ledger.move(self,funding,"cash","loans","recovery","plan:%d" % int(s.business.get("recovery_plans",0)))
	s.finance.recovery_funding+=funding
	s.business.bridge_due=float(s.business.get("bridge_due",0))+funding
	s.business.recovery_plans=int(s.business.get("recovery_plans",0))+1
	s.business.trust=maxi(0,int(s.business.trust)-1)
	log_event("Recovery plan agreed: %s covers the deficit and a reserve. Surplus cash repays it at shift close." % dollars(funding))
	return "Recovery plan agreed: %s received; customer trust %d/6." % [dollars(funding),int(s.business.trust)]

## What the business has put into a machine: its purchase price plus every Mk upgrade paid for it
## (ACC-073). Carrying cost and the 40% dismantle credit both use it.
static func station_invested(station: Dictionary) -> int:
	return int(station.get("cost",PRICES[int(station.kind)]))+int(station.get("upgrade_spend",0))

## Per-shift carrying cost of every owned machine (campaign and sandbox businesses only).
func machine_carrying_cost() -> int:
	if not is_business(): return 0
	var total: int=0
	for station in s.stations:
		total+=int(round(float(station_invested(station))*CARRY_PERCENT/100.0))
		if station.get("broken",false) and int(station.get("service_left",0))==0: total+=DEAD_FLOOR_COST
	return total

## What taking a machine away pays (40% of what went into it), or costs when it is broken.
static func resale(station: Dictionary) -> int:
	return -REMOVAL_COST if station.get("broken",false) else int(station_invested(station)*0.4)

## Per-shift carrying cost of placed site items (racks, rooms, docks, vehicles…): the same 3% of the
## price paid as a machine, in the same businesses (ACC-073).
func site_item_carrying_cost() -> int:
	if not is_business(): return 0
	var total: int=0
	for item in s.get("site_items",[]):
		total+=int(round(float(item.get("cost",0))*CARRY_PERCENT/100.0))
	return total

## Everything that accrues carrying cost each shift: machines and placed site items.
func carrying_cost() -> int:
	return machine_carrying_cost()+site_item_carrying_cost()

## Carrying cost accrues in whole dollars minute by minute while a business shift runs, like wages:
## the charge for shift minute m is floor(total*(m+1)/220)-floor(total*m/220), so a full shift costs
## exactly carrying_cost().
func carrying_charge(at_minute: int) -> int:
	var total: int=carrying_cost()
	if total<=0: return 0
	var offset: int=posmod(at_minute-shift_start(),SHIFT_LENGTH)
	return floori(float(total)*(offset+1)/SHIFT_LENGTH)-floori(float(total)*offset/SHIFT_LENGTH)

## Starts a sandbox business: no chapters, no targets, generous cash for trying catalogue machines.
func start_sandbox(origin: int) -> void:
	start_business(origin,1,false)
	s.business.sandbox=true
	s.mode="sandbox"
	s.cash=SANDBOX_CASH
	s.finance.opening_cash=s.cash
	Ledger.open(s)
	declare_opening_stock()
	begin_shift_finances()
	allow_time(0)

## G-166: the sandbox is for trying things, so each order has a whole shift more than a campaign customer would give.
func allow_time(first: int) -> void:
	for index in range(first,s.jobs.size()): s.jobs[index].due+=SHIFT_LENGTH

func next_business_shift() -> String:
	if is_workplace(): return "Workplace scenarios cover one shift. Import the scenario again to try another plan."
	if not shift_ended(): return "Finish the current shift first."
	var business: Dictionary=s.business
	var cash: float=s.cash
	if cash<0:
		match campaign_cash_blocker():
			"bridge": return "Cash is negative. Request emergency bridge funding before advancing."
			"recovery": return "Cash is negative. Agree a recovery plan before advancing."
			"closed": return "The business is insolvent. Restore a save or start a new business."
		if business.origin==2: return "The turnaround is insolvent. Start a new business to try again."
		cash=4000
	Chapters.record_close(self)
	var fulfilled: bool=Chapters.result(self).complete if Chapters.enabled(self) else on_time()>=delivery_target()
	var repayment: float=minf(float(business.get("bridge_due",0)),maxf(0.0,cash-BRIDGE_RESERVE))
	if repayment>0:
		business.bridge_due-=repayment
		cash-=repayment
		log_event("Repaid %s of emergency funding." % dollars(int(repayment)))
	var history: Array=business.get("history",[])
	history.push_front({"shift":business.shift,"sector":business.sector,"on_time":on_time(),"shipped":s.completed,"cash":s.cash,"defects":business.defects})
	if history.size()>5: history.resize(5)
	business.history=history
	if business.has("expansion_record") and business.expansion_record.get("accepted_shift",0)>0 and not business.expansion_record.has("review_shift"):
		var record: Dictionary=business.expansion_record
		if business.shift>record.accepted_shift:
			record.review_shift=business.shift
			record.review_on_time=on_time()
			record.review_cash=int(s.cash)
			log_event("Expansion benefits reviewed: %d on time, %s closing cash." % [record.review_on_time,dollars(record.review_cash)])
	business.trust=clampi(business.trust+(1 if fulfilled else -1),0,6)
	if fulfilled and business.project>1:
		business.project-=1
	elif fulfilled and business.project==1:
		var readiness=commissioning_readiness()
		var blocker=first_commissioning_blocker(readiness)
		if blocker.is_empty(): business.project=0
		else: log_event("Expansion awaiting commissioning: "+blocker)
		if business.project==0:
			business.sector+=1
			if business.has("expansion_record"):
				business.expansion_record.accepted_shift=business.shift
				business.expansion_record.accepted_checks=readiness.map(func(check): return check.evidence)
			log_event("Commissioned %s." % SECTORS[business.sector])
			if business.sector==Catalog.INDUSTRIAL_SECTOR: CraneBay.open(self)
			if business.has("product_plan"):
				var plan: Dictionary=business.product_plan
				business.product_plan={"sector":business.sector,"module":0,"quantity":1,"revision":int(plan.revision)+1}
	Wellbeing.close_shift(self)
	var crew_pay: Dictionary=PayPlan.close_shift(self)
	PerformanceTrend.record(self,int(business.shift))
	business.shift+=1
	if s.minute-shift_start()==SHIFT_LENGTH: business.erase("last_start")
	else: business.last_start=shift_start() # a night or other hours made the last shift longer or shorter (recognition.gd)
	business.shift_start=s.minute
	Wellbeing.open_shift(self)
	var unattended_night: bool=business.has("night") # its minutes were played, so deliveries have travelled already
	var authored: bool=business.has("authored_day") # a role day keeps the terms it was written and measured with (role_day.gd)
	business.erase("night")
	business.defects=0
	business.lead_spend=0
	s.erase("quality")
	s.erase("replay_objective") # #435: a question belongs to the shift it was asked about
	if repayment>0: Ledger.move(self,repayment,"loans","cash","repay","shift:%d" % (business.shift-1))
	# The reset of a negative workplace balance is new owner money.
	if cash!=s.cash: Ledger.move(self,cash-s.cash,"cash","equity","reset","shift:%d" % (business.shift-1))
	if s.has("finance") and cash!=history[0].cash:
		s.finance.recovery_funding=cash-history[0].cash+s.finance.get("recovery_funding",0)
	s.completed_before_shift=int(s.get("completed_before_shift",0))+s.completed
	for key in ["completed","late","earned","travel","released","training"]:
		s[key]=0
	var closing_wages: float=float(shift_finances().get("labor",0.0))
	begin_shift_finances()
	WageTax.next_shift(self,closing_wages+PayPlan.next_shift(self,crew_pay))
	Insurance.next_shift(self)
	SmallPurchases.next_shift(self)
	business.demand_level=demand_level()
	var orders: int=demand_orders(business.demand_level)
	if business.demand_level=="leaving": log_f("Customers are leaving: %d orders this shift, and each one that is late costs you %s.",[orders,dollars(leaving_credit())])
	elif business.demand_level!="steady":
		log_event("Customer demand %s: %d orders this shift%s." % [business.demand_level,orders," at 4% better prices" if business.demand_level=="strong" else " after late deliveries"])
	var first: int=s.jobs.size()
	var carried: int=open_orders()
	for slot in range(orders):
		s.jobs.append(new_order(first+slot,slot))
	configure_contract(first,orders)
	Chapters.open_shift(self,first)
	if not authored: promise_behind_open_work(first,carried)
	if is_sandbox(): allow_time(first)
	if not authored and not unattended_night: travel_overnight()
	StandardsDrift.open_shift(self)
	SlowChange.open_shift(self,first)
	ShiftProblems.open_shift(self) # a late supplier is late after the night, so it comes before the unloading
	receive_overnight()
	SpokeUp.advance(self) # the morning page tells it already
	release_booked_bid()
	SalesPipeline.next_shift(self)
	LosingOrder.next_shift(self)
	ForeignOrder.next_shift(self)
	MarketPlan.next_shift(self)
	MessageDesk.open_shift(self)
	log_event("Shift %d starts in %s. Customer trust %d/6." % [business.shift,SECTORS[business.sector],business.trust])
	return "New shift started. Open orders, worker assignments and training carry over."

## New promises are quoted behind the orders still open, at the pace of a full book: eight a shift. Supported quotes at
## five a shift, what the inherited line makes before anybody improves it.
const PROMISED_A_SHIFT=[5,8,8]
## Without this a missed shift made every later promise late, whatever the player did. The chapter's own promises stay
## inside the shift, and the finale's dates are fixed, its regular customer's included.
func promise_behind_open_work(first: int, carried: int) -> void:
	var wait: int=carried*SHIFT_LENGTH/PROMISED_A_SHIFT[int(s.business.get("difficulty",1))]
	var chapter: int=first+2 if Chapters.enabled(self) else first
	var regular: int=int(s.business.chapters.current.get("regular",-1)) if Chapters.enabled(self) else -1
	for index in range(first,s.jobs.size()):
		var job: Dictionary=s.jobs[index]
		if index>=chapter and index!=regular: job.due+=wait
		elif s.business.chapters.current.kind!=Chapters.FINALE: job.due=mini(job.due+wait,shift_start()+SHIFT_LENGTH)

## Purchases travel while the shop is closed: the night covers one standard delivery, so an evening order is there when
## the shift opens and a cheaper, slower supplier still costs time.
func travel_overnight() -> void:
	if not s.has("supply"): return
	for delivery in s.supply.incoming: delivery.arrival=maxi(s.minute,delivery.arrival-SUPPLY_LEAD)
	if s.supply.get("spare_due",0)>0: s.supply.spare_due=maxi(s.minute,s.supply.spare_due-SUPPLY_LEAD)
	if s.supply.has("spare_later"): s.supply.spare_later=s.supply.spare_later.map(func(due): return maxi(s.minute,int(due)-SUPPLY_LEAD))

## Minutes into the next shift at which something arriving at this minute is here; -1 while the shop is open.
func minutes_after_opening(arrival: int) -> int:
	if not is_campaign() or not shift_ended() or s.business.has("night") or s.business.has("authored_day"): return -1
	return maxi(0,arrival-s.minute-SUPPLY_LEAD)

func arrival_text(lead: int) -> String:
	var wait: int=minutes_after_opening(s.minute+lead)
	if wait<0: return "Arrival in %dm." % lead
	return "Here when the next shift opens." if wait==0 else "Arrival %dm into the next shift." % wait

func receive_overnight() -> void:
	if not s.has("supply"): return
	receive_material()
	receive_spare()

func receive_spare() -> void:
	while s.supply.get("spare_due",0)>0 and s.supply.spare_due<=s.minute:
		var later: Array=s.supply.get("spare_later",[])
		s.supply.spare_due=0 if later.is_empty() else int(later.pop_front())
		if later.is_empty(): s.supply.erase("spare_later")
		s.supply.spares=s.supply.get("spares",0)+1
		log_event("Spare part received.")

func spares_coming() -> int:
	return int(s.supply.get("spare_due",0)>0)+s.supply.get("spare_later",[]).size()

## One part may always be on its way. More only for machines that are down and have no part yet, so nobody orders twice by mistake.
func spare_wanted() -> bool:
	var down: int=s.stations.filter(func(station): return station.get("broken",false) and int(station.get("service_left",0))==0).size()
	return spares_coming()==0 or down>int(s.supply.get("spares",0))+spares_coming()

func business_goal_met() -> bool:
	if Chapters.enabled(self): return Chapters.goal_met(self)
	return mode() in ["campaign","workplace"] and s.business.sector==SECTORS.size()-1 and shift_ended() and on_time()>=delivery_target() and s.cash>=s.business.get("bridge_due",0)

func commissioning_blocker() -> String:
	return first_commissioning_blocker(commissioning_readiness())

func first_commissioning_blocker(checks: Array[Dictionary]) -> String:
	for check in checks:
		if not check.ready: return check.blocker
	return ""

func commissioning_summary() -> String:
	var lines: Array[String]=[]
	for check in commissioning_readiness():
		lines.append(("Ready · " if check.ready else "Open · ")+check.evidence)
	return "\n".join(lines)

func commissioning_readiness() -> Array[Dictionary]:
	var checks: Array[Dictionary]=[]
	if not s.business.get("check_commissioning",false) or not s.has("supply"): return checks
	var next_sector: int=s.business.sector+1
	if next_sector>=MATERIALS.size(): return checks
	var usable: int=usable_stock(next_sector)
	checks.append({"ready":usable>=SUPPLY_LOT,"evidence":"%s available: %d of %d required" % [MATERIALS[next_sector],usable,SUPPLY_LOT],
		"blocker":"Receive %d usable %s." % [SUPPLY_LOT,MATERIALS[next_sector]]})
	var route: Array=product_route(next_sector,0,false)
	var wiring: bool=Catalog.chapter_steps(s)>=Catalog.WIRED_CHAPTER
	var stages: Array=workplace_stages().filter(func(kind): return kind!=ELECTRICAL or not wiring or ELECTRICAL in route) # a wiring bench in repair does not hold up a chapter without wiring
	for kind in route: if kind not in stages: stages.append(kind)
	for kind in stages:
		var machines: Array=s.stations.filter(func(st):
			return st.kind==kind and not st.get("broken",false) and not station_outage_active(st) \
				and st.get("service_left",0)==0 and st.get("fixture_ready",0)<=s.minute)
		var crew: Array=s.workers.filter(func(worker): return kind in worker.skills and not worker.has("departed"))
		checks.append({"ready":not machines.is_empty(),"evidence":"%s equipment: %d ready" % [TYPES[kind],machines.size()],
			"blocker":"Provide a working %s station out of maintenance, commissioning and stop-work." % TYPES[kind]})
		var pair: bool=kind==ELECTRICAL and wired_chapter(next_sector)
		checks.append({"ready":crew.size()>=(WIRING_CREW if pair else 1),"evidence":"%s crew: %d qualified" % [TYPES[kind],crew.size()] if not pair else "%s crew: %d of %d qualified" % [TYPES[kind],crew.size(),WIRING_CREW],
			"blocker":"Qualify someone for %s." % TYPES[kind] if not pair else "Qualify %d people for %s: one alone cannot wire and test every cabinet." % [WIRING_CREW,TYPES[kind]]})
	if wired_chapter(next_sector):
		var testers: int=live_testers().size()
		checks.append({"ready":testers>0,"crew":true,"evidence":"Live test: %d trained in both Electrical and Inspection" % testers,
			"blocker":"Train one person in both Electrical and Inspection for the live test."})
	return checks

## G-065: a finished cabinet is tested with the power on, so Inspection of a wired order needs somebody trained in both.
## A game rule. No safety professional has reviewed it.
const WIRING_CREW=2 # with one, that person does all the wiring and all the testing, and the chapter cannot be kept
func wired_chapter(sector: int) -> bool:
	return sector==Catalog.ELECTRICAL_SECTOR and Catalog.chapter_steps(s)>=Catalog.WIRED_CHAPTER

func live_test(job: Dictionary) -> bool:
	return int(job.stage)==INSPECTION and ELECTRICAL in job.get("route",[]) and Catalog.chapter_steps(s)>=Catalog.WIRED_CHAPTER

func live_testers() -> Array:
	return s.workers.filter(func(worker): return not worker.has("departed") and ELECTRICAL in worker.skills and INSPECTION in worker.skills)

## What a person can still learn here, in the order courses teach it. In a wiring campaign a step nobody knows comes
## first, then the wiring until enough people know it and somebody can do the live test.
func training_gaps(worker: Dictionary) -> Array:
	var gaps: Array=workplace_stages().filter(func(kind): return kind not in worker.skills)
	if Catalog.chapter_steps(s)<Catalog.WIRED_CHAPTER: return gaps
	var first: Array=gaps.filter(func(kind): return not s.workers.any(func(other): return not other.has("departed") and (kind in other.skills or (other.training>0 and int(other.get("train_kind",-1))==kind))))
	var wiring: int=s.workers.filter(func(other): return not other.has("departed") and (ELECTRICAL in other.skills or (other.training>0 and int(other.get("train_kind",-1))==ELECTRICAL))).size()
	if ELECTRICAL in gaps and (wiring<WIRING_CREW or (INSPECTION in worker.skills and live_testers().is_empty())): first=[ELECTRICAL]
	return first+gaps.filter(func(kind): return kind not in first)

func fund_expansion() -> String:
	var business: Dictionary=s.business
	if is_sandbox(): return "Sandbox has no expansion targets."
	if business.sector==SECTORS.size()-1: return "All sectors are open."
	if business.project>0: return "Expansion is already underway."
	if business.trust<2 or s.cash<EXPANSION_COST: return "Expansion needs trust 2/6 and %s." % dollars(EXPANSION_COST)
	spend(EXPANSION_COST)
	business.project=2
	business.expansion_record={"cost":EXPANSION_COST,"funded_shift":business.shift,"target_sector":business.sector+1,
		"baseline_on_time":on_time(),"baseline_cash":int(s.cash)+EXPANSION_COST,"accepted_shift":0}
	return "Expansion funded. Complete two qualifying shifts and meet commissioning requirements."

func expansion_review_summary() -> String:
	var record: Dictionary=s.get("business",{}).get("expansion_record",{})
	if record.is_empty(): return ""
	var summary="%s expansion · $%d funded on shift %d" % [SECTORS[record.target_sector],record.cost,record.funded_shift]
	if record.accepted_shift==0: return summary+" · Awaiting commissioning"
	var accepted: Array=record.get("accepted_checks",[])
	if not accepted.is_empty(): summary+="\nAcceptance on shift %d\n%s" % [record.accepted_shift,"\n".join(accepted)]
	if not record.has("review_shift"): return summary+"\nBenefits review due after the next shift."
	return summary+"\nBenefits review, shift %d: %d on time and $%d closing cash. At funding: %d on time and $%d cash." % [
		record.review_shift,record.review_on_time,record.review_cash,record.baseline_on_time,record.baseline_cash]

func coach_setup() -> String:
	if shift_ended(): return "Coaching is available during a shift."
	for worker in s.workers:
		if not routed_worker_reserved(worker) and worker.job==-1 and worker.training==0 and worker.get("break_until",0)<=s.minute and 1 in worker.skills:
			worker.task="Coaching"
			worker.training=18
			worker.train_kind=-1
			s.business.coach_until=s.minute+18
			return "%s is coaching for 18m. The new setup standard takes effect after coaching." % worker.name
	return "Coaching needs an available Assembly worker."

func install_fixture(index: int) -> String:
	if not s.has("business") or shift_ended(): return "Fixtures are installed during business shifts."
	if index<0 or index>=s.stations.size(): return "Select an Assembly station."
	var station: Dictionary=s.stations[index]
	if station.kind!=ASSEMBLY: return "Select an Assembly station."
	if station.get("fixture",false): return "This station already has a fit fixture."
	if not station_available(station): return "Wait for Assembly to become idle."
	if s.cash<FIXTURE_COST: return "Insufficient cash for the fit fixture. Wait for customer payments or choose a cheaper option."
	spend(FIXTURE_COST)
	station.fixture=true
	station.fixture_ready=s.minute+FIXTURE_INSTALL_TIME
	log_event("Fit fixture installation started at Assembly.")
	return "Assembly is offline for 12m. Its fixture will prevent complex setup errors."

func station_level(station: Dictionary) -> int:
	return int(station.get("equipment_level",1))

func equipment_upgrade_quote(index: int) -> String:
	if index<0 or index>=s.stations.size(): return "Select a machine."
	var level=station_level(s.stations[index])
	if level>=3: return "Equipment fully upgraded"
	return "Upgrade to Mk %d · $%d · %dm" % [level+1,equipment_upgrade_cost(s.stations[index]),10+5*level]

## Mk upgrades cost $500 per current level on a machine bought at its stage price (the pre-catalogue
## rule, unchanged for plain, scenario and migrated stations). A catalogue machine pays the same share
## of its own purchase price, rounded to $50 and never below $50: previously a flat $500 was 2% of
## a $23,750 boring mill but more than three times a $150 bench.
func equipment_upgrade_cost(station: Dictionary) -> int:
	var level: int=station_level(station)
	var reference_entry: int=PRICES[int(station.kind)]
	var price: int=int(station.get("cost",reference_entry))
	return maxi(50,roundi(500.0*level*price/reference_entry/50.0)*50)

func upgrade_equipment(index: int) -> String:
	if index<0 or index>=s.stations.size() or shift_ended(): return "Select a machine during an open shift."
	var station: Dictionary=s.stations[index]
	var level=station_level(station)
	if level>=3: return "Equipment fully upgraded."
	if not station_available(station): return "Wait until the machine is idle and available."
	var cost: int=equipment_upgrade_cost(station)
	if s.cash<cost: return "Insufficient cash for this upgrade. Wait for customer payments or choose a cheaper option."
	spend(cost)
	station.upgrade_spend=int(station.get("upgrade_spend",0))+cost
	station.equipment_level=level+1
	station.fixture_ready=s.minute+10+5*level
	var message="%s Mk %d commissioning until minute %d. Processing will be faster once it opens." % [station_name(station),level+1,station.fixture_ready]
	log_event(message)
	return message

func station_processing_time(station: Dictionary, job: Dictionary) -> int:
	var base: int=station.get("process_minutes",processing_time(job))
	var operation: int=job.get("route_index",-1)
	if job.has("operation_minutes") and operation>=0 and operation<job.operation_minutes.size():
		base=job.operation_minutes[operation]
	return maxi(1,ceili(base*(1.0-0.15*(station_level(station)-1))))+int(station.get("control_minutes",0))

func quality_metrics() -> Dictionary:
	return s.get("quality",{"first_checks":0,"first_passes":0,"rework_minutes":0})

func record_inspection(job: Dictionary, failed: bool) -> void:
	if job.get("reworked",false): return
	if not s.has("quality"): s.quality=quality_metrics()
	s.quality.first_checks+=1
	if not failed: s.quality.first_passes+=1

func fit_failure(job: Dictionary) -> bool:
	return not fit_failure_cause(job).is_empty()

func fit_failure_cause(job: Dictionary) -> String:
	if job.get("reworked",false): return ""
	if job.get("worn_tooling",false): return "Worn Assembly tooling"
	if s.get("friday",false) and job.id in [0,2] and not job.get("setup_checked",false): return "Unverified setup"
	if s.has("business") and job.get("spec",0)==2 and not job.get("setup_checked",false): return "Unverified complex setup"
	return ""

func release_paused() -> bool:
	return s.get("release_paused",false) or s.get("quality_hold",false) or (s.has(Maintenance.CONTINUITY) and Maintenance.release_blocked(self))

func quality_status() -> String:
	var hold="Assembly open"
	if s.get("quality_hold",false): hold="Assembly held"
	var remaining: int=maxi(0,int(s.get("quality_review_due",0))-int(s.minute))
	if remaining>0: hold+=" · review ends in %dm" % remaining
	elif s.get("quality_standard",false): hold+=" · revised standard active"
	return "%s\nOrder release: %s" % [hold,"Paused" if release_paused() else "Open"]

func toggle_release_pause() -> String:
	s.release_paused=not s.get("release_paused",false)
	var message: String="Manual release pause enabled." if s.release_paused else "Manual release pause lifted."
	if s.get("quality_hold",false): message+=" Quality containment still blocks release."
	log_event(message)
	return message

func toggle_quality_hold() -> String:
	if shift_ended(): return "Start an active shift before changing the quality hold."
	if s.get("quality_review_due",0)>s.minute: return "Finish the quality review before lifting the hold."
	s.quality_hold=not s.get("quality_hold",false)
	var message: String="Assembly hold started. Existing assignments finish; new release and Assembly dispatch pause." if s.quality_hold else "Assembly hold lifted."
	log_event(message)
	return message

func toggle_lead_authority() -> String:
	if not s.has("business") or s.business.lead<0: return "Appoint a dispatch lead first."
	s.business.lead_authority=not s.business.get("lead_authority",false)
	return "Lead may hold Assembly after two fit failures in a shift." if s.business.lead_authority else "Assembly holds require the owner."

func escalate_fit_failures() -> void:
	var business: Dictionary=s.business
	if not business.get("lead_authority",false) or business.lead<0 or business.defects!=2: return
	var lead: Dictionary=s.workers[business.lead]
	if s.get("quality_hold",false): return
	s.quality_hold=true
	business.lead_decision="%s held Assembly after two fit failures at minute %d. Review the setup before restarting." % [lead.name,s.minute]
	log_event(business.lead_decision)

func review_quality_hold() -> String:
	if shift_ended() or not s.get("quality_hold",false): return "Start an Assembly hold during an active shift first."
	if s.get("quality_standard",false): return "The revised setup standard is already active."
	if s.get("quality_review_due",0)>s.minute: return "A quality review is already underway."
	for station in s.stations:
		if station.kind==ASSEMBLY and station.busy>=0: return "Let reserved Assembly work finish before reviewing the setup."
	s.quality_review_due=s.minute+QUALITY_REVIEW_TIME
	log_event("Assembly setup review started. Keep containment active for 12m.")
	return "Review started. Advance time for 12m, then lift the hold to use the revised setup."

func service_station(index: int) -> String:
	if not s.has("supply"): return "Maintenance is available in new business campaigns."
	if shift_ended(): return "Start the next shift before servicing equipment."
	if index<0 or index>=s.stations.size(): return "Select a station first."
	var station: Dictionary=s.stations[index]
	var blocked: String=SafetyAuthority.service_block(self,index) if int(station.get("service_left",0))==0 else ""
	if not blocked.is_empty(): return blocked
	if s.has(Maintenance.KEY) and (Maintenance.has_technician(self) or station.get("holds",{}).has("maintenance")):
		if station.get("broken",false) or station.get("holds",{}).has("maintenance"): return "A maintenance work order already covers this machine."
		return Maintenance.plan(self,index,int(s.minute))
	if station.get("broken",false):
		if station.get("service_left",0)>0: return "Repair is already underway."
		if s.supply.get("spares",0)<=0: return "Order a spare part from Materials and purchasing."
		s.supply.spares-=1
		station.erase("planned_service")
		if s.has("finance") and s.finance.has("shift"): s.finance.shift.upkeep+=SPARE_COST
		station.service_left=Rooms.repair_minutes(self,REPAIR_TIME,TYPES[station.kind])
		log_event("%s repair started." % TYPES[station.kind])
		return "Repair started. The machine will return in %dm." % station.service_left
	if not station_available(station): return "Wait until the station is idle."
	if s.cash<SERVICE_COST: return "Insufficient cash for maintenance. Wait for customer payments or choose a cheaper option."
	return start_preventive_service(station)

func start_preventive_service(station: Dictionary) -> String:
	station.erase("planned_service")
	spend(SERVICE_COST,"upkeep")
	station.service_left=SERVICE_TIME
	var message="%s is offline for %dm for maintenance." % [station_name(station),SERVICE_TIME]
	log_event(message)
	return message

func service_deadline() -> int:
	return (s.minute+SHIFT_LENGTH if is_sandbox() else shift_limit())-SERVICE_TIME

func schedule_station_service(index: int, minute: int) -> String:
	if not s.has("supply") or shift_ended(): return "Schedule service during an open shift with maintenance enabled."
	if index<0 or index>=s.stations.size(): return "Select a station first."
	var station: Dictionary=s.stations[index]
	if station.get("broken",false): return "Repair the station before scheduling preventive service."
	if minute<=s.minute or minute>service_deadline():
		return "Choose a start from minute %d to %d." % [s.minute+1,service_deadline()]
	if station.get("service_left",0)>0: return "Wait for the current service to finish."
	if station.get("planned_service",-1)==minute: return "Service is already scheduled for minute %d." % minute
	station.planned_service=minute
	var message="%s preventive service planned from minute %d · %s when it starts." % [station_name(station),minute,dollars(SERVICE_COST)]
	log_event(message)
	return message

func cancel_station_service(index: int) -> String:
	if index<0 or index>=s.stations.size(): return "Select a station first."
	var station: Dictionary=s.stations[index]
	if not station.erase("planned_service"): return "This station has no pending service."
	var message="%s preventive service cancelled." % station_name(station)
	log_event(message)
	return message

func advance_station_service(index: int) -> void:
	var station: Dictionary=s.stations[index]
	if station.get("service_left",0)>0:
		station.service_left-=1
		if station.service_left==0:
			station.wear=0
			station.broken=false
	if not station.has("planned_service") or station.planned_service>s.minute: return
	if s.minute>service_deadline() or station.get("broken",false):
		station.erase("planned_service")
		log_event("%s preventive service missed. Review the station before scheduling again." % station_name(station))
		return
	# #445: a planned service waits for an authorised person, and says so once, at its planned minute.
	var blocked: String=SafetyAuthority.service_block(self,index)
	if not blocked.is_empty():
		if station.planned_service==s.minute: log_event(blocked)
	elif station_available(station) and s.cash>=SERVICE_COST:
		start_preventive_service(station)

func station_available(station: Dictionary) -> bool:
	return not routed_station_reserved(station) and station_open_for_work(station)

func station_open_for_work(station: Dictionary, ignore_output_block: bool=false) -> bool:
	if station_outage_active(station): return false
	if station.get("trial_outage_until",0)>s.minute: return false
	return not station.get("broken",false) and station.busy<0 and (ignore_output_block or not station.has("blocked_job")) and station.get("service_left",0)==0 and station.get("fixture_ready",0)<=s.minute and station.get("control_until",0)<=s.minute

func station_outage_active(station: Dictionary) -> bool:
	return station.has("holds") or station.get("stop_work",false) or link_outage_active(station) or not active_safety_hold(station).is_empty()

## Why a stopped machine stands still and when it is back, in the words of the workplace.
func outage_text(station: Dictionary) -> String:
	var name: String=station_name(station)
	for interval in station.get("outages",[]):
		if s.minute<interval[0] or s.minute>=interval[1]: continue
		if station.has("outage_cause"): return "%s is stopped: %s. A technician has it running again at minute %d." % [name,station.outage_cause,interval[1]]
		return "%s is out of use until minute %d. It starts again by itself." % [name,interval[1]]
	if station.get("holds",{}).has(SensorCheck.KEY): return "%s is out of use until minute %d. It starts again by itself." % [name,int(station.holds.sensor)]
	return "%s is stopped and cannot be used yet." % name

func active_safety_hold(station: Dictionary) -> Dictionary:
	if not s.has("safety_incidents"): return {}
	var index: int=s.stations.find(station)
	for incident in s.safety_incidents:
		if incident.minute>s.minute: break
		if incident.station==index and not incident.has("controlled_at"): return incident
	return {}

func close_safety_incident(index: int, evidence: String) -> String:
	var incidents: Array=s.get("safety_incidents",[])
	if index<0 or index>=incidents.size() or shift_ended(): return "Select an active incident in an open shift."
	var incident: Dictionary=incidents[index]
	if incident.has("controlled_at") or incident.minute>s.minute: return "This incident is not active."
	if s.minute<incident.minute+incident.control_minutes:
		return "Controls are being checked. Earliest sign-off is minute %d." % (incident.minute+incident.control_minutes)
	evidence=evidence.strip_edges()
	if evidence.is_empty() or evidence.length()>160: return "Record what was checked in 1–160 characters."
	var station: Dictionary=s.stations[incident.station]
	for worker_index in s.workers.size():
		var worker: Dictionary=s.workers[worker_index]
		if not available_for_assignment(worker,station.kind) and worker_index!=station.busy: continue
		if station.kind not in worker.skills or not within_worker_calendar(worker) or worker.training>0: continue
		incident.controlled_at=s.minute
		incident.reviewer=worker_index
		incident.evidence=evidence
		if incident.has("zone"): replan_travel()
		var result="%s verified controls at %s. %s" % [worker.name,station_name(station),evidence]
		log_event(result)
		if station.busy>=0: trace_order(s.jobs[s.workers[station.busy].job],result)
		return result
	return "A qualified worker must be available to verify the controls."

func set_station_stop_work(index: int, held: bool) -> String:
	if index<0 or index>=s.stations.size() or shift_ended(): return "Select a machine during an open shift."
	var business: Dictionary=s.get("business",{})
	var lead: int=business.get("lead",-1)
	var station: Dictionary=s.stations[index]
	if lead<0 or not business.get("lead_authority",false): return "Appoint a lead and delegate quality authority in Business."
	var worker: Dictionary=s.workers[lead]
	if station.kind not in worker.skills or worker_incident_active(worker) or worker.training>0:
		return "An available lead qualified for this process must review the station."
	if station.get("stop_work",false)==held: return "Station hold is unchanged."
	station.stop_work=held
	var text="%s %s %s." % [worker.name,"stopped work at" if held else "cleared stop-work at",station_name(station)]
	if station.busy>=0:
		trace_order(s.jobs[s.workers[station.busy].job],text)
	log_event(text)
	return text

func link_outage_active(link: Dictionary) -> bool:
	return link.has("stop") or window_active(link.get("outages",[]))

## HC-13: an unguarded physical belt that runs with people beside it ends in a near miss: the emergency stop
## is pulled and the load stays on the belt until someone checks it. A guard, or a route away from walkways, avoids it.
const BELT_GUARD_COST=300
const BELT_NEAR_MISS_MINUTES=30
const BELT_CHECK_MINUTES=5

func belt_exposed(link: Dictionary) -> bool:
	var route: Array=link.get("route",[])
	for worker in s.workers:
		if not within_worker_calendar(worker): continue
		for index in range(1,route.size()-1):
			var offset: Vector2i=cell_vec(worker.cell)-cell_vec(route[index])
			if absi(offset.x)+absi(offset.y)==1: return true
	return false

func record_belt_exposure(link: Dictionary) -> void:
	if not link.has("route") or link.get("guarded",false) or not belt_exposed(link): return
	link.exposure=int(link.get("exposure",0))+1
	if link.exposure<BELT_NEAR_MISS_MINUTES: return
	link.erase("exposure")
	link.stop=s.minute
	log_event("Near miss at the unguarded belt to (%d,%d): the emergency stop was pulled and the load stays on the belt." % [int(link.to[0]),int(link.to[1])])

func fit_belt_guard(index: int) -> String:
	var link: Dictionary=s.links[index]
	if not link.has("route"): return "Only a physical belt takes a guard."
	if link.get("guarded",false): return "This belt is already guarded."
	if s.cash<BELT_GUARD_COST: return "A belt guard costs %s." % dollars(BELT_GUARD_COST)
	spend(BELT_GUARD_COST)
	link.guarded=true
	link.erase("exposure")
	log_event("Guard fitted to the belt to (%d,%d)." % [int(link.to[0]),int(link.to[1])])
	return ""

func stop_belt(index: int) -> String:
	var link: Dictionary=s.links[index]
	if link.has("stop"): return "This belt is already stopped."
	link.stop=s.minute
	log_event("Emergency stop at the belt to (%d,%d)." % [int(link.to[0]),int(link.to[1])])
	return ""

func restart_belt(index: int) -> String:
	var link: Dictionary=s.links[index]
	if not link.has("stop"): return "This belt is not stopped."
	if s.minute<int(link.stop)+BELT_CHECK_MINUTES: return "The belt is being checked. Restart from minute %d." % (int(link.stop)+BELT_CHECK_MINUTES)
	if not s.workers.any(func(worker): return within_worker_calendar(worker)): return "Someone on shift must check the belt before it restarts."
	link.erase("stop")
	log_event("The belt to (%d,%d) was checked and restarted." % [int(link.to[0]),int(link.to[1])])
	return ""

func has_service_endpoint(destination: Vector2i, kind: int=-1) -> bool:
	for index in s.stations.size():
		if (kind<0 or s.stations[index].kind==kind) and service_cell(index)==destination:
			return true
	return false

func belt_error(link: Dictionary) -> String:
	var route: Array=link.get("route",[])
	if route.is_empty(): return ""
	if route.size()<3 or route[0]!=link.from or route[-1]!=link.to:
		return "A belt needs an intermediate tile and must start and end at its handoff endpoints."
	var visited: Dictionary={}
	for index in route.size():
		var tile=cell_vec(route[index])
		if visited.has(tile) or not floor_has(tile):
			return "Belt tiles must be unique and on the factory floor."
		visited[tile]=true
		if index==0: continue
		var offset=tile-cell_vec(route[index-1])
		if absi(offset.x)+absi(offset.y)!=1: return "Belt tiles must be edge-adjacent."
		if index<route.size()-1:
			if tile==receiving_cell() or tile==dispatch_cell() or has_service_endpoint(tile):
				return "Belt interiors must leave receiving, dispatch and machine service points clear."
			for station in s.stations:
				if tile in station_cells(station): return "A belt crosses a machine footprint."
			for other in s.get("links",[]):
				if is_same(link,other): continue
				if route[index] in other.get("route",[]) or route[index]==other.from or route[index]==other.to:
					return "Belt interiors cannot overlap other handoffs."
	return ""

func belt_occupancy() -> Dictionary:
	var occupied: Dictionary={}
	for link in s.get("links",[]):
		var route: Array=link.get("route",[])
		for index in range(1,route.size()-1):
			occupied[cell_vec(route[index])]=true
	return occupied

func clearance_summary() -> String:
	var narrow: Array[String]=[]
	var entry=receiving_cell()
	for index in s.stations.size():
		var service=service_cell(index)
		var exits: int=0
		for direction in SERVICE_DIRECTIONS:
			if not blocked(service+direction) and walking_step_allowed(service,service+direction): exits+=1
		if exits<2:
			narrow.append("%s (%d,%d)" % [station_name(s.stations[index]),service.x,service.y])
	var longest: int=0
	for index in s.stations.size():
		longest=maxi(longest,path_between(entry,service_cell(index)).size())
	var access="none" if narrow.is_empty() else ", ".join(narrow)
	return "Longest walk from Receiving to a machine: %d tiles. Machines with only one way to the spot where people stand, or none: %s. Belts cover %d tiles." % [longest,access,belt_occupancy().size()]

func link_diagnostic(index: int) -> String:
	var link: Dictionary=s.links[index]
	if not has_service_endpoint(cell_vec(link.to)):
		return "Inactive: move a machine service point to the destination. New batches use manual handling."
	if link.has("stop"):
		return "Stopped: the load stays on the belt until someone checks and restarts it."
	if link.has("route") and not link.get("guarded",false) and link.get("exposure",0)>0:
		return "Unguarded: people were beside the moving belt for %d of %d minutes before a near miss." % [int(link.exposure),BELT_NEAR_MISS_MINUTES]
	if link_outage_active(link):
		return "Outage: transfers are paused and new batches use manual handling."
	var occupied: int=0
	for job in s.jobs:
		if job.status=="Automated transfer" and job.transfer_link==index: occupied+=1
	if belt_buffer_full(link): return "Output buffer full: completed transfers wait on the belt."
	if occupied>=link.capacity: return "At capacity: new batches use manual handling."
	return "%d/%d batches in transit · %dm per transfer" % [occupied,link.capacity,link.minutes]

func station_output_count(index: int) -> int:
	var slot=service_cell(index)
	var count=0
	for job in floor_jobs():
		if job.has("output_slot") and cell_vec(job.output_slot)==slot: count+=1
	return count

func station_has_queued_repeat(index: int) -> bool:
	var slot=service_cell(index)
	var kind: int=s.stations[index].kind
	for job in floor_jobs():
		if job.status=="Waiting" and job.stage==kind and job.has("output_slot") and cell_vec(job.output_slot)==slot:
			return true
	return false

func station_buffer_summary(index: int) -> String:
	if index<0 or index>=s.stations.size(): return "Select a machine."
	var station: Dictionary=s.stations[index]
	var capacity: int=station.get("output_buffer",0)
	if capacity==0: return "Output buffer: unlimited"
	var suffix=" · batch held on machine" if station.has("blocked_job") else ""
	return "Output buffer: %d/%d batches%s" % [station_output_count(index),capacity,suffix]

func set_station_output_buffer(index: int, capacity: int) -> String:
	if index<0 or index>=s.stations.size(): return "Select a machine."
	if shift_ended(): return "Open a shift to change buffer capacity."
	if capacity<0 or capacity>8: return "Choose 0 for unlimited output or 1–8 batches."
	if capacity>0:
		for other in s.stations.size():
			if other!=index and service_cell(other)==service_cell(index):
				return "Give this station a dedicated service tile before enabling a finite buffer."
	if capacity>0 and station_output_count(index)>capacity: return "Clear the queued batches before reducing capacity."
	s.stations[index].output_buffer=capacity
	return station_buffer_summary(index)

func fail_station(index: int, order: int=-1) -> void:
	var station: Dictionary=s.stations[index]
	station.broken=true
	log_event("%s failed after completing its batch. Repair requires a spare." % TYPES[station.kind],
		{"order":order,"resource":station_name(station),"cell":station.cell.duplicate()})
	SensorCheck.broke(self,station)

func finish_station_batch(index: int, job: Dictionary, operator_name: String="") -> void:
	var station: Dictionary=s.stations[index]
	var planned: Dictionary=LiveExercise.breakdown(self,index)
	if s.has("supply") and (not planned.is_empty() or (Maintenance.fails(self,index) if s.has(Maintenance.KEY) else station.get("wear",0)>=FAILURE_WEAR)):
		fail_station(index,int(job.id))
		if not planned.is_empty(): LiveExercise.mark(self,planned,index)
	advance_operation(job)
	job.erase("automated_this_step")
	job.status="Waiting"
	if station.has("instruction"): ProcessAudit.batch(self,station,job)
	# #989: an inspection the player drew earlier in the route finds a poor fit before more work goes into it.
	var early: bool=job.stage!=DONE_STAGE and int(station.kind)==INSPECTION and job.get("product",{}).get("drawn",false) and ASSEMBLY in job.route.slice(0,int(job.route_index))
	var cause: String=fit_failure_cause(job) if job.stage==DONE_STAGE or early else ""
	if cause.is_empty() and job.stage==DONE_STAGE: cause=PokaYoke.on_complete(self,job) # poka_yoke.gd hook: "" without s.poka_yoke
	if cause.is_empty() and job.stage==DONE_STAGE and job.has("gate_defect"): cause=QualityGates.ControlPlan.found(self,job)
	if cause.is_empty() and job.stage==DONE_STAGE and job.has("drift_defect"): cause=ProcessAudit.found(job)
	var failed: bool=not cause.is_empty()
	if job.stage==DONE_STAGE or (early and failed): record_inspection(job,failed)
	if failed:
		start_rework(job)
		job.reworked=true
		if s.has("business"):
			s.business.defects+=1
			escalate_fit_failures()
		else: s.rework+=1
		job.fit_failure_cause=cause
		trace_order(job,"Fit check failed. Evidence: %s. Sent back to Assembly." % cause)
		log_event("%s: %s needs fit rework. Check the custom setup." % [operator_name if not operator_name.is_empty() else station_name(station),job.name])
	if job.stage==DONE_STAGE:
		if job.has("component_for"):
			job.status="Component ready"
			trace_order(job,"Component inspected and staged for assembly.")
		elif job.has("outbound_order") and hand_to_outbound(job): pass
		elif s.has("finance") or not held_material_lots(job).is_empty() or PublicCrisis.on_slip(s,job) or int(s.get("hand_send",-1))==int(job.id):
			job.status="Ready to dispatch"
			book_finished_goods(job)
			job.inspected_at=s.minute
			trace_order(job,"Passed inspection. Awaiting dispatch.")
		else:
			deliver_order(job)
	# An order waiting for the player waits at dispatch, not in the machine's output space.
	if station.get("output_buffer",0)>0 and job.status in ["Waiting","Ready to dispatch"] and int(s.get("hand_send",-1))!=int(job.id):
		job.output_slot=job.cell.duplicate()
	if s.has(QualityGates.KEY) and job.status=="Waiting": QualityGates.on_arrival(self,job)

func unload_blocked_batches() -> void:
	for index in s.stations.size():
		var station: Dictionary=s.stations[index]
		if not station.has("blocked_job") or station_outage_active(station): continue
		var capacity: int=station.get("output_buffer",0)
		if capacity>0 and station_output_count(index)>=capacity: continue
		var job: Dictionary=s.jobs[station.blocked_job]
		station.erase("blocked_job")
		trace_order(job,"Space opened in the station output buffer.")
		finish_station_batch(index,job)

func shared_tool_available(station: Dictionary, ignore_routed_self: bool=false) -> bool:
	var tool: int=station.get("tool_pool",0)
	if tool==0: return true
	for other in s.stations:
		if other.get("tool_pool",0)!=tool: continue
		if other.busy>=0: return false
		if ignore_routed_self and other==station: continue
		if routed_station_reserved(other): return false
	return true

func set_station_tool_pool(index: int, tool: int) -> String:
	if index<0 or index>=s.stations.size(): return "Select a machine."
	if tool<0 or tool>8: return "Choose tool pool 0–8."
	var station: Dictionary=s.stations[index]
	if routed_station_reserved(station) or station.busy>=0 or station.has("blocked_job"): return "Wait until the machine is clear."
	if tool==0: station.erase("tool_pool")
	else: station.tool_pool=tool
	var label="dedicated tools" if tool==0 else "shared tool %d" % tool
	log_event("%s now uses %s." % [station_name(station),label])
	return "%s now uses %s." % [station_name(station),label]

func station_activity(index: int) -> String:
	var station: Dictionary=s.stations[index]
	if station.has("blocked_job"): return "Blocked output"
	if station.busy>=0:
		var worker: Dictionary=s.workers[station.busy]
		if station_outage_active(station) or not within_worker_calendar(worker): return "Interrupted"
		return "Working" if worker.task=="Processing" else "Reserved"
	if not station_available(station): return "Offline"
	return "Available" if shared_tool_available(station) else "Waiting for shared tool"

## Read-only: an idle machine of a kind an unreleased order needs next, where that order is short of material.
func material_waiting(index: int) -> bool:
	if not s.has("supply") or station_activity(index)!="Available": return false
	var kind: int=int(s.stations[index].kind)
	for job in live_jobs():
		if job.status=="Backlog" and kind in remaining_operations(job) and not material_shortage(job).is_empty(): return true
	return false

func window_active(windows: Array, at_minute: int=-1) -> bool:
	var minute: int=s.minute if at_minute<0 else at_minute
	for interval in windows:
		if minute>=interval[0] and minute<interval[1]: return true
	return false

func belt_buffer_full(link: Dictionary) -> bool:
	if not link.has("route") and not link.has("adoption"): return false # a bought link lands on a one-batch buffer
	var queued: int=0
	for job in floor_jobs():
		if job.status=="Waiting" and job.cell==link.to:
			queued+=1
	return queued>=int(link.get("buffer",1))

## HC-18: an inspected floor order that names an outbound desk order is marked ready on that desk (the
## same LoadPlan.mark_ready the desk's own link uses) and leaves the floor's dispatch queue; the desk packs,
## ships and delivers it. False, with the reason on the order's trace, when the desk cannot take it.
func hand_to_outbound(job: Dictionary) -> bool:
	var plan=s.get(LoadPlan.KEY)
	if not plan is Dictionary:
		trace_order(job,"No outbound desk on this site; dispatched from the floor.")
		return false
	var units: int=maxi(1,int(job.get("units",1)))
	var refusal: String=LoadPlan.mark_ready(plan,job.outbound_order,units,s.minute)
	if not refusal.is_empty():
		trace_order(job,"Outbound desk refused the handover: %s Dispatched from the floor." % refusal)
		return false
	job.status="Ready to dispatch"
	book_finished_goods(job)
	job.inspected_at=s.minute
	job.outbound_handed=s.minute
	trace_order(job,"Passed inspection. Handed to the outbound desk: %d for order %s." % [units,job.outbound_order])
	return true

func advance_automated_transfers() -> void:
	var links: Array=s.get("links",[])
	if links.is_empty(): return
	var in_use: Dictionary={}
	for job in floor_jobs():
		if job.status!="Automated transfer": continue
		var index: int=job.transfer_link
		var link: Dictionary=links[index]
		if not link_outage_active(link) and job.transfer_remaining>0:
			job.transfer_remaining-=1
			record_belt_exposure(link)
		if job.transfer_remaining<=0 and not link_outage_active(link) and not belt_buffer_full(link):
			job.cell=link.to.duplicate()
			job.status="Waiting"
			job.erase("transfer_link")
			job.erase("transfer_remaining")
			if has_service_endpoint(cell_vec(link.to),job.stage):
				trace_order(job,"Automated handoff completed.")
			else:
				trace_order(job,"Automated handoff completed. Destination changed; manual pickup required.")
		else:
			in_use[index]=int(in_use.get(index,0))+1
	for job in floor_jobs():
		if job.status!="Waiting" or job.has("warehouse_pickups") or job.has("vehicle") or job.has("gate_due") or job.get("automated_this_step",false) or not held_material_lots(job).is_empty(): continue
		if job.stage==ASSEMBLY and s.get("quality_hold",false): continue
		for index in links.size():
			var link: Dictionary=links[index]
			if link.from!=job.cell or link_outage_active(link) or int(in_use.get(index,0))>=link.capacity: continue
			if not has_service_endpoint(cell_vec(link.to),job.stage): continue
			job.erase("output_slot")
			job.status="Automated transfer"
			job.transfer_link=index
			job.transfer_remaining=link.minutes
			job.automated_this_step=true
			in_use[index]=int(in_use.get(index,0))+1
			trace_order(job,"Automated handoff started (%dm)." % link.minutes)
			break

func station_name(station: Dictionary) -> String:
	return station.get("name",TYPES[station.kind])

func buy_spare() -> String:
	if not s.has("supply"): return "Spare parts are available in business campaigns."
	if not spare_wanted(): return "A spare part is already on order."
	if s.cash<SPARE_COST: return "Insufficient cash for a spare part. Wait for customer payments or choose a cheaper option."
	spend(SPARE_COST)
	if s.supply.get("spare_due",0)==0: s.supply.spare_due=s.minute+SUPPLY_LEAD
	else: s.supply.get_or_add("spare_later",[]).append(s.minute+SUPPLY_LEAD)
	log_event("Ordered a spare part.")
	return "Spare part ordered. "+arrival_text(SUPPLY_LEAD)

func shift_ended() -> bool:
	if s.get("casual_factory",false): return false
	if is_sandbox(): return open_orders()==0
	if s.has("business"): return s.minute>=shift_limit()
	return s.minute>=RUSH_CLOSE if s.get("friday",false) else s.completed==s.jobs.size()

func rush_met() -> bool:
	var rush=s.jobs[RUSH_ORDER]
	return rush.finished>=0 and rush.finished<=rush.due

func empty_crew_plan() -> Array:
	var plan: Array=[]
	plan.resize(TYPES.size()); plan.fill(-1)
	return plan

## Stages this workplace actually uses: the three core stages plus any stage with a machine, a routed
## order, or a step in the campaign's saved product plan (so commissioning checks it before orders exist).
func workplace_stages() -> Array:
	var used: Dictionary={0:true,1:true,2:true}
	for station in s.stations: used[int(station.kind)]=true
	for job in s.jobs:
		for step in job.get("route",[]): used[int(step)]=true
	var plan: Dictionary=s.get("business",{}).get("product_plan",{})
	if is_business() and (wired_chapter(int(s.business.sector)) or (int(s.business.get("project",0))>0 and wired_chapter(int(s.business.sector)+1))): used[ELECTRICAL]=true
	if not is_workplace() and plan.has("module"):
		for step in extra_stages(plan): used[int(step)]=true
	var stages: Array=used.keys(); stages.sort()
	return stages

## Roles and overhead-crane layout data carried by imported workshops.
static func valid_workshop_layout(state: Dictionary) -> bool:
	var workers=state.get("workers")
	for worker in workers if workers is Array else []:
		if worker is Dictionary and worker.has("role") and (not worker.role is String or worker.role not in WORKER_ROLES): return false
	var workplace=state.get("workplace",{})
	if not workplace is Dictionary or not workplace.has("overhead_cranes"): return true
	var cranes=workplace.overhead_cranes
	if not cranes is Array or cranes.is_empty() or cranes.size()>MAX_CRANE_ZONES: return false
	var site: Dictionary=state.get("site",{}) if state.get("site") is Dictionary else {}
	var width: int=int(site.get("width",W))
	var height: int=int(site.get("height",H))
	for crane in cranes:
		if not crane is Dictionary or not crane.get("name") is String or crane.name.is_empty() or crane.name.length()>60: return false
		var bounds=crane.get("bounds")
		if not bounds is Array or bounds.size()!=4: return false
		for value in bounds:
			if not (value is int or value is float) or value!=floor(value): return false
		if bounds[0]<0 or bounds[1]<0 or bounds[2]<1 or bounds[3]<1 or bounds[0]+bounds[2]>width or bounds[1]+bounds[3]>height: return false
		var kg=crane.get("capacity_kg"); var hook=crane.get("hook_cm")
		if not (kg is int or kg is float) or kg<100 or kg>100000 or not (hook is int or hook is float) or hook<200 or hook>2000: return false
	return true

## Longest machine cycle a save may carry: the workplace catalogue's own bound for machine minutes.
const MAX_PROCESS_MINUTES=240
static var _catalogue_stage_by_name: Dictionary={}

## Catalogue machines get name and process_minutes; scenarios and blueprints write them
## too. station_processing_time reads process_minutes into a typed int, so a tampered value must be
## rejected here, not at runtime. A name is free text (1-60 characters, as scenario files allow), but
## a catalogue machine's name may only appear on that machine's own stage.
## The workplace stage of a catalogue machine name, or -1 for a free-text (scenario) name.
static func catalogue_stage_for_name(label: String) -> int:
	if _catalogue_stage_by_name.is_empty():
		for machine in WorkplaceCatalogue.machines(): _catalogue_stage_by_name[str(machine.name)]=int(machine.stage)
	return int(_catalogue_stage_by_name.get(label,-1))

static func valid_station_record(station) -> bool:
	if not station is Dictionary: return false
	# Type-check kind first: a crafted null, array or dictionary kind must be rejected, not raise a script error.
	var kind=station.get("kind")
	if not (kind is int or (kind is float and is_finite(kind) and kind==floor(kind))): return false
	if station.has("process_minutes"):
		var minutes=station.process_minutes
		if not (minutes is int or (minutes is float and is_finite(minutes) and minutes==floor(minutes))): return false
		if minutes<1 or minutes>MAX_PROCESS_MINUTES: return false
	if station.has("name"):
		var label=station.name
		if not label is String or label.strip_edges().is_empty() or label.length()>60: return false
		var stage: int=catalogue_stage_for_name(label)
		if stage>=0 and stage!=int(kind): return false
	return true

## Upgrades a saved state to SAVE_FORMAT in place. Idempotent; returns the state.
## Format 1 (baseline era): three stages, finished orders at stage 3, no station cost, no wellbeing.
## Format 2: eight stages with stage_count. Format 3: explicit station.cost and campaign wellbeing records.
## Format 4: the explicit mode field (E6), derived from the keys older saves used to imply it.
## A state from a newer format is left untouched so validation rejects it.
static func migrate_state(state):
	if not state is Dictionary: return state
	var format=state.get("save_format",0)
	if not (format is int or format is float) or int(format)>SAVE_FORMAT: return state
	# The journal needs both as numbers, and the validator refuses a save without them.
	for key in ["cash","minute"]: if not (state.get(key) is int or state.get(key) is float): return state
	if not state.has("stage_count"):
		var jobs=state.get("jobs")
		for job in jobs if jobs is Array else []:
			if job is Dictionary and (job.get("stage") is int or job.get("stage") is float) and int(job.stage)==CORE_STAGES: job.stage=DONE_STAGE
		var plan=state.get("crew_plan")
		if plan is Array and plan.size()==CORE_STAGES:
			for k in range(CORE_STAGES,TYPES.size()): plan.append(-1)
		state.stage_count=TYPES.size()
	if int(format)<3:
		var stations=state.get("stations")
		for station in stations if stations is Array else []:
			if station is Dictionary and not station.has("cost") and (station.get("kind") is int or station.get("kind") is float) and int(station.kind)>=0 and int(station.kind)<TYPES.size():
				station.cost=PRICES[int(station.kind)]
		if state.has("business") and not state.has("workplace"):
			var workers=state.get("workers")
			for worker in workers if workers is Array else []:
				if worker is Dictionary and not worker.has("wellbeing") and worker.get("name") is String:
					worker.wellbeing=Wellbeing.default_record(worker.name)
			if not state.has("crew_rapport"): state.crew_rapport={}
	if int(format)<4: state.mode=derive_mode(state)
	for system in systems():
		if system.has("migrate"): system.migrate.call(state)
	state.save_format=SAVE_FORMAT
	return state

## The mode an older save implied by which records it held.
static func derive_mode(state: Dictionary) -> String:
	if state.has("workplace"): return "workplace"
	var business=state.get("business")
	if business is Dictionary: return "sandbox" if business.get("sandbox",false) else "campaign"
	return "training"

func mode() -> String: return str(s.get("mode","training"))
func is_workplace() -> bool: return mode()=="workplace"
func is_sandbox() -> bool: return mode()=="sandbox"
func is_campaign() -> bool: return mode()=="campaign"
## Whether the stories of the crew run here: tiredness that shows, promises, standards, who spoke up, who is missed. Not on a day
## written for a role, in a Casual Factory or in a firm of a class market: each was measured without them, and a market firm has nobody to answer.
func crew_lives_on() -> bool:
	return is_campaign() and not s.business.has("authored_day") and not s.business.has("market_firm") and not s.get("casual_factory",false)
## Campaign or sandbox: a business with its own finance, products and shifts.
func is_business() -> bool: return mode() in ["campaign","sandbox"]

## #432: the player sends the order they chose to send themselves. After this long the dock sends it, so a forgotten order cannot keep a shift open.
const HAND_SEND_MINUTES=60
func choose_hand_send(id: int) -> void:
	s.hand_send=id

func send_order_myself(id: int) -> String:
	if shift_ended(): return "The shift has ended. This order cannot be sent now."
	if int(s.get("hand_send",-1))!=id or s.jobs[id].status!="Ready to dispatch" or not held_material_lots(s.jobs[id]).is_empty() or PublicCrisis.on_slip(s,s.jobs[id]): return "That order is not waiting for you to send it."
	var job: Dictionary=s.jobs[id]
	s.erase("hand_send")
	job.erase("output_slot")
	trace_order(job,"Sent to the customer by the owner.")
	deliver_order(job)
	return "Order sent to the customer."

func copy_model():
	var other = get_script().new()
	other.s = s.duplicate(true)
	# Nobody is there to press Send in a Ghost or a trial.
	other.s.erase("hand_send")
	# A forecast must not give away the minute of the stop that nobody is to know (#1734).
	if ManualWork.armed(other): other.s[ManualWork.KEY].armed=false
	SensorCheck.trust(other.s)
	return other

## A change that was tried on a copy becomes the real floor, with what copy_model() leaves out.
func adopt(copy) -> void:
	for key in ["hand_send",ManualWork.KEY]: if s.has(key): copy.s[key]=s[key]
	var sensed: int=SensorCheck.holder(copy.s)
	if sensed>=0 and SensorCheck.holder(s)>=0: copy.s.stations[sensed].sensor=s.stations[SensorCheck.holder(s)].sensor
	s=copy.s

## E5: log an event from a declared EventText template, so it translates without a regex.
func log_f(template: String, args: Array, context: Dictionary={}) -> void:
	if template not in EventText.TEMPLATES: push_error("Undeclared event template: "+template)
	log_event(template % args,context)

## #141: remembers in the save which shift is already in the learner record.
func mark_learner_attempt(shift: int, id: String) -> void:
	s.learner_attempt={"shift":shift,"id":id}

## #434: the next on-request hint of the case's guidance, counted for the learner record; "" when none is left.
func take_guidance_hint() -> String:
	return GuidanceLadder.take_hint(s)

func log_event(message: String, context: Dictionary={}) -> void:
	s.events.push_front("%03dm  %s" % [s.minute,message])
	if s.events.size()>8: s.events.resize(8)
	ShiftEvents.append(s,message,int(context.get("order",-1)))
	if context.has("resource") and context.has("cell"):
		s.event_history.back().resource=str(context.resource)
		s.event_history.back().cell=context.cell.duplicate()

func within_worker_calendar(worker: Dictionary, at_minute: int=-1) -> bool:
	return not worker.has("departed") and not gone_home(worker) and not (worker.has("personal_leave") and window_active(worker.personal_leave,at_minute)) and not (worker.has("incident_absences") and window_active(worker.incident_absences,at_minute)) and roster_window_active(worker,at_minute) \
		and not calendar_break_active(worker,at_minute) and not Rooms.changing(worker,s.minute if at_minute<0 else at_minute)

func calendar_break_active(worker: Dictionary, at_minute: int=-1) -> bool:
	if not worker.has("weekly_breaks") and not worker.has("weekly_unpaid_breaks"): return false
	var minute: int=s.minute if at_minute<0 else at_minute
	return window_active(worker.get("weekly_breaks",[]),(minute+OPENING_CLOCK_MINUTE)%MINUTES_PER_WEEK) or unpaid_calendar_break_active(worker,at_minute)

func unpaid_calendar_break_active(worker: Dictionary, at_minute: int=-1) -> bool:
	var minute: int=s.minute if at_minute<0 else at_minute
	return window_active(worker.get("weekly_unpaid_breaks",[]),(minute+OPENING_CLOCK_MINUTE)%MINUTES_PER_WEEK)

func calendar_break_type(worker: Dictionary, at_minute: int=-1) -> String:
	if unpaid_calendar_break_active(worker,at_minute): return "unpaid"
	return "paid" if calendar_break_active(worker,at_minute) else ""

static func valid_roster_breaks(worker: Dictionary) -> bool:
	var work=worker.get("weekly_availability",[])
	var paid=worker.get("weekly_breaks",[])
	var unpaid=worker.get("weekly_unpaid_breaks",[])
	if not weekly_breaks_fit(paid,work) or not weekly_breaks_fit(unpaid,work): return false
	for paid_break in paid:
		for unpaid_break in unpaid:
			if paid_break[0]<unpaid_break[1] and unpaid_break[0]<paid_break[1]: return false
	return true

static func weekly_breaks_fit(breaks, windows) -> bool:
	if not valid_weekly_availability(breaks) or not valid_weekly_availability(windows): return false
	for rest in breaks:
		if not windows.any(func(shift): return shift[0]<=rest[0] and shift[1]>=rest[1]): return false
	return true

func apply_weekly_roster(edits: Array) -> String:
	if edits.size()!=s.workers.size(): return "The crew changed. Reopen the roster."
	for index in edits.size():
		var entry=edits[index]
		if not entry is Dictionary or entry.get("name")!=s.workers[index].name:
			return "The crew changed. Reopen the roster."
		if not valid_weekly_availability(entry.get("weekly_availability",[])):
			return "Work hours must be ordered, with no overlapping windows."
		if not valid_roster_breaks(entry):
			return "Each break must fit inside a roster window. Paid and unpaid breaks cannot overlap."
	var changed: bool=false
	for index in edits.size():
		var entry: Dictionary=edits[index]
		var worker: Dictionary=s.workers[index]
		var was_rostered: bool=roster_window_active(worker)
		for field in ["weekly_availability","weekly_breaks","weekly_unpaid_breaks"]:
			if entry.has(field):
				if worker.get(field)!=entry[field]:
					worker[field]=entry[field].map(func(interval): return [int(interval[0]),int(interval[1])])
					changed=true
			elif worker.erase(field): changed=true
		if was_rostered!=roster_window_active(worker):
			var message: String="%s clocked %s after a roster change." % [worker.name,"in" if roster_window_active(worker) else "out"]
			log_event(message)
			if worker.job>=0: trace_order(s.jobs[worker.job],message)
	if changed: log_event("Owner updated the weekly crew roster.")
	return ""

func roster_window_active(worker: Dictionary, at_minute: int=-1) -> bool:
	var minute: int=s.minute if at_minute<0 else at_minute
	if worker.has("availability") and not window_active(worker.availability,minute): return false
	return not worker.has("weekly_availability") or window_active(worker.weekly_availability,(minute+OPENING_CLOCK_MINUTE)%MINUTES_PER_WEEK)

static func valid_weekly_availability(windows) -> bool:
	if not windows is Array or windows.size()>16: return false
	var previous_end: int=0
	for interval in windows:
		if not interval is Array or interval.size()!=2 or not Units.whole(interval[0],previous_end,MINUTES_PER_WEEK-1) \
			or not Units.whole(interval[1],int(interval[0])+1,MINUTES_PER_WEEK): return false
		previous_end=int(interval[1])
	return true

func log_roster_break(worker: Dictionary, action: String, payment: String) -> void:
	var message: String="%s %s a scheduled %s break." % [worker.name,action,payment]
	log_event(message)
	if worker.job>=0: trace_order(s.jobs[worker.job],message)

func worker_incident_active(worker: Dictionary) -> bool:
	return window_active(worker.get("incident_absences",[]))

## Routed reservations share the existing roster and factory floor.
## Ownership is derived from the tasks; there is no second reservation ledger.
func routed_tasks() -> Array:
	return s.get(RouteModel.KEY,{}).get("tasks",[]).filter(func(entry): return entry.status!="finished")

func routed_worker_reserved(worker: Dictionary) -> bool:
	for entry in routed_tasks():
		if entry.person==str(worker.name): return true
	if not s.has(RouteModel.KEY): return false
	return s.get(RouteModel.KEY,{}).get("preps",[]).any(func(prep): return prep.status=="running" and prep.person==str(worker.name))

## Match the existing authored machine overlay before considering derived IDs.
static func routed_station_matches(state: Dictionary, machine_id: String) -> Array[int]:
	var matches: Array[int]=[]
	var records: Array=state.get(RouteModel.KEY,{}).get("machines",[])
	for record in records:
		if record.id!=machine_id: continue
		for index in state.stations.size():
			var station: Dictionary=state.stations[index]
			if str(station.get("name",TYPES[int(station.kind)]))==str(record.get("name","")):
				matches.append(index)
		return matches
	for index in state.stations.size():
		if machine_id=="station-%d" % (index+1):
			matches.append(index)
	return matches

func routed_station_index(machine_id: String) -> int:
	var matches: Array[int]=routed_station_matches(s,machine_id)
	return matches[0] if not matches.is_empty() else -1

func routed_layout_addition_conflict(name: String) -> bool:
	for entry in routed_tasks():
		for record in s.get(RouteModel.KEY,{}).get("machines",[]):
			if record.id==entry.machine and str(record.get("name",""))==name:
				return true
	return false

func routed_station_reserved(station: Dictionary) -> bool:
	if routed_tasks().is_empty(): return false
	var index: int=s.stations.find(station)
	if index<0: return false
	for entry in routed_tasks():
		if routed_station_index(str(entry.machine))==index: return true
	return false

## Base availability excludes other work, but not this task's own reservation.
func routed_worker_free(worker: Dictionary) -> bool:
	if s.workers.filter(func(candidate): return str(candidate.name)==str(worker.name)).size()!=1:
		return false
	if not Crew.reserved_at(worker,int(s.minute)).is_empty() or Crew.assessing_at(self,worker,int(s.minute)) or LoadPlan.at_dock(self,worker):
		return false
	return worker.job<0 and worker.task=="Available" and worker.training==0 and worker.get("role","") not in SUPPORT_ROLES and not Practice.is_active(worker) and worker.get("break_until",0)<=s.minute and worker.get("trial_absence_until",0)<=s.minute and within_worker_calendar(worker)

## #341: whether a worker holds the process skill, read safely from saves whose numbers are still floats.
static func qualified_for(worker: Dictionary, kind: int) -> bool:
	return worker.get("skills",[]).any(func(skill): return int(skill)==kind)

func routed_task_available(entry: Dictionary) -> bool:
	var worker_found: bool=false
	var authored_qualification: bool=false
	var person: Dictionary={}
	for worker in s.workers:
		if str(worker.name)!=entry.person: continue
		if worker_found or not routed_worker_free(worker): return false
		var orders: Array=s.get(RouteModel.KEY,{}).get("work_orders",[])
		var order_id: int=int(entry.get("work_order",-1))
		if order_id>=0:
			if order_id>=orders.size(): return false
			var op: Dictionary=RouteModel.op_index(orders[order_id].definition.route).get(entry.op,{})
			if op.is_empty(): return false
			var qualification: String=str(op.get("qualification",""))
			if not qualification.is_empty():
				var qualified: bool=qualification in worker.get("qualifications",[])
				for skill in worker.skills:
					if int(skill)>=0 and int(skill)<TYPES.size() and TYPES[int(skill)].to_lower()==qualification:
						qualified=true
				if not qualified: return false
				authored_qualification=true
		worker_found=true
		person=worker
	if not worker_found: return false
	if routed_station_matches(s,str(entry.machine)).size()>1: return false
	var index: int=routed_station_index(str(entry.machine))
	var authored_machine: bool=false
	for record in s.get(RouteModel.KEY,{}).get("machines",[]):
		if record.id!=entry.machine: continue
		if not record.get("available",true) or record.get("busy",false): return false
		authored_machine=true
	if index<0: return authored_machine
	var station: Dictionary=s.stations[index]
	# #341: an operation with no authored qualification still needs the floor machine's process skill.
	if not authored_qualification and not qualified_for(person,int(station.kind)): return false
	if not station_open_for_work(station) or not shared_tool_available(station,true): return false
	if station.kind==ASSEMBLY and s.get("quality_hold",false): return false
	return not SafetyIncidents.restricted_tiles(s).has(service_cell(index))

## #271: the preparer must stay free and present for a minute to count.
func advance_preps() -> void:
	var definition: Dictionary=s.get(RouteModel.KEY,{})
	for prep in definition.get("preps",[]).filter(func(entry): return entry.status=="running"):
		var found: Array=s.workers.filter(func(worker): return str(worker.name)==prep.person)
		if found.size()!=1 or found[0].has("departed"):
			prep.status="cancelled"
			continue
		RouteModel.advance_prep(definition,prep,int(s.minute),routed_worker_free(found[0]))

func advance_routed_tasks() -> void:
	advance_preps()
	for order in s.get(RouteModel.KEY,{}).get("work_orders",[]):
		settle_work_order(order)
	for entry in routed_tasks():
		if entry.status!="running": continue
		var worked: bool=false
		if entry.has("required_minutes"):
			var before: int=int(entry.worked_minutes)
			RouteModel.advance_timed_task(entry,int(s.minute),routed_task_available(entry))
			worked=int(entry.worked_minutes)>before
		else: worked=routed_task_available(entry)
		if not worked or int(entry.get("work_order",-1))<0: continue
		for worker in s.workers:
			if str(worker.name)!=entry.person: continue
			worker.direct_paid=s.minute
			worker.direct_job=-1
			worker.direct_work_order=int(entry.work_order)

func available_for_assignment(worker: Dictionary, kind: int) -> bool:
	return not routed_worker_reserved(worker) and not CapitalPlan.installing(self,worker) and not LoadPlan.at_dock(self,worker) and worker.job<0 and worker.get("role","") not in SUPPORT_ROLES and worker.task not in ["Dock duty","Inbound dock duty","Equipment duty","To purchasing office",Vehicles.DUTY] and worker.training==0 and worker.get("break_until",0)<=s.minute \
		and worker.get("trial_absence_until",0)<=s.minute and kind in worker.skills and within_worker_calendar(worker)

## Who can take over an interrupted assignment: {"worker","path"}, or {"refusal"}. Screens ask it before they offer cover.
func cover_for(station_index: int) -> Dictionary:
	if shift_ended(): return {"refusal":"Start the next shift before handing work over."}
	if station_index<0 or station_index>=s.stations.size(): return {"refusal":"Select the interrupted machine first."}
	var station: Dictionary=s.stations[station_index]
	if station.busy<0: return {"refusal":"This machine has no interrupted assignment."}
	var original: Dictionary=s.workers[station.busy]
	if within_worker_calendar(original): return {"refusal":"This assignment is not paused by staff availability."}
	if station_outage_active(station): return {"refusal":"Wait until the machine outage ends before restarting work."}
	var job: Dictionary=s.jobs[original.job]
	var resume: bool=original.task in ["Processing","Resuming"]
	var pickup: Vector2i=cell_vec(job.cell if original.task!="Carrying" else original.cell)
	var destination: Vector2i=service_cell(station_index)
	var handoff: Vector2i=destination if resume else pickup
	var replacement: int=-1
	var route: Array=[]
	var rooms=PlannerRooms
	var room_tiles: Dictionary=rooms.parse(s.get("site",{})).get("tiles",{})
	for index in s.workers.size():
		var worker: Dictionary=s.workers[index]
		if not available_for_assignment(worker,station.kind) or (live_test(job) and ELECTRICAL not in worker.skills): continue
		if not rooms.access_issue(self,room_tiles,station_index,index,true).is_empty(): continue
		var start: Vector2i=cell_vec(worker.cell)
		var candidate: Array=operational_path(start,handoff)
		if candidate.is_empty() and start!=handoff: continue
		if replacement<0 or candidate.size()<route.size():
			replacement=index
			route=candidate
	if replacement<0: return {"refusal":"No available qualified backup can reach this work."}
	return {"worker":replacement,"path":route}

func handover_incident(station_index: int) -> String:
	var cover: Dictionary=cover_for(station_index)
	if cover.has("refusal"): return cover.refusal
	var station: Dictionary=s.stations[station_index]
	var original: Dictionary=s.workers[station.busy]
	var job: Dictionary=s.jobs[original.job]
	var resume: bool=original.task in ["Processing","Resuming"]
	var pickup: Vector2i=cell_vec(job.cell if original.task!="Carrying" else original.cell)
	var replacement: int=cover.worker
	var backup: Dictionary=s.workers[replacement]
	backup.job=job.id
	backup.station=station_index
	backup.task="Resuming" if resume else "To pickup"
	backup.path=cover.path
	backup.remaining=original.remaining if resume else 0
	backup.processing_total=original.get("processing_total",original.remaining) if resume else 0
	if original.task=="Carrying": job.cell=[pickup.x,pickup.y]
	original.job=-1
	original.station=-1
	original.task="Available"
	original.path=[]
	original.remaining=0
	station.busy=replacement
	var message: String="Owner assigned %s to cover %s on order %02d." % [backup.name,original.name,job.id+1]
	trace_order(job,message)
	log_event(message)
	return message

func preferred_worker(kind: int) -> int:
	var preferences: Array=s.get("crew_plan",empty_crew_plan())
	var index: int=preferences[kind]
	if index<0 or index>=s.workers.size() or kind not in s.workers[index].skills: return -1
	return index

## E4: the UI changes state only through these, so every write sits beside its rule.
const POLICIES=["Due date","High value"]
const MIN_WIP_CAP=2
const MAX_WIP_CAP=8
const FACTORY_FINISHES=3

func set_wip_cap(cap: int) -> String:
	if cap<MIN_WIP_CAP or cap>MAX_WIP_CAP: return "The WIP limit is %d to %d orders." % [MIN_WIP_CAP,MAX_WIP_CAP]
	s.cap=cap
	return ""

func set_dispatch_policy(policy: String) -> String:
	if policy not in POLICIES: return "Dispatch priority is earliest due date or highest value."
	s.policy=policy
	return ""

## PX-030: a cosmetic floor finish; cost, function and status cues do not depend on it.
func set_factory_finish(finish: int) -> String:
	if finish<0 or finish>=FACTORY_FINISHES: return "Choose one of the three factory finishes."
	s.factory_finish=finish
	return ""

## The guided first shift's teaching due dates, in order.
func set_due_dates(dues: Array) -> void:
	for index in mini(dues.size(),s.jobs.size()): s.jobs[index].due=int(dues[index])

func cycle_contract() -> void:
	if s.has("business"): s.business.contract="Custom" if s.business.contract=="Repeat" else "Repeat"

## Steps the business lead through no lead (-1) and each worker; a backup cannot also be the lead.
func cycle_business_lead() -> void:
	if not s.has("business"): return
	var b: Dictionary=s.business
	b.lead=(b.lead+2)%(s.workers.size()+1)-1
	if b.get("purchasing_backup",-1)==b.lead: b.erase("purchasing_backup")

## The lead by name, for a page that needs one now.
func name_business_lead(index: int) -> String:
	if not s.has("business") or not SafetyIncidents.present(self,index): return "Choose somebody who is at work now."
	s.business.lead=index
	if s.business.get("purchasing_backup",-1)==index: s.business.erase("purchasing_backup")
	return "%s is now the business lead." % s.workers[index].name

func record_tooling_trial(index: int, trial: Dictionary) -> void:
	if index>=0 and index<s.stations.size(): s.stations[index].tooling_trial=trial

func set_record(key: String, value) -> void:
	assert(key in ["plan_adoption","workshop_guide","sandbox_goal","scheduling_rules","reflection","guidance","shift_track","replay_objective","player_campaign","changed_rule"],"set_record only stores whole records the caller validated")
	s[key]=value

func set_crew_plan(preferences: Array) -> String:
	if shift_ended(): return "Open the next shift before changing the crew plan."
	if preferences.is_empty() or preferences.size()>TYPES.size(): return "Choose one preference per process."
	preferences=preferences.duplicate()
	while preferences.size()<TYPES.size(): preferences.append(-1)
	for kind in TYPES.size():
		var index=preferences[kind]
		if not index is int or index<-1 or index>=s.workers.size(): return "Choose a valid worker."
		if index>=0 and kind not in s.workers[index].skills:
			return "%s is not qualified for %s." % [s.workers[index].name,TYPES[kind]]
	if preferences==s.get("crew_plan",empty_crew_plan()): return "The crew plan is already in effect."
	s.crew_plan=preferences.duplicate()
	log_event("Crew plan changed. Active assignments continue.")
	return "Crew plan saved for upcoming assignments."

func toggle_constraint_release() -> String:
	var enabled: bool=s.get("release_rule","Standard")!="Constraint"
	s.release_rule="Constraint" if enabled else "Standard"
	var summary=constraint_release_summary()
	log_event(summary)
	return summary

func constraint_release_summary() -> String:
	if s.get("release_rule","Standard")!="Constraint":
		return "Standard release · uses the site WIP limit."
	var plan=constraint_release_plan()
	if plan.is_empty(): return "Constraint release · no remaining production load."
	return "Constraint release · %s · %d/%d batches committed to this process." % [
		TYPES[plan.kind],plan.active,plan.limit]

func remaining_operations(job: Dictionary) -> Array:
	if job.has("route"): return job.route.slice(int(job.route_index))
	return range(int(job.stage),CORE_STAGES) if int(job.stage)<CORE_STAGES else []

func constraint_release_plan() -> Dictionary:
	var workload=[]
	workload.resize(TYPES.size()); workload.fill(0)
	var active=workload.duplicate()
	for job in live_jobs():
		if job.status not in ["Backlog","Waiting","Assigned","Automated transfer","Blocked output"]: continue
		var committed: Array=[]
		for kind in remaining_operations(job):
			workload[kind]+=1
			if job.status!="Backlog" and kind not in committed:
				committed.append(kind)
				active[kind]+=1
	var best={}
	var pressure: float=-1.0
	for kind in TYPES.size():
		if workload[kind]==0: continue
		var machines: int=0
		var cycle_total: int=0
		for station in s.stations:
			if station.kind!=kind or station_outage_active(station) or station.get("broken",false) or station.get("service_left",0)>0 or station.get("fixture_ready",0)>s.minute: continue
			machines+=1
			cycle_total+=int(station.get("process_minutes",DURATIONS[kind]))
		var crew: int=0
		for worker in s.workers:
			if kind in worker.skills and worker.training==0 and not worker_incident_active(worker):
				crew+=1
		var capacity=mini(machines,crew)
		var cycle: float=float(cycle_total)/machines if machines>0 else DURATIONS[kind]
		var score: float=INF if capacity==0 else workload[kind]*cycle/capacity
		if score<=pressure: continue
		pressure=score
		best={"kind":kind,"limit":capacity+1,"active":active[kind]}
	return best

## The orders that can still change: everything from the first one that is not settled. Every simulated
## minute reads this, so a long game does not re-read its whole order history. A settled order never changes back.
var settled_of: Array=[]
var settled_count: int=0
func live_jobs() -> Array:
	if not is_same(settled_of,s.jobs) or settled_count>s.jobs.size():
		settled_of=s.jobs
		settled_count=0
	while settled_count<s.jobs.size() and OrderStatus.is_settled(s.jobs[settled_count]): settled_count+=1
	return s.jobs.slice(settled_count) if settled_count>0 else s.jobs

## #371: of those, the orders on the floor in view. With one site, all of them.
func floor_jobs() -> Array:
	return live_jobs().filter(func(job): return SiteMarket.takes(s,job)) if s.has(SiteMarket.KEY) else live_jobs()

func active_count() -> int:
	return floor_jobs().filter(OrderStatus.is_wip).size()

func cell_vec(cell) -> Vector2i:
	return Vector2i(int(cell[0]),int(cell[1]))

func site_width() -> int:
	return s.get("site",{}).get("width",W)

func site_height() -> int:
	return s.get("site",{}).get("height",H)

func receiving_cell() -> Vector2i:
	return cell_vec(s.get("site",{}).get("receiving",[0,5]))

func dispatch_cell() -> Vector2i:
	return cell_vec(s.get("site",{}).get("dispatch",s.get("site",{}).get("receiving",[0,5])))

func floor_has(cell: Vector2i) -> bool:
	if cell.x<0 or cell.y<0 or cell.x>=site_width() or cell.y>=site_height(): return false
	var mask: Array=s.get("site",{}).get("mask",[])
	return mask.is_empty() or mask[cell.y][cell.x]=="."

func footprint_size(station: Dictionary) -> Vector2i:
	var size=cell_vec(station.get("footprint",[1,1]))
	return Vector2i(size.y,size.x) if int(station.get("rotation",0))%2==1 else size

func station_cells(station: Dictionary) -> Array[Vector2i]:
	var anchor=cell_vec(station.cell)
	var size=footprint_size(station)
	var cells: Array[Vector2i]=[]
	for y in size.y:
		for x in size.x:
			if shape_filled(station,Vector2i(x,y)): cells.append(anchor+Vector2i(x,y))
	return cells

## HC-11: a machine may cover only part of its footprint box. `shape` is drawn unturned, one "#."-string per row.
static func valid_shape(shape, footprint) -> bool:
	if not shape is Array or shape.size()!=int(footprint[1]): return false
	for row in shape:
		if not row is String or row.length()!=int(footprint[0]) or not row.replace("#","").replace(".","").is_empty(): return false
	var columns: Array=range(int(footprint[0]))
	return "#" in shape.front() and "#" in shape.back() and shape.any(func(row): return row[columns.front()]=="#") and shape.any(func(row): return row[columns.back()]=="#")

## Whether the tile `local` of the turned footprint box is part of the machine.
static func shape_filled(station: Dictionary, local: Vector2i) -> bool:
	if not station.has("shape"): return true
	var box:=Vector2i(int(station.footprint[0]),int(station.footprint[1]))
	var at: Vector2i=local
	match int(station.get("rotation",0)):
		1: at=Vector2i(local.y,box.y-1-local.x)
		2: at=box-Vector2i.ONE-local
		3: at=Vector2i(box.x-1-local.y,local.x)
	return station.shape[at.y][at.x]=="#"

func blocked(cell: Vector2i, ignored: int = -1) -> bool:
	if not floor_has(cell) or belt_occupancy().has(cell): return true
	for i in s.stations.size():
		if i!=ignored:
			var station: Dictionary=s.stations[i]
			if Rect2i(cell_vec(station.cell),footprint_size(station)).has_point(cell) and shape_filled(station,cell-cell_vec(station.cell)): return true
	return false

var room_edges_hash: int=-1
var room_edge_cache: Dictionary={}

func room_edges() -> Dictionary:
	var site: Dictionary=s.get("site",{})
	if site.get("rooms",[]).is_empty(): return {}
	var fingerprint=hash([site.rooms,site_width(),site_height()])
	if fingerprint!=room_edges_hash:
		room_edges_hash=fingerprint
		room_edge_cache=PlannerRooms.room_boundaries(self)
	return room_edge_cache

func walking_step_allowed(from: Vector2i, to: Vector2i) -> bool:
	return room_edges().get(from+to,true) and Zones.allows_step(Zones.direction_map(s.get("site",{})),from,to)

func path_between(start: Vector2i, target: Vector2i, closed: Vector2i=Vector2i(-1,-1), restrictions: Dictionary={}) -> Array:
	if start==target or not floor_has(start) or not floor_has(target): return []
	return route_in(path_context(closed,restrictions),start,target)

## Everything a walking route depends on, built once: tiles that block walking, the site shape, one-way
## aisles and room walls. Restricted tiles block every step but the start, which a search never re-enters.
func path_context(closed: Vector2i=Vector2i(-1,-1), restrictions: Dictionary={}) -> Dictionary:
	var occupied: Dictionary=belt_occupancy()
	if floor_has(closed): occupied[closed]=true
	for station in s.stations:
		for tile in station_cells(station): occupied[tile]=true
	var blocked_tiles: Dictionary=occupied.duplicate()
	for tile in restrictions: blocked_tiles[tile]=true
	return {"occupied":occupied,"blocked":blocked_tiles,"restrictions":restrictions,"width":site_width(),"height":site_height(),
		"mask":s.get("site",{}).get("mask",[]),"directions":Zones.direction_map(s.get("site",{})),"boundaries":room_edges(),"searches":{}}

## The route path_between() finds, using `context` from path_context(). With `context.searches` the search
## from each start runs once to the whole floor and every target reads its route from it. A breadth-first
## search reaches each tile from the same neighbour whether it stops early or not, so the route is identical.
func route_in(context: Dictionary, start: Vector2i, target: Vector2i, keep: bool=true) -> Array:
	if start==target or not floor_has(start) or not floor_has(target): return []
	if context.occupied.has(start) or context.occupied.has(target) or context.restrictions.has(target): return []
	var previous: PackedInt32Array
	if context.searches.has(start):
		previous=context.searches[start]
	elif keep and not context.get("single",true):
		previous=search_from(context,start,Vector2i(-1,-1))
		context.searches[start]=previous
	else:
		previous=search_from(context,start,target)
	var width: int=context.width
	var cursor: int=target.y*width+target.x
	if previous[cursor]<0: return []
	var route: Array = []
	var from: int=start.y*width+start.x
	while cursor!=from:
		route.append([cursor%width,cursor/width])
		cursor=previous[cursor]
	route.reverse()
	return route

## Breadth-first search from `start`; stops once `target` is reached (no target: searches the whole floor).
## Tiles are numbered row by row. Each reached tile holds the number of the tile it was reached from, the others -1.
func search_from(context: Dictionary, start: Vector2i, target: Vector2i) -> PackedInt32Array:
	if not context.has("exits"): context.exits=tile_exits(context)
	var exits: PackedByteArray=context.exits
	var width: int=context.width
	var goal: int=target.y*width+target.x if target.x>=0 else -1
	var first: int=start.y*width+start.x
	var previous:=PackedInt32Array()
	previous.resize(exits.size())
	previous.fill(-1)
	previous[first]=first
	var queue:=PackedInt32Array([first])
	var index: int=0
	while index<queue.size():
		var here: int=queue[index]
		index+=1
		var open: int=exits[here]
		for d in 4: # in the order of STEPS, which decides between routes of the same length
			if not open&(1<<d): continue
			var next: int=here+(1 if d==0 else width if d==1 else -1 if d==2 else -width)
			if previous[next]>=0: continue
			previous[next]=here
			if next==goal: return previous
			queue.append(next)
	return previous

## For every tile the steps a walker may take from it, one bit per entry of STEPS.
func tile_exits(context: Dictionary) -> PackedByteArray:
	var width: int=context.width
	var height: int=context.height
	var exits:=PackedByteArray()
	exits.resize(width*height)
	exits.fill(15)
	var inside:=Rect2i(0,0,width,height)
	var shut=func(from: Vector2i, d: int) -> void: if inside.has_point(from): exits[from.y*width+from.x]&=~(1<<d)
	var closed: Array=context.blocked.keys()
	for y in height:
		shut.call(Vector2i(width-1,y),0)
		shut.call(Vector2i(0,y),2)
		if not context.mask.is_empty(): for x in width: if context.mask[y][x]!=".": closed.append(Vector2i(x,y))
	for x in width:
		shut.call(Vector2i(x,height-1),1)
		shut.call(Vector2i(x,0),3)
	for tile in closed: for d in 4: shut.call(tile-STEPS[d],d)
	for edge in context.boundaries: # keyed by the sum of its two tiles (planner_rooms.room_boundaries)
		if context.boundaries[edge]: continue
		var d: int=0 if edge.x%2!=0 else 1
		var tile: Vector2i=(edge-STEPS[d])/2
		shut.call(tile,d)
		shut.call(tile+STEPS[d],d+2)
	for tile in context.directions: # one-way: in and out of the tile only its own way
		for d in 4:
			if STEPS[d]==context.directions[tile]: continue
			shut.call(tile,d)
			shut.call(tile-STEPS[d],d)
	return exits

const STEPS=[Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0),Vector2i(0,-1)]

func operational_path(start: Vector2i, target: Vector2i) -> Array:
	return path_between(start,target,Vector2i(-1,-1),SafetyIncidents.restricted_tiles(s))

## The tile the operator stands on for a machine of `footprint` placed at `cell` and turned `rotation`; the placement preview uses it too.
static func service_tile(cell: Vector2i, rotation: int, footprint: Vector2i) -> Vector2i:
	var size: Vector2i=Vector2i(footprint.y,footprint.x) if rotation%2==1 else footprint
	var offset: Vector2i=SERVICE_DIRECTIONS[rotation]
	if offset==Vector2i.DOWN: offset.y=size.y
	if offset==Vector2i.RIGHT: offset.x=size.x
	return cell+offset

func service_cell(index: int) -> Vector2i:
	var station: Dictionary=s.stations[index]
	var size=footprint_size(station)
	var offset: Vector2i=SERVICE_DIRECTIONS[station.get("rotation",0)]
	if offset==Vector2i.DOWN: offset.y=size.y
	if offset==Vector2i.RIGHT: offset.x=size.x
	if station.has("shape"):
		# The operator stands against the first part of the machine along that side.
		var along: Vector2i=Vector2i.RIGHT if offset.x==0 else Vector2i.DOWN
		var inward: Vector2i=offset-SERVICE_DIRECTIONS[station.get("rotation",0)]
		for step in (size.x if offset.x==0 else size.y):
			if shape_filled(station,inward+along*step): return cell_vec(station.cell)+offset+along*step
	return cell_vec(station.cell)+offset

func valid_layout() -> bool:
	var entry=receiving_cell()
	# A single search from receiving covers every outbound target. Reverse routes
	# still respect one-way aisles and need only a single destination per start.
	var context=path_context()
	context.single=false
	if not floor_has(entry) or context.occupied.has(entry): return false
	var occupied: Dictionary=belt_occupancy()
	for station in s.stations:
		for cell in station_cells(station):
			if not floor_has(cell) or cell==entry or cell==dispatch_cell() or occupied.has(cell): return false
			occupied[cell]=true
	var targets: Array[Vector2i]=[]
	for incident in s.get("safety_incidents",[]):
		for tile in incident.get("zone",[]):
			if not floor_has(cell_vec(tile)) or context.occupied.has(cell_vec(tile)): return false
	var directional: bool=not context.directions.is_empty()
	if s.get("site",{}).has("dispatch"): targets.append(dispatch_cell())
	for link in s.get("links",[]):
		if not belt_error(link).is_empty(): return false
		targets.append(cell_vec(link.from))
		targets.append(cell_vec(link.to))
	for i in s.stations.size():
		targets.append(service_cell(i))
		if s.stations[i].get("output_buffer",0)>0:
			for other in s.stations.size():
				if other!=i and service_cell(other)==service_cell(i): return false
	for worker in s.workers:
		targets.append(cell_vec(worker.cell))
	for job in floor_jobs():
		if OrderStatus.is_on_floor(job): targets.append(cell_vec(job.cell))
	for target in targets:
		if target!=entry and route_in(context,entry,target).is_empty(): return false
		if directional and target!=entry and route_in(context,target,entry,false).is_empty(): return false
	return warehouse_layout_valid(context)

func warehouse_layout_valid(context: Dictionary={}) -> bool:
	var warehouse: Dictionary=s.get("supply",{}).get("warehouse",{})
	var entry=receiving_cell()
	for rack in warehouse.get("locations",[]):
		if context.is_empty():
			context=path_context()
			context.single=false
		var cell=cell_vec(rack.cell)
		if cell==entry or cell==dispatch_cell() or context.occupied.has(cell) or has_service_endpoint(cell): return false
		if route_in(context,entry,cell).is_empty() or route_in(context,cell,entry,false).is_empty(): return false
	return true

## Between shifts nothing can be built. Only a single case is worth restarting; a business goes on to its next shift.
func layout_closed() -> String:
	return "Continue to the next shift first, then change the layout." if is_business() else "Restart the shift to change the layout."

func training_closed() -> String:
	return "Continue to the next shift first, then start training." if is_business() else "Restart the shift to start training."

func place(kind: int, cell: Vector2i, move_index: int = -1, rotation: int = 0, preview: bool = false, dimensions: Vector2i=Vector2i.ONE, price: int = -1) -> String:
	if shift_ended(): return layout_closed()
	if move_index<0 and routed_layout_addition_conflict(str(TYPES[kind])):
		return "Wait for the station's current work to finish."
	if dimensions.x<1 or dimensions.y<1 or dimensions.x>6 or dimensions.y>6: return "Choose a machine footprint from 1 to 6 tiles per side."
	var candidate={"cell":[cell.x,cell.y],"rotation":rotation,"footprint":[dimensions.x,dimensions.y]}
	if move_index>=0:
		candidate.footprint=s.stations[move_index].get("footprint",[1,1])
		if s.stations[move_index].has("shape"): candidate.shape=s.stations[move_index].shape
	var footprint=station_cells(candidate)
	for tile in footprint:
		if blocked(tile,move_index) or tile==receiving_cell() or tile==dispatch_cell(): return "Choose free floor tiles away from receiving and dispatch."
	for w in s.workers:
		if footprint.has(cell_vec(w.cell)): return "A person is occupying that tile. Run the shift until they move, or choose another tile."
	for j in floor_jobs():
		if OrderStatus.is_on_floor(j) and footprint.has(cell_vec(j.cell)): return "Work in progress occupies that tile. Run the shift until it moves on, or choose another tile."
	if move_index>=0 and (not station_available(s.stations[move_index]) or station_output_count(move_index)>0): return "Wait until this station is idle before relocating it."
	var cost = 100 if move_index>=0 else (price if price>=0 else PRICES[kind])
	if s.cash<cost: return "Insufficient cash for this change. Wait for customer payments or choose a cheaper option."
	var before = s.stations.duplicate(true)
	if move_index>=0: s.stations[move_index].merge({"cell":[cell.x,cell.y],"rotation":rotation},true)
	else:
		var placed: Dictionary=candidate.merged({"kind":kind,"busy":-1,"worked":0})
		if price>=0: placed.cost=price
		s.stations.append(placed)
	if not valid_layout():
		s.stations=before
		return "Keep service tiles, workers and batches connected to receiving."
	if preview:
		s.stations=before
		return ""
	if move_index<0: CapitalPlan.installed(self,s.stations.back())
	record_layout(before,cost)
	replan_travel()
	spend(cost)
	if s.get("friday",false): s.interventions+=cost
	log_event("Relocated station (%s)." % dollars(100) if move_index>=0 else "Installed %s (%s)." % [TYPES[kind],dollars(cost)])
	return "Layout updated. Compare travel and delivery against the Ghost."

## Places a workplace-catalogue machine: charges its game price and applies its processing time,
## workpiece limits and output buffer, exactly as the build catalogue does.
func place_catalogue_machine(machine: Dictionary, cell: Vector2i, rotation: int=0) -> String:
	if not machine.has("stage") or not machine.has("footprint"): return "Choose a catalogue machine."
	if routed_layout_addition_conflict(str(machine.name)):
		return "Wait for the station's current work to finish."
	var footprint=Vector2i(int(machine.footprint[0]),int(machine.footprint[1]))
	var message: String=place(int(machine.stage),cell,-1,rotation,false,footprint,WorkplaceCatalogue.game_price(machine))
	if not message.begins_with("Layout updated"): return message
	var station: Dictionary=s.stations.back()
	station.merge({"name":str(machine.name),"process_minutes":int(machine.minutes),"max_workpiece":{"kg":int(machine.max_kg),"cm":int(machine.max_cm)},
		"output_buffer":clampi(int(machine.output_buffer),0,8)},true)
	if not layout_history.is_empty() and layout_history.back().removed<0:
		layout_history.back().after=s.stations.duplicate(true)
	return message

func dismantle_station(index: int) -> String:
	if shift_ended(): return "Start a new shift to change the layout."
	for entry in routed_tasks()+RouteModel.open_preps(s.get(RouteModel.KEY,{})):
		if routed_station_index(str(entry.machine))>=index and index>=0:
			return "Wait for the station's current work to finish."
	if index<0 or index>=s.stations.size(): return "Select a station first."
	var station: Dictionary=s.stations[index]
	if not s.get("safety_incidents",[]).is_empty(): return "This exercise uses fixed machine IDs for incident records. Relocate machines instead."
	if station.has("planned_service"): return "Cancel pending maintenance before dismantling this station."
	var tie: String=station_tie(index)
	if not tie.is_empty(): return tie
	if UtilityInterruption.open_outage(s): return "Restore the power outage before dismantling a machine."
	if station.busy>=0 or station.has("blocked_job") or station_output_count(index)>0 or station.get("service_left",0)>0 or station.get("fixture_ready",0)>s.minute:
		return "Wait for the station's current work to finish."
	var credit: int=resale(station)
	if credit<0 and s.cash<-credit: return "Insufficient cash for this change. Wait for customer payments or choose a cheaper option."
	var before: Array=s.stations.duplicate(true)
	var context: Dictionary=layout_context()
	s.stations.remove_at(index)
	# Finished loads name machines by position too; their trails go with the old numbering.
	if s.has("fleet"): s.fleet.moves=s.fleet.moves.filter(func(move): return not move_names_from(move,index))
	for worker in s.workers:
		if worker.station>index: worker.station-=1
	var records: Dictionary=station_records()
	UtilityInterruption.drop_station(s,index)
	renumber_station_records(index,-1)
	record_layout(before,-credit,index)
	layout_history.back().merge({"context_before":context,"context_after":layout_context(),"records_before":records,"records_after":station_records()},true)
	spend(-credit)
	if s.get("friday",false): s.interventions-=credit
	replan_travel()
	var message="Dismantled %s. Resale credit: %s." % [TYPES[station.kind],dollars(credit)]
	if credit<0:
		message="Dismantled %s. Haulage of a broken machine: $%d." % [TYPES[station.kind],-credit]
		log_f("Dismantled %s. Haulage of a broken machine: $%d.",[TYPES[station.kind],-credit])
	else: log_event(message)
	return message

## Why open records or work keep the machine at `index` in the list, or "".
func station_tie(index: int) -> String:
	if station_records_from(index): return "Maintenance, safety or hazard records name this machine by position. Relocate it instead."
	if Crew.open_follow_up_at(s,index): return "Close the open follow-up on this machine before dismantling it."
	if s.get("fleet",{}).get("moves",[]).any(func(move): return move.status!="Done" and move_names_from(move,index)): return "Wait for the vehicle loads to arrive before dismantling a machine."
	return ""

static func move_names_from(move: Dictionary, index: int) -> bool:
	return [move.from,move.to].any(func(end): return end.kind=="station" and int(end.index)>=index)

## Copies of the records that go with a machine that leaves the floor, and the crew they name by position.
func station_records() -> Dictionary:
	var kept: Dictionary={"crew":s.workers.map(func(worker): return worker.name)}
	for key in ["floor_walks","safety_walk",ClaimWalk.KEY,EnergyWalk.KEY,SafetyAuthority.KEY,SafetyErgonomics.KEY,UtilityInterruption.KEY]:
		if s.has(key): kept[key]=s[key].duplicate(true)
	return kept

## Records that name machines by position follow the list: by -1 when the machine at `index` goes, 1 when it is put back.
func renumber_station_records(index: int, by: int) -> void:
	for system in [SafetyAuthority,SafetyErgonomics]:
		if by<0: system.drop_station(s,index)
		else: system.insert_station(s,index)
	if s.has("floor_walks"): s.floor_walks=shifted(s.floor_walks,index,by)
	if s.has("safety_walk"):
		for part in ["key","notes"]: s.safety_walk[part]=shifted(s.safety_walk[part],index,by)
	if s.has(ClaimWalk.KEY):
		for part in ["sheet","notes"]: s[ClaimWalk.KEY][part]=shifted(s[ClaimWalk.KEY][part],index,by)
	if s.has(EnergyWalk.KEY):
		for part in ["key","notes","off"]: s[EnergyWalk.KEY][part]=shifted(s[EnergyWalk.KEY][part],index,by)
	for worker in s.workers:
		if not worker.get("duty",{}).has("station"): continue
		var at: int=int(worker.duty.station)
		if by<0 and at==index: worker.duty.erase("station")
		elif at>=index: worker.duty.station=at+by

static func shifted(entries: Array, index: int, by: int) -> Array:
	var kept: Array=entries.filter(func(entry): return by>0 or int(entry.station)!=index)
	for entry in kept:
		if int(entry.station)>=index: entry.station=int(entry.station)+by
	return kept

## True when a stored record names this machine or a later one by its position, which removal would shift.
func station_records_from(index: int) -> bool:
	var lists: Array=[s.get(Delegation.KEY,{}).get("cases",[]),s.get(Hazards.KEY,{}).get("areas",[]),
		s.get(Maintenance.KEY,{}).get("orders",[]),s.get(SafetyIncidents.REPORTS,{}).get("reports",[])]
	if lists.any(func(list): return list.any(func(entry): return int(entry.get("station",-1))>=index)): return true
	if s.get(Maintenance.KEY,{}).has("hazard"): return true
	return s.get(Maintenance.CONTINUITY,{}).get("events",[]).any(func(event): return event.stations.any(func(at): return int(at)>=index))

func record_layout(before: Array, cost: float, removed: int=-1) -> void:
	if not layout_history.is_empty() and (layout_history.back().minute!=s.minute or layout_history.back().after!=before):
		layout_history.clear()
		SitePlacement.drop_oldest(self)
	layout_redo.clear()
	SitePlacement.redo_stack(self).clear()
	layout_history.append({"minute":s.minute,"before":before,"after":s.stations.duplicate(true),"cost":cost,"removed":removed})
	if layout_history.size()>LAYOUT_HISTORY_LIMIT and not layout_joining:
		layout_history.pop_front()
		SitePlacement.drop_oldest(self)

## Tries a change of several machines on a copy, then makes it, as one step of the history (#1910). `work` takes the model
## and returns why it cannot, or "".
func layout_together(work: Callable) -> String:
	var refused: String=work.call(copy_model())
	if not refused.is_empty(): return refused
	var earlier: Array[Dictionary]=layout_history
	layout_history=[]
	layout_joining=true
	work.call(self)
	layout_joining=false
	var steps: Array[Dictionary]=layout_history
	layout_history=earlier
	if steps.is_empty(): return ""
	record_layout(steps[0].before,steps.reduce(func(sum,step): return sum+step.cost,0.0))
	layout_history.back().steps=steps
	if steps[0].has("context_before"): layout_history.back().merge({"context_before":steps[0].context_before,"context_after":steps[-1].context_after})
	return ""

## Blueprint history includes link and zone topology; unrelated edits invalidate undo.
func layout_context() -> Dictionary:
	var result: Dictionary={}
	for key in ["site","links",UtilityInterruption.KEY]:
		if s.has(key): result[key]=s[key].duplicate(true)
	return result

func restore_layout_context(context: Dictionary) -> void:
	for key in ["site","links",UtilityInterruption.KEY]:
		if context.has(key): s[key]=context[key].duplicate(true)
		else: s.erase(key)

func undo_layout() -> String:
	if layout_history.is_empty(): return "There is no layout edit to undo."
	var edit: Dictionary=layout_history.back()
	if s.minute!=edit.minute or s.stations!=edit.after or (edit.has("context_after") and layout_context()!=edit.context_after):
		return "Undo requires an unchanged floor and no elapsed time."
	if edit.has("closed"): return "There is no layout edit to undo."
	if edit.cost<0 and s.cash < -edit.cost: return "Insufficient cash to reverse the resale credit. Wait for customer payments or choose a cheaper option."
	var error=apply_layout_history(edit,false)
	if not error.is_empty(): return error
	layout_history.pop_back()
	layout_redo.append(edit)
	log_event("Undid layout change.")
	return "Layout change undone."

func redo_layout() -> String:
	if layout_redo.is_empty(): return "There is no layout edit to redo."
	var edit: Dictionary=layout_redo.back()
	if s.minute!=edit.minute or s.stations!=edit.before or (edit.has("context_before") and layout_context()!=edit.context_before):
		return "Redo requires an unchanged floor and no elapsed time."
	if edit.cost>0 and s.cash<edit.cost: return "Insufficient cash to redo this layout change. Wait for customer payments or choose a cheaper option."
	var error=apply_layout_history(edit,true)
	if not error.is_empty(): return error
	layout_redo.pop_back()
	layout_history.append(edit)
	log_event("Redid layout change.")
	return "Layout change redone."

func apply_layout_history(edit: Dictionary, forward: bool) -> String:
	if edit.has("steps"):
		for model in [copy_model(),self]: # first on a copy: all of the group or none
			for index in edit.steps.size():
				var step: Dictionary=edit.steps[index if forward else -1-index]
				var refused: String=model.apply_layout_history(step if model==self else step.duplicate(true),forward)
				if not refused.is_empty(): return refused
		return ""
	if not routed_tasks().is_empty():
		return "Wait for the station's current work to finish."
	var going: Array=range((edit.after if forward else edit.before).size(),s.stations.size()) if edit.removed<0 else ([edit.removed] if forward else [])
	for index in going:
		var tie: String=station_tie(index)
		if not tie.is_empty(): return tie
		if UtilityInterruption.open_outage(s) and s[UtilityInterruption.KEY].circuits.values().any(func(fed): return fed.any(func(at): return int(at)>=index)): return "Restore the power outage before dismantling a machine."
	var previous: Array=s.stations
	var previous_context=layout_context()
	if edit.has("context_before"): restore_layout_context(edit.context_after if forward else edit.context_before)
	s.stations=(edit.after if forward else edit.before).duplicate(true)
	if not valid_layout():
		s.stations=previous
		restore_layout_context(previous_context)
		return "The edit would block a worker, batch, or station access. Leave a clear path, or choose another tile."
	var now: Dictionary=station_records()
	if not going.is_empty():
		going.reverse()
		for gone in going:
			# A dismantling brings its own circuits back above; a purchase has none stored.
			if edit.removed<0: UtilityInterruption.drop_station(s,gone)
			renumber_station_records(gone,-1)
		edit.merge({"records_before":now,"records_after":station_records()},true)
	else:
		if edit.removed>=0: renumber_station_records(edit.removed,1)
		# The machine gets its own records back, unless that record or the crew changed after it went.
		for key in edit.get("records_before",{}):
			if key!="crew" and now.crew==edit.records_before.crew and now.get(key)==edit.records_after.get(key): s[key]=edit.records_before[key].duplicate(true)
	if edit.removed>=0:
		for worker in s.workers:
			if forward and worker.station>edit.removed: worker.station-=1
			elif not forward and worker.station>=edit.removed: worker.station+=1
	var cost: float=edit.cost if forward else -edit.cost
	spend(cost)
	if s.get("friday",false): s.interventions+=cost
	replan_travel()
	return ""

func replan_travel() -> void:
	# Recalculate outstanding travel after any layout change, preserving pickup phase.
	for w in s.workers:
		if w.task in ["To pickup","Carrying","Resuming"]:
			var target = cell_vec(s.jobs[w.job].cell) if w.task=="To pickup" else service_cell(w.station)
			w.path=operational_path(cell_vec(w.cell),target)
		# #1935: a stroll without work stops where a wall now stands.
		if w.get("duty",{}).has("route"):
			var at: Vector2i=cell_vec(w.duty.get("at",w.cell))
			for tile in w.duty.route:
				if not walking_step_allowed(at,cell_vec(tile)):
					w.duty.erase("route")
					break
				at=cell_vec(tile)

func train(index: int) -> String:
	if shift_ended(): return training_closed()
	var w = s.workers[index]
	if w.has("departed"): return "%s has left the company." % w.name
	if Practice.ready(w): return "Sign off supervised practice before starting a course."
	if routed_worker_reserved(w) or w.job!=-1 or w.task in ["Dock duty","Inbound dock duty","Equipment duty"] or w.training>0 or w.get("break_until",0)>s.minute: return "Training requires an available worker."
	var open: Array=training_gaps(w)
	if open.is_empty(): return "Already qualified for every process in this workplace."
	if s.cash<300: return "Training requires $300."
	w.train_kind=open[0]
	w.training=30
	w.task="Training"
	spend(300)
	if s.get("friday",false): s.interventions+=300
	log_event("%s begins 30-minute %s training." % [w.name,TYPES[w.train_kind]])
	Rooms.note_training(self,w,30)
	Chances.mark(self,w,"training")
	return "Training started. This person is unavailable for 30 simulated minutes."

## PX-045 (sweep): pre-choice comparison of paid course, supervised practice and deferral.
func compare_development(index: int) -> Dictionary:
	return DevelopmentChoice.compare(self,index)

## PX-069 (sweep): cost and downtime of adopting a Ghost plan whose opening state is given.
func plan_adoption_disclosure(plan_state: Dictionary) -> Dictionary:
	return PlanAdoption.disclose(s,plan_state)

func mentor_worker(index: int) -> String:
	return Practice.start(self,index)

func sign_off_worker(learner: int, reviewer: int) -> String:
	return Practice.sign_off(self,learner,reviewer)

func aisle_entry_delays() -> Dictionary:
	var limits: Dictionary=Zones.entry_limits(s.get("site",{}))
	if limits.is_empty(): return {}
	var queues: Dictionary={}
	for index in s.workers.size():
		var worker: Dictionary=s.workers[index]
		if worker.job<0 or worker.path.is_empty() or worker.task not in ["To pickup","Carrying","Resuming"]: continue
		if not within_worker_calendar(worker) or station_outage_active(s.stations[worker.station]): continue
		var target=cell_vec(worker.path.front())
		if not limits.has(target): continue
		var waiting: int=s.minute
		if worker.has("aisle_wait_tile") and cell_vec(worker.aisle_wait_tile)==target:
			waiting=int(worker.get("aisle_queue_since",s.minute-1))
		if not queues.has(target): queues[target]=[]
		queues[target].append({"index":index,"since":waiting})
	var delays: Dictionary={}
	for target in queues:
		var queue: Array=queues[target]
		if queue.size()<=limits[target]: continue
		queue.sort_custom(func(a,b): return a.since<b.since if a.since!=b.since else a.index<b.index)
		for request in queue.slice(limits[target]): delays[request.index]=request.since
	return delays

func tick() -> void:
	if mode() in ["campaign","workplace"] and shift_ended(): return
	if s.get("friday",false) and shift_ended(): return
	s.minute+=1
	advance_inventory_ledger()
	if s.has("regional_network"): RegionalNetwork.advance(self)
	if s.has("item_store_cell"): ItemInventory.advance(self)
	if s.get("casual_factory",false) and s.minute>=shift_start()+SHIFT_LENGTH:
		Wellbeing.close_shift(self)
		PerformanceTrend.record(self,int(s.business.shift))
		ShiftIntent.end(self)
		s.business.shift+=1
		s.business.shift_start=s.minute
		Wellbeing.open_shift(self,false)
		begin_shift_finances()
		log_event("Shift %d started. Orders and crew assignments carried over." % s.business.shift)
	ScenarioTimeline.advance(self)
	Delegation.advance(self)
	OperatingRules.advance(self)
	if s.has(Handover.KEY): Handover.advance(self)
	if s.has(SafetyIncidents.REPORTS): SafetyIncidents.advance_reports(self)
	if s.has(Maintenance.CONTINUITY): Maintenance.advance_continuity(self)
	if s.has(UtilityInterruption.KEY): UtilityInterruption.advance(self)
	advance_incidents()
	advance_supply_and_costs()
	var floor_rules: Dictionary=advance_crew()
	advance_routed_tasks()
	if not SiteMarket.moving(s):
		release_work()
		assign_work(floor_rules.restrictions,floor_rules.room_tiles,floor_rules.routes)
	advance_site_systems()
	if s.get("business",{}).has("night") and s.minute==int(s.business.night.until):
		for worker in s.workers: worker.erase("night_off")
		for site in SiteMarket.data(s).get("parked",{}).values(): for worker in site.floor.workers: worker.erase("night_off")
		log_event("The unattended night is over. The morning report is ready.")
	if check_every_minute:
		var problem: String=state_problem()
		if not problem.is_empty(): push_error("Minute %d: %s" % [s.minute,problem])

## Safety incidents that start this minute, and a revised setup standard becoming ready.
func advance_incidents() -> void:
	var restricted_now=false
	for incident in s.get("safety_incidents",[]):
		if incident.minute!=s.minute: continue
		var station: Dictionary=s.stations[incident.station]
		var event="%s reported at %s. Work stopped pending verification." % [incident.hazard,station_name(station)]+Rooms.incident_recovery(self,incident)
		log_event(event)
		if station.busy>=0: trace_order(s.jobs[s.workers[station.busy].job],event)
		if incident.has("zone"): restricted_now=true
	if restricted_now: replan_travel()
	SafetyIncidents.advance_recovery(self)
	if s.get("quality_review_due",0)==s.minute:
		s.quality_standard=true
		log_event("Revised Assembly setup standard is ready. Lift the hold when ready.")

## This minute's wages for the crew on the floor in view.
func pay_crew() -> void:
	var wages: float=wage_per_minute(s.minute-1)
	# Direct labour is paid in the minute after the work, as ever, but to the order recorded when the worker processed it.
	var direct: float=0.0
	for worker in s.workers:
		if int(worker.get("direct_paid",-1))!=s.minute-1: continue
		var work_orders: Array=s.get(RouteModel.KEY,{}).get("work_orders",[])
		var routed: int=int(worker.get("direct_work_order",-1))
		if int(worker.get("direct_job",-1))>=0:
			direct+=worker_wage(worker)
			book_direct_labor(s.jobs[worker.direct_job],worker)
		elif routed>=0 and routed<work_orders.size() and s.has("finance"):
			direct+=worker_wage(worker)
			book_routed_labor(work_orders[routed],worker)
	spend(wages-minf(wages,direct),"labor")
	if int(s.minute)%Ledger.WEEK_MINUTES==Ledger.WEEK_MINUTES-1 and s.has("finance"): # #1538: the week closes, so labour on unfinished orders stays in it
		for job in s.jobs:
			release_direct_labor(job)
			settle_order_labor(job)
		for order in s.get(RouteModel.KEY,{}).get("work_orders",[]): settle_work_order(order)

## Deliveries, spare parts, servicing, wages and carrying costs, logistics and vehicles.
func advance_supply_and_costs() -> void:
	if s.has("supply"):
		advance_stock_transfer()
		receive_material()
		SupplierPerformance.settle(self)
		if s.has("business") and s.business.get("purchase_limit",0)>0:
			lead_replenish()
		receive_spare()
		for index in s.stations.size(): advance_station_service(index)
	if s.has(Maintenance.KEY): Maintenance.advance(self)
	pay_crew()
	var carrying: int=carrying_charge(s.minute-1)
	if carrying>0: spend(carrying,"carrying")
	Wellbeing.advance(self)
	if s.has("finance"): advance_logistics()
	else:
		for job in live_jobs():
			if int(s.get("hand_send",-1))==int(job.id) and job.status=="Ready to dispatch":
				if s.minute<int(job.get("inspected_at",0))+HAND_SEND_MINUTES: continue
				s.erase("hand_send")
				trace_order(job,"Nobody sent it for an hour, so the dock sent it.")
			if job.status=="Ready to dispatch" and held_material_lots(job).is_empty() and not PublicCrisis.on_slip(s,job):
				job.erase("output_slot")
				deliver_order(job)
	unload_blocked_batches()
	Vehicles.advance(self)
	if s.get("friday",false) and s.minute==RUSH_ARRIVAL:
		s.jobs[RUSH_ORDER].status="Backlog"
		log_event("Rush order accepted. Due at %dm." % RUSH_DUE)
	Practice.advance(self)

## Every worker this minute: rosters, breaks, walking, carrying and processing. Returns the restricted tiles and room map the assignment step reuses.
func crew_step_allowed(routes: Dictionary, from: Vector2i, to: Vector2i) -> bool:
	return floor_has(to) and not routes.blocked.has(to) and routes.boundaries.get(from+to,true) and Zones.allows_step(routes.directions,from,to)

func advance_crew() -> Dictionary:
	var aisle_delays=aisle_entry_delays()
	var restrictions=SafetyIncidents.restricted_tiles(s)
	var routes=path_context(Vector2i(-1,-1),restrictions)
	routes.single=false
	var room_tiles: Dictionary=PlannerRooms.parse(s.get("site",{})).get("tiles",{})
	routes.room_tiles=room_tiles
	for index in s.workers.size():
		var w: Dictionary=s.workers[index]
		w.previous=w.cell.duplicate()
		w.erase("aisle_wait_tile")
		w.erase("aisle_queue_since")
		IdleDuties.release(self,w,index,routes)
		if w.has("weekly_availability"):
			var on_shift: bool=roster_window_active(w)
			if on_shift!=roster_window_active(w,s.minute-1):
				var attendance: String="%s clocked %s." % [w.name,"in" if on_shift else "out"]
				log_event(attendance)
				if w.job>=0: trace_order(s.jobs[w.job],attendance)
			if on_shift or roster_window_active(w,s.minute-1):
				var previous_break:=calendar_break_type(w,s.minute-1)
				var current_break:=calendar_break_type(w)
				if previous_break!=current_break:
					if not previous_break.is_empty(): log_roster_break(w,"finished",previous_break)
					if not current_break.is_empty(): log_roster_break(w,"began",current_break)
		for interval in w.get("incident_absences",[]):
			if interval[0]==s.minute or interval[1]==s.minute:
				var message: String="%s is unavailable after an incident." % w.name if interval[0]==s.minute else "%s has returned after an incident." % w.name
				log_event(message)
				if w.job>=0: trace_order(s.jobs[w.job],message)
		if not room_tiles.is_empty() and PlannerRooms.advance_break(self,w,routes): continue
		if not within_worker_calendar(w): continue
		if w.task=="To purchasing office":
			if not w.path.is_empty():
				var next=cell_vec(w.path.front())
				if crew_step_allowed(routes,cell_vec(w.cell),next):
					w.cell=w.path.pop_front()
					s.travel+=1
					tread(w.cell)
				else: w.path=[]
			if w.path.is_empty(): w.task="Available"
			continue
		if Practice.is_active(w): continue
		if w.training>0:
			if w.has("mentoring_partner") and not within_worker_calendar(s.workers[w.mentoring_partner]): continue
			w.training-=Rooms.training_step(self,w.training) if w.train_kind>=0 else 1
			if w.training==0:
				w.erase("mentoring_partner")
				if w.train_kind==StockTracking.TRAIN_KIND:
					w.scan_trained=true
					w.task="Available"
					continue
				if w.train_kind<0:
					w.task="Available"
					log_event("%s completed the mentoring assignment." % w.name if w.train_kind==-2 else "%s: the revised assembly setup is ready." % w.name)
					continue
				w.skills.append(w.train_kind)
				Wellbeing.remember(self,w,"qualified",int(w.train_kind))
				w.task="Available"
				s.training+=1
				log_event("%s qualified for %s." % [w.name,TYPES[w.train_kind]])
			continue
		if w.job<0:
			IdleDuties.advance(self,w,index,routes)
			continue
		if station_outage_active(s.stations[w.station]): continue
		var job = s.jobs[w.job]
		if w.task=="To pickup" and job.has("warehouse_pickups") and not held_material_lots(job).is_empty():
			job.wait+=1
			continue
		if w.task in ["To pickup","Carrying","Resuming"]:
			var destination=cell_vec(job.cell) if w.task=="To pickup" else service_cell(w.station)
			if not w.path.is_empty() and not s.get("site",{}).get("rooms",[]).is_empty():
				var next=cell_vec(w.path.front())
				if not crew_step_allowed(routes,cell_vec(w.cell),next):
					w.path=[]
			if w.task=="Carrying" and w.get("heavy",false) and s.minute%2==1: continue
			if w.path.is_empty() and cell_vec(w.cell)!=destination:
				w.path=route_in(routes,cell_vec(w.cell),destination,false)
			if not w.path.is_empty():
				if aisle_delays.has(index):
					w.aisle_wait=int(w.get("aisle_wait",0))+1
					w.aisle_wait_tile=w.path.front().duplicate()
					w.aisle_queue_since=aisle_delays[index]
					job.wait+=1
					continue
				w.cell=w.path.pop_front()
				s.travel+=1
				tread(w.cell)
			else:
				var target=cell_vec(job.cell) if w.task=="To pickup" else service_cell(w.station)
				if cell_vec(w.cell)!=target or restrictions.has(target):
					job.wait+=1
					continue
				if w.task=="Resuming":
					w.task="Processing"
					trace_order(job,"%s resumed %s with %dm of processing remaining." % [w.name,TYPES[job.stage],w.remaining])
				elif w.task=="To pickup":
					if job.has("warehouse_pickups") and collect_warehouse_stock(job,w): continue
					w.task="Carrying"
					job.erase("output_slot")
					trace_order(job,"%s picked up the batch." % w.name)
					choose_lift(w,job,service_cell(w.station))
					w.path=route_in(routes,cell_vec(w.cell),service_cell(w.station),false)
				else:
					w.erase("heavy")
					w.task="Processing"
					w.remaining=station_processing_time(s.stations[w.station],job)
					apply_changeover(w,job)
					if s.has("supply") and s.stations[w.station].get("wear",0)>=SERVICE_INTERVAL:
						w.remaining+=8
						trace_order(job,"Worn equipment added 8m to processing.")
					w.remaining=maxi(1,w.remaining+Wellbeing.processing_adjustment(self,index,job))
					w.processing_total=w.remaining
					job.cell=w.cell.duplicate()
					trace_order(job,"%s began %s." % [w.name,TYPES[job.stage]])
					if job.stage==ASSEMBLY and (s.has("business") or s.get("friday",false)):
						var station: Dictionary=s.stations[w.station]
						var coach_due: int=s.get("business",{}).get("coach_until",0)
						var coached: bool=coach_due>0 and s.minute>=coach_due
						job.setup_checked=coached or station.get("fixture",false) or s.get("quality_standard",false)
						job.worn_tooling=job.get("spec",0)==2 and station.get("wear",0)>=SERVICE_INTERVAL
						if job.worn_tooling:
							trace_order(job,"Assembly tooling was above its service threshold at setup.")
						if job.get("spec",0)==2:
							trace_order(job,"Complex setup verified." if job.setup_checked else "Complex setup ran without verification.")
		elif w.task=="Processing":
			w.remaining-=1
			if job.has("quote"): job.labour_minutes=int(job.get("labour_minutes",0))+1
			if job.get("reworked",false):
				if not s.has("quality"): s.quality=quality_metrics()
				s.quality.rework_minutes+=1
				s.quality.rework_cents=int(s.quality.get("rework_cents",0))+roundi(worker_wage(w)*100.0)
			w.worked+=1
			w.direct_paid=s.minute
			w.direct_job=w.job
			s.stations[w.station].worked+=1
			EnvironmentRollup.record_machine(self)
			if s.has("supply"):
				var station: Dictionary=s.stations[w.station]
				station.wear=station.get("wear",0)+1
				if station.wear==SERVICE_INTERVAL and not s.has(Maintenance.KEY): log_f("%s is worn: it works slower now and can break down after about %d more minutes of work. A service costs $%d.",[station_name(station),FAILURE_WEAR-SERVICE_INTERVAL,SERVICE_COST])
			if w.remaining<=0:
				var finished_station: Dictionary=s.stations[w.station]
				if w.has("development_goals"): Crew.record_development_operation(self,w,job,finished_station.kind)
				Wellbeing.record_operation(self,index,job)
				if s.has(WeekPromises.KEY): WeekPromises.finished(self,index)
				finished_station.busy=-1
				var capacity: int=finished_station.get("output_buffer",0)
				if capacity>0 and station_output_count(w.station)>=capacity:
					finished_station.blocked_job=job.id
					job.status="Blocked output"
					trace_order(job,"Station output buffer is full. The completed batch remains on the machine.")
				else:
					finish_station_batch(w.station,job,w.name)
				w.job=-1
				w.station=-1
				w.task="Available"
	return {"restrictions":restrictions,"room_tiles":room_tiles,"routes":routes}

## Stock already shipped for an order, or an outbound desk that packs it from finished lots, holds it off the floor:
## a started order cannot be invoiced from stock.
## shortcut: a part shipment holds the whole order; making only the remainder needs its own rule.
func stock_promised(id: int) -> bool:
	return LoadPlan.from_stock(self,str(s.jobs[id].get("outbound_order",""))) or s.get(InventoryPolicy.KEY,{}).get("lots",[]).any(func(record): return record.state=="shipped" and int(record.get("order",-1))==id)

## Releases backlog onto the floor within the work-in-progress limit and release rule.
func release_work() -> void:
	var release_queue: Array = floor_jobs()
	if s.get("friday",false):
		release_queue=release_queue.duplicate()
		release_queue.sort_custom(func(a,b): return a.due<b.due)
		if s.jobs[RUSH_ORDER].status=="Backlog":
			release_queue.erase(s.jobs[RUSH_ORDER])
			release_queue.push_front(s.jobs[RUSH_ORDER])
	var first: int=ShiftProblems.first_order(self)
	if first>=0 and s.jobs[first].status=="Backlog":
		release_queue=release_queue.duplicate()
		release_queue.erase(s.jobs[first])
		release_queue.push_front(s.jobs[first])
	var bare: bool=s.has(SiteMarket.KEY) and s.stations.is_empty() # #371: no order goes to an empty second building
	var available_slots: int=0 if release_paused() or bare else maxi(0,s.cap-active_count())
	if not PublicCrisis.paper_event(s).is_empty(): available_slots=mini(available_slots,1)
	var constraint=constraint_release_plan() if available_slots>0 and s.get("release_rule","Standard")=="Constraint" else {}
	for job in release_queue:
		if job.status=="Backlog" and available_slots>0 and material_ready(job) and Parts.ready(self,job) and not stock_promised(int(job.id)) and not LatePayers.stopped(self,job):
			var feeds_constraint: bool=not constraint.is_empty() and constraint.kind in remaining_operations(job)
			if feeds_constraint and constraint.active>=constraint.limit: continue
			if feeds_constraint: constraint.active+=1
			job.status="Waiting"
			job.started=s.minute
			if s.has(SiteMarket.KEY):
				job.site=SiteMarket.current(s)
				job.cell=[receiving_cell().x,receiving_cell().y] # written while another site was in view, it stood at that site's door
			trace_order(job,"Released to production.")
			issue_material(job)
			Parts.consume(self,job)
			s.released+=1
			PublicCrisis.write_slip(self,job)
			available_slots-=1
		if job.status in ["Waiting","Blocked output"]: job.wait+=1
	advance_automated_transfers()
	TransferAdoption.advance(self)

## Assigns waiting batches to available qualified workers and free machines, shortest walk first.
func assign_work(restrictions: Dictionary, room_tiles: Dictionary, routes: Dictionary) -> void:
	var candidates: Array = floor_jobs().filter(func(j): return j.status=="Waiting" and not j.has("vehicle") and not j.has("gate_due") and held_material_lots(j).is_empty())
	if s.policy=="High value": candidates.sort_custom(func(a,b): return a.price>b.price if a.price!=b.price else a.id<b.id)
	else: candidates.sort_custom(func(a,b): return a.due<b.due)
	var roster=range(s.workers.size())
	if s.has("business") and s.business.lead>=0:
		var lead: int=s.business.lead
		roster.erase(lead)
		roster.push_back(lead)
	var process_rosters: Array=[]
	for kind in TYPES.size():
		var preferred: int=preferred_worker(kind)
		var process_roster=roster.duplicate()
		if preferred>=0:
			process_roster.erase(preferred)
			process_roster.push_front(preferred)
		process_rosters.append(process_roster)
	# Assignment changes no walking obstacle, so one route context serves every candidate this minute.
	for job in candidates:
		if job.stage==ASSEMBLY and s.get("quality_hold",false): continue
		if restrictions.has(cell_vec(job.cell)): continue
		# Machines that could take this batch whoever carries it; nothing changes them until it is assigned.
		var open_stations: Array[int]=[]
		for si in s.stations.size():
			var st = s.stations[si]
			if st.kind!=job.stage or not Parts.compatible(st,job) or not station_available(st) or not shared_tool_available(st): continue
			var capacity: int=st.get("output_buffer",0)
			if capacity>0 and job.get("output_slot",[])!=[service_cell(si).x,service_cell(si).y]:
				if station_output_count(si)>=capacity and station_has_queued_repeat(si): continue
			if restrictions.has(service_cell(si)): continue
			open_stations.append(si)
		if open_stations.is_empty(): continue
		for wi in process_rosters[job.stage]:
			var w = s.workers[wi]
			if not available_for_assignment(w,job.stage) or (live_test(job) and ELECTRICAL not in w.skills): continue
			var chosen = -1
			var best = 100000
			var pickup = cell_vec(job.cell)
			var first = route_in(routes,cell_vec(w.cell),pickup,false)
			if first.is_empty() and cell_vec(w.cell)!=pickup: continue
			for si in open_stations:
				if not PlannerRooms.access_issue(self,room_tiles,si,wi).is_empty(): continue
				var second = route_in(routes,pickup,service_cell(si))
				if second.is_empty() and pickup!=service_cell(si): continue
				var distance = first.size()+second.size()
				if distance<best:
					chosen=si
					best=distance
			if chosen<0: continue
			w.job=job.id
			w.station=chosen
			w.task="To pickup"
			w.path=first
			s.stations[chosen].busy=wi
			job.status="Assigned"
			var planned_worker: int=preferred_worker(job.stage)
			var crew_detail: String=""
			if planned_worker==wi:
				crew_detail=" First choice in the crew plan."
			elif planned_worker>=0:
				crew_detail=" Covering for %s." % s.workers[planned_worker].name
			trace_order(job,"%s reserved %s for this batch.%s" % [w.name,TYPES[job.stage],crew_detail])
			break


## Hazards, capital projects, equipment and flow measurements.
func advance_site_systems() -> void:
	for system in systems():
		if system.has("advance"): system.advance.call(self)
	FlowMetrics.observe(self)

## ACC-228: inventory ledger arrivals, expiry and queued moves are model state and
## advance in the model tick, so headless runs, Ghost replays and the live game move the same
## ledger. inventory_surface.gd:after_tick only samples for display.
func advance_inventory_ledger() -> void:
	if not s.get(InventoryPolicy.KEY) is Dictionary: return
	InventoryPolicy.advance(s[InventoryPolicy.KEY],int(s.minute))
	for line in InventoryPolicy.watch(s[InventoryPolicy.KEY],int(s.minute),int(s.get("business",{}).get("shift",0))): log_event(line)

func collect_warehouse_stock(job: Dictionary, worker: Dictionary) -> bool:
	var index: int=job.warehouse_next
	var location: int=job.warehouse_pickups[index]
	trace_order(job,"%s picked reserved stock at %s." % [worker.name,warehouse_location_name(location)])
	if index+1==job.warehouse_pickups.size():
		job.erase("warehouse_pickups")
		job.erase("warehouse_next")
		return false
	job.warehouse_next=index+1
	var next_cell=warehouse_location_cell(job.warehouse_pickups[index+1])
	job.cell=[next_cell.x,next_cell.y]
	worker.path=operational_path(cell_vec(worker.cell),next_cell)
	return true

func processing_time(job: Dictionary) -> int:
	var imported_rates: Array=s.get("workplace",{}).get("process_minutes",[])
	if not imported_rates.is_empty() and job.stage<imported_rates.size(): return imported_rates[job.stage]+int(job.get("spec",0))*2
	var sector: int=job.get("sector",s.business.sector if s.has("business") else 0)
	var specialist_time: int=[[0,0,0],[0,0,3],[3,2,0]][sector][job.stage] if job.stage<CORE_STAGES else 0
	var quantity: int=job.get("product",{}).get("quantity",1)
	var base: int=Catalog.WIRING_MINUTES if job.stage==ELECTRICAL and wired_chapter(sector) else DURATIONS[job.stage]
	return base+(job.id%3)*2+int(job.get("spec",0))*2+specialist_time+(quantity-1)*3

func improve_changeover(index: int) -> String:
	if shift_ended() or index<0 or index>=s.stations.size(): return "Select a machine during an open shift."
	var station: Dictionary=s.stations[index]
	if station.kind==INSPECTION: return "This inspection desk does not use product changeovers."
	if station.get("quick_setup",false): return "Quick-change tooling is already installed."
	if not station.has("setup"): return "Observe this machine processing a campaign product first."
	if not station_available(station): return "Wait until the machine is available."
	if s.cash<360: return "Quick-change tooling costs $360."
	spend(360)
	var observation: Dictionary=station.get("changeover_observation",{})
	station.quick_setup_review={"adopted":s.minute,"baseline_count":observation.get("count",0),
		"baseline_minutes":observation.get("minutes",0),"review_from":shift_start()+SHIFT_LENGTH,
		"follow_count":0,"follow_minutes":0}
	station.quick_setup=true
	station.fixture_ready=s.minute+12
	log_event("Quick-change tooling commissioned at %s until minute %d." % [station_name(station),station.fixture_ready])
	return "Quick-change tooling: $360 spent, 12m offline. Later product changes take half the setup time."

func quick_setup_summary(station: Dictionary) -> String:
	var review: Dictionary=station.get("quick_setup_review",{})
	if review.is_empty(): return ""
	var prior="No measured baseline" if review.baseline_count==0 else "%.1fm average before (%d changes)" % [
		float(review.baseline_minutes)/review.baseline_count,review.baseline_count]
	var follow="Awaiting a changeover next shift or later" if review.follow_count==0 else "%.1fm average after (%d changes)" % [
		float(review.follow_minutes)/review.follow_count,review.follow_count]
	return "%s · %s" % [prior,follow]

func apply_changeover(worker: Dictionary, job: Dictionary) -> void:
	if not job.has("product") or job.stage==INSPECTION: return
	var station: Dictionary=s.stations[worker.station]
	var product: Dictionary=job.product
	var setup="%d/%d/%d" % [job.sector,product.module,job.get("spec",0)]
	if station.has("setup") and station.setup!=setup:
		var delay: int=Rooms.setup_minutes(self,job,ceili(CHANGEOVER_TIME/2.0) if station.get("quick_setup",false) else CHANGEOVER_TIME)
		worker.remaining+=delay
		job.setups=int(job.get("setups",0))+1 # #138: the setup driver of activity costing
		if not station.get("quick_setup",false):
			var observation: Dictionary=station.get("changeover_observation",{"count":0,"minutes":0})
			observation.count+=1
			observation.minutes+=delay
			station.changeover_observation=observation
		elif station.has("quick_setup_review"):
			var review: Dictionary=station.quick_setup_review
			if s.minute>=review.review_from:
				review.follow_count+=1
				review.follow_minutes+=delay
				if review.follow_count==1: log_event("First follow-up changeover recorded at %s." % station_name(station))
		trace_order(job,"Station changed setup (+%dm)." % delay)
	station.setup=setup

## HF-14: the player sends a vehicle with the next waiting batch for this machine, so nobody walks it over.
## The move reserves both ends and keeps the load's location trail.
func feed_machine(index: int) -> String:
	if index<0 or index>=s.stations.size(): return "Select a machine."
	if not s.has("fleet"): return "Place a cart, pallet truck or forklift first."
	var target: Vector2i=service_cell(index)
	var waiting: Array=floor_jobs().filter(func(job): return job.status=="Waiting" and job.stage==s.stations[index].kind and not job.has("vehicle") \
		and not job.has("gate_due") and not job.has("warehouse_pickups") and held_material_lots(job).is_empty() and Parts.compatible(s.stations[index],job) and cell_vec(job.cell)!=target)
	waiting.sort_custom(func(a,b): return a.due<b.due)
	for job in waiting:
		var from: Dictionary={}
		if cell_vec(job.cell)==receiving_cell(): from={"kind":"receiving","index":-1}
		for other in s.stations.size():
			if from.is_empty() and cell_vec(job.cell)==service_cell(other): from={"kind":"station","index":other}
		if from.is_empty(): continue
		var load: Dictionary=job.get("workpiece",{})
		var refusal: String=Vehicles.request_move(self,from,{"kind":"station","index":index},int(load.get("kg",s.fleet.unit_kg)),int(load.get("cm",60)))
		if not refusal.is_empty(): return refusal
		s.fleet.reserve_endpoints=true
		s.fleet.moves.back().job=int(job.id)
		job.vehicle=int(s.fleet.moves.back().id)
		job.erase("output_slot")
		trace_order(job,"Vehicle requested to take the batch to %s." % station_name(s.stations[index]))
		return ""
	return "No batch is waiting for this machine at receiving or another machine."

func cancel_feed(id: int) -> String:
	var move: Dictionary=Vehicles.move_by_id(s.get("fleet",{"moves":[]}),id)
	if move.is_empty() or not move.has("job") or move.status not in ["Queued","To pickup"]: return "Only a request that has not been picked up can be cancelled."
	for unit in s.fleet.units:
		if int(unit.move)==id:
			unit.move=-1
			unit.progress=0
	s.fleet.moves.erase(move)
	s.jobs[int(move.job)].erase("vehicle")
	trace_order(s.jobs[int(move.job)],"Vehicle request cancelled.")
	return ""

## HC-16: a batch over the site's hand-lift limit goes by crane (both ends under it) or on a free unit the
## carrier may operate; with neither it is dragged over by hand at half speed and tires them twice as fast.
func choose_lift(worker: Dictionary, job: Dictionary, target: Vector2i) -> void:
	worker.erase("heavy")
	var load: Dictionary=job.get("workpiece",{})
	if load.is_empty() or Handling.assess_lift({"mass_kg":load.kg,"size_cm":[load.cm,30,30]}).method=="manual": return
	var from: Vector2i=cell_vec(worker.cell)
	for zone in CraneZones.zones(s):
		if int(zone.capacity_kg)>=int(load.kg) and (not zone.licence or "crane" in worker.get("licences",[])) \
			and CraneZones.covers(zone.bounds,from) and CraneZones.covers(zone.bounds,target):
			trace_order(job,"%s moved the %d kg batch with %s." % [worker.name,int(load.kg),zone.name])
			return
	# shortcut: the unit is not held for the walk; book it as a vehicle move if players run out of units.
	for unit in s.get("fleet",{}).get("units",[]):
		var entry: Dictionary=Vehicles.row(unit.type)
		if int(unit.move)<0 and not unit.has("duty") and Vehicles.suitability(entry,int(load.kg),int(load.cm),0.0).is_empty() and Vehicles.licensed(worker,entry):
			trace_order(job,"%s moved the %d kg batch with %s." % [worker.name,int(load.kg),unit.name])
			return
	worker.heavy=true
	trace_order(job,"%s has no equipment for the %d kg batch: half speed and double fatigue." % [worker.name,int(load.kg)])

## #1212: why no machine of this kind can run when all of them have broken down; "" otherwise.
func breakdown_reason(kind: int) -> String:
	var found: Array=s.stations.filter(func(station): return station.kind==kind)
	if found.is_empty() or not found.all(func(station): return station.get("broken",false)): return ""
	var name: String=TYPES[kind]
	for station in found:
		if station.get("service_left",0)>0: return "%s has broken down. Repair is underway: %dm left." % [name,station.service_left]
	if not s.has("supply") or s.has(Maintenance.KEY): return "%s has broken down. It needs a repair before work can continue." % name
	if s.supply.get("spares",0)>0: return "%s has broken down. A spare part is in stock and the repair has not started." % name
	if s.supply.get("spare_due",0)>0: return "%s has broken down. The spare part on order arrives at minute %d." % [name,s.supply.spare_due]
	return "%s has broken down. Repair needs a spare part and none is in stock." % name

func reason(job: Dictionary) -> String:
	if ClaimWalk.hides(self,job): return ClaimWalk.HIDDEN
	if job.has("vehicle"): return "Waiting for the requested vehicle to bring it to the machine."
	if job.status=="Consumed": return "Joined into "+str(s.jobs[job.component_for].name)+"."
	if job.status=="Component ready":
		if not held_material_lots(job).is_empty(): return "Component on material hold. Review its lots before assembly."
		return "Inspected and staged for "+str(s.jobs[job.component_for].name)+"."
	if (job.status in ["Waiting","Ready to dispatch"] or job.has("warehouse_pickups")) and not held_material_lots(job).is_empty():
		return "Material lot on hold. Release it after review to resume this batch."
	if job.status=="Blocked output": return "Processing complete. Waiting for space in the station output buffer."
	if job.status=="Automated transfer":
		var link: Dictionary=s.links[job.transfer_link]
		if job.transfer_remaining==0 and belt_buffer_full(link): return "Waiting for space in the belt output buffer."
		return "Automated handoff paused by outage." if link_outage_active(link) else "Automated handoff: %dm remaining." % job.transfer_remaining
	if job.status=="Scheduled": return "The customer places this order at minute %d." % job.get("scenario_arrival",42)
	if job.status=="Ready to dispatch":
		if PublicCrisis.dispatch_waits(s,job): return PublicCrisis.dispatch_issue(s,job)
		if s.has("shipping"): return Shipping.order_status(self,job)
		return "Passed inspection. Waiting for you to send it." if int(s.get("hand_send",-1))==int(job.id) else "Passed inspection. Waiting for the crane: it lifts one order at a time and is free at minute %d." % int(CraneBay.record(s).free_at) if CraneBay.waits(s,job) else "Passed inspection. Waiting for dispatch capacity."
	if job.status=="In transit": return "Dispatched. Expected delivery at %dm." % job.delivery_due
	if job.status=="Delivered":
		var delivery="Delivered at %dm · due %dm" % [job.finished,job.due]
		if job.has("returned_at"): return delivery+" · returned at %dm" % job.returned_at
		if job.has("paid_at"): return delivery+" · paid at %dm" % job.paid_at
		if job.has("payment_due"): return delivery+" · invoice due at %dm" % job.payment_due
		return delivery
	if job.status=="Backlog":
		if release_paused(): return "New order release is paused."
		if LatePayers.stopped(self,job): return "You stopped new work for %s until it pays." % job.customer
		var shortage: String=material_shortage(job) if s.has("supply") else ""
		if not shortage.is_empty():
			if s.get("supply",{}).has("warehouse"):
				var kind: int=MATERIALS.find(shortage)
				for lot in s.supply.lots:
					if lot.kind==kind and lot.remaining>0 and held_lot_ancestor(lot)<0 and not lot_can_issue(lot):
						return "Waiting for %s to be put away before picking." % MATERIALS[lot.kind]
			return "Waiting for %s." % shortage
		if not s.has("supply") and not material_ready(job): return "Waiting for material funding."
		if not Parts.ready(self,job):
			var pending: Array=[]
			for id in job.components:
				var child: Dictionary=s.jobs[id]
				if child.status!="Component ready" or not held_material_lots(child).is_empty():
					pending.append(child.name)
			return "Waiting for components: "+", ".join(pending)+"."
		if active_count()>=s.cap: return "Waiting for a free WIP slot."
		if s.get("release_rule","Standard")=="Constraint":
			var plan=constraint_release_plan()
			if not plan.is_empty() and plan.kind in remaining_operations(job) and plan.active>=plan.limit:
				return "Waiting for space in the %s release buffer." % TYPES[plan.kind]
		return "Ready for release on the next tick."
	if job.status=="Assigned":
		for worker in s.workers:
			if worker.job==job.id and worker.has("aisle_wait_tile"):
				return "%s is waiting for space to enter a marked aisle." % worker.name
		for w in s.workers:
			if w.job==job.id:
				if worker_incident_active(w): return "%s is temporarily unavailable after an incident." % w.name
				if not within_worker_calendar(w):
					var cause: String="on a scheduled %s break" % calendar_break_type(w) if calendar_break_active(w) else "off shift"
					return "%s is %s. Assign qualified cover to resume this work." % [w.name,cause]
				var safety_hold=active_safety_hold(s.stations[w.station])
				if not safety_hold.is_empty(): return "%s stopped: %s. Review the incident before resuming." % [station_name(s.stations[w.station]),safety_hold.hazard]
				if station_outage_active(s.stations[w.station]): return outage_text(s.stations[w.station])
				return "%s · %s · %s" % [w.name,w.task,TYPES[job.stage]]
	if job.stage==ASSEMBLY and s.get("quality_hold",false): return "Assembly is held for quality containment."
	if job.has("workpiece") and not s.stations.any(func(station): return station.kind==job.stage and Parts.compatible(station,job)):
		return "No %s machine can take a %d kg, %d cm workpiece." % [TYPES[job.stage],job.workpiece.kg,job.workpiece.cm]
	if s.has("safety_incidents"):
		var stages: Array=s.stations.filter(func(station): return station.kind==job.stage)
		if not stages.is_empty() and stages.all(func(station): return not active_safety_hold(station).is_empty()):
			return "All %s stations have an active safety hold. Review the incident to resume work." % TYPES[job.stage]
	var breakdown: String=breakdown_reason(int(job.stage))
	if not breakdown.is_empty(): return breakdown
	for st in s.stations:
		if st.kind==job.stage and station_available(st) and not shared_tool_available(st):
			if not s.stations.any(func(machine): return machine.kind==job.stage and station_available(machine) and shared_tool_available(machine)):
				return "Waiting for shared tool %d." % st.tool_pool
	var free_station = false
	for st in s.stations:
		if st.kind==job.stage and station_available(st) and shared_tool_available(st): free_station=true
	if not s.stations.any(func(station): return station.kind==job.stage): return "Waiting for %s: the floor has no machine for it." % TYPES[job.stage]
	if live_test(job) and live_testers().is_empty(): return "Waiting for a live test: nobody is trained in both Electrical and Inspection."
	return "Waiting for a qualified, available person." if free_station else "Waiting for %s capacity (reserved or processing)." % TYPES[job.stage]

static var registered: Array[Dictionary]=[]

## The one registration per game system, so a new system is added here once: its name, its state check, and its
## optional save migration and per-minute step. state_problem() and SaveValidation.problem() run the checks in this
## order, migrate_state() the migrations and advance_site_systems() the steps. Steps that must run between core tick
## stages stay in tick(). SitePlacement reads the site, fleet and racks: keep it last.
## Timed routed tasks must agree with the saved factory state.
## Historical untimed records retain their existing validation.
static func routed_state_valid(state: Dictionary) -> bool:
	if not RouteModel.valid_state(state): return false
	var definition: Dictionary=state.get(RouteModel.KEY,{})
	var tasks: Array=definition.get("tasks",[])
	var people: Array=tasks.filter(func(entry): return entry.status!="finished").map(func(entry): return str(entry.person))
	for prep in definition.get("preps",[]):
		if int(prep.last_progress_minute)>int(state.minute): return false
		if prep.status!="running": continue
		var found: Array=state.workers.filter(func(worker): return str(worker.name)==prep.person)
		if found.size()!=1 or found[0].has("departed") or int(found[0].job)>=0 or prep.person in people: return false
		people.append(prep.person)
	if not tasks.any(func(entry): return entry.has("required_minutes")): return true
	var active: Array=tasks.filter(func(entry): return entry.status!="finished")
	var minute: int=int(state.minute)
	for entry in tasks:
		if not entry.has("required_minutes"): continue
		for field in ["actual_start","actual_finish","last_progress_minute"]:
			if int(entry[field])>minute: return false
		if entry.has("reserved_at") and not Units.whole(entry.reserved_at,0,minute): return false
		for pause in entry.pauses:
			if int(pause.from)>minute or int(pause.to)>minute: return false
		var order_id: int=int(entry.work_order)
		var orders: Array=definition.get("work_orders",[])
		if order_id<0 or order_id>=orders.size(): return false
		var order: Dictionary=orders[order_id]
		if not RouteModel.op_index(order.definition.route).has(entry.op): return false
		if entry.status=="finished": continue
		if order.status!="released" or entry.op not in RouteModel.ready_ops(order.definition.route,order.done): return false
		var workers: Array=state.workers.filter(func(worker): return str(worker.name)==entry.person)
		if workers.size()!=1: return false
		var worker: Dictionary=workers[0]
		if worker.has("departed") or int(worker.job)>=0 or int(worker.training)>0 or Practice.is_active(worker): return false
		if worker.task not in ["Available","To break room","Break room"]: return false
		var matches: Array[int]=routed_station_matches(state,str(entry.machine))
		if matches.size()>1: return false
		var index: int=matches[0] if not matches.is_empty() else -1
		var tool: int=0
		if index>=0:
			var station: Dictionary=state.stations[index]
			if int(station.busy)>=0 or station.has("blocked_job"): return false
			tool=int(station.get("tool_pool",0))
		elif not definition.get("machines",[]).any(func(record): return record.id==entry.machine):
			return false
		if tool>0:
			for station in state.stations:
				if int(station.get("tool_pool",0))==tool and int(station.busy)>=0:
					return false
		for other in active:
			if int(other.id)==int(entry.id): continue
			if other.person==entry.person or other.machine==entry.machine: return false
			if int(other.work_order)==order_id and other.op==entry.op: return false
			var other_matches: Array[int]=routed_station_matches(state,str(other.machine))
			if index>=0 and index in other_matches: return false
			if tool>0:
				for other_index in other_matches:
					if int(state.stations[other_index].get("tool_pool",0))==tool: return false
	return true

static func systems() -> Array[Dictionary]:
	if not registered.is_empty(): return registered
	registered.assign([
		{name="regional network",valid=func(st): return RegionalNetwork.valid(st)},
		{name="item inventory",valid=func(st): return ItemInventory.valid(st)},
		{name="industry campaign",valid=func(st): return IndustryCampaign.valid(st)},
		{name="player campaign",valid=func(st): return PlayerCampaign.valid(st)},
		{name="changed rule",valid=func(st): return not st.has("changed_rule") or load("res://game/sim/change_rule.gd").valid(st)}, # load: it reads scenarios, which read this file
		{name="scenario timeline",valid=func(st): return ScenarioTimeline.valid_state(st,SHIFT_LENGTH)},
		{name="chapter",valid=func(st): return Chapters.valid_state(st)},
		{name="shift problem",valid=func(st): return ShiftProblems.valid_state(st),advance=func(sim): ShiftProblems.advance(sim)},
		{name="standards",valid=func(st): return StandardsDrift.valid_state(st)},
		{name="floor visits",valid=func(st): return FloorVisits.valid_state(st),advance=func(sim): if sim.s.has(FloorVisits.KEY): FloorVisits.advance(sim)},
		{name="messages",valid=func(st): return MessageDesk.valid_state(st),advance=func(sim): if sim.s.has(MessageDesk.KEY): MessageDesk.advance(sim)},
		{name="slow change",valid=func(st): return SlowChange.valid_state(st)},
		{name="wait record",valid=func(st): return WaitCauses.valid_state(st),advance=func(sim): WaitCauses.advance(sim)},
		{name="warehouse",valid=func(st): return Warehouse.valid_state(st,MAX_SITE_SIZE,SHIFT_LENGTH)},
		{name="shipping",valid=func(st): return Shipping.valid_state(st,SHIFT_LENGTH)},
		{name="safety incident",valid=func(st): return SafetyIncidents.valid_state(st,SHIFT_LENGTH,MAX_SITE_SIZE)},
		{name="spare parts",valid=func(st): return Parts.valid_state(st),migrate=func(st): Parts.migrate(st)},
		{name="route",valid=func(st): return routed_state_valid(st),migrate=func(st): RouteModel.migrate(st)},
		{name="inventory policy",valid=func(st): return InventoryPolicy.valid_state(st),migrate=func(st): InventoryPolicy.migrate(st)},
		{name="stock tracking",valid=func(st): return StockTracking.valid_state(st)},
		# Ledger validity runs in state_problem after the finance rules; this entry only migrates.
		{name="ledger",valid=func(_st): return true,migrate=func(st):
			Ledger.migrate(st)
			migrate_opening_stock(st)},
		{name="schedule",valid=func(st): return Scheduling.valid_state(st),migrate=func(st): Scheduling.migrate(st)},
		{name="packaging",valid=func(st): return Packaging.valid_state(st),migrate=func(st): Packaging.migrate(st)},
		{name="load plan",valid=func(st): return LoadPlan.valid_state(st),migrate=func(st): LoadPlan.migrate(st)},
		{name="vehicle",valid=func(st): return Vehicles.valid_state(st)},
		{name="shift event",valid=func(st): return ShiftEvents.valid_state(st)},
		# Hazards, CapitalPlan and Equipment keep this relative order: it is the order their minutes advance in.
		{name="hazard",valid=func(st): return Hazards.valid_state(st),advance=func(sim): if sim.s.has(Hazards.KEY): Hazards.advance(sim)},
		{name="capital plan",valid=func(st): return CapitalPlan.valid_state(st),advance=func(sim): if sim.s.has(CapitalPlan.KEY): CapitalPlan.advance(sim)},
		{name="daily management",valid=func(st): return DailyManagement.valid_actions(st),advance=func(sim): DailyManagement.advance(sim)},
		{name="monthly budget",valid=func(st): return BudgetVariance.valid_state(st)},
		{name="standard cost",valid=func(st): return StandardCost.valid_state(st)},
		{name="activity pools",valid=func(st): return ActivityCosting.valid_state(st)},
		{name="quote",valid=func(st): return st.jobs.all(func(job): return QuoteModel.valid_job(job))},
		{name="delegation",valid=func(st): return Delegation.valid_state(st)},
		{name="transfer adoption",valid=func(st): return TransferAdoption.valid_state(st)},
		{name="operating rules",valid=func(st): return OperatingRules.valid_state(st)},
		{name="leadership",valid=func(st): return Teaching.valid_state(st) and DifficultConversation.valid_state(st),advance=func(sim): DifficultConversation.advance(sim)},
		{name="huddle",valid=func(st): return Huddle.valid_state(st)},
		{name="shift preparation",valid=func(st): return ShiftPreparation.valid_state(st),advance=func(sim): if sim.s.has(ShiftPreparation.KEY): ShiftPreparation.advance(sim)},
		{name="thanks",valid=func(st): return Recognition.valid_state(st)},
		{name="chances",valid=func(st): return Chances.valid_state(st)},
		{name="speaking up",valid=func(st): return SpokeUp.valid_state(st),advance=func(sim): SpokeUp.advance(sim)},
		{name="evenings",valid=func(st): return Evenings.valid_state(st),advance=func(sim): Evenings.advance(sim)},
		{name="harm",valid=func(st): return HarmCheck.valid_state(st),advance=func(sim): HarmCheck.advance(sim)},
		{name="crew standards",valid=func(st): return CrewStandards.valid_state(st),advance=func(sim): CrewStandards.advance(sim)},
		{name="week promises",valid=func(st): return WeekPromises.valid_state(st),advance=func(sim): if sim.s.has(WeekPromises.KEY): WeekPromises.advance(sim)},
		{name="manual work",valid=func(st): return ManualWork.valid_state(st),advance=func(sim): if sim.s.has(ManualWork.KEY): ManualWork.advance(sim)},
		{name="sensor",valid=func(st): return SensorCheck.valid_state(st),advance=func(sim): SensorCheck.advance(sim)},
		{name="handover",valid=func(st): return Handover.valid_state(st)},
		{name="utility interruption",valid=func(st): return UtilityInterruption.valid_state(st)},
		{name="equipment",valid=func(st): return Equipment.valid_state(st),advance=func(sim): if sim.s.has(Equipment.KEY): Equipment.advance(sim)},
		{name="demand plan",valid=func(st): return CapacityPlan.valid_state(st)},
		{name="crew walk",valid=func(st): return Crew.valid_walks(st)},
		{name="safety report",valid=func(st): return SafetyIncidents.valid_reports(st,MAX_SITE_SIZE) and SafetyWork.valid_state(st)},
		{name="quality gate",valid=func(st): return QualityGates.valid_state(st),advance=func(sim): if sim.s.has(QualityGates.KEY): QualityGates.advance(sim)},
		{name="process audit",valid=func(st): return ProcessAudit.valid_state(st)},
		{name="quality costs",valid=func(st): return QualityCosts.valid_state(st)},
		{name="improvement project",valid=func(st): return ProjectRecord.valid_state(st)},
		{name="maintenance",valid=func(st): return Maintenance.valid_state(st)},
		{name="workplace organisation",valid=func(st): return FiveS.valid_state(st)},
		{name="method cases",valid=func(st): return NameAfter.valid_state(st)},
		{name="kaizen event",valid=func(st): return KaizenEvent.valid_state(st)},
		{name="gemba walk",valid=func(st): return GembaWalk.valid_state(st)},
		{name="mistake-proofing",valid=func(st): return PokaYoke.valid_state(st)},
		{name="strategy deployment",valid=func(st): return Hoshin.valid_state(st)},
		{name="labour draft",valid=func(st): return People.valid_draft(st)},
		{name="inherited opening",valid=func(st): return InheritedOpening.valid_state(st)},
		{name="method case files",valid=func(st): return MethodCases.valid_state(st)},
		{name="receiving schedule",valid=func(st): return valid_schedule_impact(st)},
		{name="workshop guide",valid=func(st): return WorkshopGuideState.valid(st,SHIFT_LENGTH)},
		{name="live exercise",valid=func(st): return LiveExercise.valid_state(st),advance=func(sim): if sim.s.has(LiveExercise.KEY): LiveExercise.advance(sim)},
		{name="intent",valid=func(st): return ShiftIntent.valid_state(st),advance=func(sim): if sim.s.has(ShiftIntent.KEY): ShiftIntent.advance(sim)},
		{name="weekly review",valid=func(st): return WeeklyReview.valid_state(st)},
		{name="shift from another learner",valid=func(st): return PassedOn.valid_state(st),advance=func(sim): if sim.s.has(PassedOn.KEY): PassedOn.advance(sim)},
		{name="guidance ladder",valid=func(st): return GuidanceLadder.valid_state(st)},
		{name="shift track",valid=func(st): return ShiftTrack.valid_state(st)},
		{name="company",valid=func(st): return Company.valid_state(st)},
		{name="department measure",valid=func(st): return st.get("department_measure","releases") in ["releases","on_time"]},
		{name="turnaround plan",valid=func(st): return TurnaroundPlan.valid_state(st),advance=func(sim): if sim.s.has(TurnaroundPlan.KEY): TurnaroundPlan.advance(sim)},
		{name="public crisis",valid=func(st): return PublicCrisis.valid_state(st),advance=func(sim): if sim.s.has(PublicCrisis.KEY): PublicCrisis.advance(sim)},
		{name="neighbours",valid=func(st): return preload("res://game/sim/neighbours.gd").valid_state(st)},
		{name="board targets",valid=func(st): return BoardPack.valid_state(st)},
		{name="investment appraisal",valid=func(st): return InvestmentAppraisal.valid_state(st)},
		{name="small bets",valid=func(st): return SmallBets.valid_state(st)},
		{name="risk register",valid=func(st): return RiskRegister.valid_state(st),advance=func(sim): if sim.s.has(RiskRegister.KEY): RiskRegister.advance(sim)},
		{name="financing",valid=func(st): return Financing.valid_state(st),advance=func(sim): if sim.s.has(Financing.KEY): Financing.advance(sim)},
		{name="foreign order",valid=func(st): return ForeignOrder.valid_state(st)},
		{name="insurance",valid=func(st): return Insurance.valid_state(st)},
		{name="small purchases",valid=func(st): return SmallPurchases.valid_state(st)},
		{name="large order",valid=func(st): return LosingOrder.valid_state(st)},
		{name="pay for a year",valid=func(st): return PayPlan.valid_state(st)},
		{name="wage tax",valid=func(st): return WageTax.valid_state(st)},
		{name="late payer",valid=func(st): return LatePayers.valid_state(st)},
		{name="date talk",valid=func(st): return DateTalk.valid_state(st)},
		{name="site stock",valid=func(st): return SiteStock.valid_state(st),advance=func(sim): if sim.s.has(SiteStock.KEY): SiteStock.advance(sim)},
		{name="organisation",valid=func(st): return Organisation.valid_state(st)},
		{name="culture",valid=func(st): return Culture.valid_state(st)},
		{name="environment",valid=func(st): return EnvironmentRollup.valid_state(st)},
		{name="room works",valid=func(st): return RoomWorks.valid_state(st),advance=func(sim): if sim.s.has(RoomWorks.KEY): RoomWorks.advance(sim)},
		{name="performance trend",valid=func(st): return PerformanceTrend.valid(st),advance=func(sim): PerformanceTrend.advance(sim)},
		{name="site market",valid=func(st): return SiteMarket.valid_state(st),migrate=func(st): SiteSplit.migrate(st),advance=func(sim): SiteMarket.advance(sim)},
		{name="root cause evidence",valid=func(st): return RcaEvidence.valid(st)},
		{name="method modules",valid=func(st): return MethodModules.valid_state(st)},
		{name="safety authority",valid=func(st): return preload("res://game/sim/safety_authority.gd").valid_state(st)},
		{name="safety ergonomics",valid=func(st): return preload("res://game/sim/safety_ergonomics.gd").valid_state(st)},
		{name="safety drills",valid=func(st): return preload("res://game/sim/safety_drills.gd").valid_state(st),migrate=func(st): preload("res://game/sim/safety_drills.gd").migrate(st)},
		{name="emergency rehearsal",valid=func(st): return preload("res://game/sim/first_minute.gd").valid_state(st)},
		{name="emergency headcount",valid=func(st): return preload("res://game/sim/headcount.gd").valid_state(st)},
		{name="emergency return",valid=func(st): return preload("res://game/sim/safe_return.gd").valid_state(st)},
		{name="week after",valid=func(st): return preload("res://game/sim/week_after.gd").valid_state(st)},
		{name="scrap trail",valid=func(st): return preload("res://game/sim/scrap_trail.gd").valid_state(st)},
		{name="safety recovery",valid=func(st): return preload("res://game/sim/safety_recovery.gd").valid_state(st)},
		{name="safety psychosocial",valid=func(st): return preload("res://game/sim/safety_psychosocial.gd").valid_state(st)},
		{name="safety walk",valid=func(st): return SafetyWalk.valid_state(st)},
		{name="claim walk",valid=func(st): return ClaimWalk.valid_state(st)},
		{name="energy walk",valid=func(st): return EnergyWalk.valid_state(st)},
		{name="crane bay",valid=CraneBay.valid},
		{name="site placement",valid=func(st): return SitePlacement.valid(st)},
	])
	return registered

## The name of the first system whose record is broken, or "" when every system record is valid.
static func broken_system(state: Dictionary) -> String:
	for system in systems():
		if not system.valid.call(state): return system.name
	return ""

static func valid_systems(state: Dictionary) -> bool:
	return broken_system(state).is_empty()

## HF-09: a receipt names the orders its shortfall moved; the receiving report opens them by id.
static func valid_schedule_impact(state: Dictionary) -> bool:
	for receipt in state.get("supply",{}).get("receiving",{}).get("receipts",[]):
		var moved=receipt.get("schedule_impact",[])
		if not moved is Array or not moved.all(func(id): return Units.whole(id,0,state.jobs.size()-1)): return false
	return true

func validate_state() -> bool:
	return state_problem().is_empty()

## The first broken state rule, in plain words, or "" when the state is valid.
func state_problem() -> String:
	if PlannerTerrain.parse(s.get("site",{})).has("error"): return "The site terrain is invalid."
	if not ItemInventory.valid(s): return "Item inventory records are invalid."
	var steps=s.get("footfall",{})
	if not steps is Dictionary or not steps.keys().all(func(tile): return tile is String and tile.split(",").size()==2 and Array(tile.split(",")).all(func(part): return part.is_valid_int()) and Units.whole(steps[tile],0,1000000000)): return "The record of footsteps is invalid."
	var horizon=s.get("workplace",{}).get("run_minutes",SHIFT_LENGTH)
	if not Units.whole(horizon,SHIFT_LENGTH,MINUTES_PER_WEEK): return "The run length must be between one shift and one week."
	if not Practice.valid(s,TYPES.size()): return "Supervised practice records are invalid."
	if not FlowMetrics.valid_observation(s,shift_start()): return "Flow observation records are invalid."
	var broken: String=broken_system(s)
	if not broken.is_empty(): return "The %s record is invalid." % broken
	if not s.workers.all(func(worker): return Crew.valid_labour(worker,s)): return "A worker's labour record is invalid."
	if not valid_layout(): return "The factory layout is invalid."
	if s.has("supply"):
		for i in MATERIALS.size():
			if s.supply.stock[i]<0: return "%s stock is negative." % MATERIALS[i]
		if not valid_material_lots(): return "Material lots do not match stock."
		if not Receiving.valid_state(s.supply,MATERIALS.size(),s.minute,SUPPLY_LOT,SHIFT_LENGTH,s.workers): return "Receiving records are invalid."
	var delivered = 0
	var receivables=0
	var collected=0
	var occupied_jobs = {}
	for w in s.workers:
		if blocked(cell_vec(w.cell)): return "A worker stands on a blocked cell."
		if w.job>=0:
			if occupied_jobs.has(w.job): return "Two workers hold the same job."
			occupied_jobs[w.job]=true
			if s.stations[w.station].busy!=s.workers.find(w): return "A working station does not record its worker."
			# #341: nobody works a process they are not qualified and trained for.
			if not qualified_for(w,int(s.stations[w.station].kind)): return "%s holds work at a process they are not qualified for." % w.name
	var blocked_jobs: Dictionary={}
	for station in s.stations:
		if not valid_station_record(station): return "A station record is invalid."
		if not station.has("blocked_job"): continue
		var id: int=station.blocked_job
		if id<0 or id>=s.jobs.size() or blocked_jobs.has(id) or station.busy>=0: return "A station's blocked output does not match its job."
		if s.jobs[id].status!="Blocked output" or s.jobs[id].stage!=station.kind or s.jobs[id].has("output_slot"): return "A station's blocked output does not match its job."
		blocked_jobs[id]=true
	for j in s.jobs:
		if j.status=="Blocked output" and SiteMarket.takes(s,j) and not blocked_jobs.has(j.id): return "A job waits on blocked output that no station holds."
		if j.status=="Delivered": delivered+=1
		if j.has("payment_due"):
			if j.has("paid_at"): collected+=j.price
			else:
				collected+=LatePayers.part_paid(j)
				if not j.has("returned_at"): receivables+=LatePayers.owed(j)
		for shipment in j.get("shipments",[]):
			if shipment.has("paid_at"): collected+=int(shipment.amount)
			else: receivables+=int(shipment.amount)
	if s.has("finance"):
		if s.finance.receivables!=receivables or s.finance.collected!=collected: return "Receivables or collections do not match the jobs."
		if not is_equal_approx(float(s.cash),float(s.finance.opening_cash+s.finance.get("recovery_funding",0)+s.finance.collected-s.finance.expenses)): return "Cash does not match opening cash, collections and expenses."
	# After the finance rules, so a receivables or cash mismatch keeps its own message.
	if not Ledger.valid_state(s): return "The ledger does not balance or reconcile with cash and receivables."
	var custody: String=Ledger.custody_problem(s)
	if not custody.is_empty(): return custody
	return "" if delivered==int(s.completed)+int(s.get("completed_before_shift",0)) else "Delivered jobs do not match the completed count."



































