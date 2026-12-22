extends SceneTree

const Packs=preload("res://game/sim/content_pack.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Campaign=preload("res://game/sim/player_campaign.gd")

func fixture(id: String="workshop-pack") -> Dictionary:
	return {"format":Packs.FORMAT,"version":1,"id":id,"name":"Workshop pack","scenarios":[
		{"id":"first-case","name":"First case","scenario":JSON.parse_string(Scenario.template())}]}

func _initialize() -> void:
	if not preload("res://tests/test_case.gd").isolated_profile(self): return
	var saved: PackedByteArray=[]
	var existed: bool=FileAccess.file_exists(Packs.STORAGE_PATH)
	if existed: saved=FileAccess.get_file_as_bytes(Packs.STORAGE_PATH)
	DirAccess.remove_absolute(Packs.STORAGE_PATH)
	assert(Packs.load_installed()=={"packs":[],"errors":[]})
	var pack: Dictionary=fixture()
	assert(Packs.parse(JSON.stringify(pack)).has("pack"))
	assert(Packs.parse("{" ).has("error"))
	assert(Packs.parse(" ".repeat(Packs.MAX_BYTES+1)).has("error"))
	var invalid: Dictionary=pack.duplicate(true)
	invalid.version=2
	assert(Packs.parse(JSON.stringify(invalid)).has("error"))
	for id in ["../escape","nested/path","res://script","UPPER","-bad","bad-","x\\y",""]:
		invalid=fixture(id)
		assert(Packs.parse(JSON.stringify(invalid)).has("error"))
	invalid=pack.duplicate(true)
	invalid.scenarios.append(invalid.scenarios[0].duplicate(true))
	assert(Packs.parse(JSON.stringify(invalid)).has("error"))
	invalid=pack.duplicate(true)
	invalid.scenarios=[]
	assert(Packs.parse(JSON.stringify(invalid)).has("error"))
	invalid=pack.duplicate(true)
	for i in 16:
		var entry: Dictionary=pack.scenarios[0].duplicate(true)
		entry.id="case-%d" % i
		invalid.scenarios.append(entry)
	assert(Packs.parse(JSON.stringify(invalid)).has("error"))
	invalid=pack.duplicate(true)
	invalid.scenarios[0].scenario.cash=-1
	assert(Packs.parse(JSON.stringify(invalid)).has("error"))
	for key in ["script","resource","path","command"]:
		invalid=pack.duplicate(true)
		invalid.scenarios[0].scenario[key]="res://game/main.gd"
		assert(Packs.parse(JSON.stringify(invalid)).has("error"))
	invalid=pack.duplicate(true)
	invalid.scenarios[0].scenario.name="res://game/main.gd"
	assert(Packs.parse(JSON.stringify(invalid)).has("error"))
	invalid=pack.duplicate(true)
	invalid.script="test.gd"
	assert(Packs.parse(JSON.stringify(invalid)).has("error"))
	assert(Packs.install(JSON.stringify(pack)).get("installed",false))
	assert(Packs.load_installed().packs.size()==1)
	var original: String=FileAccess.get_file_as_string(Packs.STORAGE_PATH)
	assert(Packs.install(JSON.stringify(invalid)).has("error"))
	assert(FileAccess.get_file_as_string(Packs.STORAGE_PATH)==original)
	pack.name="Updated pack"
	pack.scenarios[0].scenario.name="Updated case"
	assert(Packs.install(JSON.stringify(pack)).get("installed",false))
	assert(Packs.load_installed().packs.size()==1 and Packs.load_installed().packs[0].name=="Updated pack")
	var entries: Array[Dictionary]=Packs.scenarios()
	assert(entries.size()==1 and entries[0].scenario.name=="Updated case")
	entries[0].scenario.cash=0
	assert(Packs.scenarios()[0].scenario.cash==12000)
	var run: Dictionary=Scenario.parse(JSON.stringify(Packs.scenarios()[0].scenario))
	assert(run.has("model"))
	for minute in 220: run.model.tick()
	assert(run.model.validate_state() and run.model.s.completed>0)
	for i in 15: assert(Packs.install(JSON.stringify(fixture("pack-%d" % i))).get("installed",false))
	assert(Packs.load_installed().packs.size()==16)
	original=FileAccess.get_file_as_string(Packs.STORAGE_PATH)
	assert(Packs.install(JSON.stringify(fixture("one-too-many"))).has("error"))
	assert(FileAccess.get_file_as_string(Packs.STORAGE_PATH)==original)
	DirAccess.make_dir_absolute(Packs.STORAGE_PATH+".pending")
	assert(Packs.install(JSON.stringify(pack)).has("error"))
	assert(Packs.remove("pack-3").contains("Previous library retained"))
	assert(FileAccess.get_file_as_string(Packs.STORAGE_PATH)==original,"A pending-file write failure must retain the existing library.")
	DirAccess.remove_absolute(Packs.STORAGE_PATH+".pending")
	# ACC-4042 (#207): removing takes out that pack only; the text saved from the library installs again unchanged.
	assert(Packs.remove("no-such-pack")=="That pack is not in the library.")
	assert(FileAccess.get_file_as_string(Packs.STORAGE_PATH)==original)
	var shared: String=JSON.stringify(Packs.load_installed().packs.filter(func(row): return row.id=="pack-3")[0])
	assert(Packs.remove("pack-3").is_empty())
	assert(Packs.load_installed().errors.is_empty() and Packs.load_installed().packs.size()==15 and not Packs.load_installed().packs.any(func(row): return row.id=="pack-3"))
	assert(Packs.install(shared).get("installed",false))
	assert(JSON.stringify(Packs.load_installed().packs.back())==shared)
	var corrupt_library: Dictionary={"version":1,"packs":[pack,pack]}
	var file=FileAccess.open(Packs.STORAGE_PATH,FileAccess.WRITE)
	file.store_string(JSON.stringify(corrupt_library)); file.close()
	assert(not Packs.load_installed().errors.is_empty())
	assert(Packs.install(JSON.stringify(pack)).has("error"))
	file=FileAccess.open(Packs.STORAGE_PATH,FileAccess.WRITE)
	file.store_string("damaged"); file.close()
	assert(not Packs.load_installed().errors.is_empty())
	assert(Packs.install(JSON.stringify(pack)).has("error"))
	assert(Packs.remove("pack-1").contains("kept unchanged"))
	assert(FileAccess.get_file_as_string(Packs.STORAGE_PATH)=="damaged")
	campaigns()
	DirAccess.remove_absolute(Packs.STORAGE_PATH)
	DirAccess.make_dir_absolute(Packs.STORAGE_PATH+".pending")
	assert(Packs.install(JSON.stringify(pack)).has("error"))
	assert(not FileAccess.file_exists(Packs.STORAGE_PATH))
	DirAccess.remove_absolute(Packs.STORAGE_PATH+".pending")
	if existed:
		file=FileAccess.open(Packs.STORAGE_PATH,FileAccess.WRITE)
		file.store_buffer(saved); file.close()
	print("PASS: strict data-only content packs, schema/version/bounds, unique safe IDs, scenario validation, prior-preserving install/update/remove, save to a file and back, reload, library limit, write failure and runnable case.")
	quit()

## ACC-4300 (#207): version 2 adds a campaign. Version 1 packs and libraries read as before, and a campaign that names a
## scenario the pack does not hold is refused with a reason and leaves the library as it was.
func campaigns() -> void:
	DirAccess.remove_absolute(Packs.STORAGE_PATH)
	var old: String=JSON.stringify(fixture("old-pack"))
	var file=FileAccess.open(Packs.STORAGE_PATH,FileAccess.WRITE)
	file.store_string('{"version":1,"packs":[%s]}' % old); file.close()
	assert(Packs.load_installed().errors.is_empty() and Packs.load_installed().packs[0].id=="old-pack","A library written before campaigns still loads.")
	var scenario: Dictionary=JSON.parse_string(Scenario.template())
	var entries: Array=[{"name":"One","scenario":scenario},{"name":"Two","scenario":scenario}]
	var pack: Dictionary=Campaign.make("My first campaign!",entries,[])
	assert(pack.id=="my-first-campaign" and pack.version==2)
	assert(Campaign.make("My first campaign!",entries,["my-first-campaign"]).id=="my-first-campaign-2" and Campaign.make("¿?",entries,[]).id=="campaign")
	assert(Packs.install(JSON.stringify(pack)).get("installed",false))
	assert(Packs.load_installed().packs.size()==2 and Packs.scenarios().size()==3)
	assert(Campaign.stages(Packs.load_installed().packs[1]).map(func(entry): return entry.name)==["One","Two"])
	var kept: String=FileAccess.get_file_as_string(Packs.STORAGE_PATH)
	var id: String=pack.scenarios[0].id
	for bad in [{"stages":[id,"gone"]},{"stages":[id]},{"stages":[]},{"stages":[id,3]},{"stages":[id,id],"script":"x"},{},[],"scenario-1",null,{"stages":range(17).map(func(_i): return id)}]:
		var broken: Dictionary=pack.duplicate(true)
		broken.campaign=bad
		assert(Packs.install(JSON.stringify(broken)).has("error"),str(bad))
	var missing: Dictionary=pack.duplicate(true)
	missing.scenarios.pop_back()
	assert(Packs.install(JSON.stringify(missing)).error=="Campaign scenario 2 is not in this pack.")
	for version in [1,3,2.5,"2",null]:
		var wrong: Dictionary=pack.duplicate(true)
		wrong.version=version
		assert(Packs.install(JSON.stringify(wrong)).has("error"),str(version))
	assert(FileAccess.get_file_as_string(Packs.STORAGE_PATH)==kept,"A refused campaign keeps the previous library.")
