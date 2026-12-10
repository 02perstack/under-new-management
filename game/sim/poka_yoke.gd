extends RefCounted
## Poka-yoke / mistake-proofing at the source (#241, ACC-350). LEI glossary (lean.org/lexicon-terms/poka-yoke and
## /error-proofing) was NOT opened in this session: the definition used here (prevent a mistake, or detect it at once
## at the source) comes from the issue text and is UNVERIFIED against the page.
## Optional state section s.poka_yoke: absent means the old behaviour, so older saves are unchanged.
## Every Assembly job offers one operator-error opportunity per step (wrong part, wrong orientation, omitted step).
## Each outcome is a KEYED draw (draws.gd), so a run with a device and the same run without one see identical luck:
##   error      Draws.unit(seed,"operator_error",    "assembly/<step>",job id) < rate_pct/100
##   device     Draws.unit(seed,"device_effect",     ...) < effect_pct/100   (a device can fail to work)
##   nuisance   Draws.unit(seed,"device_false_reject",...) < nuisance_pct/100 on a CORRECT part (line stops, minutes lost)
## prevention = the error cannot happen (no cost, no defect); detection = caught downstream: the existing fit-check path
## sends the job to rework. Workers bypass a device after bypass_after false rejects; the bypass is recorded and shown,
## never silent, and a bypassed device is just an unprotected step. Every rate, cost and minute is a GAME ASSUMPTION.
## A correct part earns no bonus: with no errors a device only costs money and false-reject minutes.
const Draws=preload("res://game/sim/draws.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="poka_yoke"
const STATION="assembly"
const KINDS=["wrong_part","orientation","omitted"]
const DEVICES={
	"interlock":{"kind":"prevention","name":"Keyed interlock","cost":400,"effect_pct":98,"nuisance_pct":6,"bypass_after":3},
	"sensor":{"kind":"detection","name":"Presence sensor","cost":150,"effect_pct":90,"nuisance_pct":3,"bypass_after":5}}
const REWORK_MIN=10 ## per detected error (rework at Assembly)
const FALSE_REJECT_MIN=4 ## line stopped for a good part
const REINSTATE_MIN=15 ## crew minutes to reinstate a bypassed device and retrain
const CHALLENGE_VALID=12 ## challenge trials: 12 correct inputs and 8 targeted wrong ones
const CHALLENGE_WRONG=8
const LEDGER=["opportunities","errors","prevented","detected","escaped","escaped_bypassed","false_rejects","lost_minutes","rework_minutes","device_cost","bypasses","crew_minutes"]

static func default_steps() -> Array:
	return [{"id":"bracket","name":"Fit the bracket","kind":"wrong_part","rate_pct":6},
		{"id":"gasket","name":"Seat the gasket","kind":"orientation","rate_pct":4},
		{"id":"fastener","name":"Torque the fastener","kind":"omitted","rate_pct":3}]

static func configure(model, spec) -> String:
	if not spec is Dictionary: return "The poka-yoke block is an object."
	if not Units.whole(spec.get("seed",0),0,2147483647): return "The run seed is a whole number from 0."
	var ledger: Dictionary={}
	for key in LEDGER: ledger[key]=0
	model.s[KEY]={"seed":int(spec.get("seed",0)),"steps":default_steps(),"devices":[],"ledger":ledger}
	return ""

static func entity(step_id: String) -> String:
	return STATION+"/"+step_id

static func step_of(book: Dictionary, step_id: String) -> Dictionary:
	for step in book.steps:
		if step.id==step_id: return step
	return {}

static func device_of(book: Dictionary, step_id: String) -> Dictionary:
	for device in book.devices:
		if device.step==step_id: return device
	return {}

## One opportunity, pure: what happens to this step on this job, given a device (or {}) and whether it is bypassed.
## Returns {error,result} with result in ok|false_reject|prevented|detected|escaped.
static func outcome(seed: int, step: Dictionary, device: Dictionary, bypassed: bool, index: int) -> Dictionary:
	var who: String=entity(step.id)
	var error: bool=Draws.unit(seed,"operator_error",who,index)<float(step.rate_pct)/100.0
	var active: bool=not device.is_empty() and not bypassed
	if not error:
		if active and Draws.unit(seed,"device_false_reject",who,index)<float(device.nuisance_pct)/100.0: return {"error":false,"result":"false_reject"}
		return {"error":false,"result":"ok"}
	if active and Draws.unit(seed,"device_effect",who,index)<float(device.effect_pct)/100.0:
		return {"error":true,"result":"prevented" if device.kind=="prevention" else "detected"}
	return {"error":true,"result":"escaped"}

## The hook: called once per job as Assembly finishes its last step (simulation.gd:finish_station_batch).
## Returns a fit-failure cause for a detected error (the existing rework path handles it), else "".
static func on_complete(model, job: Dictionary) -> String:
	if not model.s.has(KEY) or job.get("reworked",false): return ""
	var book: Dictionary=model.s[KEY]
	var ledger: Dictionary=book.ledger
	var cause: String=""
	for step in book.steps:
		var device: Dictionary=device_of(book,step.id)
		var bypassed: bool=not device.is_empty() and int(device.bypassed_at)>=0
		var got: Dictionary=outcome(int(book.seed),step,device,bypassed,int(job.id))
		ledger.opportunities=int(ledger.opportunities)+1
		if got.error: ledger.errors=int(ledger.errors)+1
		match got.result:
			"false_reject":
				ledger.false_rejects=int(ledger.false_rejects)+1
				ledger.lost_minutes=int(ledger.lost_minutes)+FALSE_REJECT_MIN
				device.strikes=int(device.strikes)+1
				if int(device.strikes)>=int(device.bypass_after):
					device.bypassed_at=int(model.s.minute)
					ledger.bypasses=int(ledger.bypasses)+1
					model.log_event("Workers bypassed the %s at %s after %d false rejects." % [device.name,step.name,int(device.strikes)])
			"prevented": ledger.prevented=int(ledger.prevented)+1
			"detected":
				ledger.detected=int(ledger.detected)+1
				ledger.rework_minutes=int(ledger.rework_minutes)+REWORK_MIN
				if cause.is_empty(): cause="Operator error caught at %s (%s)" % [step.name,step.kind.replace("_"," ")]
			"escaped":
				ledger.escaped=int(ledger.escaped)+1
				if bypassed: ledger.escaped_bypassed=int(ledger.escaped_bypassed)+1
				if model.s.has("business"): model.s.business.defects+=1
	return cause

static func install(model, step_id: String, type: String) -> String:
	if not model.s.has(KEY): return "Mistake-proofing is not enabled."
	var book: Dictionary=model.s[KEY]
	if step_of(book,step_id).is_empty(): return "No step %s." % step_id
	if not DEVICES.has(type): return "Unknown device %s." % type
	if not device_of(book,step_id).is_empty(): return "That step already has a device."
	var spec: Dictionary=DEVICES[type]
	if model.s.cash<int(spec.cost): return "Insufficient cash for the %s. Wait for customer payments or choose a cheaper option." % spec.name
	model.spend(float(spec.cost)) # the ledger path; a bare s.cash edit would break the per-minute cash rule
	book.ledger.device_cost=int(book.ledger.device_cost)+int(spec.cost)
	var device: Dictionary=spec.duplicate()
	device.merge({"type":type,"step":step_id,"strikes":0,"bypassed_at":-1,"challenge":{}})
	book.devices.append(device)
	model.log_event("%s installed at %s." % [spec.name,step_of(book,step_id).name])
	return ""

## Bypass is a leading indicator: the worker response is to find why it nuisance-stops, then reinstate it.
static func reinstate(model, step_id: String) -> String:
	if not model.s.has(KEY): return "Mistake-proofing is not enabled."
	var device: Dictionary=device_of(model.s[KEY],step_id)
	if device.is_empty() or int(device.bypassed_at)<0: return "That device is not bypassed."
	device.bypassed_at=-1
	device.strikes=0
	model.s[KEY].ledger.crew_minutes=int(model.s[KEY].ledger.crew_minutes)+REINSTATE_MIN
	model.log_event("%s reinstated (%d crew minutes)." % [device.name,REINSTATE_MIN])
	return ""

## Challenge: 12 correct and 8 targeted wrong inputs through the device. Finite, so it is evidence, not proof.
static func challenge(model, step_id: String) -> String:
	if not model.s.has(KEY): return "Mistake-proofing is not enabled."
	var book: Dictionary=model.s[KEY]
	var device: Dictionary=device_of(book,step_id)
	if device.is_empty(): return "Install a device before challenging it."
	var who: String=entity(step_id)+"/challenge"
	var rejects: int=0
	var accepts: int=0
	for i in CHALLENGE_VALID:
		if Draws.unit(int(book.seed),"device_false_reject",who,i)<float(device.nuisance_pct)/100.0: rejects+=1
	for i in CHALLENGE_WRONG:
		if not Draws.unit(int(book.seed),"device_effect",who,i)<float(device.effect_pct)/100.0: accepts+=1
	device.challenge={"valid":CHALLENGE_VALID,"false_reject":rejects,"wrong":CHALLENGE_WRONG,"false_accept":accepts}
	return ""

## Paired test: the same n jobs through a step with and without a device on identical luck. Pure; changes nothing.
static func compare(seed: int, step: Dictionary, device: Dictionary, n: int) -> Dictionary:
	var with_counts: Dictionary={"errors":0,"escaped":0,"detected":0,"prevented":0,"false_rejects":0}
	var without: Dictionary={"errors":0,"escaped":0}
	for job in n:
		var a: Dictionary=outcome(seed,step,device,false,job)
		var b: Dictionary=outcome(seed,step,{},false,job)
		if a.error: with_counts.errors+=1
		if b.error: without.errors+=1
		if b.result=="escaped": without.escaped+=1
		match a.result:
			"escaped": with_counts.escaped+=1
			"detected": with_counts.detected+=1
			"prevented": with_counts.prevented+=1
			"false_reject": with_counts.false_rejects+=1
	return {"with":with_counts,"without":without}

## Process (right control on the worst step, challenged, still in use) is scored apart from outcome (measured evidence).
static func assessment(state: Dictionary) -> Dictionary:
	if not state.has(KEY): return {}
	var book: Dictionary=state[KEY]
	var worst: Dictionary=book.steps[0]
	for step in book.steps:
		if int(step.rate_pct)>int(worst.rate_pct): worst=step
	var targeted: bool=not device_of(book,worst.id).is_empty()
	var challenged: bool=not book.devices.is_empty() and book.devices.all(func(device): return not device.challenge.is_empty())
	var in_use: bool=not book.devices.is_empty() and book.devices.all(func(device): return int(device.bypassed_at)<0)
	var steps: Array=[targeted,challenged,in_use]
	var ledger: Dictionary=book.ledger
	return {"steps":steps,"process":steps.count(true),"passed":not steps.has(false),"worst":worst.name,
		"errors":int(ledger.errors),"escaped":int(ledger.escaped),"prevented":int(ledger.prevented),"detected":int(ledger.detected),
		"rework_minutes":int(ledger.rework_minutes),"lost_minutes":int(ledger.lost_minutes),"device_cost":int(ledger.device_cost),
		"bypasses":int(ledger.bypasses),"escaped_bypassed":int(ledger.escaped_bypassed)}

static func page_lines(state: Dictionary) -> Array[String]:
	var lines: Array[String]=[]
	if not state.has(KEY): return lines
	var book: Dictionary=state[KEY]
	var r: Dictionary=assessment(state)
	lines.append("MISTAKE-PROOFING (poka-yoke definition UNVERIFIED; rates, costs and minutes are game assumptions)")
	lines.append("Measured: %d errors in %d opportunities · prevented %d · detected %d (rework %d min) · ESCAPED %d (%d while a device was bypassed) · false rejects %d (%d min lost) · device cost %d · bypasses %d." % [
		r.errors,int(book.ledger.opportunities),r.prevented,r.detected,r.rework_minutes,r.escaped,r.escaped_bypassed,int(book.ledger.false_rejects),r.lost_minutes,r.device_cost,r.bypasses])
	lines.append("Process %d of 3: device on the worst step (%s) %s · every device challenged %s · none bypassed %s. Outcome is the measured line above." % [r.process,r.worst,"yes" if r.steps[0] else "no","yes" if r.steps[1] else "no","yes" if r.steps[2] else "no"])
	for step in book.steps:
		var device: Dictionary=device_of(book,step.id)
		var text: String="no device"
		if not device.is_empty():
			text="%s (%s, works %d%%, nuisance %d%%)" % [device.name,device.kind,int(device.effect_pct),int(device.nuisance_pct)]
			if int(device.bypassed_at)>=0: text+=" · BYPASSED since minute %d" % int(device.bypassed_at)
			if not device.challenge.is_empty(): text+=" · challenge: %d/%d wrong accepted, %d/%d good rejected" % [device.challenge.false_accept,device.challenge.wrong,device.challenge.false_reject,device.challenge.valid]
		lines.append("  %s · %s %d%% · %s" % [step.name,step.kind.replace("_"," "),int(step.rate_pct),text])
	return lines

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var book=state[KEY]
	if not book is Dictionary or book.size()!=4 or not Units.whole(book.get("seed"),0,2147483647): return false
	if not book.get("steps") is Array or book.steps.is_empty() or book.steps.size()>8 or not book.get("devices") is Array or book.devices.size()>book.steps.size(): return false
	if not book.get("ledger") is Dictionary or book.ledger.size()!=LEDGER.size(): return false
	for key in LEDGER:
		if not Units.whole(book.ledger.get(key),0,2147483647): return false
	var ids: Array=[]
	for step in book.steps:
		if not step is Dictionary or step.size()!=4 or not step.get("id") is String or step.id in ids or not step.get("name") is String or step.get("kind") not in KINDS: return false
		if not Units.whole(step.get("rate_pct"),0,100): return false
		ids.append(step.id)
	var used: Array=[]
	for device in book.devices:
		if not device is Dictionary or device.size()!=11 or device.get("step") not in ids or device.step in used or not DEVICES.has(device.get("type")): return false
		used.append(device.step)
		if device.get("kind") not in ["prevention","detection"] or not device.get("name") is String: return false
		for field in ["cost","effect_pct","nuisance_pct","bypass_after","strikes"]:
			if not Units.whole(device.get(field),0,100000): return false
		if not Units.whole(device.get("bypassed_at"),-1,int(state.minute)) or not device.get("challenge") is Dictionary: return false
		if not device.challenge.is_empty() and (device.challenge.size()!=4 or device.challenge.keys().any(func(key): return not Units.whole(device.challenge[key],0,1000))): return false
	return true
