extends RefCounted
## #1600 (ACC-6113): messages of very different value, and a filter the manager sets by sender. A few matter because the model says
## so: a customer who can wait, a lapse somebody noticed, trouble of the next shift. The rest is noise, and noise likes to call
## itself urgent. A manager reads READS messages a shift. The filter never touches alerts: stoppages and safety stops keep coming.
## The rates are game assumptions. State: messages {shift, coming, items, reads, filter}.
const Draws=preload("res://game/sim/draws.gd")
const Units=preload("res://game/sim/units.gd")
const Standards=preload("res://game/sim/standards_drift.gd")
const Problems=preload("res://game/sim/shift_problems.gd")
const KEY="messages"
const READS=4
const NOISE=6
const LATER_MINUTES=40
const LATER_PERCENT=60
const SENDERS=["customers","suppliers","crew","office"]
const LEVELS=["all","marked","none"]
## kind: [sender, marked urgent by the sender, worth reading, text]; %s is the customer, supplier or order.
const KINDS={
	"later":["customers",false,true,"\"About %s: there is no hurry on our side. Forty minutes later would suit us as well.\""],
	"lapse":["crew",false,true,"\"It is probably nothing. But somebody should look at how we do things here.\""],
	"lorry":["suppliers",false,true,"\"%s here. It is getting tight with our lorry for tomorrow. We will let you know.\""],
	"soon":["customers",true,true,"\"%s here. We shall need something from you tomorrow, and fast.\""],
	"thanks":["customers",false,false,"\"Thank you for the last delivery. The boxes were very neat.\""],
	"copy":["customers",true,false,"\"URGENT! Please send the copy of last year's delivery note again.\""],
	"gloves":["suppliers",true,false,"\"URGENT! Only today: 15% off all work gloves.\""],
	"catalogue":["suppliers",false,false,"\"Our new catalogue is here, with 340 pages.\""],
	"mug":["crew",false,false,"\"Who has got the blue mug?\""],
	"music":["crew",true,false,"\"URGENT! We have to talk about the radio station.\""],
	"password":["office",true,false,"\"URGENT! Your password expires in 14 days.\""],
	"survey":["office",false,false,"\"How satisfied are you with our surveys? It only takes 25 minutes.\""],
	"colour":["office",false,false,"\"The cover sheet of the weekly report is light blue from now on.\""],
}

static func book(model) -> Dictionary: return model.s.get(KEY,{})
static func level(model, sender: String) -> String: return str(book(model).get("filter",{}).get(sender,"all"))

## As a shift opens: which noise comes, and at which minute there could be something that matters.
static func open_shift(model) -> void:
	if not model.is_campaign() or model.s.business.has("authored_day") or model.s.get("casual_factory",false): return
	var now: int=Standards.shift(model)
	var run_seed: int=int(model.s.business.get("shift_problem",{}).get("seed",0))
	var noise: Array=KINDS.keys().filter(func(kind): return not KINDS[kind][2])
	var coming: Array=[]
	for slot in NOISE: coming.append(noise.pop_at(int(Draws.unit(run_seed,"message_kind",str(slot),now)*noise.size())))
	coming.append_array(["lapse","lorry","soon"])
	if Draws.chance(LATER_PERCENT/100.0,run_seed,"message_later","shift",now): coming.append("later")
	model.s[KEY]={"shift":now,"items":[],"reads":0,"filter":book(model).get("filter",{}),
		"coming":coming.map(func(kind): return {"kind":kind,"minute":int(model.s.minute)+5+int(Draws.unit(run_seed,"message_minute",kind,now)*150)})}

## What this message would be about now: {who, about}, or {} when there is nothing to write about.
static func subject(model, kind: String) -> Dictionary:
	match kind:
		"later":
			var chapter: Dictionary=model.s.business.get("chapters",{}).get("current",{})
			var end: int=model.shift_start()+model.SHIFT_LENGTH
			var found: Dictionary={}
			for job in model.s.jobs:
				if not job.status in ["Backlog","Waiting"] or job.has("component_for") or job.has("customer") or int(job.due)<=int(model.s.minute) or int(job.due)+LATER_MINUTES>end: continue
				if not chapter.is_empty() and (int(job.id)<int(chapter.first_order)+2 or int(job.id)==int(chapter.get("regular",-1))): continue # a chapter's own promises stand
				if found.is_empty() or int(job.due)<int(found.due): found=job
			return {} if found.is_empty() else {"who":"#%02d %s" % [int(found.id)+1,found.name],"about":int(found.id)}
		"lapse":
			var lapses: Array=Standards.open_lapses(model)
			return {} if lapses.is_empty() else {"who":"","about":int(lapses[0].kind)}
		"lorry","soon":
			var trouble: Dictionary=Problems.forecast(model)
			return {"who":str(trouble.name),"about":-1} if trouble.get("kind","")==("late" if kind=="lorry" else "rush") else {}
	return {"who":"","about":-1}

