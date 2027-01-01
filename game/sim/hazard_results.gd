extends RefCounted
## Trainer pack: what learners answered in the hazard lessons, as learner-record attempts, a report for a client and a
## spreadsheet; and the facilitator guide of one lesson. An answer has no score: it was defensible or it was not, and
## that is practice, never proof of competence. Pure functions over LearnerRecord.data and the lesson files.

const Figures=preload("res://game/sim/figure_labels.gd")
const L=preload("res://game/ui/localization.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const LegalBasis=preload("res://game/sim/safety_basis.gd")
const Module=preload("res://game/sim/method_module.gd")
const Reviews=preload("res://game/sim/review_register.gd")
const Observations=preload("res://game/sim/period_observations.gd")
const Report=preload("res://game/sim/experiment_report.gd")

const LIMITS="This report supports site training. It does not replace training on the site's own hazards and procedures. It does not certify anyone or prove competence."

## The Spanish text when Spanish is chosen and the lesson gives one, else the English.
static func text(entry: Dictionary, key: String):
	if L.spanish() and entry.get("es",{}) is Dictionary and entry.get("es",{}).has(key): return entry.es[key]
	return entry.get(key,"")

## Who reviewed the version of the lesson that this learner reads, or that nobody has.
static func status(entry: Dictionary) -> String:
	return Reviews.status("hazard/"+str(entry.get("id","")),entry,L.t(Module.label_for(entry).en))

## What a response is called beside its result. One that protects people today, until the lasting answer is in place, is not
## simply wrong ("today" in the lesson file).
static func judgement(response: Dictionary) -> String:
	return "A defensible response" if response.defensible else "Right for today, but not as the answer" if response.get("today",false) else "Not a defensible response"

const OUTCOME="An example of what can follow:"

## In words what no figure shows: what can happen to somebody, and what then stands still (T-080). "" for a defensible response.
static func outcome(response: Dictionary) -> String:
	return str(response.get("outcome",{}).get("es" if L.spanish() else "en",""))

## One answer as one attempt, and whether the learner then picked out what that answer costs. The words are kept with it, so an old answer still reads the same after a lesson changes.
static func attempt(entry: Dictionary, response: Dictionary, cost_named: bool=true) -> Dictionary:
	var now: String=Time.get_datetime_string_from_system()
	return {"attempt_id":Crypto.new().generate_random_bytes(8).hex_encode(),"scenario":"hazard/"+str(entry.id),"scenario_version":LegalBasis.version(entry),
		"started":now,"finished":now,"status":"completed","outcome_score":null,"process_score":null,"rubric_version":null,"hints_used":0,"reflection":"","achievements":[],
		"game_version":str(ProjectSettings.get_setting("application/config/version")),
		"hazard":{"lesson":str(entry.id),"title":str(entry.title),"response":str(response.id),"label":str(response.label),"defensible":bool(response.defensible),"cost_named":cost_named}}

static func who(record: Dictionary) -> String:
	return str(record.display_name) if not str(record.display_name).is_empty() else L.f("learner %s",str(record.learner_id).left(6))

## One row per learner and lesson, with that learner's answers oldest first. A file read twice counts once.
static func rows(records: Array) -> Array:
	var found:={}
	var seen:={}
	for record in records:
		for a in record.attempts:
			var key: String="%s|%s" % [record.learner_id,a.attempt_id]
			if not a.has("hazard") or seen.has(key): continue
			seen[key]=true
			found.get_or_add("%s|%s" % [record.learner_id,a.hazard.lesson],{"who":who(record),"learner_id":str(record.learner_id),"lesson":str(a.hazard.lesson),"answers":[]}).answers.append(a)
	var out: Array=found.values()
	for row in out: row.answers.sort_custom(func(x,y): return str(x.get("finished",""))<str(y.get("finished","")))
	out.sort_custom(func(x,y): return [x.who.to_lower(),x.learner_id,x.lesson]<[y.who.to_lower(),y.learner_id,y.lesson])
	return out

## Two of three responses are defensible, so an answer counts only when its cost was named too (T-082). Answers kept before
## that question existed count as they did.
static func counts(answer: Dictionary) -> bool:
	return answer.defensible and answer.get("cost_named",true)

static func verdict(answer: Dictionary) -> String:
	return L.t("Not defensible" if not answer.defensible else "Defensible" if counts(answer) else "Defensible, but its cost was not named")

## The lesson's and the answer's words today, in the chosen language; the words kept with the answer when they are gone.
static func words(a: Dictionary, cases: Array) -> Dictionary:
	for entry in cases:
		if str(entry.id)!=a.hazard.lesson: continue
		for response in entry.responses:
			if str(response.id)==a.hazard.response: return {"title":str(text(entry,"title")),"label":str(text(response,"label"))}
		return {"title":str(text(entry,"title")),"label":a.hazard.label}
	return {"title":a.hazard.title,"label":a.hazard.label}

## One row per lesson: how many learners, how many were defensible at first and in any answer, and the answer that was not
## defensible that most learners gave first, which is the one to talk about.
static func by_lesson(found: Array, cases: Array) -> Array:
	var lessons:={}
	for row in found:
		var lesson: Dictionary=lessons.get_or_add(row.lesson,{"title":words(row.answers[0],cases).title,"learners":0,"first":0,"any":0,"wrong":{}})
		lesson.learners+=1
		if counts(row.answers[0].hazard): lesson.first+=1
		elif not row.answers[0].hazard.defensible:
			var label: String=words(row.answers[0],cases).label
			lesson.wrong[label]=int(lesson.wrong.get(label,0))+1
		if row.answers.any(func(a): return counts(a.hazard)): lesson.any+=1
	var out: Array=lessons.values()
	for lesson in out:
		var labels: Array=lesson.wrong.keys()
		labels.sort_custom(func(x,y): return lesson.wrong[x]>lesson.wrong[y])
		lesson.talk="" if labels.is_empty() else str(labels[0])
	return out

## The report as text for the screen and as a printable page. brand: {} or {name, logo} with the logo as base64 PNG.
static func report(records: Array, cases: Array, client: String="", brand: Dictionary={}) -> Dictionary:
	var found: Array=rows(records)
	var title: String=L.t("Hazard training report")+("" if client.is_empty() else " · "+client)
	var intro: Array=[L.t(LIMITS)]
	for entry in cases: # each review status once, for the lessons that were answered
		var status: String=status(entry)
		if found.any(func(row): return row.lesson==str(entry.id)) and not intro.has(status): intro.append(status)
	if found.is_empty(): intro.append(L.t("No hazard lesson answers are recorded yet."))
	else:
		var learners:={}
		for row in found: learners[row.learner_id]=true
		intro.append(L.f("Learners: %d. Made on %s.",[learners.size(),Time.get_date_string_from_system()]))
	var lesson_heads: Array=["Lesson","Learners","Defensible at first","Defensible in any answer","First answer to talk about"].map(func(head): return L.t(head))
	var lesson_rows: Array=by_lesson(found,cases).map(func(lesson): return [lesson.title,lesson.learners,lesson.first,lesson.any,lesson.talk if not lesson.talk.is_empty() else "-"])
	var learner_heads: Array=["Learner","Lesson","Date","First answer","Result","Answers given"].map(func(head): return L.t(head))
	var learner_rows: Array=found.map(func(row):
		var first: Dictionary=row.answers[0]
		return [row.who,words(first,cases).title,str(first.get("finished","")).left(10),words(first,cases).label,verdict(first.hazard),row.answers.size()])
	var lines: Array=[title]
	if not brand.is_empty(): lines.append(str(brand.name))
	lines.append_array(intro)
	var body: Array=[]
	if not brand.is_empty(): body.append('<p><img alt="" style="max-height:60px" src="data:image/png;base64,%s"> <strong>%s</strong></p>' % [Report.escape(brand.logo),Report.escape(brand.name)])
	for line in intro: body.append("<p>%s</p>" % Report.escape(line))
	if not found.is_empty():
		lines.append("\n"+L.t("By lesson"))
		for row in lesson_rows: lines.append(L.f("%s: %d learners, %d defensible at first, %d in any answer. First answer to talk about: %s",row))
		lines.append("\n"+L.t("By learner"))
		for row in learner_rows: lines.append(L.f("%s · %s (%s): %s. %s. Answers given: %d",row))
		body.append("<h2>%s</h2>" % Report.escape(L.t("By lesson"))+LearnerRecord.table(lesson_heads,lesson_rows))
		body.append("<h2>%s</h2>" % Report.escape(L.t("By learner"))+LearnerRecord.table(learner_heads,learner_rows))
	return {"text":"\n".join(lines),"html":LearnerRecord.printable(title,body),"empty":found.is_empty()}

## Every answer on its own row. A name that a spreadsheet would run as a formula is kept as plain text.
static func csv(records: Array, cases: Array, client: String="") -> String:
	var out: Array=[]
	for row in rows(records):
		for index in row.answers.size():
			var a: Dictionary=row.answers[index]
			var said: Dictionary=words(a,cases)
			out.append([client,row.who,row.learner_id,said.title,index+1,a.get("finished",""),said.label,verdict(a.hazard),int(a.get("scenario_version",1))].map(func(cell):
				return "'"+cell if cell is String and not cell.is_empty() and cell[0] in ["=","+","-","@","\t","\r"] else cell))
	return Observations.csv_text(out,["Group","Learner","Learner id","Lesson","Answer number","Date","Answer","Result","Sources version"].map(func(head): return L.t(head)))

## The facilitator guide of one lesson, as markdown in the chosen language. It contains the answers.
static func guide(entry: Dictionary) -> String:
	var out: Array=["# "+str(text(entry,"title")),"**%s**" % status(entry),Reviews.place_line("hazard/"+str(entry.id),entry),L.t("Facilitator guide. It contains the answers, so do not hand it to learners.")]
	entry=Figures.marked(entry)
	var section:=func(title: String, lines: Array) -> void: out.append("\n## %s\n%s" % [L.t(title),"\n".join(lines)])
	var bullets:=func(lines: Array) -> Array: return lines.map(func(line): return "- "+str(line))
	section.call("Before the session",bullets.call(["Find the site's own procedure and rule for this hazard. They come before anything in this lesson.",
		"Ask the site for one recent example, without names.","Play the lesson yourself and read the sources below.",
		"This lesson teaches a management decision. It does not teach how to do the task safely."].map(func(line): return L.t(line))))
	section.call("Session plan",bullets.call(["Each learner reads the situation and answers alone. The first answer is the one the report counts.",
		"In pairs, learners explain their answer and name the evidence they used.","Show the result together and compare the cost and benefit of all three answers.",
		"Use the discussion questions, then the follow-up situation.","Each learner names one thing to check at their own site, and who they will ask."].map(func(line): return L.t(line))))
	section.call("Situation",[str(text(entry,"situation"))])
	section.call("Evidence",bullets.call(Array(text(entry,"evidence_trail"))))
	out.append("\n## "+L.t("Answers"))
	for response in entry.responses:
		out.append("\n### %s\n**%s**\n- %s: %s\n- %s: %s\n- %s" % [str(text(response,"label")),L.t(judgement(response)),
			L.t("Benefit"),str(text(response,"benefit")),L.t("Cost"),str(text(response,"cost")),str(text(response,"debrief"))]+("" if not response.has("outcome") else "\n- %s %s" % [L.t(OUTCOME),outcome(response)]))
	var tempting: Array=entry.responses.filter(func(response): return not response.defensible).map(func(response): return L.f("Why might a good manager still choose “%s”? What would have to change to stop that?",[str(text(response,"label"))]))
	section.call("Discussion questions",bullets.call(["Which piece of evidence mattered most, and which was easy to miss?","Who else should have been asked before deciding?"].map(func(line): return L.t(line))+tempting+
		[L.t("Where could this happen at your site, and what is different there?")]))
	var follow: Dictionary=entry.get("follow_up",{})
	if not follow.is_empty(): section.call("Follow-up",["**%s**" % str(text(follow,"title")),str(text(follow,"situation")),L.f("Listen for: %s",[str(text(follow,"principle"))])])
	section.call("Figures and rules",[Figures.legend(entry)])
	section.call("Sources (not legal advice)",entry.get("sources",[]).map(func(source): return "- %s · %s · [%s](%s) · %s\n  %s" % [L.t(str(source.get("jurisdiction",""))),L.t(str(source.get("type",""))),str(source.get("title","")),str(source.get("url","")),L.f("checked %s",str(source.get("checked",""))),str(source.get("claim",""))]))
	return "\n".join(out)+"\n"
