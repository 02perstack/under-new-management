extends RefCounted

const Scenario=preload("res://game/sim/scenario_io.gd")
const Save=preload("res://game/sim/save_validation.gd")
const RULES="seeded-fabrication-v1"
const STORE="user://seeded-challenge-rankings-v1.json"
const MAX_SEED=2147483646
const LIMIT=10
## Most recently played seeds kept: at LIMIT rows each this stays far below load_store()'s 1,000,000-character read limit.
const MAX_SEEDS=200

static func valid_seed(value) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value>=0 and value<=MAX_SEED and floor(float(value))==value

## #224: the dated challenge's seed comes from the date alone, so everyone playing on that date shares it (6 Dec 2026 -> 20261206).
static func daily_seed(date: Dictionary) -> int:
	return int(date.year)*10000+int(date.month)*100+int(date.day)

## G-162: the days in a row, up to and including `date`, with a finished daily challenge. Today does not break it before it is played.
static func daily_streak(date: Dictionary) -> int:
	var played: Dictionary={}
	for entry in load_store(): played[str(entry).get_slice(":",1)]=true
	var day: int=int(Time.get_unix_time_from_datetime_dict({"year":date.year,"month":date.month,"day":date.day}))
	if not played.has(str(daily_seed(date))): day-=86400
	var days: int=0
	while played.has(str(daily_seed(Time.get_date_dict_from_unix_time(day)))):
		days+=1
		day-=86400
	return days

static func draw(state: Array, bound: int) -> int:
	state[0]=(int(state[0])*48271)%2147483647
	return int(state[0])%bound

static func generate(seed_value) -> Dictionary:
	if not valid_seed(seed_value): return {"error":"Seed must be a whole number from 0 to %d." % MAX_SEED}
	var challenge_seed: int=int(seed_value)
	var scenario: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://Training/fabrication-shop.json"))
	var state: Array=[challenge_seed+1]
	var choices: Array=scenario.orders.duplicate(true)
	scenario.name="Seeded Fabrication %d" % challenge_seed
	scenario.run_minutes=300
	scenario.cash=6500+draw(state,11)*100
	scenario.wip_cap=3+draw(state,3)
	scenario.stock=[24+draw(state,9),0,0]
	scenario.orders=[]
	for index in 3:
		var order: Dictionary=choices[draw(state,choices.size())].duplicate(true)
		order.name="%s #%d" % [order.name,index+1]
		order.units=1+draw(state,4)
		order.due=100+index*45+draw(state,21)
		order.price=600+draw(state,16)*100
		scenario.orders.append(order)
	var parsed: Dictionary=Scenario.parse(JSON.stringify(scenario))
	if parsed.has("error"): return parsed
	return scenario

static func identity(seed_value) -> Dictionary:
	var scenario=generate(seed_value)
	if scenario.has("error"): return scenario
	return {"seed":int(seed_value),"rules":RULES,"scenario_sha256":JSON.stringify(scenario).sha256_text()}

static func start(seed_value) -> Dictionary:
	var scenario=generate(seed_value)
	if scenario.has("error"): return scenario
	var parsed=Scenario.parse(JSON.stringify(scenario))
	if parsed.has("error"): return parsed
	parsed.model.s.workplace.seeded_challenge=identity(seed_value)
	parsed.model.set_factory_finish(1+int(seed_value)%2) # G-163: colour only, so the ranking key stays; two days in a row differ
	parsed.scenario=scenario
	return parsed

static func key(seed_value) -> String:
	var value=identity(seed_value)
	if value.has("error"): return ""
	return "%s:%d:%s" % [RULES,int(seed_value),value.scenario_sha256]

static func load_store() -> Dictionary:
	for path in [STORE,STORE+".previous"]:
		if not FileAccess.file_exists(path): continue
		var text=FileAccess.get_file_as_string(path)
		if text.length()>1000000: continue
		var value=JSON.parse_string(text)
		if value is Dictionary: return value
	return {}

