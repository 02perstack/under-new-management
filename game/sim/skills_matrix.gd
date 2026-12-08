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

## Workers away at the current minute, from the existing calendar (leave, incidents, roster).
static func absent_now(model) -> Array:
	return model.s.workers.filter(func(worker): return not worker.has("departed") and not model.within_worker_calendar(worker)).map(func(worker): return str(worker.name))

static func from_model(model) -> Dictionary:
	var kinds: Array=model.workplace_stages()
	var workers: Array=model.s.workers
	return {"matrix":matrix(workers,kinds),"coverage":coverage(workers,kinds,absent_now(model)),"scenarios":absence_scenarios(workers,kinds),
		"suggestions":suggest_training(workers,kinds),"minimum":MIN_QUALIFIED}
