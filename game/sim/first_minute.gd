extends RefCounted
## #1721: the first minute of an emergency, as a drill. A smoke alarm sounds on the player's own floor, with the people who
## are there now. The leader has SECONDS and WORDS, and every sentence costs both. What each person hears, from whom and when
## they leave follows only from where they stand and what was said, so the same drill always gives the same replay.
## A drill moves no work, money or morale. The texts are drafts in game/data/emergency_rehearsal.json. The paces, the reach of
## a voice and the hesitations are assumptions of the exercise and the page says so.

const Units=preload("res://game/sim/units.gd")
const Authority=preload("res://game/sim/safety_authority.gd")
const PATH="res://game/data/emergency_rehearsal.json"

const KEY="emergency_rehearsal"
const SECONDS=60
const WORDS=40
const LISTEN="listen"
const LISTEN_SECONDS=5
const EAR=6 # tiles a voice carries over the alarm
const PASS_ON=4 # seconds until somebody has passed it on
const DIAL=10
const OWN={"crew_busy":30,"crew_free":20,"crew_break":20} # second at which people leave without any word
const KINDS=["crew_busy","crew_free","crew_break","contractor"]
const MAX_PEOPLE=60
const MAX_ROWS=24
const CONTRACTOR="Ines Ward"
# #1733: the same alarm at another hour, and one detail that is different. Empty or "now" and "none" is the plain drill.
const HOURS=["now","break","night"]
const DETAILS=["none","door","loud","phone"]
const LOUD_EAR=4 # a machine that was not switched off
const LOOK_FOR_PHONE=10
const TIRED=3 # seconds more until somebody sets off at the end of a night shift
const TIRED_OWN=10
const PARTS={"minute":"minute","count":"count","restart":"back"} # the texts of each kind of row
const STEPS=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP] # the bits of simulation.gd:tile_exits
const IN_SMOKE=1000000 # one tile in the smoke weighs more than any way round it
const NO_WAY="No drill is held here yet: smoke at any machine would shut somebody in, so this floor has no clear way out. That is a fault of the floor, not of the person who leads. Put it right first: move a machine away from the way to the door, or plan a second way out."
const PHONE=["what","where","who","allout","vague"]

static var book: Dictionary={}

static func texts() -> Dictionary:
	if book.is_empty(): book=JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return book

static func data(model) -> Dictionary:
	if not model.s.has(KEY): model.s[KEY]={"made":0,"rows":[]}
	return model.s[KEY]

## Inside the building now. A break or changing clothes is not being away; leave, sickness, another shift and having left the company are.
static func on_site(model, worker: Dictionary) -> bool:
	var one: Dictionary=worker.duplicate()
	for rest in ["weekly_breaks","weekly_unpaid_breaks","shift_change_until"]: one.erase(rest)
	return model.within_worker_calendar(one)

static func resting(model, worker: Dictionary) -> bool:
	return not model.within_worker_calendar(worker) or int(worker.get("break_until",0))>int(model.s.minute)

## The name of the contractor who plays along: one who is signed in, else an invented one.
static func contractor_name(model) -> String:
	for one in model.s.get(Authority.KEY,{}).get("contractors",[]):
		if one.on_site: return str(one.name)
	return CONTRACTOR

static func refusal(model) -> String:
	if model.s.stations.is_empty(): return "Place a machine first: the drill starts at one."
	if not model.s.workers.any(func(worker): return on_site(model,worker)): return "Nobody from the crew is at work now. Hold the drill when people are here."
	return ""

static func detail(run: Dictionary) -> String:
	return str(run.get("turn",{}).get("detail","none"))

static func tired(run: Dictionary) -> bool:
	return run.get("turn",{}).get("hour","now")=="night"

static func ear(run: Dictionary) -> int:
	return LOUD_EAR if detail(run)=="loud" else EAR

static func dial(run: Dictionary) -> int:
	return DIAL+(LOOK_FOR_PHONE if detail(run)=="phone" else 0)

