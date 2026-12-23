extends RefCounted
## LE19 (#669): walk the floor to verify a claim before deciding. Somebody says why an order waits. Starting a walk reads
## the live floor once: what really holds the order, the claim (true or wrong), and at each machine on the order's route a few
## statements in a mixed order: what you see or count there, what somebody says, and a guess. The player sorts them and rules
## on the claim. A ruling is proven only by a fact noted at the right place. There is no clock, and extra places earn nothing.
## The counts are the model's own; the people's words are written for the game. Draft, not reviewed.

const Draws=preload("res://game/sim/draws.gd")
const Units=preload("res://game/sim/units.gd")

const KEY="claim_walk"
const SORTS=["fact","said","guess"]
const VERDICTS=["","true","wrong","none"] # "": still walking; "none": left without a ruling
const BAR="%s says: “%s waits. %s”"
const REPORT="The shift report"
## What the game says instead of its own reason for a wait while a claim is being checked: the reason is the answer.
const HIDDEN="The game says why once you settle the claim."
const NOWHERE="This order does not need this machine. Nothing here explains why it waits."
## What can hold an order: the claim, what an honest but perhaps mistaken person says about it, and what to do if it is so.
const CAUSES={
	"stopped":{"claim":"%s cannot run.","said":"%s: “It does not run, as far as I know.”","next":"Next: open the machine and see what it needs before it can start again."},
	"busy":{"claim":"%s is taken by other work.","said":"%s: “Another order came first, I think.”","next":"Next: decide which order goes first, or add a machine here."},
	"person":{"claim":"Nobody who can run %s is free.","said":"%s: “There was nobody free to run it.”","next":"Next: free or train someone who can run this machine."},
	"material":{"claim":"There is not enough material for it: %s.","said":"%s: “We are short of parts, I believe.”","next":"Next: find out when the material arrives, and order what is missing."},
	"held":{"claim":"Its material is here, but on hold: %s.","said":"%s: “The parts came, but nobody has checked them yet.”","next":"Next: have the material on hold checked, then release or return it."},
	"slots":{"claim":"The floor already has as many batches as allowed. Its first step is %s.","said":"%s: “We were told not to start another batch.”","next":"Next: finish a batch first. Raise the limit only if the machines can keep up."},
}
const ELSEWHERE="%s: “It is not this machine. Its next step is %s.”"
## Everything else a machine's card can say. A guess is hedged on the first walk and sounds like a fact later on.
const SEEN={
	"open":"%s is ready to run, and nothing is on it.",
	"taken":"%s is taken by %s.",
	"reserved":"%s is taken by other work.",
	"blocked":"%s holds a finished batch that has nowhere to go.",
	"stopped":"%s stands still and cannot run.",
	"row":"Machines for %s: %d ready, %d taken, %d stopped.",
	"person":"%d people can run %s. Free now: %d.",
	"stock":"%s for this order: %d needed, %d usable, %d on hold.",
	"slots":"Batches on the floor: %d. Allowed: %d.",
}
const GUESSES={
	"open":["Nothing happens here, so the crew must be slow.","The crew is slow here."],
	"taken":["This has run all day, so it must be worn out.","This machine is worn out."],
	"stopped":["Somebody must have used it wrongly.","Somebody used it wrongly."],
}
const PROVES={"stopped":"machine","busy":"machine","person":"person","material":"stock","held":"stock","slots":"slots"}

static func active(model) -> bool:
	return model.s.has(KEY) and model.s[KEY].verdict==""

## Every waiting order, not only the one in the claim: orders in the same queue wait for the same reason.
static func hides(model, job: Dictionary) -> bool:
	return active(model) and job.status in ["Backlog","Waiting"]

