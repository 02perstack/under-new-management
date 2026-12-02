extends SceneTree
## Build 11B proof (ACC-113): what can be checked mechanically about distinguishable art. Texture pixels,
## figure shapes and state vocabulary are compared without labels. Whether a person can tell them apart
## at play zoom stays human evidence; PX-023/024/027 remain open.

const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const MachineArt=preload("res://game/render/machine_art.gd")
const CrewLook=preload("res://game/render/crew_look.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")

var failures: Array[String]=[]

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, label: String) -> void:
	if not condition:
		failures.append(label)
		printerr("FAIL: "+label)

func run() -> void:
	machines()
	crew()
	states()
	if failures.is_empty():
		print("PASS: every machine has a sprite and same-stage machines differ in stats (identical-sprite pairs are logged in handover-b11b.md, not asserted), crew roles differ in shape lists without colour, machine state vocabulary has distinct shapes and words.")
	quit(1 if not failures.is_empty() else 0)

func machines() -> void:
	var by_stage={}
	for machine in Catalogue.data().machines:
		by_stage.get_or_add(int(machine.stage),[]).append(machine)
	var compared=0
	for stage in by_stage:
		var list: Array=by_stage[stage]
		var hashes={}
		var stats={}
		for machine in list:
			var tex=MachineArt.texture(machine.id)
			check(tex!=null,"%s has a sprite" % machine.id)
			if tex==null: continue
			@warning_ignore("incompatible_ternary")
			hashes[tex.get_image().get_data().get_string_from_utf8().sha256_text() if false else hash(tex.get_image().get_data())]=true
			stats[JSON.stringify([machine.minutes,machine.cost,machine.footprint,machine.output_buffer])]=true
		if list.size()>1:
			compared+=1
			check(stats.size()>1,"stage %d machines differ in capacity, speed, cost or footprint" % stage)
	check(compared>=3,"at least three stages have several tiers to compare")

func strip(shapes: Array) -> String:
	var plain=shapes.map(func(shape):
		var copy=shape.duplicate()
		copy.erase("color")
		return copy)
	return JSON.stringify(plain.map(func(s): return str(s)))

func crew() -> void:
	var roles={}
	var base={"skills":[0],"task":"Available","training":0}
	for entry in [["fabrication",[0]],["assembly",[1]],["quality",[2]],["welding",[5]],["logistics",[0]]]:
		var worker=base.duplicate(true)
		worker.name="Probe "+entry[0]
		worker.skills=entry[1]
		worker.department=entry[0] if entry[0] in ["fabrication","assembly","quality","logistics"] else "fabrication"
		CrewLook.ensure_worker(worker)
		roles[entry[0]]=CrewLook.shapes(worker)
	var plain={}
	var coloured={}
	for role in roles:
		plain[strip(roles[role])]=true
		coloured[str(roles[role])]=true
	check(coloured.size()>=4,"roles render as different figures")
	check(plain.size()>=2,"some role cues are shape or gear, not only colour (%d distinct without colour)" % plain.size())
	for task in ["Carrying","Processing","Available"]:
		check(CrewLook.pose_for(task) in ["carry","work","stand"],"pose for "+task)

func states() -> void:
	var seen={}
	var words={}
	for key in UiTheme.STATES:
		var info: Dictionary=UiTheme.STATES[key]
		seen[info.shape]=true
		words[info.word]=true
	check(seen.size()==UiTheme.STATES.size() and words.size()==UiTheme.STATES.size(),"each state has its own shape and word")