## Why no drill can be held now, "" when one can.
static func hindrance(model, turn: Dictionary={}) -> String:
	var problem: String=refusal(model)
	return NO_WAY if problem.is_empty() and scene(model,turn).is_empty() else problem

## `turn` makes it another drill (#1733): {"hour","detail"}. Then the crew has changed places and, from three people on, one is away.
static func start(model, turn: Dictionary={}) -> String:
	var problem: String=refusal(model)
	if not problem.is_empty(): return problem
	var run: Dictionary=scene(model,turn)
	if run.is_empty(): return NO_WAY
	var d: Dictionary=data(model)
	d.made=int(d.made)+1
	d.minute=run
	return "The alarm sounds. You have one minute."

## The next drill: who stands where and which machine smokes. The turn passes to the next machine where smoke would shut somebody
## in or fill every door, and a machine with all doors clear goes first. {} where no machine is left.
static func scene(model, turn: Dictionary) -> Dictionary:
	var made: int=int(data(model).made)
	var doors: Array=[model.receiving_cell(),model.dispatch_cell()]
	var machines: int=model.s.stations.size()
	var crew: Array=model.s.workers.filter(func(worker): return on_site(model,worker))
	var cells: Array=crew.map(func(worker): return model.cell_vec(worker.cell))
	if turn.get("detail","")=="door": doors.pop_back()
	var site: Dictionary={"floor":floor_rows(model),"doors":doors.map(func(door): return [door.x,door.y])}
	var open: Dictionary=search(site,[],doors)
	var away: int=-1
	if not turn.is_empty():
		cells=range(cells.size()).map(func(i): return cells[(i+1+made%maxi(1,cells.size()-1))%cells.size()])
		if turn.hour=="break": cells=together(model,open,cells.reduce(func(far,cell): return cell if reach(doors[0],cell)>reach(doors[0],far) else far,cells[0]),cells.size())
		if crew.size()>2: away=made%crew.size()
	if range(crew.size()).any(func(index): return index!=away and not open.has(cells[index])): return {} # shut in, also without smoke
	var second_best: Dictionary={}
	for step in machines:
		var station: Dictionary=model.s.stations[(int(model.s.minute)+made+step)%machines]
		var smoke: Array=model.station_cells(station).map(func(cell): return [cell.x,cell.y])
		var safe: Array=doors.filter(func(door): return not smoky(smoke,door))
		if safe.is_empty(): continue
		var clear: Dictionary=search(site,smoke,doors)
		var people: Array=[]
		for index in crew.size():
			if index==away: continue
			var worker: Dictionary=crew[index]
			var kind: String="crew_break" if resting(model,worker) or turn.get("hour","")=="break" else "crew_busy" if int(worker.job)>=0 else "crew_free"
			people.append(person(str(worker.name),kind,cells[index],clear,open))
		var you: Vector2i=safe[0]
		var back: Vector2i=you
		for index in machines:
			var at: Vector2i=model.service_cell(index)
			if open.has(at) and reach(you,at)>reach(you,back): back=at
		people.append(person(contractor_name(model),"contractor",back,clear,open))
		if people.any(func(one): return enters(smoke,one)): continue
		var run: Dictionary=site.merged({"at":int(model.s.minute),"you":[you.x,you.y],"smoke":smoke,"machine":str(model.station_name(station)),"people":people,"said":[],"closed":false})
		if not turn.is_empty(): run.turn={"hour":turn.hour,"detail":turn.detail,"away":str(crew[away].name) if away>=0 else ""}
		if safe.size()==doors.size(): return run
		if second_best.is_empty(): second_best=run
	return second_best

## Places side by side for a break: the free tiles nearest to `middle` from which a way leads to a door (`open`, a search()).
static func together(model, open: Dictionary, middle: Vector2i, many: int) -> Array:
	var free: Array=[middle]
	for ring in range(1,5):
		for y in range(-ring,ring+1):
			for x in range(-ring,ring+1):
				var cell: Vector2i=middle+Vector2i(x,y)
				if maxi(absi(x),absi(y))==ring and open.has(cell) and not model.blocked(cell): free.append(cell)
	return range(many).map(func(i): return free[i%free.size()])