static func template(key: String) -> String:
	var parts: PackedStringArray=key.split(".")
	match parts[0]:
		"claim","said": return str(CAUSES.get(parts[1],{}).get(parts[0],""))
		"seen": return str(SEEN.get(parts[1],""))
		"guess": return str(GUESSES.get(parts[1],["",""])[clampi(int(parts[2]),0,1)]) if parts.size()==3 else ""
		"elsewhere": return ELSEWHERE
	return ""

static func at_kind(model, kind: int) -> Array:
	return model.s.stations.filter(func(st): return int(st.kind)==kind)

## "stopped", "open", "blocked" or "taken".
static func state_of(model, st: Dictionary) -> String:
	if st.get("broken",false) or model.station_outage_active(st) or int(st.get("service_left",0))>0 or int(st.get("fixture_ready",0))>int(model.s.minute) \
		or int(st.get("control_until",0))>int(model.s.minute) or int(st.get("trial_outage_until",0))>int(model.s.minute): return "stopped"
	if st.has("blocked_job"): return "blocked"
	return "open" if model.station_available(st) else "taken"

static func able(model, kind: int) -> Array:
	return model.s.workers.filter(func(w): return not w.has("departed") and kind in w.skills)

static func free_hands(model, kind: int) -> int:
	return model.s.workers.filter(func(w): return model.available_for_assignment(w,kind)).size()

## The material the order is short of, or else the first it needs.
static func stock(model, job: Dictionary) -> Dictionary:
	if not model.s.has("supply") or model.ItemInventory.enabled(model.s,job): return {}
	var bill: Array=model.order_bill(job)
	var kind: int=model.MATERIALS.find(model.material_shortage(job))
	if kind<0: for k in bill.size(): if int(bill[k])>0 and kind<0: kind=k
	if kind<0: return {}
	var held: int=0
	for lot in model.s.supply.get("lots",[]): if int(lot.kind)==kind and model.held_lot_ancestor(lot)>=0: held+=int(lot.remaining)
	return {"name":model.MATERIALS[kind],"need":int(bill[kind]),"usable":maxi(0,model.usable_stock(kind)+model.SiteStock.own(model,kind)),"held":held}

## Whether a cause is so at the machines of a kind, by the live floor alone.
static func holds(model, job: Dictionary, cause: String, kind: int) -> bool:
	var states: Array=at_kind(model,kind).map(func(st): return state_of(model,st))
	match cause:
		"stopped": return not states.is_empty() and states.all(func(state): return state=="stopped")
		"busy": return "open" not in states and states.any(func(state): return state!="stopped")
		"person": return free_hands(model,kind)==0
		"slots": return model.active_count()>=int(model.s.cap)
	var have: Dictionary=stock(model,job)
	if have.is_empty() or have.usable>=have.need: return false
	return have.held>0 if cause=="held" else have.held==0

## What holds the order now, in the order simulation.gd:reason() asks. "" for a cause this walk does not teach.
static func cause_of(model, job: Dictionary) -> String:
	var route: Array=model.remaining_operations(job)
	if route.is_empty() or at_kind(model,int(route[0])).is_empty() or job.has("vehicle") or job.has("warehouse_pickups"): return ""
	var kind: int=int(route[0])
	if job.status=="Backlog":
		if model.release_paused() or not model.Parts.ready(model,job): return ""
		if model.s.has("supply"):
			if not model.material_shortage(job).is_empty():
				if model.s.supply.has("warehouse"): return ""
				for cause in ["held","material"]: if holds(model,job,cause,kind): return cause
				return ""
		elif not model.material_ready(job): return ""
		return "slots" if holds(model,job,"slots",kind) else ""
	if job.status!="Waiting" or not model.held_material_lots(job).is_empty() or model.s.get("quality_hold",false): return ""
	var fits: Array=at_kind(model,kind).filter(func(st): return not job.has("workpiece") or model.Parts.compatible(st,job))
	if fits.size()<at_kind(model,kind).size(): return ""
	if holds(model,job,"stopped",kind): return "stopped"
	if holds(model,job,"busy",kind): return "busy"
	if not fits.any(func(st): return state_of(model,st)=="open" and model.shared_tool_available(st)): return ""
	return "person" if holds(model,job,"person",kind) else ""

