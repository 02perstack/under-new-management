extends RefCounted
## Gemba walk (#243, ACC-601): go to the real place, observe, ask, verify, agree, return. The walk starts at the customer
## promise of one waiting order, then follows it upstream (dock, then machine). Observations are computed from the live
## model (order reason, receipts, held lots, station state), never invented. Operator answers are AUTHORED role-play from
## Training/cases/name-after-cases.json, labelled as such and filled with the real counts; they are not live testimony.
## Facts, testimony and inference are recorded as separate kinds. Visiting more places earns nothing. Optional state s.gemba_walk.
const Units=preload("res://game/sim/units.gd")
const PATH="res://Training/cases/name-after-cases.json"
const KEY="gemba_walk"
const PLACES=["order","dock","machine"]
const MAX_NOTES=60
const CLAIM_FIRST="Settle the claim on the floor first, then come back to the order." # the note would write down the reason that is hidden

static func data() -> Dictionary:
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return parsed.cases.gemba if parsed is Dictionary else {}

static func configure(model, spec) -> String:
	if not spec is Dictionary or not Units.whole(spec.get("order"),0,model.s.jobs.size()-1): return "The Gemba walk block names an order index."
	if not model.s.get("supply",{}).has("receiving"): return "A Gemba walk needs a receiving dock to observe."
	model.s[KEY]={"order":int(spec.order),"started":-1,"notes":[],"asked":[],"hypotheses":[],"verified":{},"action":{},"revisit":{}}
	return ""

static func book(model) -> Dictionary:
	return model.s.get(KEY,{})

static func job(model) -> Dictionary:
	return model.s.jobs[int(book(model).order)]

static func note(model, place: String, kind: String, text: String) -> void:
	var b: Dictionary=book(model)
	if b.notes.size()<MAX_NOTES: b.notes.append({"minute":int(model.s.minute),"place":place,"kind":kind,"text":text})

static func kind_of(model) -> int:
	return model.material_kind(job(model))

static func receipts(model) -> Dictionary:
	var got: int=0
	var expected: int=0
	var held: int=0
	var rec: Dictionary=model.s.supply.receiving
	for r in rec.receipts:
		if int(r.kind)!=kind_of(model): continue
		got+=int(r.units)
		expected+=int(r.get("expected_units",r.units))
		var lot: int=int(r.get("held_lot",-1))
		if lot>=0: held+=int(model.s.supply.lots[lot].remaining)
	return {"got":got,"expected":expected,"held":held,"on_dock":not rec.dock.is_empty()}

static func start(model) -> String:
	var b: Dictionary=book(model)
	if b.is_empty(): return "This floor has no Gemba walk."
	if int(b.started)>=0: return "The walk has started."
	if job(model).status in ["Delivered","In transit"]: return "That order is already with the customer."
	b.started=int(model.s.minute)
	note(model,"purpose","fact","Purpose: why will %s not reach the customer by minute %d? Question: what is stopping it from starting? Prescribe nothing yet." % [job(model).name,int(job(model).due)])
	return ""

## Go and see. The walk runs customer first, then upstream.
static func observe(model, place: String) -> String:
	var b: Dictionary=book(model)
	if int(b.started)<0: return "Start at the customer promise first."
	if place not in PLACES: return "No such place."
	if place=="order" and model.ClaimWalk.active(model): return CLAIM_FIRST
	if place!="order" and b.notes.filter(func(n): return n.place=="order").is_empty(): return "Go to the waiting order first, then follow it upstream."
	var j: Dictionary=job(model)
	match place:
		"order": note(model,place,"fact","%s: %s, waiting %d min, promise minute %d. The model says: %s" % [j.name,j.status,int(j.get("wait",0)),int(j.due),model.reason(j)])
		"dock":
			var r: Dictionary=receipts(model)
			if r.got==0: note(model,place,"fact","Dock at minute %d: nothing checked in yet%s. Come back after the delivery." % [int(model.s.minute)," (a load is unloading)" if r.on_dock else ""])
			else: note(model,place,"fact","Dock: %d of %d expected units received, %d on quality hold, %d usable." % [r.got,r.expected,r.held,r.got-r.held if r.held<=r.got else 0])
		"machine":
			for st in model.s.stations:
				if int(st.kind)!=int(j.get("stage",0)) and int(st.kind)!=1: continue
				note(model,place,"fact","%s: %s at minute %d." % [model.station_name(st),"working" if int(st.busy)>=0 else "idle",int(model.s.minute)])
				break
	return ""

static func ask(model, id: String) -> String:
	var b: Dictionary=book(model)
	if int(b.started)<0: return "Start at the customer promise first."
	var found: Array=data().prompts.filter(func(p): return p.id==id)
	if found.is_empty(): return "Choose one of the questions."
	var p: Dictionary=found[0]
	var r: Dictionary=receipts(model)
	var reply: String=str(p.reply).format({"got":r.got,"expected":r.expected,"held":r.held}) if r.got>0 else str(p.reply_early)
	if id not in b.asked: b.asked.append(id)
	note(model,"operator","testimony","You asked: %s Authored role-play, not live testimony: %s" % [p.text,reply])
	return ""

static func blame_asked(model) -> bool:
	var open: Array=data().prompts.filter(func(p): return not p.open).map(func(p): return p.id)
	return not book(model).asked.filter(func(id): return id in open).is_empty()