## Somebody with their way out: `clear` and `open` are search() to the doors with the smoke and without it. Where every way leads
## through the smoke, the shortest one is kept and the person is cut off (see enters). `open` must have the cell.
static func person(name: String, kind: String, cell: Vector2i, clear: Dictionary, open: Dictionary) -> Dictionary:
	var best=way(clear,cell)
	if best==null: best=way(open,cell)
	return {"name":name,"kind":kind,"cell":[cell.x,cell.y],"far":best.size(),"path":best.slice(0,SECONDS)}

## The tiles with smoke: every tile of the machine and one tile round them, from the alarm to the last second. It does not spread.
## `smoke` is the list of the machine's tiles; a drill from an older save has one tile [x,y].
static func smoke_tiles(smoke: Array) -> Dictionary:
	var tiles: Dictionary={}
	for cell in smoke if smoke.is_empty() or smoke[0] is Array else [smoke]:
		for y in range(-1,2): for x in range(-1,2): tiles[tile(cell)+Vector2i(x,y)]=true
	return tiles

static func smoky(smoke: Array, cell: Vector2i) -> bool:
	return smoke_tiles(smoke).has(cell)

## Whether somebody's way out leads from a clear tile into the smoke.
static func enters(smoke: Array, one: Dictionary) -> bool:
	var thick: Dictionary=smoke_tiles(smoke)
	var from: Vector2i=at_cell(one)
	for cell in one.path:
		if thick.has(tile(cell)) and not thick.has(from): return true
		from=tile(cell)
	return false

## The one search for every walk: for each tile [cost, next tile] on the best way to the nearest goal. Nobody steps from a clear tile
## into the smoke; who stands in it takes as few tiles of it as possible, then the shortest way. Tiles without such a way are missing.
static func search(site: Dictionary, smoke: Array, goals: Array) -> Dictionary:
	var thick: Dictionary=smoke_tiles(smoke)
	var best: Dictionary={}
	for goal in goals: best[goal]=[0,null]
	var queue: Array=best.keys()
	var index: int=0
	while index<queue.size():
		var to: Vector2i=queue[index]
		index+=1
		var cost: int=best[to][0]+(IN_SMOKE if thick.has(to) else 1)
		for d in 4:
			var from: Vector2i=to-STEPS[d]
			if from.y<0 or from.y>=site.floor.size() or from.x<0 or from.x>=site.floor[from.y].length(): continue
			if not (site.floor[from.y].unicode_at(from.x)-97)&(1<<d) or thick.has(to) and not thick.has(from): continue
			if best.has(from) and best[from][0]<=cost: continue
			best[from]=[cost,to]
			queue.append(from)
	return best

## The tiles from here to the goal of a search(), null where there is no way.
static func way(found: Dictionary, here: Vector2i):
	if not found.has(here): return null
	var path: Array=[]
	while found[here][1]!=null:
		here=found[here][1]
		path.append([here.x,here.y])
	return path

## One letter a tile, "a" plus the steps that can be taken from it: the drill keeps the floor it was held on.
static func floor_rows(model) -> Array:
	var exits: PackedByteArray=model.tile_exits(model.path_context())
	var wide: int=model.site_width()
	return range(model.site_height()).map(func(y): return "".join(range(wide).map(func(x): return String.chr(97+exits[y*wide+x]))))

## The floor and the doors of a drill.
## shortcut: a drill from an older save kept neither, so it gets an open floor round its walks; drop it when those saves no longer load.
static func site_of(run: Dictionary) -> Dictionary:
	if run.has("floor"): return run
	var doors: Array=[run.you]
	var size: Vector2i=smoke_tiles(run.smoke).keys().back()-Vector2i.ONE
	for one in run.people:
		if not one.path.is_empty() and int(one.far)==one.path.size(): doors.append(one.path.back())
		for cell in [one.cell]+one.path: size=size.max(tile(cell))
	return {"floor":range(size.y+3).map(func(_y): return "p".repeat(size.x+3)),"doors":doors}