## Orders that wait for a reason this walk can show, most urgent first.
static func waiting(model) -> Array:
	var found: Array=model.floor_jobs().filter(func(job): return not cause_of(model,job).is_empty())
	found.sort_custom(func(a,b): return [int(a.due),int(a.id)]<[int(b.due),int(b.id)])
	return found

static func place(model, kind: int) -> String:
	var found: Array=at_kind(model,kind)
	return model.station_name(found[0]) if found.size()==1 else str(model.TYPES[kind])

static func luck(model, what: String, index: int) -> float:
	return Draws.unit(int(model.s.minute),"claim walk",what,index)

## `about`: the order the claim is about, by its place in the list; -1 lets the walk choose.
static func start(model, about: int=-1) -> String:
	if active(model): return "You are already checking a claim."
	var jobs: Array=waiting(model).filter(func(job): return about<0 or int(job.id)==about)
	if jobs.is_empty(): return "No order waits for a reason you can check here. Run the shift for a while, then try again."
	var before: Dictionary=model.s.get(KEY,{})
	var count: int=int(before.get("count",0))
	var job: Dictionary=jobs[count%jobs.size()]
	var route: Array=model.remaining_operations(job).map(func(kind): return int(kind)).filter(func(kind): return not at_kind(model,kind).is_empty())
	var truth: Dictionary={"cause":cause_of(model,job),"kind":route[0]}
	# Wrong claims are only those the floor flatly contradicts, so no claim is half true.
	var wrong: Array=[]
	for kind in route:
		for cause in CAUSES:
			if cause in ["material","held","slots"] and (job.status!="Backlog" or kind!=route[0] or (cause!="slots" and stock(model,job).is_empty())): continue
			if not holds(model,job,cause,kind) and not wrong.any(func(row): return row.cause==cause and row.kind==kind): wrong.append({"cause":cause,"kind":kind})
	var claim: Dictionary=truth
	if not wrong.is_empty() and luck(model,"true",count)<0.5: claim=wrong[int(luck(model,"which",count)*wrong.size())]
	for row in [truth,claim]: row.place=stock(model,job).name if row.cause in ["material","held"] else place(model,row.kind)
	var people: Array=model.s.workers.filter(func(w): return not w.has("departed")).map(func(w): return str(w.name))
	var who: int=int(luck(model,"who",count)*(people.size()+1))
	model.s[KEY]={"minute":int(model.s.minute),"order":str(job.name),"who":REPORT if who>=people.size() else people[who],"claim":claim.duplicate(),"truth":truth.duplicate(),
		"sheet":[],"notes":[],"verdict":"","count":count,"proven":int(before.get("proven",0))}
	for index in model.s.stations.size():
		var kind: int=int(model.s.stations[index].kind)
		if kind in route: model.s[KEY].sheet.append({"station":index,"rows":statements(model,job,kind,route[0])})
	return ""

static func row(sort: String, key: String, args: Array, about: String="") -> Dictionary:
	return {"is":sort,"key":key,"args":args,"about":about}

