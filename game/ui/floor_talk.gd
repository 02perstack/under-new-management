extends RefCounted
## "Have a difficult conversation" on the player's own floor, as sentences on the lesson's talk page (talk_page.gd).
## Builds a talk task (conversation.gd) out of what the floor knows about this person: open orders, tiredness, hours,
## handovers. The talk ends with the one sentence that carries an `approach`; difficult_conversation.gd hold() judges it,
## once a talk, as it did when the player picked the approach by name. Texts are in the player's language already.
const L=preload("res://game/ui/localization.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const Conversation=preload("res://game/sim/conversation.gd")
const People=preload("res://game/sim/people.gd")
const Wellbeing=preload("res://game/sim/crew_wellbeing.gd")
const Signs=preload("res://game/sim/tired_signs.gd")

const SUBJECT={"performance":"the work","attendance":"hours and absence","conflict":"working with {peer}"}
## What can be named: [the fact, what a firm sentence asks for, the step to agree, what this person says about it].
const FACTS={
	"rework":["Order {order} had to be reworked, and checking it is one of your jobs.","I want us to catch that sooner.","you check the setup before the work starts, and you call me if something does not fit","I only see it when the piece is finished, and by then it is too late."],
	"material":["Order {order} cannot start because its material is missing.","I want to hear that from you, not find out by chance.","you tell me as soon as material is missing, and I chase the delivery","I can't work with what isn't here. I thought you knew."],
	"waiting":["Order {order} is waiting for {stage}, and that is one of your jobs.","It has to go next.","order {order} goes next, and you call me if anything holds it up","There is always something else in between. Nobody told me which order comes first."],
	"tired":["Your batches are taking {percent}% longer at the moment.","That cannot go on for the rest of the shift.","you take a break before the next batch, and you tell me when you need another","I can't keep this up. I need a break before the next batch."],
	"short":["You answer with one word today, and I am not used to that from you.","I want us to talk before something goes wrong.","you take a break before the next batch, and you tell me when you need another","Is it that plain? It has been a long stretch."],
	"step":["You have gone back twice for a tool that was left behind.","I want us to talk before something goes wrong.","you take a break before the next batch, and you tell me when you need another","Is it that plain? It has been a long stretch."],
	"avoid":["You turned to another job when you saw me coming.","I want us to talk before something goes wrong.","you take a break before the next batch, and you tell me when you need another","Is it that plain? It has been a long stretch."],
	"steady":["Nothing in your area is stuck or came back, and we should keep it that way.","I'm counting on you for that.","you tell me as soon as an order gets stuck, not at the end of the shift","It's going fine. I would just like to know earlier what comes next."],
	"pending":["You asked for {minutes} minutes away this shift, and I still owe you an answer.","We have to settle that today.","you tell me how much time you really need, and I find out who can cover for you","I need that time, and nobody has said yes or no."],
	"approved":["You have {minutes} minutes away this shift.","Your work has to be covered while you are gone.","you hand your work over before you go, and you tell me who takes it","I know it comes at a bad moment. I just don't know who to hand over to."],
	"declined":["You asked for {minutes} minutes away this shift, and I said no.","I need you here for the whole shift.","you tell me early when something comes up, and I look for cover before I say no","You said no, and I would have liked to know why."],
	"sick":["You were ill at the start of this shift. Nobody holds that against you.","I need to know early when you can't come in.","you call me as soon as you know, and I look for cover","I came in as soon as I could. I was worried about what you would say."],
	"overtime":["You are down for {minutes} minutes of overtime this shift.","Your hours cannot keep growing like this.","you tell me when it gets too much, and I ask somebody else first","I don't like to say no when you ask. But it is getting too much."],
	"present":["I have no absence of yours on my list, and I would rather plan ahead before one comes up.","I need to know early when something comes up.","you call me as soon as you know you will be late, and I look for cover","Nothing right now. If something comes up, I would rather tell you early."],
	"handovers":["You and {peer} have handed work over to each other {count} times so far.","The handover between you two has to work.","you and {peer} agree at the next handover what has to be written down, and you tell me how it went","We work past each other. Nobody ever said who hands over what."],
	"handover":["You and {peer} have handed work over to each other only once so far.","The handover between you two has to work.","you and {peer} agree at the next handover what has to be written down, and you tell me how it went","We work past each other. Nobody ever said who hands over what."],
	"apart":["You and {peer} have not handed a single job over to each other yet.","You two have to be able to work together.","you hand the next job to {peer} yourself, and you tell me how it went","We hardly talk. I don't know what {peer} needs from me."],
	"pair":["I would like to talk about how you and {peer} work together.","You two have to be able to work together.","you talk to {peer} about it today, and you tell me how it went","We hardly talk. I don't know what {peer} needs from me."],
}
const JUDGE={"performance":"This is down to you, {name}. The others manage it, and you don't.","attendance":"I can never count on you, {name}. With you there is always something.","conflict":"The trouble with {peer} is down to you, {name}. Nobody can work with you."}
const PROMISE="I will come back to you about it. That's a promise."
const CHECK="And I will come back and check."
## How a closing sentence landed: [the answer, why]. "low" is where the model says this approach needs more trust.
const LANDED={
	"vague_praise":["Oh. All right. Thanks.","Kind words, but nothing in them says what should change. {name} works on as before."],
	"specific_gentle":["All right. I can do that.","You named the matter calmly and said what happens next."],
	"specific_firm":["That's clear. I'll do it.","You were firm about the work, not about the person, and {name} trusts you enough to take it."],
	"specific_firm_low":["If you say so.","Firm words need some trust, and there is little between you two at the moment. {name} hears an order, not help."],
	"listen_first":["Yes, that would help. Good that you asked.","You asked first and then agreed the next step together. That is why {name} will talk to you again."],
	"forceful":["That was hard. But I know what you want. I'll do it.","It worked only because {name} trusts you a lot. It still cost some of that trust."],
	"forceful_low":["So that's what you think of me.","You pressed on the person, not on the work. {name} closes up and works more slowly."],
}

static func say(text: String, facts: Dictionary) -> String:
	return L.t(text).format(facts)

## The colleague this person has handed work over with least: that is who a talk about working together is about. -1: nobody.
static func peer(model, index: int) -> int:
	var found: int=-1
	for other in model.s.workers.size():
		if other==index or model.s.workers[other].has("departed"): continue
		if found<0 or Wellbeing.rapport(model,index,other)<Wellbeing.rapport(model,index,found): found=other
	return found

static func topics(model, index: int) -> Array:
	return Talk.TOPICS.filter(func(topic): return topic!="conflict" or peer(model,index)>=0)

## What the floor knows for this topic: `kind` is the row in FACTS, the rest fills the sentences.
static func facts(model, index: int, topic: String) -> Dictionary:
	var worker: Dictionary=model.s.workers[index]
	var other: int=peer(model,index)
	var out: Dictionary={"name":str(worker.name),"peer":str(model.s.workers[other].name) if other>=0 else ""}
	var health: Dictionary=worker.get("wellbeing",{})
	match topic:
		"performance":
			out.kind="steady"
			var orders: Array=People.evidence_orders(model,worker)
			for kind in ["rework","waiting","material"]:
				var hit: Array=orders.filter(func(job): return kind==("rework" if job.get("reworked",false) and 2 in worker.skills else "waiting" if job.status=="Waiting" else "material"))
				if hit.is_empty(): continue
				out.merge({"kind":kind,"order":"%02d" % (int(hit[0].id)+1),"stage":L.t(model.TYPES[int(hit[0].stage)])},true)
				break
			if not Signs.seen(worker).is_empty(): out.kind=Signs.seen(worker).back() # seen before any batch takes longer (#1616)
			var slower: int=Wellbeing.fatigue_penalty_percent(int(health.get("fatigue",0)))
			if slower>0: out.merge({"kind":"tired","percent":slower},true) # tiredness is the likelier cause, so it is named first
		"attendance":
			out.kind="present"
			var request: Dictionary=health.get("request",{})
			var overtime: int=People.overtime_minutes(worker,People.current_shift(model))
			if int(request.get("shift",-1))==People.current_shift(model) and request.status in ["pending","approved","declined","sick"]:
				out.merge({"kind":str(request.status),"minutes":int(request.end)-int(request.start)},true)
			elif overtime>0: out.merge({"kind":"overtime","minutes":overtime},true)
		"conflict":
			var count: int=Wellbeing.rapport(model,index,other)
			out.kind="pair" if not Wellbeing.enabled(model) else ["apart","handover"][count] if count<2 else "handovers"
			out.count=count
	var row: Array=FACTS[out.kind]
	out.merge({"fact":say(row[0],out),"want":say(row[1],out),"step":say(row[2],out),"view":say(row[3],out)})
	return out

static func task(model, index: int, topic: String) -> Dictionary:
	var rec: Dictionary=Talk.state_for(model,index)
	var recent: int=Talk.recent_talks(rec.talks,int(model.s.minute))
	var trust: int=int(rec.trust)
	var f: Dictionary=facts(model,index,topic)
	var new: bool=topic=="attendance" and promised(model,index)<0 # one promise at a time: a second one would not be recorded
	var promise: String=" "+L.t(PROMISE) if new else ""
	var check: String=" "+L.t(CHECK) if new else ""
	f.shift=Talk.promised_in(model,index)
	var broken: int=Talk.broken_in(model,index)
	var old: bool=broken>0 and broken<People.current_shift(model) # a promise broken in an earlier shift (#1620)
	# A sentence that leaves the talk open: the answer comes from how this person stands towards you.
	var open:=func(id: String, text: String, sets: Array, answer: String, why: String) -> Dictionary:
		return {"id":id,"say":say(text,f),"sets":sets,"replies":[{"text":say(answer,f)}],"why":say(why,f)}
	# A sentence that ends the talk: the crew model says how it lands.
	var close:=func(id: String, approach: String, text: String, sets: Array, extra: String="") -> Dictionary:
		var felt: Array=Talk.outcome(approach,trust,recent,topic)
		var low: bool=recent<2 and (felt[3]>0 or approach=="specific_firm" and felt[0]<0)
		var row: Array=LANDED[approach+("_low" if low else "")]
		if recent>=2: row=["Again? We keep talking about it. Let me get on with my work.","Too many talks in two hours. By now any sentence sounds like nagging, however good it is."]
		elif recent==1 and not low: row=["We only just talked. But all right.",row[1]]
		if old and not low and recent<2 and extra==promise and not extra.is_empty(): row=["You said that in shift {shift} too." if f.shift>0 else "You said that once before.",row[1]]
		return {"id":id,"approach":approach,"say":say(text,f)+extra,"sets":["closed"]+sets,"replies":[{"text":say(row[0],f)}],"why":say(row[1],f)}
	var heard:=Talk.will_raise_problem(model,index)
	var view: String="{view}" if heard else "Everything's fine. Really."
	var view_why: String="You asked an open question, and {name} told you something you could not see on the board." if heard else "The question was good. But {name} does not tell you about problems at the moment. That takes trust."
	var seen: Array=Signs.seen(model.s.workers[index])
	var curt: bool=not seen.is_empty() # a tired person answers shortly (#1616)
	var drop: String="Oh, forget it, it isn't that important. You're doing fine."
	var press: String="I don't want to hear excuses, {name}. Pull yourself together, or we will have a very different talk."
	var turns: Array=[
		{"id":"start","ask":say("{name} looks up at you. How do you begin?",f),"options":[
			open.call("ask","{name}, how do you see it yourself: what gets in your way?" if topic!="conflict" else "{name}, how do you see it yourself: how is it going with {peer}?",["asked"],view,view_why),
			open.call("gentle","Have you got a minute, {name}? {fact} I'd like to talk it through with you.",["fact"],"What?" if curt else "Sure. What do you have in mind?","You said what it is about, in a way {name} can check."),
			open.call("firm","{name}, I'll be plain. {fact} {want}",["fact","firm"],"Fine." if curt else "All right. What do you need from me?" if trust>=40 else "I'm doing what I can.","You said what it is about and what you expect."),
			open.call("praise","{name}! Nothing bad, don't worry. You're doing fine, really. Maybe keep an eye on things a little.",["praised"],"Hm." if curt else "Thanks. Is something wrong?","{name} notices that there is something, and does not learn what."),
			close.call("judge","forceful",JUDGE[topic],[],check)]},
		{"id":"named","if":{"has":["fact"],"not":["closed"]},"ask":L.t("What do you say now?"),"options":[
			open.call("view","Before I decide anything: how do you see it?",["asked"],view,view_why),
			close.call("agree","specific_gentle","Let's agree on one thing: {step}. Is that all right with you?",["agreed"],promise).merged({"if":{"not":["firm"]}}),
			close.call("order","specific_firm","From now on it goes like this: {step}.",["agreed"],promise).merged({"if":{"has":["firm"]}}),
			close.call("press","forceful",press,[],check),
			close.call("drop","vague_praise",drop,[])]},
		{"id":"vague","if":{"has":["praised"]},"ask":L.t("What do you say now?"),"options":[
			close.call("name_it","specific_gentle","Yes, there is something. {fact} Let's agree on one thing: {step}.",["fact","agreed"],promise),
			open.call("ask_late","You tell me: how do you see it?",["asked"],view,view_why),
			close.call("leave","vague_praise","No, no, everything's fine. Carry on like this!",[])]},
		{"id":"heard","if":{"has":["asked"],"not":["closed"]},"ask":L.t("What do you say to that?"),"options":[
			close.call("together","listen_first","Thanks for telling me. Then let's do it like this: {step}. Would that help you?",["agreed"],promise).merged({"if":{"has":["fact"]}}),
			close.call("together_fact","listen_first","Thanks for telling me. This is what I see: {fact} Let's do it like this: {step}. Would that help you?",["fact","agreed"],promise).merged({"if":{"not":["fact"]}}),
			close.call("tell","specific_firm","I hear you. Even so: {fact} {want} From now on it goes like this: {step}.",["fact","agreed"],promise),
			close.call("press_late","forceful",press,[],check),
			close.call("drop_late","vague_praise",drop,[])]}]
	# The order of the lines changes from talk to talk, so that no place in the list is the right one.
	for i in turns.size():
		var lines: Array=turns[i].options
		for step in (index+rec.talks.size()*2+Talk.TOPICS.find(topic)+i)%lines.size(): lines.append(lines.pop_front())
	var hello: String="Again? I'm in the middle of my work." if recent>=2 else "Is there something else?" if recent==1 else ("In shift {shift} you said you would come back to me. You never did. What is it today?" if f.shift>0 else "You said you would come back to me. You never did. What is it today?") if old else "Not now. I want to get this done." if "avoid" in seen else "Yes?" if curt else "You wanted to talk to me?" if trust>=40 else "What have I done now?"
	return {"who":f.name,"person":model.s.workers[index],"start":{"trust":trust,"voice":int(rec.voice),"clarity":int(rec.clarity)},"recent":recent,"doubted":broken>0,"topic":topic,"open":say(hello,f),"turns":turns,"after":[],"goals":[
		{"id":"fact","if":{"has":["fact"]},"text":L.t("You named something that can be checked."),"why":say("{name} still does not know what exactly you mean.",f)},
		{"id":"view","if":{"has":["asked"]},"text":L.t("You heard the other side."),"why":say("You never asked how {name} sees it.",f)},
		{"id":"next","if":{"has":["agreed"]},"text":L.t("You both know what happens next."),"why":L.t("No next step was said out loud.")}]}

## Hands the finished talk to the crew model, once, and says what the words did. {} when the model refuses it (`refused`).
static func hold(model, index: int, talk: Dictionary, said: Array) -> Dictionary:
	var recent: int=Talk.recent_talks(Talk.state_for(model,index).talks,int(model.s.minute))
	var was: Dictionary=Talk.state_for(model,index).duplicate()
	var held: Dictionary=Talk.hold(model,index,talk.topic,str(Conversation.play(talk,said).steps.back().option.approach))
	if not held.ok: return {"refused":held.text}
	var now: Dictionary=Talk.state_for(model,index)
	var out: Dictionary=Conversation.check(talk,said,"en") # every text is in the player's language already
	out.talk.figures=["trust","voice","clarity"].map(func(k): return {"name":Conversation.FIGURES[k],"from":int(was[k]),"to":int(now[k])})
	var f: Dictionary={"name":talk.who,"batches":int(now.batches),"percent":int(now.effect)}
	var lines: Array=["The next {batches} batches {name} works on each take a minute less, if they are longer than a minute." if int(now.effect)<0 else "The next {batches} batches {name} works on take {percent}% longer, at least a minute each." if int(now.effect)>0 else "{name} works at the same pace as before."]
	lines.append("{name} will tell you when something goes wrong." if Talk.will_raise_problem(model,index) else "{name} will not tell you when something goes wrong. You will have to find out yourself.")
	if recent==1: lines.append("It was the second talk within two hours, so it did only half as much good.")
	if Talk.due_now(model,index): lines.append("You owe {name} something: you said you would come back about it. Do it before this shift ends, and trust grows. Forget it, and three good talks are undone.")
	elif promised(model,index)>=0: lines.append("You owe {name} something: you said you would come back about it. Do it before the end of the next shift, and trust grows. Forget it, and three good talks are undone." if Talk.remembers(model) else "You owe {name} something: you said you would come back about it. Keep it, and trust grows. Forget it, and it costs twice as much.")
	out.talk.after=lines.map(func(line): return say(line,f))
	return out

## The minute of a promise that is still open, or -1.
static func promised(model, index: int) -> int:
	var commitment: Dictionary=Talk.state_for(model,index).get("commitment",{})
	return int(commitment.minute) if int(commitment.get("kept",1))==-1 else -1