static func exits_of(run: Dictionary) -> Dictionary:
	var site: Dictionary=site_of(run)
	return search(site,run.smoke,site.doors.map(tile))

static func reach(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x-b.x),absi(a.y-b.y))

static func at_cell(one: Dictionary) -> Vector2i:
	return tile(one.cell)

static func tile(at: Array) -> Vector2i:
	return Vector2i(int(at[0]),int(at[1]))

# ---------------------------------------------------------------- what the leader says

static func words(id: String) -> int:
	return 0 if id==LISTEN else int(texts().minute.say[id].words)

## Seconds a sentence takes: 150 words a minute, 3 seconds to turn to the next person, and the time to dial before the first one on the phone.
static func takes(said: Array, id: String, dialling: int=DIAL) -> int:
	if id==LISTEN: return LISTEN_SECONDS
	return ceili(words(id)*0.4)+3+(dialling if id in PHONE and not said.any(func(one): return one in PHONE) else 0)

static func used(run: Dictionary) -> Dictionary:
	var before: Array=[]
	var sum: Dictionary={"words":0,"seconds":0}
	for id in run.said:
		sum.words+=words(id)
		sum.seconds=mini(SECONDS,sum.seconds+takes(before,id,dial(run)))
		before.append(id)
	return sum

## The part that stands still, played by one of three or more: everybody knows that it is a part.
static func frozen(run: Dictionary) -> int:
	return (int(run.at)/7)%(run.people.size()-1) if run.people.size()>3 else -1

## Who is meant by a sentence to one person, "" for a sentence to everybody or on the phone.
static func meant(run: Dictionary, id: String) -> String:
	match id:
		"contractor": return str(run.people.back().name)
		"still": return str(run.people[frozen(run)].name)
		"back": return str(run.people[runner(run)].name) if runner(run)>=0 else ""
	return ""

## The one you send to the back, or have sent; -1 where nobody can be sent.
static func runner(run: Dictionary) -> int:
	var before: Dictionary=run.duplicate()
	if "back" in run.said: before.said=run.said.slice(0,run.said.find("back"))
	return nearest(before,play(before),used(before).seconds)

## The nearest to you who is still inside, hears you, stands clear of the smoke with a clear way out and is not the one that stands still.
static func nearest(run: Dictionary, lives: Array, second: int) -> int:
	var you: Vector2i=tile(run.you)
	var best: int=-1
	var least: int=ear(run)+1
	var ways: Dictionary=exits_of(run)
	for index in run.people.size()-1:
		var at=place(run,lives,index,second)
		if index==frozen(run) or lives[index].cut or at==null or reach(you,tile(at))>=least or smoky(run.smoke,tile(at)) or not ways.has(tile(at)): continue
		best=index
		least=reach(you,tile(at))
	return best

## Whether this floor has somebody to whom the sentence can be said.
static func possible(run: Dictionary, id: String) -> bool:
	return id in texts().minute.say and (id!="still" or frozen(run)>=0) and (id!="back" or run.people.size()>2)

## Whether it can be said now: to send somebody to the back, that person must be inside and hear you.
static func offered(run: Dictionary, id: String) -> bool:
	return possible(run,id) and (id!="back" or id in run.said or runner(run)>=0)

static func say(model, id: String) -> String:
	var run: Dictionary=data(model).get("minute",{})
	if run.is_empty() or run.closed: return "No drill is running."
	if id!=LISTEN and (id in run.said or not possible(run,id)): return "You have said that already."
	if id!=LISTEN and not offered(run,id): return "Nobody who can hear you is inside with a clear way out."
	var now: Dictionary=used(run)
	if now.words+words(id)>WORDS: return "That sentence has more words than you have left."
	if id!=LISTEN and now.seconds+takes(run.said,id,dial(run))>SECONDS: return "The minute ends before that sentence does."
	run.said.append(id)
	if used(run).seconds>=SECONDS: finish(model)
	return "You listened for 5 seconds." if id==LISTEN else "Said."

