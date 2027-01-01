extends RefCounted
## #106: a difficult conversation with one crew member, as a logged decision.
## Per worker (optional "leadership.trust" section): trust, voice safety (willingness to raise a
## problem), task clarity, and a bounded list of recent talks. Feedback is NON-MONOTONIC: how it lands
## depends on the approach, the worker's existing trust and how much feedback they already had
## recently (evidence in the literature is mixed: feedback often helps but can also lower
## performance, so more or harsher is not better). No personality or demographic input; morale is
## left to crew_wellbeing. Fictional balance numbers.

const Chances=preload("res://game/sim/chances.gd")
const Units=preload("res://game/sim/units.gd")
const KEY="leadership"
const TOPICS=["performance","attendance","conflict"]
const APPROACHES=["vague_praise","specific_gentle","specific_firm","forceful","listen_first"]
const LABEL={"vague_praise":"Reassure without specifics","specific_gentle":"Name the task problem gently and agree a fix","specific_firm":"Name the task problem firmly and agree a fix","forceful":"Press hard on the person","listen_first":"Ask for their view, then agree a fix together"}
const RECENT_WINDOW=120     # minutes in which earlier talks count as already-given feedback
const START_TRUST=50
const TELLS=40 ## from this voice on somebody tells you when something goes wrong
const MAX_TALKS=8
const EFFECT_BATCHES=6
## #1620: in a campaign one broken promise undoes three of the best talks, and every gain in trust is halved until a later promise is kept.
const BROKEN=15
const RETURNS=10 ## shifts after which an old promise comes up by itself, again and again

## Lessons, scenarios and role days keep the figures they were written and measured with.
static func remembers(model) -> bool:
	return model.is_campaign() and not model.s.business.has("authored_day") and not model.s.get("casual_factory",false)

## The shift in which a promise to this person was broken and not made good since, or 0.
static func broken_in(model, index: int) -> int: return int(model.s.get(KEY,{}).get("trust",{}).get(str(index),{}).get("broken",0))
## The shift in which that promise was made; 0 when a save from before this rule does not say.
static func promised_in(model, index: int) -> int: return int(model.s.get(KEY,{}).get("trust",{}).get(str(index),{}).get("promised",0))
static func hurt(model, index: int) -> bool: return broken_in(model,index)>0
## What a gain in trust is worth to this person now.
static func gain(model, index: int, points: int) -> int: return points/2 if points>1 and hurt(model,index) else points

## An open promise that has to be kept before this shift ends.
static func due_now(model, index: int) -> bool:
	var commitment: Dictionary=model.s.get(KEY,{}).get("trust",{}).get(str(index),{}).get("commitment",{})
	return remembers(model) and int(commitment.get("kept",1))==-1 and commitment.has("until") and int(model.s.business.shift)>=int(commitment.until)

## A promise holds until the end of the shift after the one it was made in. One from an older save counts from the shift it is loaded in.
static func advance(model) -> void:
	if not model.s.has(KEY) or not remembers(model): return
	for key in trust_map(model).keys():
		var commitment: Dictionary=trust_map(model)[key].get("commitment",{})
		if int(commitment.get("kept",1))!=-1: continue
		if not commitment.has("until"): commitment.until=int(model.s.business.shift)+1
		if model.shift_ended() and due_now(model,int(key)) and not model.s.workers[int(key)].has("departed"): follow_through(model,int(key),false)

## What this person says about a promise without being asked.
static func notes(model, index: int) -> Array[String]:
	var found: Array[String]=[]
	if not remembers(model): return found
	var person: String=str(model.s.workers[index].name)
	if due_now(model,index): found.append("%s: You said you would come back to me about it. Is it today?" % person)
	var ago: int=int(model.s.business.shift)-broken_in(model,index)
	if hurt(model,index) and ago>0 and ago%RETURNS==0: found.append("%s: In shift %d you let me down. You said you would come back to me." % [person,broken_in(model,index)])
	return found

static func trust_map(model) -> Dictionary:
	if not model.s.has(KEY): model.s[KEY]={}
	if not model.s[KEY].has("trust"): model.s[KEY].trust={}
	return model.s[KEY].trust

