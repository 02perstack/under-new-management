extends "res://tests/test_case.gd"
## #445: authorised work. Attendance, competence and authorisation stay separate for employees and
## contractors; work missing any of them is blocked with the reason; the record survives save and load.
const Model=preload("res://game/sim/simulation.gd")
const Authority=preload("res://game/sim/safety_authority.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	var m=Model.new()
	m.start_business(1)
	var station: int=0
	var kind: int=int(m.s.stations[station].kind)
	var skilled: int=-1
	var unskilled: int=-1
	for index in m.s.workers.size():
		if Model.qualified_for(m.s.workers[index],kind): skilled=index if skilled<0 else skilled
		else: unskilled=index if unskilled<0 else unskilled
	check(skilled>=0,"a worker holds the machine's process skill")
	if unskilled<0:
		unskilled=m.s.workers.size()-1 if skilled==0 else 0
		m.s.workers[unskilled].skills=[]
	var signer: int=[0,1,2].filter(func(i): return i!=skilled and i<m.s.workers.size())[0]
	var worker: Dictionary={"type":"worker","index":skilled}
	var row: Dictionary=Authority.check(m,worker,station,"hot_work")
	check(row.has("attending") and row.has("competent") and row.has("authorised"),"three answers shown separately")
	check(row.competent and not row.authorised and not row.allowed and row.reason.contains("not authorised"),"competent is not the same as authorised")
	var snapshot: String=JSON.stringify(m.s)
	check(Authority.start_work(m,worker,station,"hot_work").begins_with("Work blocked") and JSON.stringify(m.s)==snapshot,"unauthorised work is blocked with a reason and changes nothing")
	check(Authority.authorise(m,{"type":"worker","index":unskilled},station,"hot_work",signer).contains("no recorded competence"),"competence comes before authorisation")
	check(Authority.authorise(m,worker,station,"hot_work",skilled).contains("Another employee"),"nobody signs their own authorisation")
	check(Authority.authorise(m,worker,station,"hot_work",signer).contains("is authorised"),"a colleague authorises the competent worker")
	check(Authority.start_work(m,worker,station,"hot_work").begins_with("Work may start"),"present, competent and authorised work may start")
	check(not Authority.check(m,worker,station,"stored_energy").authorised,"authorisation is per work kind")
	# Contractors: same three answers; on site is their attendance.
	check(Authority.add_contractor(m,"Ola","Brightline Electrical",[kind]).contains("added"),"contractor added")
	var c: Dictionary={"type":"contractor","index":0}
	check(Authority.check(m,c,station,"hot_work").reason.contains("not signed in"),"a contractor not signed in is blocked for attendance")
	Authority.sign(m,0,true)
	check(Authority.check(m,c,station,"hot_work").reason.contains("not authorised"),"signed in and competent, still not authorised")
	check(Authority.authorise(m,c,station,"hot_work",signer).contains("is authorised") and Authority.check(m,c,station,"hot_work").allowed,"contractor authorised and allowed")
	var names: Array=Authority.board(m,station,"hot_work").map(func(r): return r.type)
	check(names.has("worker") and names.has("contractor"),"the board lists employees and contractors")
	check(Authority.revoke(m,c,station,"hot_work").contains("withdrawn") and not Authority.check(m,c,station,"hot_work").allowed,"withdrawn authorisation blocks again")
	# Save and load.
	check(Authority.valid_state(m.s) and Model.valid_systems(m.s),"state valid and registered")
	var copy=Model.new()
	copy.s=JSON.parse_string(JSON.stringify(m.s))
	check(Authority.valid_state(copy.s) and Authority.check(copy,worker,station,"hot_work").authorised,"authorisation survives save and load")
	copy.s[Authority.KEY].permits[0].kind="anything"
	check(not Authority.valid_state(copy.s) and not Model.valid_systems(copy.s),"corrupt authorisation rejected on load")
	var source: String=FileAccess.get_file_as_string("res://game/sim/safety_authority.gd")
	for banned in ["randf","randi","RandomNumberGenerator","shuffle"]: check(not source.contains(banned),"no random source: "+banned)
	for text in english(source): check(L.TABLES.any(func(t): return t.has(text)),"Spanish: "+text)
	if failures.is_empty(): print("Safety authority: %d checks, 0 failures." % checks)
	quit(1 if not failures.is_empty() else 0)

## Player-visible sentences in a source: double-quoted literals that start with a capital and hold a space.
static func english(source: String) -> Array:
	var found: Array=[]
	var re:=RegEx.create_from_string("\"([A-Z%][^\"]* [^\"]*)\"")
	for hit in re.search_all(source):
		var text: String=hit.get_string(1)
		if not text.begins_with("res://") and text not in found: found.append(text)
	return found
