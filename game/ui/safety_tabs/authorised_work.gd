extends RefCounted
## #445: who may do high-risk work. Shows attendance, competence and authorisation separately for every
## employee and contractor, and lets the player add a contractor, authorise or withdraw, and try to start.

const Authority=preload("res://game/sim/safety_authority.gd")
const Hazards=preload("res://game/sim/hazards.gd")
const Safety=preload("res://game/sim/safety_incidents.gd")
const L=preload("res://game/ui/localization.gd")

const TITLE="Authorised work"

var machine: int=0
var kind: int=0
var who: int=0
var signer: int=0
var draft_name: String=""
var draft_company: String=""
var draft_skill: int=0

## Before the page takes its snapshot, so opening it never looks like a change.
func prepare(ui) -> void:
	Authority.data(ui.model())

func build(ui, lines: Array) -> void:
	var model=ui.model()
	var s: Dictionary=model.s
	lines.append(L.t("Draft, not reviewed by a qualified person; sources not yet recorded"))
	lines.append(L.t("A game model of an authorisation record, not legal advice and not a qualification. What it does here: it records who may do high-risk work and answers whether a job may start. Once someone is signed for stored energy on a machine, a repair or service there starts only while someone here is competent and authorised for it. Other machines are not checked. It does not stop machines or change who the game puts on them."))
	lines.append(L.t("Three separate questions, all needed: are they here (attendance), can they do it (competence), and has someone allowed them to do this work on this machine (authorisation)?"))
	var people: Array=[]
	for index in s.workers.size():
		if not s.workers[index].has("departed"): people.append({"type":"worker","index":index})
	for index in Authority.data(model).contractors.size(): people.append({"type":"contractor","index":index})
	if s.stations.is_empty() or people.is_empty():
		lines.append(L.t("This floor needs a machine and at least one person before work can be authorised."))
		return
	machine=machine%s.stations.size()
	var work: String=Authority.WORK_KINDS[kind%Authority.WORK_KINDS.size()]
	var work_title: String=L.t(Hazards.KINDS[work].title)
	var at: String=L.dynamic(model.station_name(s.stations[machine]))
	who=who%people.size()
	var person: Dictionary=people[who]
	var person_name: String=Authority.person_name(model,person)
	lines.append("")
	lines.append(L.f("WHO MAY DO THIS · %s at %s",[work_title,at]))
	for entry in people:
		var row: Dictionary=Authority.check(model,entry,machine,work)
		var role: String=L.t("employee") if entry.type=="worker" else L.f("contractor, %s",str(Authority.data(model).contractors[int(entry.index)].company))
		var permit: int=Authority.permit_index(model,entry,machine,work)
		var granted: String=L.t("no")
		if permit>=0:
			var record: Dictionary=Authority.data(model).permits[permit]
			granted=L.f("yes, signed by %s at minute %d",[ui.worker_name(int(record.by)),int(record.minute)])
		lines.append("  "+L.f("%s (%s) · attendance: %s · competence: %s · authorisation: %s",[Authority.person_name(model,entry),role,
			L.t("yes") if row.attending else L.t("no"),L.t("yes") if row.competent else L.t("no"),granted]))
	ui.link(L.f("Machine: %s (change)",at),func():
		machine+=1
		ui.open())
	ui.link(L.f("Work: %s (change)",work_title),func():
		kind+=1
		ui.open())
	ui.link(L.f("Person: %s (change)",person_name),func():
		who+=1
		ui.open())
	var signers: Array=range(s.workers.size()).filter(func(i): return Safety.present(model,i) and not s.workers[i].has("departed") and not (person.type=="worker" and int(person.index)==i))
	var by: int=-1
	if signers.is_empty(): lines.append(L.t("No other employee is at work to sign. Wait until someone is on shift."))
	else:
		by=signers[signer%signers.size()]
		ui.link(L.f("Signer: %s (change)",ui.worker_name(by)),func():
			signer+=1
			ui.open())
	ui.link(L.f("Try to start work: %s",person_name),func():
		var row: Dictionary=Authority.check(model,person,machine,work)
		var answer: String=L.f("Work may start: %s is present, competent and authorised.",person_name) if row.allowed else L.t("Work blocked. ")+L.f(row.why,L.dynamic(row.subject))
		ui.say(answer,not row.allowed,[next_step(person,row,at)]))
	if Authority.permit_index(model,person,machine,work)<0:
		ui.link(L.f("Authorise %s for this work",person_name),func():
			var before: int=Authority.data(model).permits.size()
			var message: String=Authority.authorise(model,person,machine,work,by)
			ui.say(message,Authority.data(model).permits.size()==before))
	else:
		ui.link(L.f("Withdraw %s's authorisation",person_name),func():
			var before: int=Authority.data(model).permits.size()
			var message: String=Authority.revoke(model,person,machine,work,by)
			ui.say(message,Authority.data(model).permits.size()==before))
	for record in Authority.data(model).permits:
		if record.type!="worker" or not s.workers[int(record.index)].has("departed"): continue
		var gone: Dictionary={"type":"worker","index":int(record.index)}
		ui.link(L.f("Withdraw %s's authorisation (left the company)",ui.worker_name(int(record.index))),func():
			ui.say(Authority.revoke(model,gone,int(record.station),str(record.kind),by),false))
	if person.type=="contractor":
		var inside: bool=Authority.attending(model,person)
		ui.link(L.f("Sign %s out" if inside else "Sign %s in",person_name),func():
			ui.say(Authority.sign(model,int(person.index),not inside),false))
	lines.append("")
	lines.append(L.t("ADD A CONTRACTOR · type their name and company, and record what their company says they are competent to run."))
	ui.field(L.t("Contractor's name"),draft_name,func(text): draft_name=text)
	ui.field(L.t("Contractor's company"),draft_company,func(text): draft_company=text)
	var skills: Array=[]
	for station in s.stations:
		if int(station.kind) not in skills: skills.append(int(station.kind))
	var choice: int=draft_skill%(skills.size()+1)
	var vouched: Array=[] if choice==skills.size() else [skills[choice]]
	ui.link(L.f("Company vouches for: %s (change)",L.t("nothing on this floor") if vouched.is_empty() else L.t(model.TYPES[vouched[0]])),func():
		draft_skill+=1
		ui.open())
	ui.link(L.t("Add contractor"),func():
		var before: int=Authority.data(model).contractors.size()
		var message: String=Authority.add_contractor(model,draft_name,draft_company,vouched)
		var added: bool=Authority.data(model).contractors.size()>before
		if added:
			draft_name=""
			draft_company=""
			who=people.size()
		ui.say(message,not added))

## A refusal names the missing answer; this says what to do about it.
func next_step(person: Dictionary, row: Dictionary, at: String) -> String:
	var contractor: bool=person.type=="contractor"
	if row.allowed: return L.t("All three answers are yes. If anything looks dangerous once work has begun, stop.")
	if row.stopped: return L.t("What to do next: keep clear. Open Stop work or report a danger and see it through: the cause fixed, checked, and the restart authorised.")
	if not row.attending: return L.t("What to do next: sign them in when they arrive on site, then try again.") if contractor else L.t("What to do next: wait until they are on shift, or choose someone who is at work now.")
	if not row.competent: return L.f("What to do next: ask their company for someone who is competent on %s. A signature cannot replace competence.",at) if contractor else L.f("What to do next: choose someone with the skill for %s, or train this person first. A signature cannot replace competence.",at)
	return L.t("What to do next: ask another employee who is at work to sign an authorisation for this person, this machine and this work. Then try again.")
