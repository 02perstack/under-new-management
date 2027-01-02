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

## `turn` makes it another drill (#1733): {"hour","detail"}. Then the crew has changed places and, from three people on, one is away.
static func start(model, turn: Dictionary={}) -> String:
	var problem: String=refusal(model)
	if not problem.is_empty(): return problem
	var d: Dictionary=data(model)
	var doors: Array=[model.receiving_cell(),model.dispatch_cell()]
	var machines: int=model.s.stations.size()
	var smoke: int=(int(model.s.minute)+int(d.made))%machines
	var crew: Array=model.s.workers.filter(func(worker): return on_site(model,worker))
	var cells: Array=crew.map(func(worker): return model.cell_vec(worker.cell))
	var away: int=-1
	if not turn.is_empty():
		if turn.detail=="door": doors.pop_back()
		cells=range(cells.size()).map(func(i): return cells[(i+1+int(d.made)%maxi(1,cells.size()-1))%cells.size()])
		if turn.hour=="break": cells=together(model,cells.reduce(func(far,cell): return cell if reach(doors[0],cell)>reach(doors[0],far) else far,cells[0]),cells.size())
		if crew.size()>2: away=int(d.made)%crew.size()
	# Smoke beside a door would shut everybody in: then the alarm starts at the next machine, where there is one.
	for step in machines:
		var next: int=(smoke+step)%machines
		if doors.any(func(door): return reach(door,tile(model.s.stations[next].cell))<=1): continue
		smoke=next
		break
	var station: Dictionary=model.s.stations[smoke]
	var ways: Array=[model.path_context(Vector2i(-1,-1),smoke_tiles(station.cell)),model.path_context()] # round the smoke, and any way
	var people: Array=[]
	for index in crew.size():
		var worker: Dictionary=crew[index]
		if index==away: continue
		var kind: String="crew_break" if resting(model,worker) or turn.get("hour","")=="break" else "crew_busy" if int(worker.job)>=0 else "crew_free"
		people.append(person(model,ways,str(worker.name),kind,cells[index],doors,station.cell))
	var you: Vector2i=doors[0]
	var back: Vector2i=you
	for index in model.s.stations.size():
		var at: Vector2i=model.service_cell(index)
		if model.floor_has(at) and reach(you,at)>reach(you,back): back=at
	people.append(person(model,ways,contractor_name(model),"contractor",back,doors,station.cell))
	d.made=int(d.made)+1
	d.minute={"at":int(model.s.minute),"you":[you.x,you.y],"smoke":[int(station.cell[0]),int(station.cell[1])],"machine":str(model.station_name(station)),"people":people,"said":[],"closed":false}
	if not turn.is_empty(): d.minute.turn={"hour":turn.hour,"detail":turn.detail,"away":str(crew[away].name) if away>=0 else ""}
	return "The alarm sounds. You have one minute."

## Places side by side for a break: the free tiles nearest to `middle`.
static func together(model, middle: Vector2i, many: int) -> Array:
	var free: Array=[middle]
	for ring in range(1,5):
		for y in range(-ring,ring+1):
			for x in range(-ring,ring+1):
				var cell: Vector2i=middle+Vector2i(x,y)
				if maxi(absi(x),absi(y))==ring and model.floor_has(cell) and not model.blocked(cell): free.append(cell)
	return range(many).map(func(i): return free[i%free.size()])

## Somebody with the shortest way out that keeps clear of the smoke, by whichever door. Where every way leads through it, the
## shortest one is kept and the person is cut off (see smoky).
static func person(model, ways: Array, name: String, kind: String, cell: Vector2i, doors: Array, smoke: Array) -> Dictionary:
	var found: Array=[]
	for door in doors:
		if cell==door: found.append([])
		else:
			var routes: Array=ways.map(func(context): return model.route_in(context,cell,door)).filter(func(path): return not path.is_empty())
			found.append_array(routes if not routes.is_empty() else [straight(cell,door)]) # boxed in, or standing on a machine's tile
	var clear: Array=found.filter(func(path): return not smoky(smoke,cell,path))
	var best: Array=(found if clear.is_empty() else clear).reduce(func(least,path): return path if path.size()<least.size() else least)
	return {"name":name,"kind":kind,"cell":[cell.x,cell.y],"far":best.size(),"path":best.slice(0,SECONDS).map(func(at): return [int(at[0]),int(at[1])])}

static func smoke_tiles(smoke: Array) -> Dictionary:
	var tiles: Dictionary={}
	for y in range(-1,2): for x in range(-1,2): tiles[tile(smoke)+Vector2i(x,y)]=true
	return tiles

## Whether a walk goes into the smoke or within one tile of it. Who stands there when the alarm sounds may walk out of it.
static func smoky(smoke: Array, from: Vector2i, tiles: Array) -> bool:
	var clear: bool=reach(from,tile(smoke))>1
	for cell in tiles:
		var near: bool=reach(tile(cell),tile(smoke))<=1
		if near and clear: return true
		clear=clear or not near
	return false

