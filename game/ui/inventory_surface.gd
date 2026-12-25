extends RefCounted
const Batched=preload("res://game/render/batched.gd")
const Routes=preload("res://game/sim/route_model.gd")
const Items=preload("res://game/sim/item_master.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
## The inventory ledger, dock plan, scheduling rules and timed flow in the game.
## A main.gd module (like production_surface.gd). It reads state.inventory_ledger and
## state.scheduling_rules (authored by a scenario's "inventory_ledger" and "scheduling" blocks) and
## measures the live floor for the constraint diagnosis and timed flow.
##
## Player surface:
##   INVENTORY LEDGER clipboard (Menu, Receiving and Warehouse terminals, or a zone tile on the floor):
##     MF-001  stock keyed ITEM@revision with packs; a lookalike revision is refused until a substitution
##             is approved (approve action).
##     MF-002  purchase lines: usable, held and outstanding with linked jobs and cash; receive (in packs,
##             with damaged units), hold and close-short actions.
##     MF-004  inspection receipts land in quarantine and cannot be moved or picked; inspect (split
##             accepted/rejected on the same supplier lot) and return-to-supplier with credit.
##     MF-005  zones with capacity; a move into a full zone queues and the floor highlights that zone.
##     MF-006  putaway/kit/line-side moves list every destination with its travel minutes; stock is in
##             transit until it arrives; reserved kits are never offered twice; issue to a work order.
##     MF-007  shortages from late supply or a count discrepancy name the affected order with expedite,
##             substitute, adjust-plan and later-promise choices; cycle count action.
##     MF-008  trace a lot forward (stock, WIP, shipments) and backward (materials, route, shipment).
##     HF-26   every inventory state per item; reorder sized to holding space with cost and service risk.
##   DOCK APPOINTMENTS clipboard (MF-003): trucks from open purchase lines on the shared dock, dwell and
##     usable-stock minutes; move a truck or send a qualified receiver and see both change.
##   SCHEDULING RULES clipboard (PX-065, MF-014): release, dispatch and assignment rules changed one at a
##     time on the live order book; a capacity plan names each late order's shift, resource or material
##     constraint.
##   CONSTRAINT AND FLOW clipboard (PX-064, PX-067): per-machine starved/blocked/qualification/capacity
##     minutes measured on the live floor, the constraint marked on the floor and in the machine
##     inspector; timed flow at a chosen horizon reconciling processing, queue, handling and other time,
##     counting and naming the open batches.
## Floor marks (main._draw): zones with use and state, full/queued zones highlighted, stock in transit,
## the constraint machine and the cause on each symptom machine.
##
## Measurements (station samples, job intervals) and the dock crew are kept for the current session
## only; they restart after a load. The ledger and the rules are saved with the game.

const Model=preload("res://game/sim/simulation.gd")
const Capital=preload("res://game/sim/capital_plan.gd")
const WRITE_OFF_REASONS=["Damaged","Unrecorded use","Lost or stolen","Cause unknown"]
const Ledger=preload("res://game/sim/inventory_policy.gd")
const LoadPlan=preload("res://game/sim/load_plan.gd")
const Tracking=preload("res://game/sim/stock_tracking.gd")
const Recall=preload("res://game/sim/recall_notice.gd")
const PublicCrisis=preload("res://game/sim/public_crisis.gd")
const OrderPath=preload("res://game/ui/order_path.gd")
const Rules=preload("res://game/sim/scheduling.gd")
const Policy=preload("res://game/sim/release_policy.gd")
const Receiving=preload("res://game/sim/receiving.gd")
const Flow=preload("res://game/sim/flow_metrics.gd")
const Toc=preload("res://game/sim/constraint_analysis.gd")
const Vsm=preload("res://game/sim/value_stream.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const StandardWork=preload("res://game/sim/standard_work.gd")
const L=preload("res://game/ui/localization.gd")
const Status=preload("res://game/ui/status_vocabulary.gd")

const PITCHES=[2,4,6,8]
const TARGETS=[0,6,12,24]
const FULFILMENT_NAMES={"make_to_order":"Make to order","make_to_stock":"Make to stock"}
const RELEASE_NAMES={"all":"Release all backlog","wip_cap":"WIP cap","material_ready":"Material ready only"}
const DISPATCH_NAMES={"fifo":"First in, first out","due":"Earliest due date","shortest":"Shortest work first"}
const ASSIGNMENT_NAMES={"first_qualified":"First qualified","least_loaded":"Least loaded","most_skilled":"Most skilled"}
const STATE_NAMES={"available":"available","reserved":"reserved","in_transit":"in transit","blocked":"blocked","quarantined":"quarantined","expired":"expired",
	"returned":"returned","wip":"WIP","consumed":"consumed","finished":"finished","shipped":"shipped","scrapped":"scrapped"}
const CAUSE_NAMES={"capacity":"limited processing capacity","qualification":"qualification shortage","starved":"waiting for work","blocked":"blocked","idle":"idle"}
const RUNNING=["Assigned","Automated transfer","Blocked output","In transit","Waiting"]
const DONE=["Delivered","Consumed","Ready to dispatch","Component ready"]
const SHIFT_MOVE=30
const HORIZONS=[0,30,60]
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const HIGHLIGHT_CORAL=Color("d9785a")

var main
## Model the session measurements belong to; a new or loaded model restarts them.
var bound=null
## Per station index: {busy, starved, blocked, unstaffed} minutes observed this session.
var samples: Dictionary={}
var sampled: int=0
## Per live job id: {started, finished, intervals [{kind, from, to}]} observed this session.
var job_flow: Dictionary={}
## Worker names at the receiving dock.
var dock_crew: Array=[]
var fast_receiving: bool=false
## Recorded shortage decisions (adjust-plan choices and others): text lines.
var decisions: Array[String]=[]
var horizon_back: int=0

func _init(host) -> void:
	main=host

# ---------------------------------------------------------------- state

func sync() -> void:
	if bound==main.model: return
	bound=main.model
	samples.clear()
	sampled=0
	job_flow.clear()
	dock_crew.clear()
	decisions.clear()
	horizon_back=0
	for worker in main.model.s.workers:
		if receiver_qualified(worker):
			dock_crew.append(worker.name)
			break

func ledger() -> Dictionary:
	var found=main.model.s.get(Ledger.KEY,{})
	return found if found is Dictionary else {}

func has_ledger() -> bool:
	return not ledger().is_empty()

func minute() -> int:
	return int(main.model.s.minute)

func rules() -> Dictionary:
	var found=main.model.s.get(Rules.KEY,{})
	return found if found is Dictionary and Rules.rules_issue(found).is_empty() else Rules.default_rules()

func lot_name(id: int) -> String:
	return L.f("Lot %d",id+1)

func state_word(state: String) -> String:
	return L.t(STATE_NAMES.get(state,state))

## Units and pack names are authored in the scenario; the common ones read in Spanish too.
func unit_word(word: String) -> String:
	return L.t(word)

func job_ref(job: Dictionary) -> String:
	return "Job %d" % (int(job.id)+1)

func live_job(ref: String) -> Dictionary:
	for job in main.model.s.jobs:
		if job_ref(job)==ref: return job
	return {}

## Quantity in base units with its whole packs: "60 ea (5 case)".
func amount(key: String, base: int) -> String:
	var entry: Dictionary=ledger().get("items",{}).get(key,{})
	var unit: String=str(entry.get("unit","ea"))
	var packs: Dictionary=entry.get("packs",{})
	if packs.is_empty() or base==0: return "%d %s" % [base,unit_word(unit)]
	var pack: String=packs.keys()[0]
	var split: Dictionary=Ledger.in_packs(ledger(),key,base,pack)
	var parts: String="%d %s" % [int(split[pack]),unit_word(pack)]
	if int(split.get(unit,0))>0: parts+=" + %d %s" % [int(split[unit]),unit_word(unit)]
	return "%d %s (%s)" % [base,unit_word(unit),parts]

# ---------------------------------------------------------------- per-tick measurement (main.gd calls after each tick)

## main.gd:_process calls this after every model tick: display samples of stations and jobs only.
## Ledger arrivals, expiry and queued moves advance in simulation.gd:tick (ACC-228).
## inventory_surface.gd:after_tick
func after_tick() -> void:
	sync()
	var now: int=minute()
	sample_stations()
	sample_jobs(now)

func waiting_for(kind: int) -> bool:
	for job in main.model.s.jobs:
		if job.status=="Waiting" and int(job.stage)==kind: return true
	return false

func qualified_free(kind: int) -> bool:
	for worker in main.model.s.workers:
		if not worker.has("departed") and main.model.available_for_assignment(worker,kind): return true
	return false

## What one station did this minute: busy, starved (no input), blocked (output full),
## unstaffed (input waiting and no qualified person free) or "" (offline / being dispatched).
## inventory_surface.gd:station_state
func station_state(index: int) -> String:
	var station: Dictionary=main.model.s.stations[index]
	match main.model.station_activity(index):
		"Blocked output": return "blocked"
		"Working","Reserved": return "busy"
		"Interrupted": return "unstaffed"
		"Offline": return ""
	if not waiting_for(int(station.kind)): return "starved"
	return "" if qualified_free(int(station.kind)) else "unstaffed"

func sample_stations() -> void:
	sampled+=1
	for index in main.model.s.stations.size():
		if not samples.has(index): samples[index]={"busy":0,"starved":0,"blocked":0,"unstaffed":0,"queued":0}
		if waiting_for(int(main.model.s.stations[index].kind)): samples[index].queued+=1
		var state: String=station_state(index)
		if not state.is_empty(): samples[index][state]+=1

func job_kind(job: Dictionary) -> String:
	match str(job.status):
		"Waiting","Blocked output": return "queue"
		"Automated transfer","In transit": return "handling"
		"Assigned":
			for worker in main.model.s.workers:
				if int(worker.get("job",-1))==int(job.id): return "processing" if worker.task=="Processing" else "handling"
			return "handling"
	return ""

## inventory_surface.gd:sample_jobs
func sample_jobs(now: int) -> void:
	for job in main.model.s.jobs:
		var id: int=int(job.id)
		var status: String=str(job.status)
		if status in OrderStatus.UNRELEASED: continue
		if not job_flow.has(id):
			if status in DONE and int(job.get("finished",-1))>=0 and int(job.finished)<now-1: continue
			job_flow[id]={"started":int(job.started) if int(job.get("started",-1))>=0 else now-1,"finished":-1,"intervals":[]}
		var entry: Dictionary=job_flow[id]
		if int(entry.finished)>=0: continue
		if status in DONE:
			entry.finished=int(job.finished) if int(job.get("finished",-1))>=0 else now
			continue
		var kind: String=job_kind(job)
		if kind.is_empty(): continue
		var last: Dictionary=entry.intervals.back() if not entry.intervals.is_empty() else {}
		if not last.is_empty() and last.kind==kind and int(last.to)==now-1: last.to=now
		else: entry.intervals.append({"kind":kind,"from":maxi(now-1,int(entry.started)),"to":now})

# ---------------------------------------------------------------- constraint diagnosis (PX-064)

func station_label(index: int) -> String:
	return main.model.station_name(main.model.s.stations[index])

## inventory_surface.gd:diagnosis
func diagnosis() -> Dictionary:
	sync()
	if sampled<1 or main.model.s.stations.is_empty(): return {}
	var rows: Array=[]
	for index in main.model.s.stations.size():
		var seen: Dictionary=samples.get(index,{"busy":0,"starved":0,"blocked":0,"unstaffed":0,"queued":0})
		rows.append({"id":station_label(index),"cell":main.model.s.stations[index].cell.duplicate(),"busy":seen.busy,"starved":seen.starved,"blocked":seen.blocked,"unstaffed":seen.unstaffed,"queued":seen.get("queued",sampled)})
	var result: Dictionary=Rules.diagnose(rows,sampled)
	for index in result.stations.size(): result.stations[index].index=index
	for index in main.model.s.stations.size():
		if station_label(index)==result.constraint.id: result.constraint.index=index
	return result

## T-008: the stage every page names as the constraint, {"kind","stage",...}: the measured one, or before anything is measured, the
## one with the most committed work per machine.
func limit() -> Dictionary:
	var at: int=int(diagnosis().get("constraint",{}).get("index",-1))
	if at<0: return Capital.constraint(main.model)
	var kind: int=int(main.model.s.stations[at].kind)
	return {"kind":kind,"stage":Model.TYPES[kind]}

## True when this machine mostly stands for want of somebody who can run it.
func lacks_people(index: int) -> bool:
	return station_cause(index).get("cause","")=="qualification"

func station_cause(index: int) -> Dictionary:
	var result: Dictionary=diagnosis()
	if result.is_empty() or index<0 or index>=result.stations.size(): return {}
	var row: Dictionary=result.stations[index].duplicate()
	row.constraint=int(result.constraint.get("index",-1))==index
	return row

## Machine inspector lines for the selected station (hud_panels.gd adds them).
## inventory_surface.gd:inspector_lines
func inspector_lines(index: int) -> Array[String]:
	var lines: Array[String]=[]
	var row: Dictionary=station_cause(index)
	if row.is_empty() or main.model.s.stations[index].get("broken",false): return lines # the breakdown is the cause, and the card says so
	var result: Dictionary=diagnosis()
	if row.constraint: lines.append(L.f("CONSTRAINT · %s",L.t(CAUSE_NAMES[result.constraint.cause])))
	if row.cause=="qualification": lines.append(L.f("Work waits, but nobody free can run %s. Open Crew and teach somebody.",L.t(Model.TYPES[int(main.model.s.stations[index].kind)])))
	elif row.constraint: pass
	elif result.constraint.cause=="travel" and row.cause in ["starved","capacity","idle"]: lines.append(L.t("No work waits here. The time goes into walking and carrying."))
	else: lines.append(L.f("Cause · %s",L.t(CAUSE_NAMES.get(row.cause,row.cause))))
	lines.append(L.dynamic(result.constraint.text) if row.constraint else L.dynamic(row.text))
	return lines

# ---------------------------------------------------------------- floor marks (main._draw)

## Everything the floor shows for the ledger and the diagnosis: {kind, cell, text, highlight}.
## inventory_surface.gd:floor_marks
func floor_marks() -> Array:
	var marks: Array=[]
	if has_ledger():
		var book: Dictionary=ledger()
		for row in Ledger.zone_status(book):
			var states: Dictionary={}
			for entry in book.lots:
				if entry.zone==row.id and int(entry.quantity)>0 and entry.state not in Ledger.OFF_FLOOR and entry.state!="in_transit":
					states[entry.state]=int(states.get(entry.state,0))+int(entry.quantity)
			var words: Array=states.keys().map(func(state): return "%d %s" % [int(states[state]),state_word(state)])
			var text: String="%s %d/%d" % [row.id,int(row.used),int(row.capacity)]
			if not words.is_empty(): text+=" · "+", ".join(words)
			if row.highlight: text+=" · "+L.f("FULL · %d waiting for space",int(row.queued))
			elif row.full: text+=" · "+L.t("FULL")
			marks.append({"kind":"zone","id":row.id,"cell":row.cell,"text":text,"highlight":row.highlight or row.full})
		for entry in book.lots:
			if entry.state=="in_transit" and int(entry.quantity)>0:
				var from: Dictionary=Ledger.zone(book,entry.zone)
				var to: Dictionary=Ledger.zone(book,str(entry.get("to_zone","")))
				if from.is_empty() or to.is_empty(): continue
				marks.append({"kind":"transit","cell":from.cell,"to":to.cell,"highlight":false,
					"text":L.f("%s · %d to %s · %d min",[lot_name(int(entry.id)),int(entry.quantity),to.id,maxi(0,int(entry.ready)-minute())])})
	var result: Dictionary=diagnosis()
	if not result.is_empty():
		for row in result.stations:
			var constraint: bool=int(result.constraint.get("index",-1))==int(row.index)
			if not constraint and row.cause=="idle": continue
			var text: String=L.f("CONSTRAINT · %s",L.t(CAUSE_NAMES[result.constraint.cause])) if constraint else L.t(CAUSE_NAMES.get(row.cause,row.cause))
			var cause: String=str(result.constraint.cause) if constraint else str(row.cause)
			marks.append({"kind":"constraint" if constraint else "symptom","index":row.index,"cell":row.cell,"text":text,"highlight":constraint,
				"cause":cause,"relevant":problem_now(int(row.index),cause,constraint)})
	return marks

# ---------------------------------------------------------------- floor pictograms (#319)

## Each cause's sign: its shape, colour and what usually helps. Shapes differ, so colour is never the only cue.
const PICTOGRAMS={
	"starved":{"shape":"square","color":Color("e8b54a"),"fix":"Usually helps: release work sooner, or move this machine closer to the one that feeds it."},
	"blocked":{"shape":"circle","color":Color("d9534f"),"fix":"Usually helps: clear the next machine, or give this one more output space."},
	"qualification":{"shape":"diamond","color":Color("4a8fd9"),"fix":"Usually helps: train another operator, or move a qualified worker here."},
	"capacity":{"shape":"triangle","color":Color("f08a3c"),"fix":"Usually helps: upgrade this machine, add a second one, or shorten its setups."},
}
const PICTOGRAM_SIZE=24.0

## True while the cause is happening now: a machine that is fine, or a shift that has not started work, shows nothing.
func problem_now(index: int, cause: String, constraint: bool) -> bool:
	if index<0 or index>=main.model.s.stations.size() or main.model.s.minute<=0: return false
	if main.model.s.jobs.all(func(job): return OrderStatus.is_unreleased(job)): return false
	var state: String=station_state(index)
	match cause:
		"starved": return state=="starved"
		"blocked": return state=="blocked"
		"qualification": return state=="unstaffed"
		"capacity": return constraint and state=="busy" and waiting_for(int(main.model.s.stations[index].kind))
	return false

## The floor marks that draw a pictogram now.
func pictogram_marks() -> Array:
	if main.build_mode: return []
	return floor_marks().filter(func(mark): return mark.kind in ["constraint","symptom"] and mark.relevant and PICTOGRAMS.has(mark.cause))

## Where a machine's pictogram sits on screen: above the machine's name.
func pictogram_rect(mark: Dictionary) -> Rect2:
	var point: Vector2=main.floor_camera.iso(Vector2(int(mark.cell[0]),int(mark.cell[1])))
	var side: float=PICTOGRAM_SIZE*maxf(main.zoom,1.0)
	return Rect2(point+Vector2(-side*0.5,-76.0*main.zoom-side),Vector2.ONE*side)

func pictogram_at(point: Vector2) -> Dictionary:
	for mark in pictogram_marks():
		if pictogram_rect(mark).grow(4.0).has_point(point): return mark
	return {}

## A click on a pictogram selects its machine and explains the problem and what usually helps.
func explain_pictogram(mark: Dictionary) -> String:
	var row: Dictionary=station_cause(int(mark.index))
	var result: Dictionary=diagnosis()
	var evidence: String=L.dynamic(result.constraint.text) if bool(mark.highlight) else L.dynamic(row.get("text",""))
	return evidence+" "+L.t(PICTOGRAMS[mark.cause].fix)

func draw_pictogram(mark: Dictionary, hovered: bool) -> void:
	var rect: Rect2=pictogram_rect(mark)
	var centre: Vector2=rect.get_center()
	var half: float=rect.size.x*0.5
	var pict: Dictionary=PICTOGRAMS[mark.cause]
	var ink: Color=UiTheme.INK
	var outline: PackedVector2Array
	match pict.shape:
		"circle":
			Batched.circle(main,centre,half+2.0,ink)
			Batched.circle(main,centre,half,pict.color)
		"square":
			main.draw_rect(rect.grow(2.0),ink)
			main.draw_rect(rect,pict.color)
		"diamond":
			outline=PackedVector2Array([centre+Vector2(0,-half-3),centre+Vector2(half+3,0),centre+Vector2(0,half+3),centre+Vector2(-half-3,0)])
			Batched.polygon(main,outline,ink)
			Batched.polygon(main,PackedVector2Array([centre+Vector2(0,-half),centre+Vector2(half,0),centre+Vector2(0,half),centre+Vector2(-half,0)]),pict.color)
		"triangle":
			Batched.polygon(main,PackedVector2Array([centre+Vector2(0,-half-4),centre+Vector2(half+3,half+2),centre+Vector2(-half-3,half+2)]),ink)
			Batched.polygon(main,PackedVector2Array([centre+Vector2(0,-half),centre+Vector2(half,half),centre+Vector2(-half,half)]),pict.color)
	var u: float=half/12.0
	var width: float=2.0*maxf(u,0.8)
	match mark.cause:
		"starved":  # an empty tray
			Batched.polyline(main,PackedVector2Array([centre+Vector2(-7,-2)*u,centre+Vector2(-6,4)*u,centre+Vector2(6,4)*u,centre+Vector2(7,-2)*u]),ink,width,true)
		"blocked":  # a full stack behind a bar
			for row in 2: main.draw_rect(Rect2(centre+Vector2(-6,-7+row*5)*u,Vector2(12,4)*u),ink)
			Batched.line(main,centre+Vector2(-8,5)*u,centre+Vector2(8,5)*u,ink,width*1.3,true)
		"qualification":  # a person with no badge
			Batched.circle(main,centre+Vector2(0,-4)*u,2.6*u,ink)
			Batched.line(main,centre+Vector2(0,-1)*u,centre+Vector2(0,5)*u,ink,width*1.4,true)
		"capacity":  # an hourglass at a narrow neck
			Batched.polyline(main,PackedVector2Array([centre+Vector2(-5,-3)*u,centre+Vector2(5,-3)*u,centre+Vector2(-5,8)*u,centre+Vector2(5,8)*u,centre+Vector2(-5,-3)*u]),ink,width,true)
	if hovered: main.floor_painter.floor_tag(rect.position+Vector2(rect.size.x+6.0,0.0),mark.text)

## inventory_surface.gd:draw_floor
func draw_floor() -> void:
	sync()
	if main.build_mode: return
	for mark in floor_marks():
		var point: Vector2=main.floor_camera.iso(Vector2(int(mark.cell[0]),int(mark.cell[1])))
		match mark.kind:
			"zone":
				var edge: Color=HIGHLIGHT_CORAL if mark.highlight else UiTheme.FLOOR_TEAL
				main.floor_painter.diamond(point,Color(edge,0.28),edge)
				main.floor_painter.floor_tag(point+Vector2(8,-26)*main.zoom,mark.text)
			"transit":
				var finish: Vector2=main.floor_camera.iso(Vector2(int(mark.to[0]),int(mark.to[1])))
				main.draw_dashed_line(point,finish,UiTheme.FLOOR_GOLD,2,6)
				main.floor_painter.floor_tag(point.lerp(finish,0.5),mark.text)
			"constraint","symptom":
				if not mark.relevant or not PICTOGRAMS.has(mark.cause): continue
				var hovered: bool=main.hover==main.model.cell_vec(mark.cell) or pictogram_rect(mark).grow(4.0).has_point(main.get_local_mouse_position())
				draw_pictogram(mark,hovered)

func zone_at(cell: Vector2i) -> String:
	for entry in ledger().get("zones",[]):
		if int(entry.cell[0])==cell.x and int(entry.cell[1])==cell.y: return entry.id
	return ""

# ---------------------------------------------------------------- ledger actions (each returns the status line)

func done(message: String) -> String:
	return L.dynamic(message)

## Receives against a purchase line in a pack (or base units) with damaged units held on arrival.
## inventory_surface.gd:receive
func receive(po: int, quantity: int, pack: String="", damaged: int=0, delivered: String="") -> String:
	var options: Dictionary={"pack":pack,"damaged":damaged,"supplier_lot":"SL-%d-%d" % [po+1,ledger().orders[po].receipts.size()+1] if po>=0 and po<ledger().orders.size() else ""}
	if not delivered.is_empty(): options.item=delivered
	var result: Dictionary=Ledger.receive(ledger(),po,quantity,minute(),options)
	if result.has("error"): return done(result.error)
	return L.f("Received %s on PO %d into %s.",[amount(result.lot.item,int(result.lot.quantity)),po+1,result.lot.zone])

func hold(lot_id: int, quantity: int, reason: String="Held for review.") -> String:
	var result: Dictionary=Ledger.hold(ledger(),lot_id,quantity,reason,minute())
	if result.has("error"): return done(result.error)
	if int(result.waiting)>0: return L.f("Held %d of %s in %s; %d more wait unusable in %s until there is space.",[int(result.held),lot_name(lot_id),result.quarantine,int(result.waiting),result.waits_in])
	return L.f("Held %d of %s in %s.",[quantity,lot_name(lot_id),result.lot.zone])

## inventory_surface.gd:inspect_lot
func inspect_lot(lot_id: int, accepted: int, rejected: int) -> String:
	var result: Dictionary=Ledger.disposition(ledger(),lot_id,accepted,rejected,minute())
	if result.has("error"): return done(result.error)
	return L.f("Inspection: %d accepted, %d rejected; both stay on supplier lot %s.",[accepted,rejected,str(Ledger.lot(ledger(),lot_id).supplier_lot)])

func return_lot(lot_id: int) -> String:
	var result: Dictionary=Ledger.return_to_supplier(ledger(),lot_id,minute())
	return done(result.error) if result.has("error") else L.f("Returned %s to the supplier: credit %s.",[lot_name(lot_id),L.money(int(result.credit))])

func close_short(po: int) -> String:
	var issue: String=Ledger.close_short(ledger(),po)
	return done(issue) if not issue.is_empty() else L.f("PO %d closed short.",po+1)

## Every zone a lot may move to with its travel minutes (MF-006: the player chooses the position).
## inventory_surface.gd:destinations
func destinations(lot_id: int, kind: String="putaway") -> Array:
	var book: Dictionary=ledger()
	var entry: Dictionary=Ledger.lot(book,lot_id)
	var rows: Array=[]
	if entry.is_empty(): return rows
	for place in book.zones:
		if place.id==entry.zone or not Ledger.zone_accepts(place,entry.state): continue
		var free: int=int(place.capacity)-Ledger.zone_used(book,place.id)
		rows.append({"zone":place.id,"minutes":Ledger.travel_minutes(book,entry.zone,place.id,kind),"free":free,
			"text":L.f("%s · %d min · %d free",[place.id,Ledger.travel_minutes(book,entry.zone,place.id,kind),free])})
	return rows

## inventory_surface.gd:move_lot
func move_lot(lot_id: int, quantity: int, to: String, kind: String="putaway") -> String:
	var result: Dictionary=Ledger.move(ledger(),lot_id,quantity,to,minute(),kind)
	if result.has("error"): return done(result.error)
	if result.get("queued",false): return done(result.reason)
	return L.f("%s: %d moving to %s, %d min (ready at minute %d).",[lot_name(lot_id),quantity,to,int(result.minutes),int(result.ready)])

## inventory_surface.gd:reserve_kit
func reserve_kit(ref: String, key: String, quantity: int, requirement: String="") -> String:
	var result: Dictionary=Ledger.reserve(ledger(),ref,key,quantity,minute(),"",requirement)
	if result.has("error"): return done(result.error)
	return L.f("Reserved %s for %s (reservation %d).",[amount(key,quantity),ref,int(result.reservation.id)+1])

func issue_kit(reservation: int, work_order: int) -> String:
	var issue: String=Ledger.issue(ledger(),reservation,work_order,minute())
	return done(issue) if not issue.is_empty() else L.f("Reservation %d issued to WO %d.",[reservation+1,work_order+1])

func approve(requirement: String, candidate: String) -> String:
	var issue: String=Ledger.approve_substitution(ledger(),requirement,candidate,"Planner")
	return done(issue) if not issue.is_empty() else L.f("%s approved as a substitute for %s.",[candidate,requirement])

func count(zone_id: String, key: String, counted: int) -> String:
	var result: Dictionary=Tracking.count(main.model,zone_id,key,counted)
	if result.has("error"): return done(result.error)
	var text: String=L.dynamic(result.text)
	if result.discrepancy!=0: text+=" "+L.t("Nothing is adjusted until the discrepancy is closed.")
	if result.has("method"): text+=" "+L.f("%s count, %d min.",[L.t("Scanned" if result.method=="scan" else "Paper"),result.minutes])
	return text

func locate(zone_id: String, key: String, searched: String, found: int) -> String:
	var result: Dictionary=Ledger.locate(ledger(),zone_id,key,searched,found,minute())
	if result.has("error"): return done(result.error)
	if result.found==0: return L.f("Nothing found in %s.",searched)
	return logged(L.f("Found %d of %s in %s and returned them to %s; %d still missing.",[result.found,key,searched,zone_id,result.missing]))

func write_off(zone_id: String, key: String, reason: String) -> String:
	var result: Dictionary=Ledger.write_off(ledger(),zone_id,key,reason,minute())
	if result.has("error"): return done(result.error)
	var text: String=L.f("Posted %+d of %s in %s. Reason: %s.",[result.discrepancy,key,zone_id,L.t(reason)])
	if not result.affected.is_empty(): text+=" "+L.f("Affected: %s.",", ".join(result.affected))
	return logged(text)

func complete_order(work_order: int, key: String, quantity: int, route: String) -> String:
	var place: String=Ledger.first_zone(ledger(),"finished")
	var result: Dictionary=Ledger.complete(ledger(),work_order,key,quantity,minute(),route,place)
	return done(result.error) if result.has("error") else L.f("WO %d made %s as %s.",[work_order+1,amount(key,quantity),lot_name(int(result.lot.id))])

func ship_lot(lot_id: int, quantity: int, shipment: String, order: int=-1) -> String:
	var result: Dictionary=Ledger.ship(ledger(),lot_id,quantity,shipment,minute(),order)
	return done(result.error) if result.has("error") else L.f("Shipped %d of %s on %s.",[quantity,lot_name(lot_id),shipment])

## Finished route work orders whose issued kit has not been stocked yet (#21).
func stockable_orders() -> Array:
	return main.model.s.get(Routes.KEY,{}).get("work_orders",[]).filter(func(order): return order.status=="complete" \
		and not ledger().lots.any(func(entry): return entry.origin=="produced" and int(entry.work_order)==int(order.id)))

func stock_order(order: Dictionary) -> String:
	var result: Dictionary=Ledger.complete_work_order(ledger(),order,minute(),Ledger.first_zone(ledger(),"finished"))
	return done(result.error) if result.has("error") else L.f("WO %d made %s as %s.",[int(order.id)+1,amount(result.lot.item,int(result.lot.quantity)),lot_name(int(result.lot.id))])

## Floor orders a stock shipment may bill: unbilled in full, not started on the floor, not shipped by the outbound desk, and
## the order the shipment is for if one was named.
func billable_orders(item: String, shipment: String="") -> Array:
	var named: Array=ledger().lots.filter(func(entry): return entry.state=="shipped" and entry.shipment==shipment and entry.item==item and entry.has("order")).map(func(entry): return int(entry.order))
	return main.model.s.jobs.filter(func(job): return job.status!="Delivered" and not job.has("payment_due") and int(job.get("started",-1))<0 and job.get("ledger_item",item)==item and not LoadPlan.from_stock(main.model,str(job.get("outbound_order",""))) and (named.is_empty() or int(job.id) in named))

func open_ship(lot_id: int, reopen: Callable) -> ConfirmationDialog:
	var entry: Dictionary=Ledger.lot(ledger(),lot_id)
	var shipment: String="SHIP-%d" % (ledger().lots.filter(func(other): return other.state=="shipped").size()+1)
	var fields: Array=[{"name":L.t("Units"),"min":1,"max":int(entry.quantity),"value":int(entry.quantity)}]
	var jobs: Array=billable_orders(entry.item) if main.model.s.has("finance") else []
	var names: Array=[L.t("Decide when invoicing")]+jobs.map(func(job): return "%s %s" % [job_ref(job),L.job(job.name)])
	if not jobs.is_empty(): fields.append({"name":L.t("For order"),"options":names})
	return ask(L.f("Ship %s",lot_name(lot_id)),fields,func(values):
		var chosen: int=names.find(values[1])-1 if values.size()>1 else -1
		act(ship_lot(lot_id,int(values[0]),shipment,int(jobs[chosen].id) if chosen>=0 else -1),reopen))

## Routes the customer return (MF-008) from the shipped lot's action list; was only reachable from tests.
func open_take_return(shipment: String, key: String, units: int, reopen: Callable) -> ConfirmationDialog:
	return ask(L.f("Customer return from %s",shipment),[{"name":L.t("Units"),"min":1,"max":units,"value":1}],
		func(values): act(take_return(shipment,key,int(values[0])),reopen))

func open_invoice(shipment: String, item: String, units: int, reopen: Callable) -> ConfirmationDialog:
	var jobs: Array=billable_orders(item,shipment)
	var names: Array=jobs.map(func(job): return "%s %s" % [job_ref(job),L.job(job.name)])
	# Default to every unit of the item still in finished stock or shipped, so a part shipment does not bill the whole price.
	var made: int=0
	for entry in ledger().lots:
		if entry.item==item and entry.state in ["finished","shipped"]: made+=int(entry.quantity)
	return ask(L.f("Invoice %s",shipment),[{"name":L.t("For order"),"options":names},{"name":L.t("Units the order asked for"),"min":1,"max":100000,"value":int(jobs[0].get("ordered_units",made))}],
		func(values):
			var issue: String=main.model.invoice_shipment(int(jobs[names.find(values[0])].id),shipment,mini(units,int(values[1])),int(values[1]),item)
			act(L.dynamic(issue) if not issue.is_empty() else L.f("%s invoiced.",shipment),reopen))

func take_return(shipment: String, key: String, quantity: int) -> String:
	var result: Dictionary=Ledger.customer_return(ledger(),shipment,key,quantity,minute(),Ledger.first_zone(ledger(),"returns"))
	return done(result.error) if result.has("error") else L.f("Customer return from %s booked as %s.",[shipment,lot_name(int(result.lot.id))])

# ---------------------------------------------------------------- returned product disposition (#1262)

func inspect_return(lot_id: int, by: String) -> String:
	var result: Dictionary=Ledger.inspect_return(ledger(),lot_id,by,minute())
	return done(result.error) if result.has("error") else L.f("%s is in inspection at %s.",[lot_name(lot_id),result.lot.zone])

## The split chooses the stock states and the credit: saleable and repairable units are credited, rejected ones are not.
func grade_return(lot_id: int, saleable: int, repairable: int, rejected: int, by: String) -> String:
	var entry: Dictionary=Ledger.lot(ledger(),lot_id)
	var result: Dictionary=Ledger.grade_return(ledger(),lot_id,saleable,repairable,rejected,by,minute())
	if result.has("error"): return done(result.error)
	var recalled: bool=Ledger.under_recall(ledger(),lot_id)
	var sold: Dictionary=entry
	while sold.state!="shipped" and int(sold.parent)>=0: sold=Ledger.lot(ledger(),int(sold.parent))
	var credit: int=main.model.credit_shipment_return(str(entry.shipment),str(entry.item),saleable+repairable+(rejected if recalled else 0),int(sold.get("order",-1))) if main.model.s.has("finance") else 0
	return L.f("Graded: %d saleable, %d repairable, %d rejected. Credit %s.",[saleable,repairable,rejected,L.money(credit)])+(" "+L.t("Recalled: every unit is credited and none goes back on sale.") if recalled else "")

func authoriser_field() -> Dictionary:
	return {"name":L.t("Authorised by"),"options":Ledger.RETURN_AUTHORISERS.map(func(name): return L.t(name))}

func authoriser(shown: String) -> String:
	for name in Ledger.RETURN_AUTHORISERS:
		if L.t(name)==shown: return name
	return shown

func open_inspect_return(lot_id: int, reopen: Callable) -> ConfirmationDialog:
	return ask(L.f("Inspect %s",lot_name(lot_id)),[authoriser_field()],func(values): act(inspect_return(lot_id,authoriser(values[0])),reopen))

func open_grade_return(lot_id: int, reopen: Callable) -> ConfirmationDialog:
	var units: int=int(Ledger.lot(ledger(),lot_id).quantity)
	return ask(L.f("Grade %s",lot_name(lot_id)),[{"name":L.t("Saleable"),"min":0,"max":units,"value":units},{"name":L.t("Repairable"),"min":0,"max":units,"value":0},
		{"name":L.t("Rejected"),"min":0,"max":units,"value":0},authoriser_field()],
		func(values): act(grade_return(lot_id,int(values[0]),int(values[1]),int(values[2]),authoriser(values[3])),reopen))

# ---------------------------------------------------------------- outbound picking strategy (#1261)

const PICK_SITE="res://Training/picking-shift.json"

func wave() -> Dictionary:
	return ledger().get("wave",{})

func choose_policy(policy: String) -> String:
	if not Ledger.PICK_POLICIES.has(policy) or not wave().has("ends"): return done("This site has no outbound picks.")
	if wave().has("done"): return done("This shift's picks are already made.")
	ledger().pick_policy=policy
	return logged("Picking strategy set to %s." % Ledger.PICK_POLICIES[policy])

func pick_wave() -> String:
	var result: Dictionary=Ledger.pick_wave(ledger(),minute())
	if result.has("error"): return done(result.error)
	return logged("Picked %s: %d travel minutes, %d units expire this shift." % [Ledger.PICK_POLICIES[ledger().pick_policy],int(result.travel),int(result.lost)])

func logged(message: String) -> String:
	main.model.log_event(message)
	return L.dynamic(message)

## The picks made and, once the shift is over, what actually expired. Shared by the ledger page and the shift report.
func pick_result_lines() -> Array[String]:
	var lines: Array[String]=[]
	if wave().is_empty(): return lines
	var made: Dictionary=wave().get("done",{})
	var over: bool=minute()>=int(wave().ends)
	var lost: int=Ledger.lost_units(ledger())
	if not made.is_empty(): lines.append(L.f("Picked %s: %d travel minutes.",[L.t(Ledger.PICK_POLICIES[made.policy]),int(made.travel)]))
	if not over: return lines
	lines.append(L.f("Picking shift over: %d units expired on the shelf.",lost))
	if made.is_empty(): lines.append(L.t("No picks were made, so nothing short-dated left in time."))
	elif lost>0: lines.append(L.t("The oldest or nearest stock is not always the first to expire. Check the date codes before choosing."))
	else: lines.append(L.t("Every short-dated unit left before its date. The extra walking paid for that."))
	return lines

## The busiest picked item against the zone nearest the outbound zone, with what the swap costs the lot it displaces (#1264).
func slotting_plan() -> Dictionary:
	var out: String=Ledger.first_zone(ledger(),"outbound")
	var counts: Dictionary=Ledger.picks_per_item(ledger())
	if out.is_empty() or counts.is_empty(): return {}
	var busiest: String=str(counts.keys()[0])
	for key in counts:
		if int(counts[key])>int(counts[busiest]): busiest=str(key)
	var nearest: String=""
	for record in ledger().zones:
		if record.kind=="outbound": continue
		if nearest.is_empty() or Ledger.travel_minutes(ledger(),record.id,out,"pick")<Ledger.travel_minutes(ledger(),nearest,out,"pick"): nearest=str(record.id)
	var plan: Dictionary=Ledger.slotting_preview(ledger(),busiest,nearest,out)
	plan.out=out
	return plan

func slot_busiest() -> String:
	var plan: Dictionary=slotting_plan()
	if plan.is_empty(): return done("No picks have been made yet.")
	var result: Dictionary=Ledger.slot_item(ledger(),str(plan.get("item","")),str(plan.get("to","")),str(plan.out),minute())
	if result.has("error"): return done(result.error)
	return logged("Moved %s to %s." % [result.item,result.to])

## Families that make finished goods: an item the production definition makes, or one with finished stock.
func making_families() -> Array:
	var book: Dictionary=ledger()
	var made: Array=main.production_surface.definition().get("items",[]).filter(func(item): return item.get("kind")=="manufactured").map(func(item): return item.id) if main.production_surface.has_definition() else []
	return Ledger.families(book).filter(func(family): return Ledger.family_keys(book,family).any(func(key): return Ledger.item_id(key) in made or book.lots.any(func(entry): return entry.item==key and entry.state in ["finished","shipped"])))

## Units already being made for a stocked item: released work orders that have not finished, at their expected good units.
func making_now(key: String) -> int:
	var total: int=0
	for order in main.model.s.get(Routes.KEY,{}).get("work_orders",[]):
		if order.status=="released" and "%s@%d" % [order.item,int(order.revision)]==key: total+=Items.expected_good(order.definition.item,int(order.quantity))
	return total

func set_fulfilment(family: String, policy: String, target: int) -> String:
	var issue: String=Ledger.set_fulfilment(ledger(),family,policy,target)
	return done(issue) if not issue.is_empty() else logged(L.f("%s: %s, stock target %d.",[family,L.t(FULFILMENT_NAMES[policy]),target]))

## Releases work orders through the production surface to top finished stock up to the family's target (#1259).
func build_ahead(family: String) -> String:
	var pending: Dictionary={}
	for key in Ledger.family_keys(ledger(),family): pending[key]=making_now(key)
	var needs: Array=Ledger.build_needs(ledger(),family,pending)
	if needs.is_empty(): return L.f("%s already has its stock target in hand or being made.",family)
	var released: int=0
	for need in needs:
		var item: Dictionary=Items.find(main.production_surface.definition().get("items",[]),Ledger.item_id(need.key))
		if item.is_empty(): continue
		var record: Dictionary=Items.revision(item,int(item.default_revision))
		var start: int=ceili(int(need.units)*100.0/maxi(1,int(record.yield_percent)))
		while Items.expected_good(record,start)<int(need.units): start+=1
		var order: Dictionary=main.production_surface.release(item.id,start)
		if not order.has("error"): released+=1
	return logged(L.f("%s: %d work order(s) released to build up to the stock target.",[family,released]))

func fulfilment_block(lines: Array[String], reopen: Callable) -> void:
	var book: Dictionary=ledger()
	var shown: Array=making_families()
	if shown.is_empty(): return
	lines.append("")
	lines.append(L.t("FULFILMENT BY PRODUCT FAMILY"))
	for family in shown:
		var setting: Dictionary=Ledger.fulfilment(book,family)
		var keys: Array=Ledger.family_keys(book,family)
		var finished: int=0
		var values: Dictionary={}
		for key in keys:
			finished+=Ledger.finished_free(book,key)
			values[key]=int(book.items[key].get("unit_value",0))
		lines.append("  "+L.f("%s · %s · stock target %d · finished and free %d",[family,L.t(FULFILMENT_NAMES[setting.policy]),int(setting.target),finished]))
		var pair: Dictionary=Ledger.compare_fulfilment(keys,values,Ledger.demo_demand(keys),int(setting.target),Ledger.DEMO_LEAD,main.model.SHIFT_LENGTH,Ledger.DEMO_HORIZON)
		lines.append("    "+L.t("Same demand under each policy (teaching demand, not your orders):"))
		for policy in Ledger.FULFILMENT_POLICIES:
			var row: Dictionary=pair[policy]
			lines.append("    "+L.f("%s: service %d%% (%d of %d on time) · closing finished units %d · stock value %s · carrying cost %s",[L.t(FULFILMENT_NAMES[policy]),int(row.service_percent),int(row.on_time),int(row.orders),int(row.closing_units),L.money(int(row.closing_value)),L.money(int(row.carrying_cost))]))
		var name: String=family
		var next_policy: String="make_to_order" if setting.policy=="make_to_stock" else "make_to_stock"
		main.report_dialogs.report_link(L.f("Change fulfilment for %s (now %s)",[name,L.t(FULFILMENT_NAMES[setting.policy])]),func(): act(set_fulfilment(name,next_policy,int(setting.target)),reopen))
		if setting.policy=="make_to_stock":
			main.report_dialogs.report_link(L.f("Change stock target for %s (now %d units)",[name,int(setting.target)]),func(): act(set_fulfilment(name,"make_to_stock",TARGETS[(TARGETS.find(int(setting.target))+1)%TARGETS.size()]),reopen))
			main.report_dialogs.report_link(L.f("Build ahead for %s",name),func(): act(build_ahead(name),reopen))

func slotting_block(lines: Array[String], reopen: Callable) -> void:
	var plan: Dictionary=slotting_plan()
	if plan.is_empty(): return
	lines.append("")
	lines.append(L.t("SLOTTING"))
	if plan.has("error"):
		lines.append("  "+L.dynamic(str(plan.error)))
		return
	lines.append("  "+L.f("%s: %d picks · %s to %s: %d min a pick now, %d proposed · saves %d min",[plan.item,int(plan.picks),plan.from,plan.to,int(plan.travel_now),int(plan.travel_new),int(plan.minutes_saved)]))
	if not plan.displaced.is_empty(): lines.append("  "+L.f("Displaces %s to %s: %d min a pick now, %d after · adds %d min",[plan.displaced.item,plan.from,int(plan.displaced.travel_now),int(plan.displaced.travel_new),int(plan.minutes_added)]))
	main.report_dialogs.report_link(L.f("Move %s to %s",[plan.item,plan.to]),func(): act(slot_busiest(),reopen))

func pick_block(lines: Array[String], reopen: Callable) -> void:
	if wave().is_empty(): return
	lines.append("")
	lines.append(L.f("OUTBOUND PICKS · shift ends minute %d",int(wave().ends)))
	for line in wave().picks: lines.append("  %s · %s" % [L.show(line.ref),amount(line.item,int(line.quantity))])
	if not wave().has("done") and minute()<int(wave().ends):
		var preview: Dictionary=Ledger.pick_preview(ledger(),minute())
		for policy in preview:
			var row: Dictionary=preview[policy]
			var name: String=L.t(Ledger.PICK_POLICIES[policy])
			lines.append("  "+(L.f("%s: %d travel minutes, %d units expire this shift",[name,int(row.travel),int(row.lost)]) if not row.has("error") else "%s: %s" % [name,L.dynamic(row.error)]))
			var chosen: String=policy
			if ledger().pick_policy!=policy: main.report_dialogs.report_link(L.f("Choose %s",name),func(): act(choose_policy(chosen),reopen))
		var current: String=L.t(Ledger.PICK_POLICIES[ledger().pick_policy])
		lines.append("  "+L.f("Chosen: %s",current))
		main.report_dialogs.report_link(L.f("Pick the shift's orders: %s",current),func(): act(pick_wave(),reopen))
	lines.append_array(pick_result_lines())

## A site without picks offers the practice shift; it replaces the running game, so it asks first.
func open_pick_site() -> void:
	main.confirm_session_change("Leave this game and open the picking shift?",func():
		var error: String=main.start_workplace_case(FileAccess.get_file_as_string(PICK_SITE))
		if error.is_empty(): open_ledger()
		else: main.refuse(error))

# ---------------------------------------------------------------- shortages, reorder and decisions (MF-007, HF-26)

## Demand for a key: each live job linked from its purchase lines needs its share of the largest
## line bought for it (an expedited top-up line does not add demand); short reservations add their
## missing quantity. Each entry names the order and its due minute.
## inventory_surface.gd:demand
func demand(key: String) -> Array:
	var book: Dictionary=ledger()
	var rows: Dictionary={}
	for line in book.orders:
		if line.item!=key or line.jobs.is_empty(): continue
		for ref in line.jobs:
			var job: Dictionary=live_job(ref)
			if job.is_empty() or str(job.status) in DONE: continue
			var entry: Dictionary=rows.get(ref,{"order":ref,"qty":0,"due":int(job.due)})
			entry.qty=maxi(int(entry.qty),int(line.ordered)/line.jobs.size())
			rows[ref]=entry
	for reservation in book.reservations:
		if reservation.status!="short" or reservation.requirement!=key: continue
		var missing: int=int(reservation.quantity)-Ledger.reserved_quantity(book,int(reservation.id))
		var job: Dictionary=live_job(reservation.ref)
		var entry: Dictionary=rows.get(reservation.ref,{"order":reservation.ref,"qty":0,"due":int(job.due) if not job.is_empty() else minute()})
		entry.qty+=missing
		rows[reservation.ref]=entry
	return rows.values()

func shortages(key: String) -> Array:
	var wanted: Array=demand(key)
	if wanted.is_empty(): return []
	return Ledger.forecast(ledger(),key,wanted,minute()).shortages

## Applies one shortage choice. Expedite raises a purchase line from the faster supplier; substitute
## reserves the approved alternative for the order; a later promise moves the live order's due minute;
## adjusting the plan records the start-after minute for the planner.
## inventory_surface.gd:choose
func choose(key: String, order: String, kind: String) -> String:
	for shortage in shortages(key):
		if shortage.order!=order: continue
		for option in shortage.options:
			if option.kind!=kind: continue
			match kind:
				"expedite":
					var supplier: Dictionary={}
					for row in ledger().items[key].suppliers:
						if row.id==option.supplier: supplier=row
					var added: Dictionary=Ledger.add_order(ledger(),{"supplier":option.supplier,"item":key,"ordered":int(shortage.short),"unit_cost":int(supplier.unit_cost),
						"window":[int(option.arrival),int(option.arrival)],"jobs":[order]})
					if added.has("error"): return done(added.error)
					return record(L.f("%s: expedite %d from %s, arriving minute %d (%s).",[order,int(shortage.short),option.supplier,int(option.arrival),L.money(int(option.cost))]))
				"substitute":
					var reserved: String=reserve_kit(order,option.use,int(shortage.short),key)
					return record(L.f("%s: substitute %s. %s",[order,option.use,reserved]))
				"adjust_plan":
					return record(L.f("%s: plan adjusted to start after minute %d.",[order,int(option.start_after)]))
				"later_promise":
					var job: Dictionary=live_job(order)
					if not job.is_empty(): job.due=maxi(int(job.due),int(option.minute))
					return record(L.f("%s: later promise accepted, now due at minute %d.",[order,int(option.minute)]))
	return L.f("%s has no %s choice now.",[order,kind])

func record(text: String) -> String:
	decisions.append(text)
	main.model.log_event(text)
	return text

## Reorder advice sized to free holding space, with its cost and the orders at risk until it arrives.
## inventory_surface.gd:reorder_advice
func reorder_advice(key: String) -> Dictionary:
	var book: Dictionary=ledger()
	var due: Dictionary=Ledger.reorder_due(book,key,minute())
	if due.is_empty(): return {}
	var space: int=0
	for place in book.zones:
		if place.kind in ["receiving","raw"]: space+=int(place.capacity)-Ledger.zone_used(book,place.id)
	var supplier: Dictionary={}
	for row in book.items[key].get("suppliers",[]):
		if row.id==due.supplier: supplier=row
	var quantity: int=mini(int(due.quantity),maxi(0,space))
	var lead: int=int(supplier.get("lead_minutes",0))
	var at_risk: Array=shortages(key).filter(func(row): return int(row.due)<minute()+lead).map(func(row): return row.order)
	var text: String=L.dynamic(due.text)+"\n    "+L.f("Holding space %d free · order %d at %s each = %s · arrives minute %d",[space,quantity,L.money(int(supplier.get("unit_cost",0))),L.money(quantity*int(supplier.get("unit_cost",0))),minute()+lead])
	text+=" · "+(L.f("service risk: %s short before it arrives",", ".join(at_risk)) if not at_risk.is_empty() else L.t("no order at risk before it arrives"))
	if quantity<int(due.quantity): text+=" · "+L.f("capped from %d so the floor is not flooded",int(due.quantity))
	return {"quantity":quantity,"space":space,"supplier":due.supplier,"lead":lead,"cost":quantity*int(supplier.get("unit_cost",0)),"at_risk":at_risk,"text":text}

func place_reorder(key: String) -> String:
	var advice: Dictionary=reorder_advice(key)
	if advice.is_empty(): return L.f("%s does not need a reorder.",key)
	if int(advice.quantity)<1: return L.f("No holding space for %s: clear stock before ordering.",key)
	var at: int=minute()+int(advice.lead)
	var added: Dictionary=Ledger.add_order(ledger(),{"supplier":advice.supplier,"item":key,"ordered":int(advice.quantity),"unit_cost":int(advice.cost)/int(advice.quantity),"window":[at,at+60],"jobs":[]})
	return done(added.error) if added.has("error") else L.f("Ordered %d of %s from %s (PO %d).",[int(advice.quantity),key,advice.supplier,int(added.order.id)+1])

# ---------------------------------------------------------------- ledger text

func lookalikes() -> Array:
	var book: Dictionary=ledger()
	var pairs: Array=[]
	for key in book.items:
		for other in book.items:
			if key!=other and Ledger.item_id(key)==Ledger.item_id(other) and not Ledger.fill_issue(book,key,other).is_empty(): pairs.append([key,other])
	return pairs

## inventory_surface.gd:item_lines
func item_lines(key: String) -> Array[String]:
	var book: Dictionary=ledger()
	var lines: Array[String]=[]
	var balance: Dictionary=Ledger.balances(book,key)
	var parts: Array=[]
	for state in Ledger.STATES:
		if int(balance[state])!=0: parts.append("%s %d" % [state_word(state),int(balance[state])])
	var item_entry: Dictionary=book.items[key]
	var packs: Array=item_entry.get("packs",{}).keys().map(func(pack): return "%s = %d %s" % [unit_word(pack),int(item_entry.packs[pack]),unit_word(item_entry.unit)])
	lines.append("  %s · %s%s · %s" % [key,unit_word(item_entry.unit)," · "+", ".join(packs) if not packs.is_empty() else "",", ".join(parts) if not parts.is_empty() else L.t("no stock")])
	if item_entry.get("inspect",false): lines.append("    "+L.t("Inspection required before use."))
	for entry in book.substitutions:
		if entry.for==key: lines.append("    "+L.f("Approved substitute: %s (by %s)",[entry.use,entry.approved_by]))
	var advice: Dictionary=reorder_advice(key)
	if not advice.is_empty(): lines.append("    "+advice.text)
	for shortage in shortages(key):
		lines.append("    "+L.dynamic(shortage.text))
		for option in shortage.options: lines.append("      · "+L.dynamic(option.text))
	return lines

## inventory_surface.gd:order_lines
func order_lines(po: int) -> Array[String]:
	var book: Dictionary=ledger()
	var line: Dictionary=book.orders[po]
	var status: Dictionary=Ledger.order_status(book,po)
	var lines: Array[String]=["  "+L.dynamic(status.text)+" · "+line.supplier]
	var cash: Dictionary=status.cash
	lines.append("    "+L.f("Window %d–%d · cash committed %s, received %s, held %s, outstanding %s, credit %s",[int(line.window[0]),int(line.window[1]),
		L.money(int(cash.committed)),L.money(int(cash.received)),L.money(int(cash.held)),L.money(int(cash.outstanding)),L.money(int(cash.credit))]))
	if not status.jobs.is_empty():
		var linked: Array=status.jobs.map(func(ref):
			var job: Dictionary=live_job(ref)
			return ref if job.is_empty() else "%s (%s, %s)" % [ref,L.job(job.name),L.f("due minute %d",int(job.due))])
		lines.append("    "+L.f("Feeds %s",", ".join(linked)))
	var flags: Array=status.flags.duplicate()
	if line.status=="open" and int(status.outstanding)>0 and minute()>int(line.window[1]) and "late" not in flags: flags.append("late")
	if not flags.is_empty(): lines.append("    "+L.f("Flags: %s",", ".join(flags.map(func(flag): return L.t(flag)))))
	if int(status.rejected)>0 or int(status.returned)>0: lines.append("    "+L.f("%d rejected, %d returned",[int(status.rejected),int(status.returned)]))
	return lines

func lot_line(entry: Dictionary) -> String:
	var where: String=entry.zone if entry.state!="in_transit" else L.f("%s → %s, ready at minute %d",[entry.zone,str(entry.get("to_zone","")),int(entry.get("ready",0))])
	var supplier: String=" · %s %s" % [entry.supplier,entry.supplier_lot] if not str(entry.supplier).is_empty() else ""
	var po: String=" · PO %d" % (int(entry.po)+1) if int(entry.po)>=0 else ""
	var why: String=" · "+L.dynamic(str(entry.reason)) if entry.has("reason") and not str(entry.reason).is_empty() else ""
	var packed: String=" · "+L.f("load %s",entry.load) if entry.has("load") else ""
	return "  %s · %s · %s · %s%s%s%s%s" % [lot_name(int(entry.id)),entry.item,amount(entry.item,int(entry.quantity)),state_word(entry.state)+" · "+where,packed,supplier,po,why]

# ---------------------------------------------------------------- clipboard pages

## `title` heads the page when its look (`kind`) belongs to more than one page (G-182: the room has the name of its door).
func page_start(kind: String, title: String="") -> void:
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style(kind)
	if not title.is_empty(): main.session_panels.report_header.text=L.t(title)
	shown_state=main.model.s.hash()

func open_page(show: Callable) -> void:
	sync()
	main.report_dialogs.clear_report_links()
	show.call()
	main.report_dialogs.open_detail_report()

func open_ledger() -> void: open_page(show_ledger)
func open_dock() -> void: open_page(show_dock)
func open_rules() -> void: open_page(show_rules)
func open_flow() -> void: open_page(show_flow)
## #195: what the accepted orders still need from stock, and when to buy it.
func open_plan() -> void: load("res://game/ui/material_plan_page.gd").new(main).open()
func open_zone(zone_id: String): open_page(func(): show_ledger(zone_id))

var shown_state: int=0

func act(message: String, reopen: Callable) -> void:
	# An action that changed nothing was refused (#69).
	main.answer(message if main.model.s.hash()==shown_state else "",message)
	reopen.call()
	main.queue_redraw()

## #1295: one zone's paper counts against scanning, with the price and training it takes.
func tracking_block(lines: Array, id: String, reopen: Callable) -> void:
	var entry: Dictionary=Tracking.record(main.model,id)
	if entry.is_empty():
		main.report_dialogs.report_link(L.f("Compare scanning with paper in %s",id),func(): act(tracked(Tracking.compare(main.model,id),L.f("Paper counts in %s are now timed.",id)),reopen))
		return
	var rows: Dictionary=Tracking.summary(main.model,id)
	for method in ["paper","scan"]:
		var row: Dictionary=rows[method]
		var name: String=L.t("Before (paper)" if method=="paper" else "After (scanning)")
		lines.append("    "+(L.f("%s: %d counts, %.1f min each, %d units unexplained",[name,row.counts,row.minutes,row.difference]) if row.counts>0 else L.f("%s: no counts yet",name)))
	if not entry.scanning:
		main.report_dialogs.report_link(L.f("Buy a scanner for %s (%s, %d min training a person)",[id,L.money(Tracking.COST),Tracking.TRAIN_MINUTES]),
			func(): act(tracked(Tracking.adopt(main.model,id),L.f("%s now has a scanner.",id)),reopen))
		return
	var who: int=Tracking.scanner(main.model)
	lines.append("    "+(L.f("Scanning: %s is trained and on site.",main.model.s.workers[who].name) if who>=0 else L.t("Nobody trained to scan is on site, so counts stay on paper.")))
	for index in main.model.s.workers.size():
		var worker: Dictionary=main.model.s.workers[index]
		if worker.get("scan_trained",false) or worker.has("departed") or worker.training>0: continue
		main.report_dialogs.report_link(L.f("Train %s to scan (%d min)",[worker.name,Tracking.TRAIN_MINUTES]),
			func(): act(tracked(Tracking.train(main.model,index),L.f("%s started scanner training.",worker.name)),reopen))

func tracked(issue: String, success: String) -> String:
	return success if issue.is_empty() else done(issue)

## The INVENTORY LEDGER clipboard; with a zone, that zone's inspector (its lots and actions) first.
## inventory_surface.gd:show_ledger
func show_ledger(focus_zone: String="") -> void:
	page_start("STOCK TERMINAL","INVENTORY LEDGER")
	if not has_ledger():
		main.report_text.text=L.t("This workplace does not track stock by lot and place. Open the picking shift to practise that.")
		main.report_dialogs.report_link(L.t("Open the picking shift practice site…"),open_pick_site)
		return
	var book: Dictionary=ledger()
	var reopen=func(): show_ledger(focus_zone)
	var lines: Array[String]=[L.f("INVENTORY LEDGER · minute %d",minute())]
	var issues: Array=Ledger.reconcile(book)
	lines.append(L.t("Every unit reconciles to one lot and one state.") if issues.is_empty() else L.f("Does not reconcile: %s",L.dynamic(issues[0])))
	if not focus_zone.is_empty():
		var row: Dictionary={}
		for zone_row in Ledger.zone_status(book):
			if zone_row.id==focus_zone: row=zone_row
		lines.append("")
		lines.append(L.f("ZONE · %s (%s) · %d/%d",[focus_zone,L.t(row.get("kind","")),int(row.get("used",0)),int(row.get("capacity",0))]))
		if row.get("highlight",false): lines.append("  "+L.f("FULL · %d waiting for space",int(row.queued)))
		for entry in book.lots:
			if (entry.zone==focus_zone or entry.get("to_zone","")==focus_zone) and int(entry.quantity)>0 and entry.state not in Ledger.OFF_FLOOR:
				lines.append(lot_line(entry))
				lot_actions(entry,reopen)
	if not book.discrepancies.is_empty():
		lines.append("")
		lines.append(L.t("OPEN DISCREPANCIES"))
		for entry in book.discrepancies:
			var zone_id: String=entry.zone
			var key: String=entry.item
			lines.append("  "+discrepancy_line(entry))
			main.report_dialogs.report_link(L.f("Investigate %s in %s…",[key,zone_id]),func(): show_discrepancy(zone_id,key))
	pick_block(lines,reopen)
	slotting_block(lines,reopen)
	fulfilment_block(lines,reopen)
	lines.append("")
	lines.append(L.t("ITEMS"))
	for key in book.items:
		lines.append_array(item_lines(key))
		var item_key: String=key
		main.report_dialogs.report_link(L.f("Set reorder rule for %s",key),func(): open_rule(item_key,reopen))
		if not reorder_advice(key).is_empty(): main.report_dialogs.report_link(L.f("Reorder %s",key),func(): act(place_reorder(item_key),reopen))
		for shortage in shortages(key):
			var order: String=shortage.order
			for option in shortage.options:
				var kind: String=option.kind
				main.report_dialogs.report_link(L.f("%s: %s",[order,L.dynamic(option.text)]),func(): act(choose(item_key,order,kind),reopen))
	for pair in lookalikes():
		var requirement: String=pair[0]
		var candidate: String=pair[1]
		main.report_dialogs.report_link(L.f("Approve %s as a substitute for %s",[candidate,requirement]),func(): act(approve(requirement,candidate),reopen))
	lines.append("")
	lines.append(L.t("PURCHASE LINES"))
	for line in book.orders:
		var po: int=int(line.id)
		lines.append_array(order_lines(po))
		if line.status=="open":
			main.report_dialogs.report_link(L.f("Receive on PO %d…",po+1),func(): open_receive(po,reopen))
			if int(line.received)<int(line.ordered): main.report_dialogs.report_link(L.f("Close PO %d short",po+1),func(): act(close_short(po),reopen))
	lines.append("")
	lines.append(L.t("ZONES"))
	for row in Ledger.zone_status(book):
		lines.append("  %s · %s%s" % [row.text,L.t(row.kind)," · "+L.t("FULL") if row.full else ""])
		var id: String=row.id
		main.report_dialogs.report_link(L.f("Count stock in %s…",id),func(): open_count(id,reopen))
		tracking_block(lines,id,reopen)
		var rule: Dictionary=Ledger.zone(book,id)
		if rule.has("items") or rule.has("parent"):
			lines.append("    "+L.f("Takes %s%s",[", ".join(rule.get("items",[])) if rule.has("items") else L.t("any item")," · "+L.f("inside %s",rule.parent) if rule.has("parent") else ""]))
		main.report_dialogs.report_link(L.f("Set what %s takes…",id),func(): open_zone_rule(id,reopen))
	recall_block(lines,reopen)
	lines.append("")
	lines.append(L.t("LOTS"))
	for entry in book.lots:
		if int(entry.quantity)==0 or entry.state in ["consumed"]: continue
		lines.append(lot_line(entry))
		if focus_zone.is_empty(): lot_actions(entry,reopen)
	lines.append("")
	lines.append(L.t("KITS AND RESERVATIONS"))
	if book.reservations.is_empty(): lines.append("  "+L.t("No reservations."))
	for reservation in book.reservations:
		lines.append("  "+L.f("Reservation %d · %s · %s for %s · %s",[int(reservation.id)+1,reservation.item,amount(reservation.item,int(reservation.quantity)),reservation.ref,L.t(reservation.status)]))
		if reservation.status=="open":
			var id: int=int(reservation.id)
			var job: Dictionary=live_job(reservation.ref)
			var work_order: int=int(job.id) if not job.is_empty() else (reservation.ref.trim_prefix("WO ").to_int()-1 if reservation.ref.begins_with("WO ") else id)
			main.report_dialogs.report_link(L.f("Issue reservation %d to WO %d",[id+1,work_order+1]),func(): act(issue_kit(id,work_order),reopen))
	main.report_dialogs.report_link(L.t("Reserve a kit…"),func(): open_reserve(reopen))
	for entry in stockable_orders():
		var order: Dictionary=entry
		main.report_dialogs.report_link(L.f("Stock the output of WO %d",int(order.id)+1),func(): act(stock_order(order),reopen))
	if not decisions.is_empty():
		lines.append("")
		lines.append(L.t("SHORTAGE DECISIONS"))
		for text in decisions: lines.append("  "+text)
	main.report_dialogs.report_link(L.t("Dock appointments"),show_dock)
	main.report_text.text="\n".join(lines)

func open_zone_rule(zone_id: String, reopen: Callable) -> ConfirmationDialog:
	var keys: Array=ledger().items.keys()
	return ask(L.f("What %s takes",zone_id),[{"name":L.t("Item"),"options":[L.t("any item")]+keys}],func(values):
		var choice: int=int(values[0])
		var issue: String=Ledger.assign_zone(ledger(),zone_id,[] if choice==0 else [keys[choice-1]])
		act(L.dynamic(issue) if not issue.is_empty() else L.f("%s now takes %s.",[zone_id,L.t("any item") if choice==0 else keys[choice-1]]),reopen))

## The person who owns a recall: the selected worker, else the first.
func recall_owner() -> String:
	var workers: Array=main.model.s.workers
	if workers.is_empty(): return L.t("Quality lead")
	return str(workers[main.selected_worker if main.selected_worker>=0 and main.selected_worker<workers.size() else 0].name)

## Supplier lots that can be recalled and each open recall with its reason, owner and reconciled quantities (MF-039).
func recall_block(lines: Array, reopen: Callable) -> void:
	var book: Dictionary=ledger()
	lines.append("")
	lines.append(L.t("SUPPLIER RECALLS"))
	for entry in book.get("recalls",[]):
		var id: int=int(entry.id)
		lines.append("  "+L.f("%s lot %s · %s · %s · owner %s",[entry.supplier if not entry.supplier.is_empty() else L.t("Opening stock"),entry.supplier_lot,
			L.t("drill") if entry.trigger=="drill" else L.t("supplier failure"),L.dynamic(entry.reason),entry.owner]))
		var where: Dictionary=Ledger.recall_custody(book,entry)
		lines.append("    "+L.f("Held stock %d · in process %d · in products %d · with customers %d · returned %d · sent back %d · scrapped %d",
			[roundi(where.stock),roundi(where.wip),roundi(where.products),roundi(where.external),roundi(where.returned),roundi(where.sent_back),roundi(where.scrapped)]))
		lines.append("    "+L.f("%d of %d received units accounted for · %d unaffected%s",[roundi(where.total),roundi(where.expected),int(where.unaffected),
			" · "+L.t("mixed batches held whole") if where.mixed else ""]))
		var customers: Array=[]
		recall_customers(customers,"recall",id,reopen)
		lines.append_array(customers.map(func(line): return "    "+line))
		if entry.has("requalified"):
			lines.append("    "+L.f("Supplier requalified by %s: %s",[entry.requalified.by,L.dynamic(entry.requalified.evidence)]))
		elif entry.trigger=="supplier":
			main.report_dialogs.report_link(L.f("Requalify %s after a verified lot",entry.supplier),func():
				var issue: String=Ledger.requalify(ledger(),id,recall_owner(),"Corrective action and a first-article sample checked.",minute())
				act(L.dynamic(issue) if not issue.is_empty() else L.t("Supplier requalified."),reopen))
	var seen: Array=[]
	for lot in book.lots:
		var key: String=str(lot.supplier)+"|"+str(lot.supplier_lot)
		if lot.origin not in ["receipt","opening"] or str(lot.supplier_lot).is_empty() or key in seen or Ledger.recalled(book,lot): continue
		seen.append(key)
		var supplier: String=lot.supplier
		var supplier_lot: String=lot.supplier_lot
		main.report_dialogs.report_link(L.f("Recall drill on lot %s",supplier_lot),func(): act(start_recall(supplier,supplier_lot,"drill"),reopen))
		if not supplier.is_empty():
			main.report_dialogs.report_link(L.f("Recall lot %s for a supplier failure",supplier_lot),func(): act(start_recall(supplier,supplier_lot,"supplier"),reopen))

## The message a customer gets, by what is known; it never says more than the records do (#544).
const RECALL_MESSAGES={
	"unknown":"“Lot %s is on hold and may be in your order. We do not know the cause yet. Please set the goods aside and do not use them. We will write again when we know more.”",
	"fault":"“Lot %s failed %d of %d checks, and your order may have the same fault. Please stop using the goods. We can refund or replace them.”",
	"no_fault":"“Lot %s is still on hold. We found no fault in %d checked units, but we are not certain yet. Please keep the goods aside until we confirm.”",
	"clear":"“Lot %s is released. You can use the goods. Thank you for waiting.”"}
const RECALL_UNKNOWNS={"unknown":"Not known yet: whether there is a fault, and what causes it.","fault":"Not known yet: how many of the shipped units have the fault.",
	"no_fault":"Not known yet: whether the unchecked units are good."}

func recall_message(kind: String, id: int, known: Dictionary) -> String:
	var values: Array=[Recall.label(main.model,kind,id)]
	match Recall.stage(known):
		"fault": values.append_array([known.failures,known.checked])
		"no_fault": values.append(known.checked)
	return L.f(RECALL_MESSAGES[Recall.stage(known)],values)

## Who already has units of a recall: what is known, what each customer was told, and what is still out (#544).
## `kind` and `id` as in recall_notice.gd: the ledger page shows supplier recalls, the lot page a business lot.
func recall_customers(lines: Array, kind: String, id: int, reopen: Callable) -> void:
	shown_state=main.model.s.hash()
	var rows: Array=Recall.rows(main.model,kind,id)
	lines.append(L.t("CUSTOMERS WHO HAVE IT"))
	if rows.is_empty():
		lines.append("  "+L.t("No units have left the site."))
		return
	var sum: Dictionary=Recall.totals(rows)
	lines.append("  "+L.f("Shipped %d = returned %d + replaced %d + still out %d",[sum.units,sum.returned,sum.replaced,sum.out]))
	if Recall.record(main.model,kind,id).get("trigger","")=="drill":
		lines.append("  "+L.t("This is a drill. No customer is told."))
		return
	var known: Dictionary=Recall.facts(main.model,kind,id)
	lines.append("  "+(L.f("Known: %d of %d checked units failed.",[known.failures,known.checked]) if known.checked>0 else L.t("Known: which orders have it. No unit has been checked.")))
	if known.held: lines.append("  "+L.t(RECALL_UNKNOWNS[Recall.stage(known)]))
	var spent: Dictionary=Recall.costs(main.model,kind,id)
	lines.append("  "+L.f("Cost so far: refunds %s · replacements %s",[L.money(roundi(spent.refunds/100.0)),L.money(roundi(spent.replacements/100.0))]))
	var untold: Array=rows.filter(func(row): return Recall.notice_issue(main.model,kind,id,row.ref,true).is_empty())
	if not untold.is_empty(): lines.append("  "+L.f("Message ready to send: %s",recall_message(kind,id,known)))
	if untold.size()>1:
		main.report_dialogs.report_link(L.f("Tell all %d customers now",untold.size()),func():
			for row in untold: Recall.decide(main.model,kind,id,row.ref,true)
			act(L.f("%d customers told.",untold.size()),reopen)).tooltip_text=recall_message(kind,id,known)
	var records: Array=[]
	for row in rows:
		var ref: int=row.ref
		var name: String=L.f("Order %02d",row.order+1) if row.shipment.is_empty() else L.f("Shipment %s",row.shipment)
		var who: String=OrderPath.customer(main.model.s.jobs[row.order]) if row.order>=0 else L.t("customer not named")
		lines.append("  "+L.f("%s · %s · shipped %d · still out %d",[name,who,row.units,row.out])+(" · "+L.t("replacement on its way") if row.pending else ("" if row.arrived else " · "+L.t("In transit"))))
		var said: Array=Recall.notices(main.model,kind,id,ref)
		var told: Dictionary=Recall.last_told(main.model,kind,id,ref)
		if not told.is_empty():
			lines.append("    "+L.f("Told at minute %d: %s",[int(told.minute),recall_message(kind,id,told)]))
			if not Recall.same_facts(told,known): lines.append("    "+L.t("You know more now than this customer does."))
		elif not said.is_empty(): lines.append("    "+L.f("Not told. Waiting for more facts since minute %d.",int(said.back().minute)))
		else: lines.append("    "+L.t("Not told."))
		if Recall.notice_issue(main.model,kind,id,ref,true).is_empty():
			main.report_dialogs.report_link(L.f("%s: tell the customer now",name),func(): recall_act(Recall.decide(main.model,kind,id,ref,true),L.f("%s: customer told.",name),reopen)).tooltip_text=recall_message(kind,id,known)
		if Recall.notice_issue(main.model,kind,id,ref,false).is_empty():
			main.report_dialogs.report_link(L.f("%s: wait for more facts",name),func(): recall_act(Recall.decide(main.model,kind,id,ref,false),L.f("%s: waiting. The customer has not been told.",name),reopen))
		if Recall.remedy_issue(main.model,kind,id,ref).is_empty(): recall_remedies(kind,id,row,name,reopen)
		if not row.customer.is_empty() and row.customer not in records and main.model.is_business():
			records.append(row.customer)
			lines.append("    "+L.dynamic(main.model.customer_relationship_line(row.customer)))
	if {"kind":kind,"ref":id} in PublicCrisis.topics(main.model):
		main.report_dialogs.report_link(L.t("A journalist asks about this lot"),func(): main.operations_desk.crisis.show_topic(kind,id))
	if main.model.is_business():
		lines.append("  "+L.t("Telling a customer costs nothing and does not change its record. A refund gives the price back. A replacement is a normal order at no charge: it uses material and crew time, and arrives on time or late like any other."))

## Refund and replacement go through the return and shipping rules the site already has.
func recall_remedies(kind: String, id: int, row: Dictionary, name: String, reopen: Callable) -> void:
	var ref: int=row.ref
	if kind=="recall":
		main.report_dialogs.report_link(L.f("Book a customer return from %s…",row.shipment),func(): open_take_return(row.shipment,row.item,row.out,reopen))
		main.report_dialogs.report_link(L.f("%s: send replacements from good stock",name),func():
			var sent: Dictionary=Recall.replace(main.model,kind,id,ref)
			recall_act(sent.get("error",""),"" if sent.has("error") else L.f("%d replacement units sent.",int(sent.lot.quantity)),reopen))
		return
	var job: Dictionary=main.model.s.jobs[ref]
	if main.model.s.has("finance") and job.has("payment_due"):
		main.report_dialogs.report_link(L.f("%s: take it back and refund %s",[name,L.money(int(job.price))]),func(): act(L.dynamic(main.model.accept_customer_return(ref)),reopen))
	if main.model.is_business() and not job.has("components"):
		main.report_dialogs.report_link(L.f("%s: replace at no charge (about %s of material)",[name,L.money(Model.QuoteModel.bill_cost(main.model,job))]),func():
			recall_act(Recall.replace(main.model,kind,id,ref).get("error",""),L.f("%s: replacement order raised.",name),reopen))

func recall_act(issue: String, success: String, reopen: Callable) -> void:
	act(success if issue.is_empty() else L.dynamic(issue),reopen)

func start_recall(supplier: String, supplier_lot: String, trigger: String) -> String:
	var result: Dictionary=Ledger.open_recall(ledger(),supplier,supplier_lot,"Traceability drill." if trigger=="drill" else "Supplier quality failure.",recall_owner(),trigger,minute())
	if result.has("error"): return L.dynamic(result.error)
	return L.f("Lot %s recalled: affected stock is held.",supplier_lot)

func lot_actions(entry: Dictionary, reopen: Callable) -> void:
	var id: int=int(entry.id)
	match entry.state:
		"quarantined":
			if entry.origin=="customer_return": main.report_dialogs.report_link(L.f("Grade %s…",lot_name(id)),func(): open_grade_return(id,reopen))
			else: main.report_dialogs.report_link(L.f("Inspect %s…",lot_name(id)),func(): open_inspect(id,reopen))
		"returned":
			if entry.origin=="customer_return": main.report_dialogs.report_link(L.f("Send %s to inspection…",lot_name(id)),func(): open_inspect_return(id,reopen))
		"available","reserved","finished" when not entry.has("load"):
			main.report_dialogs.report_link(L.f("Move %s…",lot_name(id)),func(): open_move(id,reopen))
			if entry.state=="available": main.report_dialogs.report_link(L.f("Hold %s…",lot_name(id)),func(): open_hold(id,reopen))
			if entry.state=="finished": main.report_dialogs.report_link(L.f("Ship %s…",lot_name(id)),func(): open_ship(id,reopen))
		"shipped":
			var shipment: String=entry.shipment
			var item: String=entry.item
			var open_units: int=main.model.uninvoiced_shipped(shipment,item)
			if open_units>0 and main.model.s.has("finance") and not billable_orders(item,shipment).is_empty():
				main.report_dialogs.report_link(L.f("Invoice shipment %s…",shipment),func(): open_invoice(shipment,item,open_units,reopen))
			main.report_dialogs.report_link(L.f("Book a customer return from %s…",shipment),func(): open_take_return(shipment,item,int(entry.quantity),reopen))
	if entry.state in ["blocked","quarantined"] and int(entry.po)>=0:
		main.report_dialogs.report_link(L.f("Return %s to the supplier",lot_name(id)),func(): act(return_lot(id),reopen))
	main.report_dialogs.report_navigation_link(L.f("Trace %s",lot_name(id)),reopen,func(): show_trace(id,reopen))

func discrepancy_line(entry: Dictionary) -> String:
	return L.f("%s in %s: counted %d against %d recorded (%+d) at minute %d.",[entry.item,entry.zone,int(entry.counted),int(entry.system),int(entry.counted)-int(entry.system),int(entry.minute)])

## The evidence and closing actions for one open count difference; the ledger once it is closed.
func show_discrepancy(zone_id: String, key: String) -> void:
	var entry: Dictionary=Ledger.discrepancy(ledger(),zone_id,key)
	if entry.is_empty():
		show_ledger()
		return
	page_start("STOCK TERMINAL")
	var reopen=func(): show_discrepancy(zone_id,key)
	var lines: Array[String]=[L.t("DISCREPANCY"),discrepancy_line(entry),"",L.f("RECENT MOVEMENTS · %s in %s",[key,zone_id])]
	var history: Array=Ledger.zone_history(ledger(),zone_id,key)
	if history.is_empty(): lines.append("  "+L.t("No recorded movements."))
	for move in history:
		lines.append("  "+L.f("Minute %d · %s · %d · %s · %s → %s%s",[int(move.minute),L.t(move.kind),int(move.quantity),lot_name(int(move.lot)),move.from,move.to," · "+L.t(move.ref) if not str(move.ref).is_empty() else ""]))
	main.report_dialogs.report_link(L.t("Recount…"),func(): open_recount(zone_id,key,reopen))
	var short: bool=int(entry.counted)<int(entry.system)
	if short: main.report_dialogs.report_link(L.t("Look in another zone…"),func(): open_locate(zone_id,key,reopen))
	main.report_dialogs.report_link(L.t("Write off the difference…") if short else L.t("Book the surplus…"),func(): open_write_off(zone_id,key,reopen))
	main.report_dialogs.report_link(L.t("Back to the inventory ledger"),show_ledger)
	main.report_text.text="\n".join(lines)

## Forward and backward trace for one lot (MF-008).
## inventory_surface.gd:trace_lines
func trace_lines(lot_id: int) -> Array[String]:
	var book: Dictionary=ledger()
	var forward: Dictionary=Ledger.trace_forward(book,lot_id)
	var backward: Dictionary=Ledger.trace_backward(book,lot_id)
	var lines: Array[String]=[L.f("TRACE · %s",lot_name(lot_id))]
	lines.append(L.t("Forward"))
	var states: Array=forward.by_state.keys().map(func(state): return "%s %d" % [state_word(state),int(forward.by_state[state])])
	lines.append("  "+L.f("Reached: %s",", ".join(states) if not states.is_empty() else L.t("nothing")))
	lines.append("  "+L.f("Stock lots: %s",", ".join(forward.stock.map(func(id): return lot_name(int(id))))))
	lines.append("  "+L.f("Work in process: %s",", ".join(forward.wip.map(func(id): return lot_name(int(id))))))
	lines.append("  "+L.f("Work orders: %s",", ".join(forward.work_orders.map(func(id): return "WO %d" % (int(id)+1)))))
	lines.append("  "+L.f("Customer shipments: %s",", ".join(forward.shipments)))
	lines.append(L.t("Backward"))
	for material in backward.materials:
		lines.append("  "+L.f("Material %s · %s · supplier %s lot %s%s",[lot_name(int(material.lot)),material.item,material.supplier,material.supplier_lot," · PO %d" % (int(material.po)+1) if int(material.po)>=0 else ""]))
	lines.append("  "+L.f("Work orders: %s",", ".join(backward.work_orders.map(func(id): return "WO %d" % (int(id)+1)))))
	lines.append("  "+L.f("Routes: %s",", ".join(backward.routes)))
	lines.append("  "+L.f("Shipments: %s",", ".join(backward.shipments)))
	return lines

func show_trace(lot_id: int, back: Callable=Callable()) -> void:
	page_start("STOCK TERMINAL")
	main.report_text.text="\n".join(trace_lines(lot_id))
	for id in Ledger.descendants(ledger(),lot_id):
		var load_id: String=str(Ledger.lot(ledger(),int(id)).get("load",""))
		if not load_id.is_empty(): main.report_dialogs.report_link(L.f("Open load %s",load_id),func(): main.freight_surface.show_load(load_id))
	main.report_dialogs.report_link(L.t("Back to the inventory ledger"),back if back.is_valid() else show_ledger)

# ---------------------------------------------------------------- dialogs

## A small form: fields [{name, min, max, value}] become spin boxes, or {name, options} a picker.
## Confirm calls apply with the chosen values. inventory_surface.gd:ask
func ask(title: String, fields: Array, apply: Callable) -> ConfirmationDialog:
	var dialog=ConfirmationDialog.new()
	dialog.title=title
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var inputs: Array=[]
	for field in fields:
		var caption=Label.new()
		caption.text=field.name
		body.add_child(caption)
		if field.has("options"):
			var picker=OptionButton.new()
			for option in field.options: picker.add_item(L.show(option))
			body.add_child(picker)
			inputs.append(picker)
		else:
			var spin=SpinBox.new()
			spin.min_value=field.min
			spin.max_value=field.max
			spin.value=field.value
			body.add_child(spin)
			inputs.append(spin)
	dialog.confirmed.connect(func():
		# The option as offered, not as shown: an order's reference is written another way on screen.
		var values: Array=range(inputs.size()).map(func(index): return fields[index].options[inputs[index].selected] if inputs[index] is OptionButton else int(inputs[index].value))
		dialog.queue_free()
		apply.call(values)
	)
	Dialogs.present(main,dialog,Vector2i(420,200))
	return dialog

func open_receive(po: int, reopen: Callable) -> ConfirmationDialog:
	var line: Dictionary=ledger().orders[po]
	var entry: Dictionary=ledger().items[line.item]
	var units: Array=[entry.unit]+entry.get("packs",{}).keys()
	var keys: Array=[line.item]+ledger().items.keys().filter(func(key): return key!=line.item and Ledger.item_id(key)==Ledger.item_id(line.item))
	return ask(L.f("Receive on PO %d",po+1),[{"name":L.t("Quantity"),"min":1,"max":100000,"value":maxi(1,int(line.ordered)-int(line.received))},
		{"name":L.t("Unit"),"options":units},{"name":L.t("Damaged units"),"min":0,"max":100000,"value":0},{"name":L.t("Delivered item"),"options":keys}],
		func(values): act(receive(po,int(values[0]),values[1],int(values[2]),values[3]),reopen))

func open_hold(lot_id: int, reopen: Callable) -> ConfirmationDialog:
	var entry: Dictionary=Ledger.lot(ledger(),lot_id)
	return ask(L.f("Hold %s",lot_name(lot_id)),[{"name":L.t("Units to hold"),"min":1,"max":int(entry.quantity),"value":1}],
		func(values): act(hold(lot_id,int(values[0])),reopen))

func open_inspect(lot_id: int, reopen: Callable) -> ConfirmationDialog:
	var entry: Dictionary=Ledger.lot(ledger(),lot_id)
	return ask(L.f("Inspect %s",lot_name(lot_id)),[{"name":L.t("Accepted"),"min":0,"max":int(entry.quantity),"value":int(entry.quantity)},{"name":L.t("Rejected"),"min":0,"max":int(entry.quantity),"value":0}],
		func(values): act(inspect_lot(lot_id,int(values[0]),int(values[1])),reopen))

func open_move(lot_id: int, reopen: Callable) -> ConfirmationDialog:
	var entry: Dictionary=Ledger.lot(ledger(),lot_id)
	var rows: Array=destinations(lot_id)
	return ask(L.f("Move %s",lot_name(lot_id)),[{"name":L.t("Destination · travel · free space"),"options":rows.map(func(row): return row.text)},
		{"name":L.t("Units"),"min":1,"max":int(entry.quantity),"value":int(entry.quantity)},{"name":L.t("Kind of move"),"options":Ledger.MOVE_KINDS}],
		func(values):
			for row in rows:
				if row.text==values[0]: act(move_lot(lot_id,int(values[1]),row.zone,values[2]),reopen)
	)

func open_reserve(reopen: Callable) -> ConfirmationDialog:
	var keys: Array=ledger().items.keys()
	var refs: Array=main.model.s.jobs.filter(func(job): return str(job.status) not in DONE).map(func(job): return job_ref(job))
	# #21: a kit for a released route work order; the ledger numbers work orders as WO n.
	for order in main.model.s.get(Routes.KEY,{}).get("work_orders",[]):
		if order.status!="complete": refs.append("WO %d" % (int(order.id)+1))
	if refs.is_empty(): refs=["Kit 1"]
	return ask(L.t("Reserve a kit"),[{"name":L.t("For order"),"options":refs},{"name":L.t("Needs item"),"options":keys},{"name":L.t("Uses stock of"),"options":keys},
		{"name":L.t("Quantity"),"min":1,"max":100000,"value":1}],
		func(values): act(reserve_kit(values[0],values[2],int(values[3]),values[1]),reopen))

func open_rule(key: String, reopen: Callable) -> ConfirmationDialog:
	var rule: Dictionary=ledger().items[key].get("reorder",{})
	return ask(L.f("Replenishment rule for %s",key),[{"name":L.t("Reorder point (propose an order below this)"),"min":0,"max":100000,"value":int(rule.get("point",0))},
		{"name":L.t("Order quantity"),"min":1,"max":100000,"value":int(rule.get("quantity",1))}],
		func(values): act(set_rule_for(key,int(values[0]),int(values[1])),reopen))

func set_rule_for(key: String, point: int, quantity: int) -> String:
	var error: String=Ledger.set_reorder_rule(ledger(),key,point,quantity)
	return L.dynamic(error) if not error.is_empty() else L.f("Rule saved: order %d of %s when free and incoming stock falls below %d.",[quantity,key,point])

## The shift report's line per item with a rule: stock-out minutes and average cash tied up.
func reorder_result_lines() -> Array[String]:
	var lines: Array[String]=[]
	for key in ledger().get("items",{}):
		var stats: Dictionary=ledger().items[key].get("reorder",{}).get("stats",{})
		if int(stats.get("minutes",0))<1: continue
		lines.append(L.f("Replenishment %s: %d stock-out minutes · %s average cash tied up in stock",[key,int(stats.stockout),L.money(roundi(float(stats.value_minutes)/int(stats.minutes)))]))
	return lines

func open_count(zone_id: String, reopen: Callable) -> ConfirmationDialog:
	return ask(L.f("Count stock in %s",zone_id),[{"name":L.t("Item"),"options":ledger().items.keys()},{"name":L.t("Counted"),"min":0,"max":100000,"value":0}],
		func(values): act(count(zone_id,values[0],int(values[1])),func():
			if Ledger.discrepancy(ledger(),zone_id,values[0]).is_empty(): reopen.call()
			else: show_discrepancy(zone_id,values[0])))

func open_recount(zone_id: String, key: String, reopen: Callable) -> ConfirmationDialog:
	return ask(L.f("Recount %s in %s",[key,zone_id]),[{"name":L.t("Counted"),"min":0,"max":100000,"value":int(Ledger.discrepancy(ledger(),zone_id,key).counted)}],
		func(values): act(count(zone_id,key,int(values[0])),reopen))

func open_locate(zone_id: String, key: String, reopen: Callable) -> ConfirmationDialog:
	var entry: Dictionary=Ledger.discrepancy(ledger(),zone_id,key)
	var others: Array=ledger().zones.map(func(row): return row.id).filter(func(id): return id!=zone_id)
	return ask(L.f("Look for %s",key),[{"name":L.t("Zone to look in"),"options":others},{"name":L.t("Units found there"),"min":0,"max":int(entry.system)-int(entry.counted),"value":0}],
		func(values): act(locate(zone_id,key,values[0],int(values[1])),reopen))

func open_write_off(zone_id: String, key: String, reopen: Callable) -> ConfirmationDialog:
	var shown: Array=WRITE_OFF_REASONS.map(func(reason): return L.t(reason))
	return ask(L.f("Close %s in %s",[key,zone_id]),[{"name":L.t("Reason"),"options":shown}],
		func(values): act(write_off(zone_id,key,WRITE_OFF_REASONS[shown.find(values[0])]),reopen))

# ---------------------------------------------------------------- dock appointments (MF-003)

func receiver_qualified(worker: Dictionary) -> bool:
	var skill: int=int(main.model.s.get("supply",{}).get("receiving",{}).get("dock_skill",-1))
	return worker.get("role","")=="logistics" or (skill>=0 and skill in worker.get("skills",[]))

func trucks() -> Array:
	var book: Dictionary=ledger()
	var capacity: int=staging_capacity()
	var rows: Array=[]
	for line in book.orders:
		var outstanding: int=int(line.ordered)-int(line.received)
		if line.status!="open" or outstanding<1: continue
		var units: int=mini(outstanding,capacity)
		var inspect: bool=book.items.get(line.item,{}).get("inspect",false)
		rows.append({"id":"PO %d" % (int(line.id)+1),"arrival":int(line.window[0]),"units":units,"unload_minutes":10+units/10,"check_minutes":15 if inspect else 5,"inspect":inspect})
	return rows

func staging_capacity() -> int:
	var place: String=Ledger.first_zone(ledger(),"receiving")
	return int(Ledger.zone(ledger(),place).get("capacity",100)) if not place.is_empty() else 100

func dock_site() -> Dictionary:
	var crew: Array=[]
	for worker in main.model.s.workers:
		if worker.has("departed"): continue
		crew.append({"id":worker.name,"qualified":receiver_qualified(worker),"at":"dock" if worker.name in dock_crew else "floor"})
	return {"doors":1,"staging_capacity":staging_capacity(),"fast":fast_receiving,"workers":crew}

## inventory_surface.gd:dock_plan
func dock_plan() -> Dictionary:
	sync()
	var rows: Array=trucks()
	if rows.is_empty(): return {"trucks":[],"total_dwell":0,"last_usable":0}
	return Receiving.dock_plan(rows,dock_site())

func dock_summary(plan: Dictionary) -> String:
	if plan.has("error"): return L.dynamic(plan.error)
	return L.f("Total dock dwell %d min · last stock usable at minute %d",[int(plan.total_dwell),int(plan.last_usable)])

## Moves a purchase line's delivery window (its truck appointment) by `shift` minutes.
## inventory_surface.gd:reschedule
func reschedule(po: int, shift: int) -> String:
	var before: Dictionary=dock_plan()
	var line: Dictionary=ledger().orders[po]
	if int(line.window[0])+shift<0: return L.t("A delivery cannot move before minute 0.")
	var moved: Array=Receiving.reschedule_truck(trucks(),"PO %d" % (po+1),int(line.window[0])+shift)
	if moved.is_empty(): return L.t("Choose an open purchase line.")
	line.window=[int(line.window[0])+shift,int(line.window[1])+shift]
	return L.f("PO %d truck moved to minute %d. %s → %s",[po+1,int(line.window[0]),dock_summary(before),dock_summary(dock_plan())])

## inventory_surface.gd:send_receiver
func send_receiver(name: String) -> String:
	var before: Dictionary=dock_plan()
	var moved: Dictionary=Receiving.move_receiver(dock_site(),name)
	if moved.has("error"): return L.dynamic(moved.error)
	if name not in dock_crew: dock_crew.append(name)
	return L.f("%s now receives at the dock. %s → %s",[name,dock_summary(before),dock_summary(dock_plan())])

## A truck row in the player's language, naming its purchase line the way the ledger does (PO / OC).
func truck_text(row: Dictionary) -> String:
	var shown: String=L.dynamic(row.text)
	var id: String=str(row.id)
	if L.spanish() and id.begins_with("PO ") and shown.begins_with(id): shown=L.f("PO %d",id.substr(3).to_int())+shown.substr(id.length())
	return shown

## inventory_surface.gd:show_dock
func show_dock() -> void:
	page_start("DOCK TERMINAL","DOCK APPOINTMENTS")
	if not has_ledger():
		main.report_text.text=L.t("This workplace does not track stock by lot and place. Open the picking shift to practise that.")
		main.report_dialogs.report_link(L.t("Open the picking shift practice site…"),open_pick_site)
		return
	var plan: Dictionary=dock_plan()
	var lines: Array[String]=[L.f("DOCK APPOINTMENTS · shared dock · 1 door · staging %d units%s",[staging_capacity()," · "+L.t("fast receiving") if fast_receiving else ""])]
	lines.append(dock_summary(plan))
	for row in plan.get("trucks",[]): lines.append("  "+truck_text(row)+" · "+L.f("receiver %s",row.receiver))
	lines.append("")
	lines.append(L.t("RECEIVING CREW"))
	for worker in dock_site().workers:
		lines.append("  %s · %s · %s" % [worker.id,L.t("qualified to receive") if worker.qualified else L.t("not qualified to receive"),L.t("at the dock") if worker.at=="dock" else L.t("on the floor")])
		if worker.qualified and worker.at!="dock":
			var name: String=worker.id
			main.report_dialogs.report_link(L.f("Send %s to the dock",name),func(): act(send_receiver(name),show_dock))
	for line in ledger().orders:
		if line.status!="open" or int(line.received)>=int(line.ordered): continue
		var po: int=int(line.id)
		main.report_dialogs.report_link(L.f("Move PO %d truck %d min later",[po+1,SHIFT_MOVE]),func(): act(reschedule(po,SHIFT_MOVE),show_dock))
		if int(line.window[0])>=SHIFT_MOVE: main.report_dialogs.report_link(L.f("Move PO %d truck %d min earlier",[po+1,SHIFT_MOVE]),func(): act(reschedule(po,-SHIFT_MOVE),show_dock))
	main.report_dialogs.report_link(L.t("Fast receiving off") if fast_receiving else L.t("Fast receiving on (simple sites)"),toggle_fast)
	main.report_dialogs.report_link(L.t("Inventory ledger"),show_ledger)
	main.report_text.text="\n".join(lines)

# ---------------------------------------------------------------- scheduling rules (PX-065, MF-014)

func rule_status(job: Dictionary) -> String:
	var status: String=str(job.status)
	if status in OrderStatus.UNRELEASED: return "backlog"
	if status=="Waiting": return "queued"
	if status in RUNNING: return "running"
	return "done"

## Whether a live order's linked purchase material is usable now.
func material_ready(job: Dictionary) -> bool:
	if not has_ledger(): return true
	var ref: String=job_ref(job)
	for line in ledger().orders:
		if ref in line.jobs and line.status=="open" and int(line.received)<int(line.ordered): return false
	for reservation in ledger().reservations:
		if reservation.ref==ref and reservation.status=="short": return false
	return true

func stage_kind(job: Dictionary) -> int:
	return int(job.stage)

## The live order book as the scheduling model's orders.
## inventory_surface.gd:rule_orders
func rule_orders() -> Array:
	var rows: Array=[]
	for job in main.model.s.jobs:
		var kind: int=stage_kind(job)
		rows.append({"id":job_ref(job),"arrival":int(job.id),"due":int(job.due),"work":main.model.processing_time(job) if kind<Model.TYPES.size() else 0,
			"status":rule_status(job),"family":str(job.get("product",{}).get("module",Model.TYPES[kind] if kind<Model.TYPES.size() else "")),"released_at":-1,"material_ready":material_ready(job),"qualification":Model.TYPES[kind] if kind<Model.TYPES.size() else ""})
	return rows

func rule_people() -> Array:
	var rows: Array=[]
	for worker in main.model.s.workers:
		if worker.has("departed"): continue
		var skills: Dictionary={}
		var skill_list: Array=worker.get("skills",[])
		for index in skill_list.size(): skills[Model.TYPES[int(skill_list[index])]]=maxi(1,3-index)
		rows.append({"id":worker.name,"skills":skills,"load":int(worker.get("worked",0))})
	return rows

## inventory_surface.gd:decisions_now
func decisions_now() -> Dictionary:
	return Rules.decide(rule_orders(),rule_people(),rules(),minute())

## Changes one rule. Only that rule's decision can change.
## inventory_surface.gd:set_rule
func set_rule(part: String, value: String, limit: int=0) -> String:
	var next: Dictionary=rules().duplicate(true)
	match part:
		"release": next.release={"kind":value,"limit":limit if value=="wip_cap" else 0}
		"policy": next.policy={"kind":value,"cards":limit if value=="kanban" else 0,"pitch":limit if value in ["heijunka","paced"] else 0}
		"dispatch": next.dispatch=value
		"assignment": next.assignment=value
	var issue: String=Rules.rules_issue(next)
	if not issue.is_empty(): return issue
	main.model.set_record(Rules.KEY,next)
	if part=="policy": return L.f("Release policy: %s.",[L.t(Policy.label(next.policy))])
	var names: Dictionary={"release":RELEASE_NAMES,"dispatch":DISPATCH_NAMES,"assignment":ASSIGNMENT_NAMES}[part]
	return L.f("%s rule: %s.",[L.t(part.capitalize()),L.t(names[value])])

func cycle(options: Array, current: String) -> String:
	return options[(options.find(current)+1)%options.size()]

## Remaining operations of a live order as schedule operations on the site's machines.
func plan_jobs(_resources: Dictionary, people: Array) -> Dictionary:
	var jobs: Array=[]
	var skipped: Array[String]=[]
	for job in main.model.s.jobs:
		if rule_status(job)=="done": continue
		var kinds: Array=[]
		if job.has("route"): kinds=job.route.slice(int(job.get("route_index",0)))
		else:
			for kind in range(stage_kind(job),3): kinds.append(kind)
		var ops: Array=[]
		var reason: String=""
		for kind in kinds:
			if int(kind)>=Model.TYPES.size(): continue
			var machine: String=""
			for index in main.model.s.stations.size():
				if int(main.model.s.stations[index].kind)==int(kind) and machine.is_empty(): machine="m%d" % index
			var qualification: String=Model.TYPES[int(kind)]
			if machine.is_empty(): reason=L.f("%s: no %s machine on the floor.",[job_ref(job),L.t(qualification)])
			elif not people.any(func(person): return qualification in person.qualifications): reason=L.f("%s: no one is qualified for %s.",[job_ref(job),L.t(qualification)])
			var copy: Dictionary=job.duplicate()
			copy.stage=int(kind)
			ops.append({"id":qualification,"minutes":main.model.processing_time(copy),"uses":[machine],"qualification":qualification})
		if not reason.is_empty():
			skipped.append(reason)
			continue
		var ready: int=-1
		var item: String=""
		if has_ledger():
			for line in ledger().orders:
				if job_ref(job) in line.jobs and line.status=="open" and int(line.received)<int(line.ordered) and int(line.window[1])>ready:
					ready=int(line.window[1])
					item=line.item
		if ready>minute() and not ops.is_empty(): ops[0].material={"item":item,"ready_at":ready}
		if not ops.is_empty(): jobs.append({"id":job_ref(job),"due":int(job.due),"release":minute(),"ops":ops})
	return {"jobs":jobs,"skipped":skipped}

## Finite capacity plan across machines, people and purchased material within the shift windows.
## inventory_surface.gd:capacity_plan
func capacity_plan() -> Dictionary:
	var resources: Dictionary={}
	for index in main.model.s.stations.size(): resources["m%d" % index]={"kind":"machine","name":station_label(index)}
	var end: int=main.model.shift_start()+Model.SHIFT_LENGTH*(1+maxi(0,(minute()-main.model.shift_start())/Model.SHIFT_LENGTH))
	var shifts: Array=[[minute(),end],[end+Model.SHIFT_LENGTH,end+Model.SHIFT_LENGTH*2]]
	var people: Array=[]
	for worker in main.model.s.workers:
		if worker.has("departed"): continue
		var person: Dictionary={"id":worker.name,"qualifications":worker.get("skills",[]).map(func(kind): return Model.TYPES[int(kind)])}
		if ["availability","weekly_availability","personal_leave","incident_absences"].any(func(key): return worker.has(key)): person.available=own_windows(worker,shifts)
		people.append(person)
	var built: Dictionary=plan_jobs(resources,people)
	var plan: Dictionary=Rules.schedule(built.jobs,resources,people,shifts) if not built.jobs.is_empty() else {"jobs":[],"busy":{}}
	plan.skipped=built.skipped
	return plan

## The minutes inside `shifts` when this worker is rostered and not on leave or a planned absence.
## shortcut: breaks, training and protected time are not taken out; add them if the plan must be minute-exact.
func own_windows(worker: Dictionary, shifts: Array) -> Array:
	var windows: Array=[]
	for shift in shifts:
		for at in range(int(shift[0]),int(shift[1])):
			if not main.model.roster_window_active(worker,at) or main.model.window_active(worker.get("personal_leave",[]),at) or main.model.window_active(worker.get("incident_absences",[]),at): continue
			if not windows.is_empty() and windows[-1][1]==at: windows[-1][1]=at+1
			else: windows.append([at,at+1])
	return windows

## What this floor delivers by shift close with its current layout, crew and settings: the simulation run forward
## on a copy. Authored scenarios keep it hidden because it would reveal their scheduled events.
## inventory_surface.gd:likely_lines
func likely_lines() -> Array[String]:
	var lines: Array[String]=[L.t("LIKELY RESULT · this floor and its current settings, simulated to shift close")]
	if main.model.is_workplace() or main.model.s.get("friday",false):
		lines.append("  "+L.t("Not shown in scenarios: it would reveal scheduled events."))
		return lines
	var forecast=main.model.copy_model()
	var guard: int=0
	while not forecast.shift_ended() and guard<Model.SHIFT_LENGTH*2:
		forecast.tick()
		guard+=1
	for job in forecast.s.jobs:
		if int(job.id)>=main.model.s.jobs.size() or job.has("component_for"): continue
		if rule_status(main.model.s.jobs[int(job.id)])=="done": continue
		if int(job.finished)<0: lines.append("  "+L.f("%s: not delivered by minute %d, due minute %d",[job_ref(job),int(forecast.s.minute),int(job.due)]))
		elif int(job.finished)>int(job.due): lines.append("  "+L.f("%s: delivered at minute %d, %d min late",[job_ref(job),int(job.finished),int(job.finished)-int(job.due)]))
		else: lines.append("  "+L.f("%s: delivered at minute %d, on time",[job_ref(job),int(job.finished)]))
	return lines

## inventory_surface.gd:show_rules
func show_rules() -> void:
	page_start("SCHEDULING RULES")
	var current: Dictionary=rules()
	var made: Dictionary=decisions_now()
	var lines: Array[String]=[L.t("SCHEDULING RULES · three separate decisions on the live order book")]
	var release_name: String=L.t(RELEASE_NAMES[current.release.kind])+(" (%d)" % int(current.release.limit) if current.release.kind=="wip_cap" else "")
	lines.append(L.f("Release · %s",release_name))
	lines.append("  "+L.f("Allowed onto the floor now: %s",", ".join(made.released) if not made.released.is_empty() else L.t("none")))
	lines.append(L.f("Dispatch · %s",L.t(DISPATCH_NAMES[current.dispatch])))
	lines.append("  "+L.f("Next queued order to run: %s",made.next if not made.next.is_empty() else L.t("none queued")))
	lines.append(L.f("Assignment · %s",L.t(ASSIGNMENT_NAMES[current.assignment])))
	lines.append("  "+L.f("Who takes it: %s",made.assignee if not made.assignee.is_empty() else L.t("no one yet")))
	main.report_dialogs.report_link(L.f("Change release rule (now %s)",release_name),func(): act(set_rule("release",cycle(Rules.RELEASE_RULES,current.release.kind),2),show_rules))
	main.report_dialogs.report_link(L.f("Change dispatch rule (now %s)",L.t(DISPATCH_NAMES[current.dispatch])),func(): act(set_rule("dispatch",cycle(Rules.DISPATCH_RULES,current.dispatch)),show_rules))
	main.report_dialogs.report_link(L.f("Change assignment rule (now %s)",L.t(ASSIGNMENT_NAMES[current.assignment])),func(): act(set_rule("assignment",cycle(Rules.ASSIGNMENT_RULES,current.assignment)),show_rules))
	var policy: Dictionary=current.get("policy",Policy.default_policy())
	if policy.kind!="push": lines.append(L.f("Release policy · %s",L.t(Policy.label(policy))))
	main.report_dialogs.report_link(L.t("Release policy: a worked example"),show_policy)
	lines.append("")
	lines.append(L.t("CAPACITY PLAN · machines, people, purchased material and shifts"))
	var plan: Dictionary=capacity_plan()
	if plan.has("error"): lines.append("  "+L.dynamic(plan.error))
	lines.append("  "+L.f("Earliest possible times. Not counted: walking, carrying, the work-in-progress limit (%d) and disruptions.",int(main.model.s.cap)))
	for row in plan.get("jobs",[]):
		if int(row.late)>0: lines.append("  "+L.dynamic(row.text))
		else: lines.append("  "+L.f("%s: ready at minute %d at the earliest, due minute %d",[row.id,int(row.finish),int(live_job(row.id).get("due",0))]))
	for reason in plan.get("skipped",[]): lines.append("  "+reason)
	for id in plan.get("unplaced",[]): lines.append("  "+L.f("%s: no one qualified is available long enough in the shifts ahead.",[id]))
	lines.append("")
	lines.append_array(likely_lines())
	main.report_dialogs.report_link(L.t("Constraint and flow"),show_flow)
	main.report_text.text="\n".join(lines)

## G-183: the release policies on a small example of their own, away from the player's orders.
func show_policy() -> void:
	page_start("SCHEDULING RULES")
	var policy: Dictionary=rules().get("policy",Policy.default_policy())
	var lines: Array[String]=[L.f("Release policy · %s",L.t(Policy.label(policy)))]
	lines.append("  "+L.t("Paired run, 6 A then 6 B, 4 min each, 2 min changeover (teaching fixture, not your orders):"))
	for row in Policy.compare(Policy.demo_orders(),Policy.demo_policies(policy),Policy.DEMO_SETUP,"A"):
		lines.append("  "+L.f("%s: WIP %.1f, lead %.1f min, service %d%%, changeovers %d, done at minute %d",[L.t(Policy.label(row.policy)),row.wip,row.lead,int(row.service*100),row.changeovers,row.makespan]))
	if policy.kind=="paced":
		var run: Dictionary=Policy.paced_run(Policy.DEMO_LINE,Policy.DEMO_COUNT,int(policy.pitch))
		lines.append("  "+L.f("Paced line, %d orders through Cut 3 · Bend 6 · Pack 4 min (teaching fixture, not your orders):",[Policy.DEMO_COUNT]))
		lines.append("  "+L.f("Pitch %d min against the slowest station %d min · last order out at minute %d · waiting to start %d min in all",[int(run.pitch),int(run.slowest),int(run.makespan),int(run.head_wait)]))
		for station in run.stations: lines.append("    "+L.f("%s: blocked %d min · starved %d min",[L.dynamic(station.name),int(station.blocked),int(station.starved)]))
		if run.too_fast: lines.append("  "+L.t("The pitch is faster than the slowest station: orders pile up in front of it and output does not rise."))
		main.report_dialogs.report_link(L.f("Change pitch (now %d min)",int(policy.pitch)),func(): act(set_rule("policy","paced",PITCHES[(PITCHES.find(int(policy.pitch))+1)%PITCHES.size()]),show_policy))
	main.report_dialogs.report_link(L.f("Change release policy (now %s)",L.t(Policy.label(policy))),func(): act(set_rule("policy",cycle(Policy.KINDS,policy.kind),2 if policy.kind=="push" else 4),show_policy))
	main.report_dialogs.report_link(L.t("Back to scheduling rules"),show_rules)
	main.report_text.text="\n".join(lines)

# ---------------------------------------------------------------- constraint and timed flow (PX-064, PX-067)

## Timed batches: every live order seen this session plus the production definition's tasks.
## inventory_surface.gd:batches
func batches() -> Array:
	var rows: Array=[]
	for id in job_flow:
		var entry: Dictionary=job_flow[id]
		var job: Dictionary=main.model.s.jobs[int(id)] if int(id)<main.model.s.jobs.size() else {}
		rows.append({"id":"%s (%s)" % [job_ref(job),L.job(job.name)] if not job.is_empty() else "Job %d" % (int(id)+1),"started":int(entry.started),"finished":int(entry.finished),"intervals":entry.intervals})
	if main.production_surface.has_definition(): rows.append_array(Flow.batches_from_tasks(main.production_surface.definition().get("tasks",[])))
	return rows

## inventory_surface.gd:flow_report
func flow_report(horizon: int=-1) -> Dictionary:
	sync()
	var at: int=minute()-horizon_back if horizon<0 else horizon
	return Flow.timed_flow(batches(),maxi(1,at))

## inventory_surface.gd:show_flow
func show_flow() -> void:
	page_start("MACHINE BOARD","CONSTRAINT AND FLOW")
	var lines: Array[String]=[L.t("CONSTRAINT")]
	var result: Dictionary=diagnosis()
	if result.is_empty(): lines.append("  "+L.t("Run the shift to measure each machine."))
	else:
		lines.append("  "+L.dynamic(result.constraint.text))
		for row in result.stations:
			var seen: Dictionary=samples.get(int(row.index),{})
			var number: String=Status.twin_number(main.model,int(row.index))
			lines.append("  "+(number.strip_edges()+" · " if not number.is_empty() else "")+L.dynamic(row.text)+" "+L.f("[busy %d · starved %d · blocked %d · no qualified operator %d of %d min]",[int(seen.get("busy",0)),int(seen.get("starved",0)),int(seen.get("blocked",0)),int(seen.get("unstaffed",0)),sampled]))
			var index: int=int(row.index)
			main.report_dialogs.report_link(L.f("Show %s on the floor",L.dynamic(row.id)+number),func(): show_station(index))
	lines.append("")
	var report: Dictionary=flow_report()
	lines.append(L.f("TIMED FLOW · horizon minute %d",int(report.horizon)))
	if report.has("error"): lines.append("  "+L.dynamic(report.error))
	else:
		lines.append("  "+L.dynamic(report.text))
		lines.append("  "+(L.t("Every batch reconciles: processing + queue + handling + other = elapsed.") if report.reconciled else L.t("Batches do not reconcile.")))
		lines.append("  "+L.f("Open batches (%d): %s",[int(report.open_count),", ".join(report.open_ids) if not report.open_ids.is_empty() else L.t("none")]))
		for row in report.batches:
			lines.append("  "+L.f("%s · %s · elapsed %d = processing %d + queue %d + handling %d + other %d",[row.id,L.t("open") if row.open else L.t("finished"),int(row.elapsed),int(row.processing),int(row.queue),int(row.handling),int(row.other)]))
	for back in HORIZONS:
		var value: int=back
		main.report_dialogs.report_link(L.t("Horizon: now") if back==0 else L.f("Horizon: %d min ago",back),func(): set_horizon(value))
	main.report_dialogs.report_link(L.t("Scheduling rules"),show_rules)
	main.report_dialogs.report_link(L.t("Theory of Constraints"),func(): open_method(toc_text()))
	main.report_dialogs.report_link(L.t("Value stream map"),func():
		open_method(vsm_text())
		var stream: Dictionary=Vsm.current_state(flow_report())
		main.session_panels.add_chart(null if stream.has("error") else PageChart.parts(L.f("Where the time of %d batches went",int(stream.batches)),
			[[L.t("Processing"),stream.processing],[L.t("Queue"),stream.queue],[L.t("Handling"),stream.handling],[L.t("Other"),stream.other]]),L.dynamic(str(stream.get("error","")))))
	main.report_dialogs.report_link(L.t("Standard work"),func(): open_method(standard_work_text()))
	main.report_text.text="\n".join(lines)

func open_method(text: String) -> void:
	page_start("MACHINE BOARD","CONSTRAINT AND FLOW")
	main.report_dialogs.report_link(L.t("Back to constraint and flow"),show_flow)
	main.report_text.text=text

## inventory_surface.gd:toc_rows
func toc_rows() -> Array:
	var rows: Array=[]
	var model=main.model
	for index in model.s.stations.size():
		var seen: Dictionary=samples.get(index,{})
		var kind: int=int(model.s.stations[index].kind)
		var same: int=model.s.stations.filter(func(st): return int(st.kind)==kind).size()
		var queued: int=model.s.jobs.filter(func(j): return j.status=="Waiting" and not model.remaining_operations(j).is_empty() and int(model.remaining_operations(j)[0])==kind).size()
		rows.append({"id":station_label(index),"busy":int(seen.get("busy",0)),"starved":int(seen.get("starved",0)),"blocked":int(seen.get("blocked",0)),"unstaffed":int(seen.get("unstaffed",0)),"queue_ahead":float(queued)/same})
	return rows

## inventory_surface.gd:toc_text
func toc_text() -> String:
	sync()
	return L.dynamic(Toc.describe(Toc.identify(toc_rows(),sampled),main.model.constraint_release_summary()))

## inventory_surface.gd:vsm_text
func vsm_text() -> String:
	var current: Dictionary=Vsm.current_state(flow_report())
	return L.dynamic(Vsm.describe(current,Vsm.future_state(current,int(current.get("queue",0))/2)))

## inventory_surface.gd:standard_work_text
func standard_work_text() -> String:
	var model=main.model
	var demand: int=model.s.jobs.filter(func(j): return not j.has("component_for")).size()
	var processes: Array=[]
	for kind in model.TYPES.size():
		var own: Array=model.s.stations.filter(func(st): return int(st.kind)==kind)
		if own.is_empty(): continue
		var total: int=0
		for st in own: total+=int(st.get("process_minutes",model.DURATIONS[kind]))
		processes.append({"id":model.TYPES[kind],"cycle":float(total)/own.size(),"machines":own.size()})
	return L.dynamic(StandardWork.describe(model.shift_limit()-model.shift_start(),demand,processes,REFERENCE_SEQUENCE))

## Authored one-machine one-operator reference (LEI standardized work example); a teaching chart, not live data.
const REFERENCE_SEQUENCE=[{"name":"Unload previous","kind":"manual","from":0,"to":1,"offset":-1},{"name":"Load next","kind":"manual","from":1,"to":2,"offset":0},
	{"name":"Automatic run","kind":"machine","from":2,"to":6,"unattended":true,"offset":0},{"name":"Inspect previous","kind":"check","from":2,"to":4,"offset":-1},
	{"name":"Walk and return","kind":"walk","from":4,"to":5},{"name":"Wait","kind":"wait","from":5,"to":6}]

func set_horizon(back: int) -> void:
	horizon_back=back
	show_flow()

func show_station(index: int) -> void:
	main.report_panel.hide()
	main.focus_station(index)

func toggle_fast() -> void:
	fast_receiving=not fast_receiving
	act(dock_summary(dock_plan()),show_dock)
