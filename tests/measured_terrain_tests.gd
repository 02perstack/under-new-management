extends SceneTree

const Model=preload("res://game/sim/simulation.gd")
const Terrain=preload("res://game/sim/planner_terrain.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Layout=preload("res://game/sim/scenario_layout.gd")
const Save=preload("res://game/sim/save_validation.gd")
var failures: Array=[]

func check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		printerr(message)

func ramp(rise: int=20) -> Dictionary:
	return {"name":"Dock approach","kind":"ramp","bounds":[4,0,1,10],"surface":"paved","direction":"east","rise_cm":rise}

func _initialize() -> void:
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	draft.site.tile_cm=100
	draft.site.terrain=[ramp()]
	var parsed=Scenario.parse(JSON.stringify(draft))
	check(not parsed.has("error"),"measured scenario parses: "+str(parsed.get("error","")))
	if parsed.has("error"):
		quit(1)
		return
	var model=parsed.model
	check(Terrain.grade(model.s.site,model.s.site.terrain[0])==20.0,"authored physical grade")
	var assessment=Terrain.assess(model,"h03",Vector2i(8,5),500,120)
	check(not assessment.ok and assessment.reason.contains("grade"),"high grade blocks actual vehicle route")
	check(Terrain.set_region(model.s.site,ramp(5),0).is_empty(),"edit ramp atomically")
	assessment=Terrain.assess(model,"h03",Vector2i(8,5),500,120)
	check(assessment.ok and not assessment.route.is_empty(),"low grade unlocks same route")
	var unchanged: Dictionary=model.s.duplicate(true)
	var invalid=ramp(60)
	check(not Terrain.set_region(model.s.site,invalid,0).is_empty() and model.s==unchanged,"reject invalid rise without modifying source")
	var yard={"name":"Gravel yard","kind":"yard","bounds":[4,0,1,10],"surface":"gravel"}
	check(Terrain.set_region(model.s.site,yard,0).is_empty(),"author gravel yard")
	check(not Terrain.assess(model,"h01",Vector2i(8,5),500,120).ok,"indoor pallet jack excluded from gravel")
	check(Terrain.assess(model,"h03",Vector2i(8,5),500,120).ok,"forklift uses gravel game-model route")
	var clone=model.copy_model()
	Terrain.remove_region(clone.s.site,0)
	check(model.s.site.terrain.size()==1 and not clone.s.site.has("terrain"),"Ghost terrain independence")
	var restored=Model.new()
	restored.s=Save.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Save.check_state(restored.s) and restored.validate_state() and restored.s.site.terrain==model.s.site.terrain,"save roundtrip retains geometry")
	var corrupt=restored.s.duplicate(true)
	corrupt.site.terrain[0].bounds=[4,0,100,10]
	check(not Save.check_state(corrupt),"malformed terrain rejected on load")
	corrupt=restored.s.duplicate(true)
	corrupt.site.erase("tile_cm")
	check(not Save.check_state(corrupt),"missing measurement rejected on load")
	var exported=Layout.export_layout(draft)
	check(not exported.has("error"),"layout exports terrain")
	var decoded=Layout.decode(exported.text)
	check(not decoded.has("error") and Save.normalize(decoded.layout.site.terrain)==Save.normalize(draft.site.terrain.duplicate(true)),"layout exchange roundtrip")
	var applied=Layout.apply_layout(JSON.parse_string(Scenario.template()),decoded.layout)
	check(not applied.has("error") and applied.model.s.site.terrain[0].rise_cm==20,"layout import parses terrain")
	var site=model.s.site.duplicate(true)
	check(not Terrain.set_region(site,yard).is_empty(),"overlap rejected")
	site.mask=[]
	for y in 10: site.mask.append("....#.......")
	check(Terrain.parse(site).has("error"),"terrain cannot overlay blocked floor")
	var north={"name":"Narrow ramp","kind":"ramp","surface":"paved","bounds":[3,1,1,4],"rise_cm":10,"direction":"north"}
	site={"width":12,"height":10,"tile_cm":100,"terrain":[north]}
	check(Terrain.step_reason(site,Terrain.tiles(site),model.Vehicles.row("h03"),Vector2i(3,0),Vector2i(3,1)).contains("narrower"),"physical ramp width constrains vehicle")
	check(Terrain.step_reason(site,Terrain.tiles(site),model.Vehicles.row("h00"),Vector2i(2,2),Vector2i(3,2)).contains("cross-slope"),"ramp cross-slope route blocked")
	var current: Dictionary=site.duplicate(true)
	site.height=3
	Terrain.crop(site)
	check(not site.has("terrain") and current.terrain.size()==1,"resize removes clipped region without distorting rise/run")
	# Actual assignment uses the same terrain gate as the planner assessment.
	var live=Model.new()
	live.s.site={"width":12,"height":10,"receiving":[0,5],"tile_cm":100,"terrain":[ramp()]}
	var config=live.Vehicles.configure(live,{"units":[{"type":"h03","cell":[3,5]}]})
	check(config.is_empty(),"configure actual vehicle")
	var rules=live.Vehicles.floor_rules(live)
	check(live.Vehicles.route(live,rules,live.Vehicles.row("h03"),Vector2i(3,5),Vector2i(8,5)).is_empty(),"live fleet routing enforces authored grade")
	Terrain.set_region(live.s.site,ramp(5),0)
	rules=live.Vehicles.floor_rules(live)
	check(not live.Vehicles.route(live,rules,live.Vehicles.row("h03"),Vector2i(3,5),Vector2i(8,5)).is_empty(),"live routing updates after geometry edit")
	if failures.is_empty(): print("PASS: measured terrain persists, validates and constrains live vehicle routes.")
	quit(0 if failures.is_empty() else 1)