## The statements at the machines of one kind, mixed so that their place on the list says nothing.
static func statements(model, job: Dictionary, kind: int, first: int) -> Array:
	var walk: Dictionary=model.s[KEY]
	var states: Array=at_kind(model,kind).map(func(st): return state_of(model,st))
	var name: String=place(model,kind)
	var out: Array=[]
	if states.size()>1:
		var stopped: int=states.count("stopped")
		out.append(row("fact","seen.row",[name,states.count("open"),states.size()-stopped-states.count("open"),stopped],"machine"))
	else:
		var st: Dictionary=at_kind(model,kind)[0]
		if states[0]!="taken": out.append(row("fact","seen."+states[0],[name],"machine"))
		elif int(st.busy)>=0 and int(model.s.workers[int(st.busy)].job)>=0: out.append(row("fact","seen.taken",[name,str(model.s.jobs[int(model.s.workers[int(st.busy)].job)].name)],"machine"))
		else: out.append(row("fact","seen.reserved",[name],"machine"))
	var needed: Array=[]
	for ruling in [walk.claim,walk.truth]: if ruling.kind==kind and PROVES[ruling.cause] not in needed: needed.append(PROVES[ruling.cause])
	if "person" in needed: out.append(row("fact","seen.person",[able(model,kind).size(),name,free_hands(model,kind)],"person"))
	if "stock" in needed:
		var have: Dictionary=stock(model,job)
		out.append(row("fact","seen.stock",[have.name,have.need,have.usable,have.held],"stock"))
	if "slots" in needed: out.append(row("fact","seen.slots",[model.active_count(),int(model.s.cap)],"slots"))
	var people: Array=able(model,kind).filter(func(w): return w.name!=walk.who)
	if not people.is_empty():
		var speaker: String=str(people[int(luck(model,"speaker %d" % kind,walk.count)*people.size())].name)
		# From the second walk on the person at the machine may repeat the claim, and be wrong.
		var heard: Dictionary=walk.claim if walk.claim.kind==kind and walk.count>0 and luck(model,"mistaken",walk.count)<0.5 else walk.truth
		if kind==first: out.append(row("said","said."+heard.cause,[speaker]))
		else: out.append(row("said","elsewhere",[speaker,place(model,first)]))
	var look: String="stopped" if states.all(func(state): return state=="stopped") else ("open" if "open" in states else "taken")
	out.append(row("guess","guess.%s.%d" % [look,mini(walk.count,1)],[]))
	var order: Dictionary={}
	for entry in out: order[entry.key]=luck(model,"order %d %s" % [kind,entry.key],walk.count)
	out.sort_custom(func(a,b): return order[a.key]<order[b.key])
	return out

static func rows_at(model, station: int) -> Array:
	for entry in model.s[KEY].sheet: if int(entry.station)==station: return entry.rows
	return []

static func notes_at(model, station: int) -> Array:
	return model.s[KEY].notes.filter(func(n): return int(n.station)==station)

## The first statement here that is not sorted yet, or -1.
static func open_row(model, station: int) -> int:
	var done: int=notes_at(model,station).size()
	return done if done<rows_at(model,station).size() else -1

## Sorts the next statement at a machine as a fact, something said, or a guess.
static func sort(model, station: int, as_what: String) -> bool:
	if not active(model) or as_what not in SORTS or open_row(model,station)<0: return false
	model.s[KEY].notes.append({"station":station,"row":open_row(model,station),"as":as_what})
	return true

## Takes the last note at a machine back.
static func take_back(model, station: int) -> bool:
	if not active(model) or notes_at(model,station).is_empty(): return false
	model.s[KEY].notes.erase(notes_at(model,station).back())
	return true

static func settles(entry: Dictionary, ruling: Dictionary, kind: int) -> bool:
	return entry.about==PROVES[ruling.cause] and kind==int(ruling.kind)

static func rule(model, verdict: String) -> Dictionary:
	if not active(model) or verdict not in ["true","wrong","none"]: return {}
	var walk: Dictionary=model.s[KEY]
	walk.verdict=verdict
	if verdict=="none": return {}
	walk.count+=1
	var result: Dictionary=debrief(model)
	if result.right and result.proof and not result.mixed: walk.proven+=1
	return result

static func is_true(walk: Dictionary) -> bool:
	return walk.claim.cause==walk.truth.cause and int(walk.claim.kind)==int(walk.truth.kind)

