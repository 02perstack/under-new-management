extends RefCounted
## #441 criteria 3-6: a two-question check for each programme stage, the closing challenge in a business the player has
## not run, and the closing account. State is business.chapters.checks: {id: {answers, first, tries, shift}}, where
## `first` is the first finished attempt (kept for the account) and `shift` is the shift of the latest finished one.
## A passed check covers a stage on paper only; it is never recorded as shown in the business.

const Units=preload("res://game/sim/units.gd")
const FILE="res://Training/cases/programme-checks.json"
const FINAL="final"
const MAX_TRIES=99
const STAGES=["order","plan","delegate","monitor","approve"]

static func sheet(id: String) -> Dictionary:
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return data.final if id==FINAL else data.checks.get(id,{})

static func entry(progress: Dictionary, id: String) -> Dictionary:
	return progress.get("checks",{}).get(id,{"answers":[],"first":[],"tries":0,"shift":0})

static func scores(id: String, answers: Array) -> Array:
	var questions: Array=sheet(id).questions
	return range(answers.size()).map(func(index): return int(questions[index].options[int(answers[index])].score))

static func finished(progress: Dictionary, id: String) -> bool:
	return entry(progress,id).answers.size()==sheet(id).questions.size()

## The case files' bar: every answer at least partly right and three quarters of the points.
static func passed(progress: Dictionary, id: String) -> bool:
	if not finished(progress,id): return false
	var got: Array=scores(id,entry(progress,id).answers)
	return got.all(func(score): return score>=1) and got.reduce(func(a,b): return a+b,0)*4>=got.size()*2*3

static func answer(progress: Dictionary, id: String, option: int, shift: int) -> String:
	var questions: Array=sheet(id).questions
	if finished(progress,id): return "This check is finished."
	var row: Dictionary=entry(progress,id)
	if option<0 or option>=questions[row.answers.size()].options.size(): return "Choose one of the listed answers."
	row.answers.append(option)
	if row.answers.size()==questions.size():
		if row.first.is_empty(): row.first=row.answers.duplicate()
		row.shift=shift
	progress.get_or_add("checks",{})[id]=row
	return ""

static func retry(progress: Dictionary, id: String) -> String:
	if not finished(progress,id) or passed(progress,id): return "Only a finished check that was not passed can be retried."
	var row: Dictionary=entry(progress,id)
	row.answers=[]
	row.tries=mini(MAX_TRIES,int(row.tries)+1)
	return ""

static func valid(checks, shift: int) -> bool:
	if not checks is Dictionary: return false
	for id in checks:
		var row=checks[id]
		if (id not in STAGES and id!=FINAL) or not row is Dictionary or row.size()!=4: return false
		var questions: Array=sheet(id).questions
		if not row.get("first") is Array or row.first.size() not in [0,questions.size()]: return false
		if not Units.whole(row.get("tries"),0,MAX_TRIES) or not Units.whole(row.get("shift"),0,shift): return false
		if not row.get("answers") is Array or row.answers.size()>questions.size(): return false
		# A finished attempt always leaves its first answers and its shift; a retry needs one before it.
		if (row.first.is_empty())!=(int(row.shift)==0): return false
		if row.first.is_empty() and (int(row.tries)>0 or row.answers.size()==questions.size()): return false
		for given in [row.answers,row.first]:
			for index in given.size():
				if not Units.whole(given[index],0,questions[index].options.size()-1): return false
	return true

## The closing account, from recorded answers and shifts only. `rows` is campaign_chapters.gd:programme(model).
## hard: first answers that missed something. handled: how each stage was shown. next: stages to practise.
static func account(progress: Dictionary, rows: Array) -> Dictionary:
	var hard: Array=[]
	for id in STAGES+[FINAL]:
		var first: Array=entry(progress,id).first
		var got: Array=scores(id,first)
		var questions: Array=sheet(id).questions
		for index in first.size():
			if got[index]<2: hard.append({"check":id,"stage":questions[index].get("stage",id),"prompt":questions[index].prompt})
	var weak: Array=[]
	var latest: Array=entry(progress,FINAL).answers
	var marks: Array=scores(FINAL,latest)
	for index in latest.size():
		if marks[index]<2: weak.append(sheet(FINAL).questions[index].stage)
	var handled: Array=[]
	var next: Array=[]
	for row in rows:
		var kind: String="business" if row.shown>0 else ("check" if row.skipped>0 else "none")
		handled.append({"stage":row.id,"title":row.title,"kind":kind,"shift":row.shown if row.shown>0 else row.skipped,"final":row.id not in weak and latest.size()==rows.size()})
		if row.id in weak: next.append({"stage":row.id,"title":row.title,"why":"final"})
		elif kind!="business": next.append({"stage":row.id,"title":row.title,"why":"business"})
	return {"hard":hard,"handled":handled,"next":next}