static func state_for(model, index: int) -> Dictionary:
	return trust_map(model).get(str(index),{"trust":START_TRUST,"voice":START_TRUST,"clarity":0,"effect":0,"batches":0,"talks":[]})

static func recent_talks(talks: Array, minute: int) -> int:
	return talks.filter(func(m): return minute-int(m)<RECENT_WINDOW).size()

## Effect of one approach: [trust, voice, clarity, processing percent (negative = faster)].
static func outcome(approach: String, trust: int, recent: int, topic: String, doubted: bool=false) -> Array:
	var base: Array
	match approach:
		"vague_praise": base=[3,0,0,0]
		"specific_gentle": base=[2,2,15,-4]
		"specific_firm": base=[3,1,25,-8] if trust>=40 else [-3,-4,8,-2]
		"forceful": base=[-4,-8,20,-10] if trust>=75 else [-10,-14,-5,8]
		"listen_first": base=[5,10,12,-5]
		_: return [0,0,0,0]
	if topic=="conflict" and approach=="listen_first": base[1]+=4
	if recent==1:   # second talk soon after: smaller gains, same harm
		base=base.map(func(v): return v/2 if v>0 else v)
	elif recent>=2: # a third talk in the window reads as nagging and reverses the gain
		base=[mini(base[0],0)-3,mini(base[1],0)-3,0,absi(base[3])+2]
	if doubted and base[0]>1: base[0]/=2
	return base

static func hold(model, index: int, topic: String, approach: String) -> Dictionary:
	if index<0 or index>=model.s.workers.size() or topic not in TOPICS or approach not in APPROACHES:
		return {"ok":false,"text":"Choose a crew member, a topic and an approach."}
	if model.shift_ended(): return {"ok":false,"text":"Hold conversations during an open shift."}
	var worker: Dictionary=model.s.workers[index]
	if worker.has("departed"): return {"ok":false,"text":"%s has left the crew." % worker.name}
	var rec: Dictionary=state_for(model,index)
	var minute: int=int(model.s.minute)
	var recent: int=recent_talks(rec.talks,minute)
	var result: Array=outcome(approach,int(rec.trust),recent,topic,hurt(model,index))
	rec.trust=clampi(int(rec.trust)+result[0],0,100)
	rec.voice=clampi(int(rec.voice)+result[1],0,100)
	rec.clarity=clampi(int(rec.clarity)+result[2],0,100)
	rec.effect=result[3]
	rec.batches=EFFECT_BATCHES if result[3]!=0 else 0
	rec.talks.append(minute)
	if rec.talks.size()>MAX_TALKS: rec.talks=rec.talks.slice(rec.talks.size()-MAX_TALKS)
	# a promise still open stays open: another talk must not wipe it before it is recorded as kept or broken
	if topic=="attendance" and approach!="vague_praise" and int(rec.get("commitment",{}).get("kept",1))!=-1:
		rec.commitment={"minute":minute,"kept":-1}
		if remembers(model): rec.commitment.merge({"shift":int(model.s.business.shift),"until":int(model.s.business.shift)+1})
	trust_map(model)[str(index)]=rec
	if approach=="listen_first": Chances.mark(model,worker,"hearing")
	var why: String="%s (%s, %d earlier talks in %dm): trust %+d, voice %+d, clarity %+d, batch time %+d%%." % [LABEL[approach],topic,recent,RECENT_WINDOW,result[0],result[1],result[2],result[3]]
	var text: String="%s · %s" % [worker.name,why]
	model.log_event(text)
	return {"ok":true,"text":text,"process":process_score(approach,recent,topic,rec),"deltas":result}

## What the supervisor did, scored apart from what happened: asked for their view, named the task,
## did not repeat within the window, and left a commitment to follow up when the topic called for one.
static func process_score(approach: String, recent: int, topic: String, rec: Dictionary) -> int:
	var score: int=0
	if approach=="listen_first": score+=1
	if approach in ["specific_gentle","specific_firm","listen_first"]: score+=1
	if recent==0: score+=1
	if topic!="attendance" or rec.has("commitment"): score+=1
	return score

