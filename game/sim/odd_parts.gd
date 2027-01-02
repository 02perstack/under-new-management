extends RefCounted
## #1700: a door that slams, a small budget and odd parts. An answer is judged by what it does: the pulls and drags of its parts are
## added up. Any set that meets the need works. Invented figures. Nothing is saved; an answer is shared as a short text.
const BUDGET=8
const NEEDED=3 # pull it takes to reach the latch
const MOST=2   # pull minus drag above this slams; below 1 the door stays where it is
const PARTS=[
	{"name":"Old bicycle inner tube","made":"Made to hold air in a tyre.","pull":3,"drag":0,"price":2},
	{"name":"Brick on a cord over a hook","made":"Made to build walls.","pull":2,"drag":0,"price":1},
	{"name":"Sock filled with washers","made":"Made to keep a foot warm.","pull":1,"drag":0,"price":1},
	{"name":"Bicycle pump with its outlet nearly shut","made":"Made to push air into a tyre.","pull":0,"drag":2,"price":4},
	{"name":"Carpet offcut that the door rubs over","made":"Made to cover a floor.","pull":0,"drag":1,"price":1},
	{"name":"Luggage bungee cord","made":"Made to hold a suitcase on a rack.","pull":5,"drag":0,"price":3},
	{"name":"New door spring from the catalogue","made":"Made to shut doors.","pull":5,"drag":0,"price":7},
	{"name":"Bent gas strut from a car boot","made":"Made to hold a boot lid up.","pull":2,"drag":3,"price":6},
]
const PREFIX="DOOR:"

## `picked` lists part numbers from 0, each part once. `fails` is empty when the answer works.
static func judge(picked: Array) -> Dictionary:
	var out: Dictionary={"pull":0,"drag":0,"price":0}
	for i in picked:
		for key in out: out[key]+=PARTS[i][key]
	var speed: int=out.pull-out.drag
	var fails: Array=[]
	if out.price>BUDGET: fails.append("dear")
	if out.pull<NEEDED: fails.append("short")
	if speed<1: fails.append("stuck")
	elif speed>MOST: fails.append("slam")
	return out.merged({"speed":speed,"fails":fails})

## The answer as a text to pass on: DOOR:1,5 with the part numbers as the page shows them.
static func code(picked: Array) -> String:
	var numbers: Array=picked.map(func(i): return i+1)
	numbers.sort()
	return PREFIX+",".join(numbers.map(func(n): return str(n)))

## A typed text is untrusted: the parts it names, or nothing when it is not exactly such a code.
static func read(text: String) -> Array:
	var clean: String=text.strip_edges().to_upper()
	if clean.length()>40 or not clean.begins_with(PREFIX): return []
	var picked: Array=[]
	for word in clean.trim_prefix(PREFIX).split(","):
		var n: String=word.strip_edges()
		if n.length()!=1 or not n.is_valid_int() or int(n)<1 or int(n)>PARTS.size() or (int(n)-1) in picked: return []
		picked.append(int(n)-1)
	picked.sort()
	return picked
