extends RefCounted
## Curriculum catalogue (#146): existing scenarios tagged with a stable version, one primary track, the tracks they
## appear in and observable objectives. A case listed in several tracks is one case: identity and scores are keyed by
## scenario file and version, never copied per track. A scenario with no metadata is reported untagged, never guessed.
## Objectives are things visible in a run; the catalogue makes no competency claim.
const FILE="res://Training/curriculum-catalogue.json"

static func load_catalogue() -> Dictionary:
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return parsed if parsed is Dictionary else {}

## "" when consistent, else the first problem: unknown track, primary not among tracks, no objective, missing
## scenario file, duplicate scenario, prerequisite not in the catalogue or a prerequisite cycle.
static func problem(cat: Dictionary) -> String:
	var tracks: Array=cat.get("tracks",[])
	var by:={}
	for c in cat.get("cases",[]):
		var s: String=str(c.get("scenario",""))
		if by.has(s): return "duplicate case "+s
		by[s]=c
		if not FileAccess.file_exists("res://Training/"+s): return "no scenario file "+s
		if not c.get("version") is float and not c.get("version") is int: return s+": version missing"
		if not c.get("primary_track") in tracks or not c.get("primary_track") in c.get("tracks",[]): return s+": primary track not among its tracks"
		for t in c.tracks: if not t in tracks: return "%s: unknown track %s" % [s,t]
		if c.get("objectives",[]).is_empty(): return s+": no observable objective"
	for s in by:
		var seen:={}
		var stack: Array=[s]
		while not stack.is_empty():
			var cur: String=stack.pop_back()
			for p in by[cur].get("prerequisites",[]):
				if not by.has(p): return "%s: prerequisite %s not in the catalogue" % [cur,p]
				if p==s: return "prerequisite cycle at "+s
				if not seen.has(p):
					seen[p]=true
					stack.append(p)
	return ""

## The name a run of this scenario records, which is how learner records identify the case.
static func case_name(scenario: String) -> String:
	var parsed=JSON.parse_string(FileAccess.get_file_as_string("res://Training/"+scenario))
	return str(parsed.get("name",scenario)) if parsed is Dictionary else scenario

## Cases of a track in prerequisite order (stable by file name), each once.
static func track_cases(cat: Dictionary, track: String) -> Array:
	var in_track: Array=cat.get("cases",[]).filter(func(c): return track in c.tracks)
	in_track.sort_custom(func(a,b): return a.scenario<b.scenario)
	var out: Array=[]
	var done:={}
	var progress:=true
	while out.size()<in_track.size() and progress:
		progress=false
		for c in in_track:
			if done.has(c.scenario): continue
			if c.prerequisites.all(func(p): return done.has(p) or not in_track.any(func(x): return x.scenario==p)):
				out.append(c)
				done[c.scenario]=true
				progress=true
	return out

## Scenario files in Training/ that the catalogue does not tag.
static func untagged(cat: Dictionary, scenario_files: Array) -> Array:
	var tagged: Array=cat.get("cases",[]).map(func(c): return c.scenario)
	return scenario_files.filter(func(f): return not f in tagged)