## right: the ruling; proof: a fact about the claim noted as a fact; found: the same for what really holds the order;
## mixed: a word or a guess was taken for a fact, so noting everything as a fact proves nothing;
## hearsay: somebody's word stood where that fact should be; missed: machines that had the fact; slips: notes sorted wrongly.
static func debrief(model) -> Dictionary:
	var walk: Dictionary=model.s.get(KEY,{})
	if walk.is_empty() or walk.verdict not in ["true","wrong"]: return {}
	var out: Dictionary={"right":(walk.verdict=="true")==is_true(walk),"proof":false,"found":false,"hearsay":false,"mixed":false,"proven_at":[],"missed":[],"slips":[]}
	for entry in walk.sheet:
		var at: int=int(entry.station)
		var kind: int=int(model.s.stations[at].kind)
		var notes: Array=notes_at(model,at)
		for index in entry.rows.size():
			var said: Dictionary=entry.rows[index]
			var noted: String=str(notes[index]["as"]) if index<notes.size() else ""
			if not noted.is_empty() and noted!=said.is: out.slips.append({"station":at,"row":index,"as":noted})
			if said.is!="fact":
				if said.is=="said" and not noted.is_empty(): out.hearsay=true
				continue
			for ruling in [walk.claim,walk.truth]:
				if not settles(said,ruling,kind): continue
				if noted=="fact":
					if is_same(ruling,walk.claim): out.proof=true
					else: out.found=true
					if at not in out.proven_at: out.proven_at.append(at)
				elif at not in out.missed: out.missed.append(at)
	if is_true(walk): out.found=out.proof
	out.mixed=out.slips.any(func(slip): return slip["as"]=="fact")
	out.hearsay=out.hearsay and not out.proof
	# One machine of a kind is enough: the others show the same count.
	var seen: Array=out.proven_at.map(func(at): return int(model.s.stations[at].kind))
	out.missed=out.missed.filter(func(at): return at in out.proven_at or int(model.s.stations[at].kind) not in seen)
	return out

static func valid_ruling(row) -> bool:
	return row is Dictionary and row.size()==3 and row.get("cause") is String and row.cause in CAUSES and Units.whole(row.get("kind"),0,1000) and row.get("place") is String and row.place.length()<=200

static func valid_row(row) -> bool:
	if not row is Dictionary or row.size()!=4 or row.get("is") not in SORTS or not row.get("key") is String or not row.get("args") is Array or not row.get("about") is String: return false
	if row.key.split(".").size()<2 and row.key!="elsewhere": return false
	var text: String=template(row.key)
	if text.is_empty(): return false
	var marks: PackedStringArray=[]
	for part in text.split("%").slice(1): marks.append(part.left(1))
	if marks.size()!=row.args.size(): return false
	for index in marks.size():
		if marks[index]=="s" and (not row.args[index] is String or row.args[index].length()>200): return false
		if marks[index]=="d" and not Units.whole(row.args[index],0,10000000): return false
	return true

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var w=state[KEY]
	if not w is Dictionary or w.size()!=10 or w.get("verdict") not in VERDICTS or not Units.whole(w.get("minute"),0,int(state.minute)): return false
	for key in ["order","who"]: if not w.get(key) is String or w[key].length()>200: return false
	for key in ["count","proven"]: if not Units.whole(w.get(key),0,1000000): return false
	if not valid_ruling(w.get("claim")) or not valid_ruling(w.get("truth")) or not w.get("sheet") is Array or not w.get("notes") is Array: return false
	var last: int=state.stations.size()-1
	var rows: Dictionary={}
	for entry in w.sheet:
		if not entry is Dictionary or not Units.whole(entry.get("station"),0,last) or not entry.get("rows") is Array or entry.rows.size()>8 or not entry.rows.all(valid_row): return false
		rows[int(entry.station)]=entry.rows.size()
	for n in w.notes:
		if not n is Dictionary or not Units.whole(n.get("station"),0,last) or n.get("as") not in SORTS: return false
		if not Units.whole(n.get("row"),0,int(rows.get(int(n.station),0))-1): return false
	return true