static func straight(from: Vector2i, to: Vector2i) -> Array:
	var path: Array=[]
	while from!=to:
		from+=Vector2i(signi(to.x-from.x),0) if from.x!=to.x else Vector2i(0,signi(to.y-from.y))
		path.append([from.x,from.y])
	return path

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

## The nearest to you who is still inside, hears you and is not the one that stands still.
static func nearest(run: Dictionary, lives: Array, second: int) -> int:
	var you: Vector2i=tile(run.you)
	var best: int=-1
	var least: int=ear(run)+1
	for index in run.people.size()-1:
		var at=place(run,lives,index,second)
		if index==frozen(run) or lives[index].cut or at==null or reach(you,tile(at))>=least: continue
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
		return {"start":-1,"cut":smoky(run.smoke,at_cell(one),one.path),"held":false,"steady":false,"knows":-1,"events":[[0,{"crew_busy":"alarm_busy","contractor":"alarm_contractor"}.get(one.kind,"alarm_free"),""]]})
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
## to everybody who cannot hear you, tells each of them face to face and walks out. Nobody goes past the
## smoke: where the way of the last one told leads through it, the walk goes back the way it came.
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
	var last: int=sent # whose way out the walk follows
	var goal: int=-1
	var way: Array=[]
	while second<SECONDS:
		for index in left.duplicate():
			var beside: bool=reach(here,at_cell(run.people[index]))<=1
			if beside and not gone(run,lives,index,second):
				go(run,lives,index,second,"runner",str(run.people[sent].name),1)
				last=index
			if beside or gone(run,lives,index,second): left.erase(index)
		if goal not in left:
			goal=-1
			for index in left.duplicate():
				var there: Array=way_to(here,run.people[index])
				if there.any(func(cell): return reach(tile(cell),tile(run.smoke))<=1):
					left.erase(index)
					if not life.events.any(func(event): return event[1]=="smoke"): life.events.append([second,"smoke",""])
				elif goal<0 or there.size()<way.size():
					goal=index
					way=there
			if goal<0: break
		var step: Array=way.pop_front()
		here=tile(step)
		tiles.append(step)
		second+=1
	if second<SECONDS: life.events.append([second,"turns",""])
	var line: Array=line_of(run.people[last])
	var join: int=closest(here,line)
	var out: Array=straight(here,tile(line[join]))+line.slice(join+1)
	if lives[last].cut or smoky(run.smoke,here,out):
		last=sent
		line=line_of(run.people[sent])
		out=[life.walk.stand]+tiles.slice(0,-1)
		out.reverse()
		if tiles.is_empty(): out.clear()
		out+=line.slice(closest(tile(life.walk.stand),line)+1)
	tiles.append_array(out)
	life.out=int(life.start)+tiles.size()+int(run.people[last].far)-run.people[last].path.size()

## Somebody's place and their way to the door, tile by tile.
static func line_of(one: Dictionary) -> Array:
	return ([one.cell]+one.path).map(func(at): return [int(at[0]),int(at[1])])

static func closest(here: Vector2i, line: Array) -> int:
	return range(line.size()).reduce(func(best,at): return at if reach(here,tile(line[at]))<reach(here,tile(line[best])) else best,0)

## The way from `here` to somebody: to the nearest tile of their way to the door, then along it.
## shortcut: the first tiles are a straight line and may cross a machine; store routes between people when that looks wrong.
static func way_to(here: Vector2i, one: Dictionary) -> Array:
	var line: Array=line_of(one)
	var join: int=closest(here,line)
	var back: Array=line.slice(0,join)
	back.reverse()
	return straight(here,tile(line[join]))+back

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

static func name_ok(value) -> bool:
	return value is String and not value.is_empty() and value.length()<=120

static func valid_minute(run, minute: int) -> bool:
	if not run is Dictionary or not Units.whole(run.get("at"),0,minute) or not tile_ok(run.get("you")) or not tile_ok(run.get("smoke")) or not name_ok(run.get("machine")): return false
	if not run.get("closed") is bool or not run.get("said") is Array or not run.get("people") is Array or run.people.size()<2 or run.people.size()>MAX_PEOPLE: return false
	for index in run.people.size():
		var one=run.people[index]
		if not one is Dictionary or not name_ok(one.get("name")) or one.get("kind") not in KINDS or (one.kind=="contractor")!=(index==run.people.size()-1) or not tile_ok(one.get("cell")): return false
		if not Units.whole(one.get("far"),0,1000000) or not one.get("path") is Array or one.path.size()!=mini(SECONDS,int(one.far)) or not one.path.all(tile_ok): return false
	if run.has("turn") and not (run.turn is Dictionary and run.turn.get("hour") in HOURS and run.turn.get("detail") in DETAILS and run.turn.get("away") is String and run.turn.away.length()<=120): return false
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