## The minute runs out. The row stays for comparing drills; only the newest drill keeps its replay.
static func finish(model) -> String:
	var d: Dictionary=data(model)
	var run: Dictionary=d.get("minute",{})
	if run.is_empty() or run.closed: return "No drill is running."
	run.closed=true
	var found: Dictionary=result(run)
	keep(d,{"part":"minute","at":int(run.at),"people":run.people.size(),"missed":found.people.size()-found.out,"words":int(found.words),"seconds":int(found.last),"next":found.next,"hour":str(run.get("turn",{}).get("hour","now")),"detail":detail(run)})
	return "The minute is over."

## The list is short: the oldest drill of the part with the most drills makes room, so no part is forgotten.
static func keep(d: Dictionary, row: Dictionary) -> void:
	d.rows.append(row)
	if d.rows.size()<=MAX_ROWS: return
	var many=func(part): return d.rows.filter(func(one): return one.part==part).size()
	var most: String=PARTS.keys().reduce(func(best,part): return part if many.call(part)>many.call(best) else best)
	for at in d.rows.size():
		if d.rows[at].part==most:
			d.rows.remove_at(at)
			return

# ---------------------------------------------------------------- what people do

## Every person's minute: {"start","out","events":[[second, key, name]]}; out is -1 for somebody who has not set off. Whoever was
## sent to the back has a "walk" too (see send).
static func play(run: Dictionary) -> Array:
	var you:=Vector2i(int(run.you[0]),int(run.you[1]))
	var still: int=frozen(run)
	var lives: Array=run.people.map(func(one):
		return {"start":-1,"cut":enters(run.smoke,one),"held":false,"steady":false,"knows":-1,"events":[[0,{"crew_busy":"alarm_busy","contractor":"alarm_contractor"}.get(one.kind,"alarm_free"),""]]})
	if still>=0: lives[still].events.clear()
	var before: Array=[]
	var at: int=0
	for id in run.said:
		var from: int=at
		at+=takes(before,id,dial(run))
		before.append(id)
		if id==LISTEN or id in PHONE or id=="rumour": continue
		if id=="back":
			send(run,lives,from,at)
			continue
		var words_of: Array=news(run,lives,you,at) if id=="leave" else []
		for index in lives.size():
			var life: Dictionary=lives[index]
			var away: int=reach(you,at_cell(run.people[index]))
			match id:
				"leave":
					var word: Array=words_of[index]
					if word[0]==0: go(run,lives,index,at,"heard","",1)
					elif word[0]==1 and run.people[index].kind!="contractor": go(run,lives,index,at+PASS_ON,"told",word[1],1)
					elif word[0]>=1: note(run,lives,index,at+PASS_ON*word[0],"garbled",word[1])
				"calm": if away<=ear(run): go(run,lives,index,at,"slow","",10)
				"wait":
					if away<=ear(run) and not gone(run,lives,index,at):
						life.held=true
						life.start=-1
						life.events.append([at,"waits",""])
				"fear":
					if away<=ear(run) and index==still:
						life.steady=true
						if life.knows>=0: go(run,lives,index,maxi(at,life.knows),"steadied","",1)
				"still","contractor":
					if index==(still if id=="still" else lives.size()-1):
						life.steady=true
						go(run,lives,index,at+PASS_ON*maxi(0,ceili(away/float(ear(run)))-1),"named","",1)
	for index in lives.size():
		var life: Dictionary=lives[index]
		if life.has("walk"):
			if life.walk.before>=0 and life.walk.before<life.walk.from: life.events.append([life.walk.before,"leaves",""])
		elif life.start<0 and own(run,lives,index)>=0:
			life.start=own(run,lives,index)
			life.events.append([life.start,"own",""])
		elif life.start>=0: life.events.append([life.start,"leaves",""])
		elif life.cut and not life.events.any(func(event): return event[1]=="cut"): # nobody had to say a word to them
			life.events.append([SECONDS if life.held or index==still or alone(run,index)<0 else alone(run,index),"cut",""])
		if not life.has("walk"): life.out=life.start+int(run.people[index].far) if life.start>=0 else -1
		if life.out>=0 and life.out<=SECONDS: life.events.append([life.out,"out",""])
		else: life.events.append([SECONDS,"stands" if life.start<0 or life.start>=SECONDS else "inside",""])
		life.events=life.events.filter(func(event): return event[0]<=SECONDS and (event[1] not in ["leaves","own"] or event[0]<SECONDS) and (event[1]!="runner" or life.start<0 or event[0]<=life.start))
		for order in life.events.size(): life.events[order].append(order)
		life.events.sort_custom(func(a,b): return a[0]<b[0] or a[0]==b[0] and a[3]<b[3]) # sorting alone may swap what happens in one second
	return lives