static func persist(store: Dictionary,path: String=STORE) -> String:
	var user_root=ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")+"/"
	var destination=ProjectSettings.globalize_path(path).simplify_path()
	if not path.begins_with("user://") or not destination.begins_with(user_root) or not DirAccess.dir_exists_absolute(destination.get_base_dir()) or DirAccess.dir_exists_absolute(destination):
		return "Local challenge ranking destination is unavailable."
	var pending=destination+".pending"
	var previous=destination+".previous"
	var file=FileAccess.open(pending,FileAccess.WRITE)
	if file==null: return "Local challenge rankings could not be staged."
	# Unsorted keys keep play order across a reload, which the MAX_SEEDS trim in record() relies on.
	file.store_string(JSON.stringify(store,"",false))
	file.flush()
	var error=file.get_error()
	file.close()
	if error!=OK:
		DirAccess.remove_absolute(pending)
		return "Local challenge ranking write failed."
	var had_previous=FileAccess.file_exists(destination)
	if had_previous:
		if FileAccess.file_exists(previous): DirAccess.remove_absolute(previous)
		if DirAccess.rename_absolute(destination,previous)!=OK:
			DirAccess.remove_absolute(pending)
			return "Previous challenge rankings could not be preserved."
	if DirAccess.rename_absolute(pending,destination)!=OK:
		if had_previous: DirAccess.rename_absolute(previous,destination)
		return "Challenge rankings could not be committed."
	return ""

static func valid_row(row) -> bool:
	if not row is Dictionary or not row.get("id") is String or row.id.length()!=64: return false
	for field in ["on_time","completed","late","cash","travel","minute"]:
		if not (row.get(field) is int or row.get(field) is float) or not is_finite(float(row[field])): return false
	return row.on_time>=0 and row.completed>=row.on_time and row.completed<=3 and row.late>=0 and row.travel>=0 and row.minute==300

static func better(a: Dictionary,b: Dictionary) -> bool:
	for field in ["on_time","completed"]:
		if a[field]!=b[field]: return a[field]>b[field]
	if a.late!=b.late: return a.late<b.late
	if a.cash!=b.cash: return a.cash>b.cash
	if a.travel!=b.travel: return a.travel<b.travel
	return a.id<b.id

static func rankings(seed_value) -> Array:
	var challenge_key=key(seed_value)
	if challenge_key.is_empty(): return []
	var store=load_store()
	var rows: Array=[]
	if store.get(challenge_key) is Array:
		for row in store[challenge_key]:
			if valid_row(row): rows.append(row)
	rows.sort_custom(better)
	return rows.slice(0,LIMIT)

static func record(model) -> Dictionary:
	if model==null or not model.s is Dictionary: return {"error":"No challenge model."}
	var metadata=model.s.get("workplace",{}).get("seeded_challenge",{})
	if not metadata is Dictionary or not valid_seed(metadata.get("seed")): return {"error":"No valid seeded challenge identity."}
	var expected=identity(metadata.seed)
	if metadata!=expected: return {"error":"Challenge rules or scenario identity changed."}
	if model.s.minute!=300 or not model.shift_ended() or not model.validate_state() or not Save.check_state(model.s):
		return {"error":"Finish a valid challenge before recording its result."}
	var opening=start(metadata.seed).model
	if model.s.jobs.size()!=opening.s.jobs.size(): return {"error":"Challenge order set changed."}
	for index in opening.s.jobs.size():
		for field in ["name","units","due","price","route"]:
			if model.s.jobs[index].get(field)!=opening.s.jobs[index].get(field): return {"error":"Challenge order contract changed."}
	var row={"on_time":model.on_time(),"completed":model.s.completed,"late":model.s.late,
		"cash":model.s.cash,"travel":model.s.travel,"minute":model.s.minute}
	row.id=JSON.stringify(row).sha256_text()
	if not valid_row(row): return {"error":"Invalid challenge outcome."}
	var rows=rankings(metadata.seed)
	if not rows.any(func(existing): return existing.id==row.id): rows.append(row)
	rows.sort_custom(better)
	rows=rows.slice(0,LIMIT)
	var store=load_store()
	# Re-insert so a replayed seed counts as recent; the oldest seeds go first.
	store.erase(key(metadata.seed))
	store[key(metadata.seed)]=rows
	while store.size()>MAX_SEEDS: store.erase(store.keys()[0])
	var error=persist(store)
	if not error.is_empty(): return {"error":error}
	return {"result":row,"rankings":rows,"seed":metadata.seed,"rules":RULES,"local_only":true}
