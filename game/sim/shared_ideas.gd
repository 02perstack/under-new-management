extends RefCounted
## #1756: the wrong idea behind the wrong answers of a class, how many learners share it, and one short activity for each.
## Hazard answers are linked to an idea in game/data/shared_ideas.json; a method lesson names its own ideas (misconceptions),
## and the learner record keeps which of them the first tries showed. Pure functions over LearnerRecord.data; no names go out.

const L=preload("res://game/ui/localization.gd")
const Module=preload("res://game/sim/method_module.gd")
const Results=preload("res://game/sim/hazard_results.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Text=preload("res://game/sim/module_text.gd")
const FILE="res://game/data/shared_ideas.json"
## One learner's slip is that learner's own business; an idea is shared from two learners on.
const SHARED=2
const MODULE_MINUTES=5

static func hazard_ideas() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(FILE)).ideas

## The ideas behind a learner's first try at each task of a method lesson, for the learner record.
static func of_book(module: Dictionary, book: Dictionary) -> Array:
	var out: Array=[]
	for found in Rubric.misconceptions(module,Rubric.first(book)): if not found.id in out: out.append(found.id)
	return out

## Every idea that at least SHARED learners showed, most shared first: {id, title, explain, minutes, steps, learners, asked, lesson, module, scenario}.
## `asked` counts the learners who met it: an answer in one of its hazard lessons, or that method lesson finished.
static func shared(records: Array) -> Array:
	var lang: String="es" if L.spanish() else "en"
	var ideas: Array=hazard_ideas()
	var asked:={} # key of an idea: {learner id: true}
	var held:={}
	for row in Results.rows(records):
		var said: String="%s:%s" % [row.lesson,row.answers[0].hazard.response]
		for idea in ideas:
			if not idea.answers.any(func(answer): return answer.get_slice(":",0)==row.lesson): continue
			asked.get_or_add(idea.id,{})[row.learner_id]=true
			if said in idea.answers: held.get_or_add(idea.id,{})[row.learner_id]=true
	var modules:={}
	for r in records:
		for a in r.attempts:
			if not a.has("lesson") or not a.lesson.has("ideas") or not a.lesson.id in Module.list(): continue
			modules.get_or_add(a.lesson.id,{})[str(r.learner_id)]=true
			for id in a.lesson.ideas: held.get_or_add(a.lesson.id+":"+id,{})[str(r.learner_id)]=true
	var out: Array=[]
	for idea in ideas:
		out.append({"id":idea.id,"title":Text.pick(idea.title,lang),"explain":Text.pick(idea.explain,lang),"minutes":int(idea.minutes),"steps":idea.activity[lang],
			"learners":held.get(idea.id,{}).size(),"asked":asked.get(idea.id,{}).size(),"lesson":L.t("Hazard lessons"),"module":"","scenario":""})
	for id in modules:
		var module: Dictionary=Module.load_file(Module.DIR+id+".json").module
		for idea in module.misconceptions: out.append(of_module(module,idea,held.get(id+":"+str(idea.id),{}).size(),modules[id].size(),lang))
	out=out.filter(func(row): return row.learners>=SHARED)
	out.sort_custom(func(x,y): return [-x.learners,x.asked,x.id]<[-y.learners,y.asked,y.id])
	return out

## The lesson already holds a task that was built to show the idea, so that task is the activity.
static func of_module(module: Dictionary, idea: Dictionary, learners: int, asked: int, lang: String) -> Dictionary:
	var built: Array=module.scenarios.filter(func(s): return str(s.id) in idea.exposed_by)
	var task: Dictionary=(built if not built.is_empty() else module.scenarios)[0]
	return {"id":str(module.id)+":"+str(idea.id),"title":Text.pick(idea.title,lang),"explain":Text.pick(idea.explain,lang),"minutes":MODULE_MINUTES,
		"steps":[L.t("Write the idea on the board. Everybody shows a thumb up or down, without talking."),
			L.f("In pairs, work the task \"%s\" once more and find the figure that decides it.",[Text.pick(task.title,lang)]),
			L.t("One pair that changed its mind explains why. Read the correction only then.")],
		"learners":learners,"asked":asked,"lesson":Module.plain_title(module,lang),"module":str(module.id),"scenario":str(task.id)}