## The one you send hears the name as you begin to speak and stays for the sentence. Then that person walks, one tile a second,
## to everybody who cannot hear you, the nearest first, tells each of them face to face and walks out by the nearest clear way from
## there. Nobody goes into the smoke, nor to a place without a clear way out.
static func send(run: Dictionary, lives: Array, from: int, at: int) -> void:
	var sent: int=nearest(run,lives,from)
	if sent<0: return
	var here: Vector2i=tile(place(run,lives,sent,from))
	var life: Dictionary=lives[sent]
	var tiles: Array=[]
	life.walk={"before":life.start if life.start>=0 else own(run,lives,sent),"from":from,"stand":[here.x,here.y],"tiles":tiles}
	life.start=at+(TIRED if tired(run) else 0)
	life.events.append([at,"sent",""])
	var second: int=life.start
	var left: Array=range(run.people.size()).filter(func(index): return index!=sent and reach(tile(run.you),at_cell(run.people[index]))>ear(run))
	var site: Dictionary=site_of(run)
	var ways: Dictionary=exits_of(run)
	var route=null
	var known: int=-1 # how many were left when the route was looked for
	while second<SECONDS:
		for index in left.duplicate():
			var beside: bool=reach(here,at_cell(run.people[index]))<=1
			if beside and not gone(run,lives,index,second): go(run,lives,index,second,"runner",str(run.people[sent].name),1)
			if beside or gone(run,lives,index,second): left.erase(index)
		if left.size()!=known:
			known=left.size()
			var goals: Array=[]
			for index in left:
				for y in range(-1,2): for x in range(-1,2):
					var cell: Vector2i=at_cell(run.people[index])+Vector2i(x,y)
					if ways.has(cell) and not smoky(run.smoke,cell): goals.append(cell)
			route=way(search(site,run.smoke,goals),here)
		if route==null: break
		var step: Array=route.pop_front()
		here=tile(step)
		tiles.append(step)
		second+=1
	if second<SECONDS:
		if not left.is_empty(): life.events.append([second,"smoke",""])
		life.events.append([second,"turns",""])
	tiles.append_array(way(ways,here)) # nearest() sends nobody without one
	life.out=int(life.start)+tiles.size()

## The second at which somebody goes without a word, -1 for never.
static func own(run: Dictionary, lives: Array, index: int) -> int:
	return -1 if lives[index].held or lives[index].cut or index==frozen(run) else alone(run,index)

static func alone(run: Dictionary, index: int) -> int:
	return int(OWN[run.people[index].kind])+(TIRED_OWN if tired(run) else 0) if run.people[index].kind in OWN else -1

static func gone(run: Dictionary, lives: Array, index: int, at: int) -> bool:
	var start: int=lives[index].start
	return start>=0 and start<=at or start<0 and own(run,lives,index)>=0 and own(run,lives,index)<=at

