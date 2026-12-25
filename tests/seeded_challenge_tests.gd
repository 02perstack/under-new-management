extends SceneTree
const Challenge=preload("res://game/sim/seeded_challenge.gd")
const Model=preload("res://game/sim/simulation.gd")
const Save=preload("res://game/sim/save_validation.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")

func _initialize() -> void:
	if not preload("res://tests/test_case.gd").isolated_profile(self): return
	var path=Challenge.STORE
	var existed=FileAccess.file_exists(path)
	var prior=FileAccess.get_file_as_string(path) if existed else ""
	if existed: DirAccess.remove_absolute(path)
	for seed_value in [-1,2147483647,1.5,"12",null]:
		assert(Challenge.generate(seed_value).has("error"))
	assert(Challenge.generate(42)==Challenge.generate(42))
	assert(Challenge.generate(42)!=Challenge.generate(43))
	assert(not Challenge.generate(0).has("error") and not Challenge.generate(Challenge.MAX_SEED).has("error"))
	var daily: int=Challenge.daily_seed({"year":2026,"month":12,"day":6})
	assert(daily==20261206 and Challenge.valid_seed(daily) and Challenge.valid_seed(Challenge.daily_seed({"year":9999,"month":12,"day":31})),"A date gives a readable, valid seed")
	assert(daily!=Challenge.daily_seed({"year":2026,"month":12,"day":7}) and daily!=Challenge.daily_seed({"year":2026,"month":11,"day":6}),"Each date has its own seed")
	assert(Challenge.valid_seed(Challenge.daily_seed(Time.get_date_dict_from_system())),"Today's system date gives a valid seed")
	for seed_value in 32: assert(Challenge.start(seed_value).has("model"))
	var floors: Array=[42,43].map(func(value): return int(Challenge.start(value).model.s.get("factory_finish",0)))
	assert(floors[0]!=floors[1] and 0 not in floors,"G-163: a challenge does not look like the Casual floor or like the day before")
	var challenge=Challenge.start(42)
	assert(challenge.has("model"),str(challenge))
	var model=challenge.model
	assert(Challenge.record(model).has("error"))
	for minute in 25: model.tick()
	var restored=Model.new()
	restored.s=SaveValidation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	assert(Save.check_state(restored.s) and restored.validate_state())
	assert(restored.s.workplace.seeded_challenge==model.s.workplace.seeded_challenge)
	while not model.shift_ended():
		model.tick()
		restored.tick()
	assert(SaveValidation.normalize(model.s.duplicate(true))==SaveValidation.normalize(restored.s.duplicate(true)))
	var result=Challenge.record(restored)
	assert(result.has("result"),str(result))
	assert(result.result.completed==restored.s.completed and result.result.on_time==restored.on_time())
	assert(Challenge.rankings(42).size()==1 and Challenge.rankings(43).is_empty())
	assert(Challenge.record(restored).has("result") and Challenge.rankings(42).size()==1,"Identical outcomes de-duplicate")
	var other=Challenge.start(43).model
	while not other.shift_ended(): other.tick()
	assert(Challenge.record(other).has("result"))
	assert(Challenge.rankings(43).size()==1 and Challenge.rankings(42).size()==1)
	var full: Dictionary={}
	for index in Challenge.MAX_SEEDS: full["zz-placeholder:%d" % index]=[]
	assert(Challenge.persist(full).is_empty())
	assert(Challenge.record(restored).has("result"))
	var capped: Dictionary=Challenge.load_store()
	assert(capped.size()==Challenge.MAX_SEEDS and capped.has(Challenge.key(42)) and not capped.has("zz-placeholder:0") and capped.has("zz-placeholder:1"),"Rankings keep the most recent seeds and drop the oldest")
	assert(Challenge.record(other).has("result"))
	capped=Challenge.load_store()
	assert(capped.size()==Challenge.MAX_SEEDS and capped.has(Challenge.key(42)) and capped.has(Challenge.key(43)) and not capped.has("zz-placeholder:1"),"Play order survives a reload, so a recent seed is not dropped")
	var changed=restored.copy_model()
	changed.s.workplace.seeded_challenge.rules="other"
	assert(Challenge.record(changed).has("error"))
	changed=restored.copy_model()
	changed.s.jobs[0].price+=100
	assert(Challenge.record(changed).has("error"))
	var a={"on_time":3,"completed":3,"late":0,"cash":1,"travel":10,"id":"a"}
	var b={"on_time":2,"completed":3,"late":1,"cash":99999,"travel":1,"id":"b"}
	assert(Challenge.better(a,b) and not Challenge.better(b,a),"Promise performance precedes cash")
	assert(not Challenge.persist({},"user://missing-seed-ranking-directory/records.json").is_empty())
	assert(not Challenge.persist({},"user://../escaped-ranking.json").is_empty())
	assert(FileAccess.file_exists(path+".previous"),"Atomic replacement preserves prior primary")
	var primary=FileAccess.get_file_as_string(path)
	DirAccess.remove_absolute(path)
	assert(not Challenge.load_store().is_empty(),"Interrupted replacement can read preserved previous state")
	var primary_file=FileAccess.open(path,FileAccess.WRITE)
	primary_file.store_string(primary)
	primary_file.close()
	print("Seed 42 outcome: ",JSON.stringify(result.result))
	if existed:
		var file=FileAccess.open(path,FileAccess.WRITE)
		file.store_string(prior)
		file.close()
	else: DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(path+".previous")
	# G-162: the days in a row, over the end of a month; today does not break them before it is played.
	var days: Dictionary={}
	for day in [[2026,11,30],[2026,12,1],[2026,12,2],[2026,11,27]]: days[Challenge.key(Challenge.daily_seed({"year":day[0],"month":day[1],"day":day[2]}))]=[]
	assert(Challenge.persist(days).is_empty())
	assert(Challenge.daily_streak({"year":2026,"month":12,"day":2})==3 and Challenge.daily_streak({"year":2026,"month":12,"day":3})==3 and Challenge.daily_streak({"year":2026,"month":12,"day":4})==0)
	print("PASS: seeded generation reproducible and bounded, seed/rules identity survives save/reload, completed-model scores and local rankings de-duplicate and separate seeds; altered contracts rejected.")
	quit()