static func passes(model, kind: String) -> bool:
	var chosen: String=level(model,KINDS[kind][0])
	return chosen=="all" or (chosen=="marked" and KINDS[kind][1])

## Once a minute: what is due arrives, and the filter decides at that moment.
static func advance(model) -> void:
	var held: Dictionary=model.s[KEY]
	for entry in held.coming.filter(func(each): return int(each.minute)<=int(model.s.minute)):
		held.coming.erase(entry)
		var about: Dictionary=subject(model,entry.kind)
		if not about.is_empty() and int(held.shift)==Standards.shift(model): held.items.append({"kind":entry.kind,"minute":int(entry.minute),"kept":not passes(model,entry.kind),"read":false,"done":false}.merged(about))

static func set_level(model, sender: String, chosen: String) -> String:
	if sender not in SENDERS or chosen not in LEVELS: return "Choose a sender and how much of it reaches you."
	if not model.s.has(KEY): return "There are no messages on this floor yet."
	model.s[KEY].filter[sender]=chosen
	return ""

static func inbox(model) -> Array: return book(model).get("items",[]).filter(func(item): return not item.kept)
static func unread(model) -> int: return inbox(model).filter(func(item): return not item.read).size()

static func read(model, item: Dictionary) -> String:
	if item.read or item.kept: return "Choose a message you have not read."
	if model.shift_ended(): return "The shift is over. Tomorrow brings new messages."
	if int(model.s[KEY].reads)>=READS: return "You have no time left for messages this shift."
	model.s[KEY].reads=int(model.s[KEY].reads)+1
	item.read=true
	return ""

## What a message is good for once it is read: a later promise, or a lapse put right.
static func usable(model, item: Dictionary) -> bool:
	if not item.read or item.done or model.shift_ended(): return false
	if item.kind=="later": return model.s.jobs[int(item.about)].status not in ["Ready to dispatch","In transit","Delivered","Consumed","cancelled"]
	return item.kind=="lapse" and Standards.open_lapses(model).any(func(lapse): return int(lapse.kind)==int(item.about))

static func use(model, item: Dictionary) -> String:
	if not usable(model,item): return "There is nothing left to do about this message."
	item.done=true
	if item.kind=="lapse":
		Standards.put_right(model,int(item.about))
		return "You had a look together, and it is put right."
	var job: Dictionary=model.s.jobs[int(item.about)]
	job.due=int(job.due)+LATER_MINUTES
	model.trace_order(job,"The customer agreed to a later time.")
	return "Agreed: the order may come forty minutes later."

## For the evening: messages that mattered and that the player did not get to see, and how much noise was kept out.
static func evening(model) -> Dictionary:
	var items: Array=book(model).get("items",[]) if int(book(model).get("shift",0))==Standards.shift(model) else []
	return {"kept":items.filter(func(item): return item.kept),"unread":items.filter(func(item): return not item.kept and not item.read)}

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var held=state[KEY]
	if not held is Dictionary or held.size()!=5 or not Units.whole(held.get("shift"),1,1000000) or not Units.whole(held.get("reads"),0,READS) or not held.get("filter") is Dictionary: return false
	for sender in held.filter: if sender not in SENDERS or held.filter[sender] not in LEVELS: return false
	if not held.get("coming") is Array or not held.get("items") is Array or held.coming.size()+held.items.size()>KINDS.size(): return false
	for entry in held.coming: if not entry is Dictionary or entry.size()!=2 or not KINDS.has(entry.get("kind")) or not Units.whole(entry.get("minute"),0,2147483647): return false
	for item in held.items:
		if not item is Dictionary or item.size()!=7 or not KINDS.has(item.get("kind")) or not item.get("who") is String or not Units.whole(item.get("minute"),0,int(state.minute)): return false
		for key in ["kept","read","done"]: if not item.get(key) is bool: return false
		if not Units.whole(item.get("about"),-1,state.jobs.size()-1 if item.kind=="later" else Standards.LAPSES.size()-1) or (item.kind in ["later","lapse"] and int(item.about)<0): return false
	return true