static func note(run: Dictionary, lives: Array, index: int, at: int, key: String, name: String) -> void:
	if not gone(run,lives,index,at): lives[index].events.append([at,key,name])

## A word to leave reaches somebody: they set off `after` seconds later, unless they are on their way or stand still.
static func go(run: Dictionary, lives: Array, index: int, at: int, key: String, name: String, after: int) -> void:
	if gone(run,lives,index,at): return
	var life: Dictionary=lives[index]
	life.events.append([at,key,name])
	if life.cut: # wants to go and cannot
		if not life.events.any(func(event): return event[1]=="cut"): life.events.append([at,"cut",""])
		return
	if index==frozen(run) and not life.steady:
		if life.knows<0: life.events.append([at,"frozen",""])
		life.knows=at
		return
	if tired(run): after+=TIRED
	if life.start<0 or at+after<life.start: life.start=at+after

## How a word travels from you: [people it passed through, the name it came from], -1 where it never arrives.
static func news(run: Dictionary, lives: Array, you: Vector2i, at: int) -> Array:
	var spots: Array=range(run.people.size()).map(func(index): return place(run,lives,index,at))
	var word: Array=spots.map(func(spot): return [0,""] if spot!=null and reach(you,tile(spot))<=ear(run) else [-1,""])
	for hop in run.people.size():
		for index in word.size():
			if word[index][0]>=0 or spots[index]==null: continue
			for other in word.size():
				if word[other][0]==hop and reach(tile(spots[other]),tile(spots[index]))<=ear(run):
					word[index]=[hop+1,str(run.people[other].name)]
					break
	return word

## Where somebody is at a second while the minute is still being worked out.
static func place(run: Dictionary, lives: Array, index: int, second: int):
	var life: Dictionary=lives[index].duplicate()
	if life.start<0: life.start=own(run,lives,index)
	if not life.has("walk"): life.out=life.start+int(run.people[index].far) if life.start>=0 else -1
	return where(run.people[index],life,second)

## Where somebody is at a second: a tile, or null once they are out.
static func where(one: Dictionary, life: Dictionary, second: int):
	if life.out>=0 and second>=life.out: return null
	var start: int=int(life.start)
	if life.has("walk"):
		if second>start: return life.walk.tiles[mini(second-start,life.walk.tiles.size())-1]
		if second>=life.walk.from: return life.walk.stand
		start=life.walk.before
	var steps: int=second-start if start>=0 else 0
	return one.cell if steps<=0 or one.path.is_empty() else one.path[mini(steps,one.path.size())-1]

static func result(run: Dictionary) -> Dictionary:
	var lives: Array=play(run)
	var sum: Dictionary=used(run)
	var out: int=lives.filter(func(life): return life.out>=0 and life.out<=SECONDS).size()
	var early: int=0
	var facts: Array=[]
	var facts_at: int=-1
	var rumour_at: int=-1
	var claimed: int=-1 # how many were inside when you said that everybody was out
	var before: Array=[]
	var at: int=0
	for id in run.said:
		at+=takes(before,id,dial(run))
		before.append(id)
		if at<=SECONDS/2: early+=words(id)
		if id in ["what","where","who"]:
			facts.append(id)
			if "what" in facts and "where" in facts and facts_at<0: facts_at=at
		if id=="rumour": rumour_at=at
		if id=="allout": claimed=lives.filter(func(life): return life.out<0 or life.out>at).size()
	var last: int=lives.reduce(func(most,life): return maxi(most,life.out if life.out>=0 and life.out<=SECONDS else SECONDS),0)
	var found: Dictionary={"people":lives,"out":out,"words":sum.words,"early":early,"late":sum.words-early,"facts":facts,"facts_at":facts_at,"rumour_at":rumour_at,"claimed":claimed,"last":last}
	found.next=weak(run,found)
	return found

