extends RefCounted
## Departments and personal look for every worker: the rules the simulation and saves rely on.
## The procedural figure that draws them lives in game/render/crew_look.gd. Workers carry an optional `department`
## (workplace catalogue id) and `appearance` record; saves without them default from skills and name,
## so nothing is lost and nothing needs migrating.

const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const SKIN=["#F1C7A1","#E3AE86","#C68B63","#A06A47","#7A4B31","#F6D8C0"]
const HAIR=["#2A2420","#5A3A22","#8B5A2B","#C9A063","#B5651D","#7A7F85","#3B2618","#D8C08A"]
const HAIR_STYLES=8
const HEADWEAR=["none","hard_hat","hi_vis_hat","cap","welding_helmet","face_shield"]
const PPE=["gloves","ear_defenders","safety_glasses","welding_apron","hi_vis","lab_coat","esd_smock","overalls","tool_belt","lanyard"]
const APPEARANCE_KEYS=["skin","hair_style","hair_colour","headwear","glasses","ppe"]
const INK="#2F2A26"
const WELDING=5
const ELECTRICAL=7
## people.py palette per look (shirt, trousers, glove colour or "" for bare hands)
const DRESS={
	"fabrication":["#C9562B","#2F3B4C","#454A50"],
	"welding":["#C9562B","#2F3B4C","#6E4A2C"],
	"assembly":["#23877D","#3B4250",""],
	"esd":["#73C3B8","#2E333A",""],
	"quality":["#F3F4F1","#3B4250",""],
	"logistics":["#4C525A","#2E333A","#454A50"],
	"maintenance":["#2C4770","#2C4770","#454A50"],
	"office":["#7E8F55","#3E3A35",""]
}
## Extra departments that no production stage maps to; chosen explicitly with set_department.
const SUPPORT_ROLES={"logistics":"Logistics","maintenance":"Maintenance","office":"Office and leads"}


static func departments() -> Array:
	return Catalogue.data().get("departments",[])


static func department_row(id: String) -> Dictionary:
	for row in departments():
		if row.id==id: return row
	return {}


static func valid_department(value) -> bool:
	return value is String and not department_row(value).is_empty()


## Department from skills: the department holding most of the worker's stages; ties go to the first
## listed skill. Workers with no production skill work in logistics.
static func department_for_skills(skills: Array) -> String:
	var counts: Dictionary={}
	var order: Array=[]
	for skill in skills:
		var id: String=str(Catalogue.stage(int(skill)).get("department",""))
		if id.is_empty(): continue
		if not counts.has(id): order.append(id)
		counts[id]=int(counts.get(id,0))+1
	var best: String="logistics"
	var best_count: int=0
	for id in order:
		if int(counts[id])>best_count:
			best=id
			best_count=int(counts[id])
	return best


static func department(worker: Dictionary) -> String:
	var value=worker.get("department")
	return value if valid_department(value) else department_for_skills(worker.get("skills",[]))


static func department_name(worker: Dictionary) -> String:
	return str(department_row(department(worker)).get("name","Logistics"))


static func name_seed(name: String) -> int:
	var seed_hash: int=17
	for i in name.length():
		seed_hash=(seed_hash*31+name.unicode_at(i)*(i+1))%1000003
	return seed_hash


## Default PPE and headwear follow the department dress code and the worker's skills.
static func dress_code(id: String, skills: Array) -> Dictionary:
	match id:
		"fabrication":
			if WELDING in skills: return {"headwear":"welding_helmet","ppe":["gloves","welding_apron"]}
			return {"headwear":"none","ppe":["gloves","ear_defenders","safety_glasses"]}
		"assembly":
			return {"headwear":"none","ppe":["esd_smock"] if ELECTRICAL in skills else []}
		"quality": return {"headwear":"none","ppe":["lab_coat","safety_glasses"]}
		"logistics": return {"headwear":"hi_vis_hat","ppe":["hi_vis","gloves"]}
		"maintenance": return {"headwear":"cap","ppe":["overalls","tool_belt","gloves"]}
		"office": return {"headwear":"none","ppe":["lanyard"]}
	return {"headwear":"none","ppe":[]}


