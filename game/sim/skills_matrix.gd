extends RefCounted
## Skills matrix (#119, ACC-320): stations-by-workers competency from the existing worker `skills`,
## single points of failure, the cover left when named workers are absent, and a training
## SUGGESTION. Read only: nothing here changes a worker; a suggestion is applied only by the player
## through the existing development goals (people.gd:start_development_goal).
## Competency is the recorded skill list only; people are individuals, nothing is inferred from names.

## Assumption: a process needs at least this many qualified people to survive one absence.
const MIN_QUALIFIED=2
## Assumption: a suggestion never takes a worker past this many processes (bounded capability).
const MAX_SKILLS=3

static func active(workers: Array) -> Array:
	return workers.filter(func(worker): return not worker.has("departed"))

static func qualified(workers: Array, kind: int) -> Array:
	return active(workers).filter(func(worker): return kind in worker.skills).map(func(worker): return str(worker.name))

static func matrix(workers: Array, kinds: Array) -> Dictionary:
	var crew: Array=active(workers)
	var cells: Dictionary={}
	for kind in kinds:
		cells[int(kind)]={}
		for worker in crew: cells[int(kind)][str(worker.name)]=int(kind) in worker.skills
	return {"kinds":kinds,"workers":crew.map(func(worker): return str(worker.name)),"cells":cells}

## One row per process. `absent` names workers who are away: present is who is left to cover.
static func coverage(workers: Array, kinds: Array, absent: Array=[], minimum: int=MIN_QUALIFIED) -> Array:
	var rows: Array=[]
	for kind in kinds:
		var names: Array=qualified(workers,int(kind))
		var here: Array=names.filter(func(name): return name not in absent)
		rows.append({"kind":int(kind),"qualified":names,"present":here,"single_point":names.size()<minimum,"uncovered":here.is_empty()})
	return rows

## Each worker away alone: which processes lose all cover.
static func absence_scenarios(workers: Array, kinds: Array, minimum: int=MIN_QUALIFIED) -> Array:
	var out: Array=[]
	for worker in active(workers):
		var gone: Array=[str(worker.name)]
		var lost: Array=coverage(workers,kinds,gone,minimum).filter(func(row): return row.uncovered).map(func(row): return row.kind)
		out.append({"absent":gone,"uncovered":lost})
	return out

## Suggestion only: for each process under the minimum, the people with the fewest processes who
## are not yet qualified, one new skill per person per plan, none past MAX_SKILLS.
static func suggest_training(workers: Array, kinds: Array, minimum: int=MIN_QUALIFIED) -> Array:
	var picked: Array=[]
	var out: Array=[]
	for row in coverage(workers,kinds,[],minimum):
		var need: int=minimum-row.qualified.size()
		if need<=0: continue
		var pool: Array=active(workers).filter(func(worker): return row.kind not in worker.skills and worker.skills.size()<MAX_SKILLS and str(worker.name) not in picked)
		pool.sort_custom(func(a,b): return a.skills.size()<b.skills.size())
		for worker in pool.slice(0,need):
			picked.append(str(worker.name))
			out.append({"kind":row.kind,"worker":str(worker.name),"reason":"only %d qualified (minimum %d)" % [row.qualified.size(),minimum]})
	return out

## #1288 (read only): who could succeed on each process, from practice evidence already recorded.
## Not yet qualified people only; readiness is "awaiting_sign_off" (practice complete), "in_practice"
## (practice running for this process) or "untrained". Departed workers are excluded.
const READINESS_ORDER=["awaiting_sign_off","in_practice","untrained"]