## Follow-up on an attendance commitment: keeping it builds trust, breaking it costs more than keeping gains.
static func follow_through(model, index: int, kept: bool) -> Dictionary:
	var rec: Dictionary=state_for(model,index)
	var commitment: Dictionary=rec.get("commitment",{})
	if commitment.is_empty() or int(commitment.kept)!=-1: return {"ok":false,"text":"No open commitment to follow up."}
	commitment.kept=1 if kept else 0
	rec.commitment=commitment
	var change: int=(3 if hurt(model,index) else 6) if kept else (-BROKEN if remembers(model) else -12)
	if kept:
		rec.erase("broken")
		rec.erase("promised")
	elif remembers(model):
		rec.broken=int(model.s.business.shift)
		rec.promised=int(commitment.get("shift",0))
	rec.trust=clampi(int(rec.trust)+change,0,100)
	rec.voice=clampi(int(rec.voice)+(3 if kept else -8),0,100)
	trust_map(model)[str(index)]=rec
	var text: String="%s: the supervisor %s the agreed commitment: trust %+d, voice %+d." % [model.s.workers[index].name,"kept" if kept else "did not keep",change,3 if kept else -8]
	model.log_event(text)
	return {"ok":true,"text":text}

## Willing to raise a problem without being asked: below the line, issues surface late.
static func will_raise_problem(model, index: int) -> bool:
	return int(state_for(model,index).voice)>=TELLS

## Extra (or fewer) processing minutes for the next batches after a conversation.
static func extra_minutes(model, index: int, base: int) -> int:
	var rec: Dictionary=trust_map(model).get(str(index),{})
	if rec.is_empty() or int(rec.batches)<=0 or int(rec.effect)==0: return 0
	rec.batches=int(rec.batches)-1
	if int(rec.effect)>0: return maxi(1,ceili(base*int(rec.effect)/100.0))
	return -1 if base>1 else 0

static func assessment(model, index: int) -> Dictionary:
	var rec: Dictionary=state_for(model,index)
	return {"process":"%d talks recorded; process is scored per talk from what was done" % rec.talks.size(),
		"outcome":"trust %d, voice safety %d, clarity %d" % [rec.trust,rec.voice,rec.clarity],
		"achievement":"Game achievement is recorded separately from this assessment.",
		"competency":"Not verified: an in-game conversation is practice, not certification."}

static func valid_state(state) -> bool:
	if not state is Dictionary or not state.has(KEY): return true
	var data=state[KEY]
	if not data is Dictionary: return false
	var trust=data.get("trust",{})
	if not trust is Dictionary: return false
	var workers: int=state.get("workers",[]).size()
	for key in trust:
		var rec=trust[key]
		if not str(key).is_valid_int() or not Units.whole(int(key),0,workers-1) or not rec is Dictionary: return false
		for field in ["trust","voice","clarity"]:
			if not Units.whole(rec.get(field),0,100): return false
		if not Units.whole(rec.get("batches"),0,EFFECT_BATCHES) or not Units.whole(rec.get("effect"),-100,100): return false
		var talks=rec.get("talks")
		if not talks is Array or talks.size()>MAX_TALKS: return false
		for minute in talks:
			if not Units.whole(minute,0,int(state.minute)): return false
		var shift: int=int(state.business.get("shift",1)) if state.get("business") is Dictionary else 0
		if rec.has("promised") and not Units.whole(rec.promised,0,shift): return false
		if rec.get("commitment") is Dictionary and (rec.commitment.has("shift") and not Units.whole(rec.commitment.shift,1,shift) or rec.commitment.has("until") and not Units.whole(rec.commitment.until,1,shift+1)): return false
		if rec.has("broken") and (not state.get("business") is Dictionary or not Units.whole(rec.broken,1,int(state.business.get("shift",1)))): return false
		if rec.has("commitment") and (not rec.commitment is Dictionary or not Units.whole(rec.commitment.get("kept"),-1,1) or not Units.whole(rec.commitment.get("minute"),0,int(state.minute))): return false
	return true
