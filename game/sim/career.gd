extends RefCounted
## #540: a career is a chain of the role days that exist, in one company. What a day measured, and how the player
## prepared a successor, changes how the later days open (Training/roles/career.json). A career is kept as
## {"now": job, "jobs": [{"id", "picks", "facts", "met"}], "help": {job: option}}; the last entry of `jobs` is the
## finished day of `now`, once there is one. No points, and no title that says anything about real work.

const RoleDay=preload("res://game/sim/role_day.gd")
const FILE="res://Training/roles/career.json"

static func data() -> Dictionary:
	return RoleDay._file(FILE)

static func begin() -> Dictionary:
	return {"now":str(data().start),"jobs":[],"help":{}}

## A stored career that does not fit the data any more counts as none.
static func valid(career) -> bool:
	if not (career is Dictionary) or not career.has_all(["now","jobs","help"]) or not (career.jobs is Array) or not (career.help is Dictionary): return false
	var known: Dictionary=data().jobs
	var before: Dictionary={}
	for job in career.jobs:
		if not (job is Dictionary) or not job.has_all(["id","picks","facts","met"]) or not (job.picks is Array) or not (job.facts is Dictionary) or not (job.met is Array): return false
		if not follows(before,job.id) or job.met.size()!=RoleDay.roles()[job.id].play_goals.size(): return false
		if not job.met.all(func(met): return met is bool) or not job.facts.values().all(func(value): return value is int or value is float): return false
		before=job
	for id in career.help:
		if not known.has(id) or not known[id].has("help") or not (career.help[id] is int) or career.help[id]<0 or career.help[id]>=known[id].help.options.size(): return false
	return (not before.is_empty() and career.now is String and career.now==before.id) or follows(before,career.now)

## Whether `id` is a job somebody may hold after this finished one; with none finished, only the first.
static func follows(before: Dictionary, id) -> bool:
	if before.is_empty(): return id is String and id==data().start
	return id is String and id in data().jobs[before.id].up+data().jobs[before.id].aside and ready(before)

static func ready(job: Dictionary) -> bool:
	return job.met.count(true)>=int(data().jobs[job.id].needs)

## The finished day of the job the player holds now, {} before it is played.
static func finished(career: Dictionary) -> Dictionary:
	return career.jobs[-1] if not career.jobs.is_empty() and career.jobs[-1].id==career.now else {}

static func finish(career: Dictionary, picks: Array, day: Dictionary) -> void:
	if not finished(career).is_empty(): career.jobs.pop_back()
	career.help.erase(career.now)
	career.jobs.append({"id":career.now,"picks":picks.duplicate(),"facts":day.counts.duplicate(),"met":day.goals.map(func(goal): return bool(goal.met))})

## The jobs open after this one: {"up": [...], "aside": [...]}, both empty until the day has shown enough.
static func open_jobs(career: Dictionary) -> Dictionary:
	var last: Dictionary=finished(career)
	if last.is_empty() or not ready(last): return {"up":[],"aside":[]}
	return {"up":data().jobs[career.now].up,"aside":data().jobs[career.now].aside}

## Whether the player still has to decide how to prepare a successor before moving.
static func owes_help(career: Dictionary) -> bool:
	return data().jobs[career.now].has("help") and not career.help.has(career.now)

static func move(career: Dictionary, id: String) -> bool:
	if finished(career).is_empty() or not follows(finished(career),id) or owes_help(career): return false
	career.now=id
	return true

## What earlier jobs left behind for this one, oldest first: [{"from", "text", "setup"}].
static func carried(career: Dictionary, id: String) -> Array:
	var found: Array=[]
	for job in career.jobs:
		if job.id==id: break
		for line in data().carry:
			if line.from!=job.id or id not in line.to: continue
			if line.has("help"):
				if int(career.help.get(job.id,-1))==int(line.help): found.append(line)
			elif RoleDay._in_range(line,int(job.facts.get(line.fact,0))): found.append(line)
	return found

static func setup(career: Dictionary, id: String) -> Dictionary:
	return carried(career,id).reduce(func(all,line): return RoleDay.with_carried(all,line.setup),{})