static func successors(workers: Array, kinds: Array) -> Array:
	var out: Array=[]
	for kind in kinds:
		var rows: Array=[]
		for worker in active(workers):
			if int(kind) in worker.skills: continue
			var practice=worker.get("practice",{})
			var readiness: String="untrained"
			if practice is Dictionary and int(practice.get("kind",-1))==int(kind):
				readiness="awaiting_sign_off" if int(practice.get("remaining",0))==0 else "in_practice"
			rows.append({"worker":str(worker.name),"readiness":readiness})
		rows.sort_custom(func(a,b): return READINESS_ORDER.find(a.readiness)<READINESS_ORDER.find(b.readiness))
		out.append({"kind":int(kind),"successors":rows})
	return out

## Workers away at the current minute, from the existing calendar (leave, incidents, roster).
## Assumption: overtime is paid at time and a half.
const OVERTIME_PAY=1.5
const People=preload("res://game/sim/people.gd")

## What could cover `kind` next shift, with cost and delay. Overtime only from the matrix's qualified
## people (restriction and onboarding judged for the TARGET shift); training and hiring add skill later.
static func staffing_options(model, kind: int, minutes: int=60) -> Array:
	var target: int=People.current_shift(model)+1
	var role: String="quality" if kind==2 else "operators"
	var out: Array=[]
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		if worker.has("departed") or kind not in worker.skills: continue
		var rule=worker.get("restricted_duties",{})
		if rule is Dictionary and not rule.is_empty() and int(rule.until_shift)>=target and role in rule.roles: continue
		if worker.has("onboarding") and int(worker.onboarding.until_shift)>=target: continue
		if minutes<1 or People.overtime_minutes(worker,target)+minutes>People.OVERTIME_LIMIT: continue
		out.append({"action":"overtime","worker":index,"name":str(worker.name),"minutes":minutes,"cost":ceili(minutes*model.worker_wage(worker)*OVERTIME_PAY),"delay_shifts":0})
	for index in model.s.workers.size():
		var worker: Dictionary=model.s.workers[index]
		if worker.has("departed") or kind in worker.skills: continue
		var gaps: Array=model.workplace_stages().filter(func(skill): return skill not in worker.skills)
		if not gaps.is_empty() and int(gaps[0])==kind and worker.skills.size()<MAX_SKILLS:
			out.append({"action":"train","worker":index,"name":str(worker.name),"minutes":30,"cost":300,"delay_shifts":0})
	var names: Array=model.s.workers.map(func(worker): return worker.name)
	var pool: Array=People.CANDIDATES.filter(func(person): return person.name not in names)
	if not pool.is_empty() and kind in pool[0].skills:
		out.append({"action":"hire","worker":-1,"name":str(pool[0].name),"minutes":0,"cost":People.HIRE_COST,"delay_shifts":People.ONBOARDING_SHIFTS})
	return out

## Do one listed option. Anything the matrix does not list is refused, so an unqualified person can never be staffed.
static func staff(model, kind: int, action: String, worker: int, minutes: int=60) -> String:
	var found: Array=staffing_options(model,kind,minutes).filter(func(option): return option.action==action and option.worker==worker)
	if found.is_empty(): return "Refused: the skills matrix lists nobody who can be staffed on %s that way." % model.TYPES[kind]
	var option: Dictionary=found[0]
	if model.s.cash<int(option.cost): return "Needs $%d in cash." % int(option.cost)
	match action:
		"overtime":
			var result: String=People.approve_overtime(model,worker,minutes,People.current_shift(model)+1)
			if result.contains(" approved"): model.spend(int(option.cost))
			return result
		"train": return model.train(worker)
	return People.hire(model)

static func absent_now(model) -> Array:
	return model.s.workers.filter(func(worker): return not worker.has("departed") and not model.within_worker_calendar(worker)).map(func(worker): return str(worker.name))

static func from_model(model) -> Dictionary:
	var kinds: Array=model.workplace_stages()
	var workers: Array=model.s.workers
	return {"matrix":matrix(workers,kinds),"coverage":coverage(workers,kinds,absent_now(model)),"scenarios":absence_scenarios(workers,kinds),
		"suggestions":suggest_training(workers,kinds),"successors":successors(workers,kinds),"minimum":MIN_QUALIFIED}