## The one thing to practise next: the order to leave, then who is cut off by the smoke, then what kept most people inside, then the phone, then the words.
static func weak(run: Dictionary, found: Dictionary) -> String:
	if "leave" not in run.said: return "leave" # also when the crew saved itself
	var inside: Array=range(run.people.size()).filter(func(index): return found.people[index].out<0 or found.people[index].out>SECONDS)
	if not inside.is_empty():
		if inside.any(func(index): return found.people[index].cut): return "cut"
		for index in inside: if found.people[index].events.any(func(event): return event[1]=="garbled"): return "back"
		if frozen(run) in inside and found.people[frozen(run)].start<0: return "frozen"
		if run.people.size()-1 in inside and found.people.back().start<0: return "contractor"
		return "sooner"
	if found.claimed>0: return "claim"
	if found.rumour_at>=0: return "rumour"
	return "facts" if found.facts.size()<3 else "good"

# ---------------------------------------------------------------- saves

static func tile_ok(value) -> bool:
	return value is Array and value.size()==2 and value.all(func(part): return Units.whole(part,0,999))

static func smoke_ok(value) -> bool:
	return tile_ok(value) or value is Array and value.size() in range(1,1000) and value.all(tile_ok)

static func name_ok(value) -> bool:
	return value is String and not value.is_empty() and value.length()<=120

static func valid_minute(run, minute: int) -> bool:
	if not run is Dictionary or not Units.whole(run.get("at"),0,minute) or not tile_ok(run.get("you")) or not smoke_ok(run.get("smoke")) or not name_ok(run.get("machine")): return false
	if not run.get("closed") is bool or not run.get("said") is Array or not run.get("people") is Array or run.people.size()<2 or run.people.size()>MAX_PEOPLE: return false
	for index in run.people.size():
		var one=run.people[index]
		if not one is Dictionary or not name_ok(one.get("name")) or one.get("kind") not in KINDS or (one.kind=="contractor")!=(index==run.people.size()-1) or not tile_ok(one.get("cell")): return false
		if not Units.whole(one.get("far"),0,1000000) or not one.get("path") is Array or one.path.size()!=mini(SECONDS,int(one.far)) or not one.path.all(tile_ok): return false
	if run.has("turn") and not (run.turn is Dictionary and run.turn.get("hour") in HOURS and run.turn.get("detail") in DETAILS and run.turn.get("away") is String and run.turn.away.length()<=120): return false
	if run.has("floor") or run.has("doors"):
		if not run.get("doors") is Array or run.doors.is_empty() or run.doors.size()>2 or not run.doors.all(tile_ok): return false
		if not run.get("floor") is Array or run.floor.is_empty() or run.floor.size()>999 or not run.floor.all(func(row): return row is String and row.length() in range(1,1000) and row.lstrip("abcdefghijklmnop").is_empty()): return false
	var seen: Array=[]
	for id in run.said:
		if not id is String or id!=LISTEN and (id in seen or not possible(run,id)): return false
		seen.append(id)
	return seen.size()<=SECONDS/LISTEN_SECONDS+texts().minute.say.size() and used(run).words<=WORDS

static func valid_state(state: Dictionary) -> bool:
	if not state.has(KEY): return true
	var d=state[KEY]
	if not d is Dictionary or not Units.whole(d.get("made"),0,1000000) or not d.get("rows") is Array or d.rows.size()>MAX_ROWS: return false
	for row in d.rows:
		if not row is Dictionary or row.get("part") not in PARTS.keys() or not Units.whole(row.get("at"),0,int(state.minute)): return false
		if row.has("next") and not texts()[PARTS[row.part]].next.has(row.next) or row.get("hour","now") not in HOURS or row.get("detail","none") not in DETAILS: return false
		for field in ["people","missed","words","seconds"]: if not Units.whole(row.get(field),0,100000): return false
		if not Units.whole(row.get("extra",0),0,100000): return false
	return not d.has("minute") or valid_minute(d.minute,int(state.minute))