static func default_appearance(worker: Dictionary, id: String="") -> Dictionary:
	var seed_hash: int=name_seed(str(worker.get("name","")))
	var dress: Dictionary=dress_code(id if not id.is_empty() else department(worker),worker.get("skills",[]))
	return {"skin":seed_hash%SKIN.size(),"hair_style":(seed_hash/7)%HAIR_STYLES,"hair_colour":(seed_hash/61)%HAIR.size(),
		"headwear":dress.headwear,"glasses":(seed_hash/389)%4==0,"ppe":dress.ppe}


static func appearance(worker: Dictionary) -> Dictionary:
	var value=worker.get("appearance")
	return value if value is Dictionary and valid_appearance(value) else default_appearance(worker)


## Writes department and appearance on workers that lack them (new crews and hires).
static func ensure_worker(worker: Dictionary) -> void:
	if not valid_department(worker.get("department")): worker.department=department_for_skills(worker.get("skills",[]))
	if not worker.get("appearance") is Dictionary or not valid_appearance(worker.appearance):
		worker.appearance=default_appearance(worker,worker.department)


static func ensure(model) -> void:
	for worker in model.s.workers: ensure_worker(worker)


## Moves a worker to a department; the dress code (headwear and PPE) follows, personal look stays.
static func set_department(model, index: int, id: String) -> String:
	if index<0 or index>=model.s.workers.size(): return "Choose a worker."
	if not valid_department(id): return "Choose a department."
	var worker: Dictionary=model.s.workers[index]
	if worker.has("departed"): return "%s has left the company." % worker.name
	var look: Dictionary=appearance(worker).duplicate(true)
	var dress: Dictionary=dress_code(id,worker.get("skills",[]))
	look.headwear=dress.headwear
	look.ppe=dress.ppe
	worker.department=id
	worker.appearance=look
	var message: String="%s moved to %s." % [worker.name,department_row(id).name]
	model.log_event(message)
	return message


static func valid_appearance(record) -> bool:
	if not record is Dictionary: return false
	for key in record:
		if key not in APPEARANCE_KEYS: return false
	if not whole(record.get("skin"),0,SKIN.size()-1) or not whole(record.get("hair_style"),0,HAIR_STYLES-1) or not whole(record.get("hair_colour"),0,HAIR.size()-1): return false
	if record.get("headwear") not in HEADWEAR or not record.get("glasses") is bool: return false
	var ppe=record.get("ppe")
	if not ppe is Array or ppe.size()>PPE.size(): return false
	var seen: Dictionary={}
	for item in ppe:
		if not item is String or item not in PPE or seen.has(item): return false
		seen[item]=true
	return true


## save_validation hook. Both fields are optional so older saves stay valid.
static func valid(state: Dictionary) -> bool:
	for worker in state.get("workers",[]):
		if not worker is Dictionary: return false
		if worker.has("department") and not valid_department(worker.department): return false
		if worker.has("appearance") and not valid_appearance(worker.appearance): return false
	return true


static func whole(value, low: int, high: int) -> bool:
	return (value is int or value is float) and float(value)==floor(float(value)) and value>=low and value<=high


static func summary(worker: Dictionary) -> String:
	var row: Dictionary=department_row(department(worker))
	var look: Dictionary=appearance(worker)
	var gear: Array=look.ppe.map(func(item): return str(item).replace("_"," "))
	if look.headwear!="none": gear.push_front(str(look.headwear).replace("_"," "))
	return "Department · %s · %s\nPPE · %s" % [row.get("name","Logistics"),row.get("dress",""),", ".join(gear) if not gear.is_empty() else "none required"]