static func hypothesise(model, id: String) -> String:
	var b: Dictionary=book(model)
	if b.notes.filter(func(n): return n.kind=="fact" and n.place!="purpose").is_empty(): return "Observe something first: a hypothesis follows evidence."
	var found: Array=data().hypotheses.filter(func(h): return h.id==id)
	if found.is_empty(): return "Choose one of the hypotheses."
	if not b.action.is_empty(): return "An action is already agreed; revisit it first."
	b.hypotheses.append({"id":id,"minute":int(model.s.minute),"after_dock":not b.notes.filter(func(n): return n.place=="dock" and "received" in n.text).is_empty()})
	b.verified={}
	note(model,"hypothesis","inference","Hypothesis (not yet verified): %s" % found[0].text)
	return ""

## Check the latest hypothesis against the ledger: shortage, held lots, usable stock.
static func verify(model) -> String:
	var b: Dictionary=book(model)
	if b.hypotheses.is_empty(): return "State a hypothesis first."
	var h: String=b.hypotheses.back().id
	var j: Dictionary=job(model)
	var short: String=model.material_shortage(j)
	var held: int=model.held_material_lots(j).size()
	var supported: bool=(not short.is_empty() or held>0) if data().hypotheses.filter(func(x): return x.id==h)[0].cause=="materials" else false
	b.verified={"minute":int(model.s.minute),"hypothesis":h,"supported":supported}
	note(model,"ledger","fact","Ledger at minute %d: %s, %d held lot(s) on this order, usable %s stock %d. Hypothesis %s." % [int(model.s.minute),"short of "+short if not short.is_empty() else "no shortage",held,model.MATERIALS[kind_of(model)],model.usable_stock(kind_of(model)),"supported" if supported else "NOT supported"])
	return ""

static func agree(model, id: String, owner: String, after: int) -> String:
	var b: Dictionary=book(model)
	if b.verified.is_empty(): return "Verify against the ledger before agreeing an action."
	var found: Array=data().actions.filter(func(a): return a.id==id)
	if found.is_empty(): return "Choose one of the actions."
	if not b.action.is_empty(): return "An action is already agreed."
	if model.s.workers.filter(func(w): return w.name==owner).is_empty(): return "Name an owner from the crew."
	if not Units.whole(after,1,480): return "Give a due time within one shift."
	var a: Dictionary=found[0]
	b.action={"id":id,"owner":owner,"minute":int(model.s.minute),"due":int(model.s.minute)+int(after),"fits":a.feasible and a.cause==data().hypotheses.filter(func(x): return x.id==b.verified.hypothesis)[0].cause and b.verified.supported}
	note(model,"agreement","fact","Agreed with %s by minute %d: %s" % [owner,b.action.due,a.text])
	return ""

## Return to the same place: the earlier hypothesis stays in the notebook.
static func revisit(model) -> String:
	var b: Dictionary=book(model)
	if b.action.is_empty(): return "Agree an action first."
	if int(model.s.minute)<int(b.action.due): return "Come back at minute %d, when the action is due." % int(b.action.due)
	if not b.revisit.is_empty(): return "Already revisited."
	if model.ClaimWalk.active(model): return CLAIM_FIRST
	var first: Array=b.notes.filter(func(n): return n.place=="order")
	var j: Dictionary=job(model)
	var now: String=model.reason(j)
	b.revisit={"minute":int(model.s.minute),"changed":first.is_empty() or not first[0].text.ends_with(now)}
	note(model,"order","fact","Revisit: %s is %s. %s Your earlier hypothesis is unchanged above." % [j.name,j.status,now])
	return ""

static func assessment(model) -> Dictionary:
	var b: Dictionary=book(model)
	if b.is_empty(): return {}
	var seen: bool=not b.notes.filter(func(n): return n.place=="order").is_empty()
	var counted: bool=not b.notes.filter(func(n): return n.place=="dock" and "received" in n.text).is_empty()
	var open: int=b.asked.size()
	var p: int=(1 if int(b.started)>=0 else 0)+(1 if not b.hypotheses.is_empty() and b.hypotheses[0].after_dock else 0)
	var e: int=(1 if seen and counted else 0)+(1 if not b.verified.is_empty() and b.verified.supported else 0)
	var t: int=(1 if open>0 else 0)+(1 if open>0 and not blame_asked(model) else 0)
	var f: int=(1 if not b.action.is_empty() and b.action.fits else 0)+(1 if not b.revisit.is_empty() else 0)
	var scores: Array=[p,e,t,f]
	return {"scores":scores,"total":p+e+t+f,"passed":not scores.has(0) and p+e+t+f>=6}

static func lines(model) -> Array[String]:
	var out: Array[String]=[]
	var b: Dictionary=book(model)
	if b.is_empty(): return out
	out.append("GEMBA WALK · go and see, ask why, show respect. Customer promise first, then upstream.")
	for n in b.notes: out.append("Minute %d · %s · %s: %s" % [n.minute,n.place,n.kind.to_upper(),n.text])
	if b.notes.is_empty(): out.append("Nothing recorded yet. Start at the customer promise of %s." % job(model).name)
	return out

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var b=state[KEY]
	if not b is Dictionary or b.size()!=8 or not Units.whole(b.get("order"),0,state.jobs.size()-1) or not Units.whole(b.get("started"),-1,10000000): return false
	if not b.get("notes") is Array or b.notes.size()>MAX_NOTES or not b.get("asked") is Array or not b.get("hypotheses") is Array: return false
	for n in b.notes:
		if not n is Dictionary or n.size()!=4 or n.get("kind") not in ["fact","testimony","inference"] or not n.get("text") is String or not Units.whole(n.get("minute"),0,10000000): return false
	return b.get("verified") is Dictionary and b.get("action") is Dictionary and b.get("revisit") is Dictionary
