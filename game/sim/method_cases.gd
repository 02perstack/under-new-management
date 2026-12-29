extends RefCounted
## Method learner cases (#32 #232 #233 #234 #236 #237 #239 #245). The learner meets a real operating problem first and
## answers four assessed questions in order (prediction, evidence, trade-off, follow-up; 0-2 each, as in
## Training/Workshop.md). The method's name is shown only after a pass: every question answered, no zero, total at
## least PASS_TOTAL of 8, the same bar as improvement projects. A failed attempt may be retried; nothing is unlocked
## by luck. State is the optional section `method_cases`: {case id: {answers: [option index], tries: int}}.

const Hoshin=preload("res://game/sim/hoshin.gd")
const KEY="method_cases"
const FILE="res://Training/cases/method-cases.json"
const PASS_TOTAL=6
const QUESTIONS=4
const MAX_TRIES=99

static func cases() -> Dictionary:
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(FILE))
	var found: Dictionary={}
	if parsed is Dictionary:
		for id in parsed:
			if parsed[id] is Dictionary: found[id]=parsed[id]
	return found

static func answers(model, id: String) -> Array:
	return model.s.get(KEY,{}).get(id,{}).get("answers",[])

static func finished(model, id: String) -> bool:
	return answers(model,id).size()==QUESTIONS

## Records the option chosen for the next unanswered question. Returns "" or why it was refused.
static func answer(model, id: String, option: int) -> String:
	var data: Dictionary=cases()
	if not data.has(id): return "Choose one of the case files."
	var given: Array=answers(model,id)
	if given.size()>=QUESTIONS: return "This case is finished."
	if option<0 or option>=data[id].questions[given.size()].options.size(): return "Choose one of the listed answers."
	var book: Dictionary=model.s.get(KEY,{})
	if not book.has(id): book[id]={"answers":[],"tries":0}
	book[id].answers.append(option)
	model.s[KEY]=book
	# The strategy page exists only once its case is passed (#245): no shipped floor carries a hoshin block.
	if data[id].method=="hoshin" and passed(model,id) and not model.s.has(Hoshin.KEY): Hoshin.configure(model,{})
	return ""

## Answers kept outside the save (lesson_place.gd) come back into it; anything that does not fit this case is ignored.
static func resume(model, id: String, place: Dictionary) -> void:
	if place.has("book") and valid_state({KEY:{id:place.book}}): model.s.get_or_add(KEY,{})[id]=place.book

static func scores(model, id: String) -> Array:
	var out: Array=[]
	var given: Array=answers(model,id)
	var questions: Array=cases().get(id,{}).get("questions",[])
	for index in given.size(): out.append(int(questions[index].options[given[index]].score))
	return out

static func total(model, id: String) -> int:
	return scores(model,id).reduce(func(a,b): return a+b,0)

static func passed(model, id: String) -> bool:
	if not finished(model,id): return false
	var got: Array=scores(model,id)
	return got.all(func(s): return s>=1) and total(model,id)>=PASS_TOTAL

## The method's name, or "" until the case has been passed.
static func method_name(model, id: String) -> String:
	return str(cases()[id].method_name) if passed(model,id) else ""

## A failed attempt can be retried; a passed one is kept.
static func retry(model, id: String) -> String:
	if not finished(model,id) or passed(model,id): return "Only a finished, unpassed case can be retried."
	var entry: Dictionary=model.s[KEY][id]
	entry.answers=[]
	entry.tries=mini(MAX_TRIES,int(entry.tries)+1)
	return ""

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var book=state[KEY]
	if not book is Dictionary: return false
	var data: Dictionary=cases()
	for id in book:
		var entry=book[id]
		if not data.has(id) or not entry is Dictionary or entry.size()!=2: return false
		if not entry.get("tries") is int or entry.tries<0 or entry.tries>MAX_TRIES: return false
		if not entry.get("answers") is Array or entry.answers.size()>QUESTIONS: return false
		for index in entry.answers.size():
			var option=entry.answers[index]
			if not option is int or option<0 or option>=data[id].questions[index].options.size(): return false
	return true
