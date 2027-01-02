extends "res://tests/safety_management_tests.gd"
## #1721 (ACC-6700, ACC-6701): the first minute of an emergency as a drill on the player's own floor: one alarm, a limit on
## seconds and words, and a replay from above with what each person did. Also what a player really does: a break, leave,
## people who left, saving and loading halfway, the next shift, a second press, Spanish and a phone.
const Minute=preload("res://game/sim/first_minute.gd")
const Series=preload("res://game/sim/drill_series.gd")
const Replay=preload("res://game/ui/emergency_replay.gd")
const Sites=preload("res://game/sim/site_market.gd")

func run() -> void:
	L.install()
	L.select_locale("en")
	texts()
	one_alarm()
	limits()
	what_people_do()
	the_way_round()
	the_way_back()
	no_way_out()
	large_machines()
	closed_corner()
	many_floors()
	who_is_here()
	saves()
	await screen()
	if failures.is_empty(): print("PASS: the first minute of an emergency (%d checks)." % checks)
	quit(1 if not failures.is_empty() else 0)

func business():
	var m=Model.new()
	m.start_business(1)
	return m

func straight(from: Vector2i, to: Vector2i) -> Array:
	var path: Array=[]
	while from!=to:
		from+=Vector2i(signi(to.x-from.x),0) if from.x!=to.x else Vector2i(0,signi(to.y-from.y))
		path.append([from.x,from.y])
	return path

## A drill with people where the test wants them, seen from a door at 0,0.
func drill(cells: Array, said: Array=[], kinds: Array=[]) -> Dictionary:
	var people: Array=[]
	for index in cells.size():
		var at: Vector2i=cells[index]
		var path: Array=straight(at,Vector2i.ZERO)
		people.append({"name":"P%d" % index,"kind":"contractor" if index==cells.size()-1 else kinds[index] if index<kinds.size() else "crew_free","cell":[at.x,at.y],"far":path.size(),"path":path.slice(0,Minute.SECONDS)})
	return {"at":0,"you":[0,0],"smoke":[30,30],"machine":"Cutting","people":people,"said":said,"closed":false}

func both(value, where: String) -> void:
	if value is Dictionary and value.has("en"):
		for language in ["en","es"]: check(value.get(language) is String and not value[language].strip_edges().is_empty(),"%s is written in %s" % [where,language])
		check(value.en.count("%s")==value.es.count("%s"),where+" has the same gaps in both languages")
	elif value is Dictionary: for key in value: both(value[key],where+"/"+str(key))

func texts() -> void:
	both(Minute.texts(),"texts")
	for id in Minute.texts().minute.say:
		var one: Dictionary=Minute.texts().minute.say[id]
		for language in ["en","es"]: check(one.text[language].split(" ").size()==int(one.words),"%s: the number of words is right in %s" % [id,language])
	var all: String=JSON.stringify(Minute.texts()).to_lower()
	for banned in ["blood","dead","death","died","kill","scream","fatal","muerto","sangre"]: check(RegEx.create_from_string("\\b"+banned).search(all)==null,"nothing frightens for show: "+banned)
	check(Minute.texts().status.begins_with("draft") and Minute.texts().draft.en.contains("its own emergency plan"),"the texts are a draft and point to the site's own plan")

func one_alarm() -> void:
	var m=business()
	for turn in 30: m.tick()
	var untouched: String=JSON.stringify([m.s.cash,m.s.minute,m.s.jobs,m.s.workers,m.s.stations])
	check(Minute.start(m).contains("alarm sounds"),"an alarm in the middle of a shift")
	var run: Dictionary=m.s[Minute.KEY].minute
	check(run.at==30 and run.people.size()==m.s.workers.size()+1 and run.people.back().kind=="contractor","everybody at work is in it, and one contractor")
	for id in ["leave","contractor","what","where","who"]: check(Minute.say(m,id)=="Said.","said: "+id)
	Minute.finish(m)
	check(JSON.stringify([m.s.cash,m.s.minute,m.s.jobs,m.s.workers,m.s.stations])==untouched,"the drill moves no money, time, work or person")
	check(m.s[Minute.KEY].rows.size()==1 and m.s[Minute.KEY].rows[0].words==32 and Model.valid_systems(m.s),"one row is kept and the save is valid")
	check(Minute.finish(m)=="No drill is running." and m.s[Minute.KEY].rows.size()==1,"a minute ends once")
	var again=business()
	for turn in 30: again.tick()
	Minute.start(again)
	for id in ["leave","contractor","what","where","who"]: Minute.say(again,id)
	check(JSON.stringify(Minute.play(run))==JSON.stringify(Minute.play(again.s[Minute.KEY].minute)),"the same shift and the same words give the same minute")

func limits() -> void:
	var m=business()
	Minute.start(m)
	check(Minute.say(m,"leave")=="Said." and Minute.say(m,"leave").contains("already") and Minute.say(m,"no such")!="Said.","a sentence is said once")
	check(Minute.say(m,"calm")=="Said." and Minute.say(m,"what")=="Said." and Minute.say(m,"where")=="Said.","40 words are 40 words")
	check(Minute.used(m.s[Minute.KEY].minute).words==40 and Minute.say(m,"who").contains("more words"),"and no more")
	check(Minute.data(m).minute.said.size()==4,"a refused sentence costs nothing")
	while not m.s[Minute.KEY].minute.closed: check(Minute.say(m,Minute.LISTEN).contains("listened"),"listening spends the rest")
	check(Minute.used(m.s[Minute.KEY].minute).seconds==60 and m.s[Minute.KEY].rows.size()==1,"the minute ends by itself at 60 seconds")
	check(Minute.say(m,"fear")=="No drill is running." and Minute.start(m).contains("alarm sounds"),"then nothing can be added, and a new drill can start")
	Minute.say(m,Minute.LISTEN)
	check(Minute.takes(["leave"],"what")==Minute.takes(["what"],"where")+Minute.DIAL,"dialling takes time once")
	for listen in 10: Minute.say(m,Minute.LISTEN)
	check(Minute.say(m,"leave").contains("minute ends") and not m.s[Minute.KEY].minute.closed,"a sentence that does not fit into the minute is refused")
	for turn in 40:
		Minute.start(m)
		Minute.finish(m)
	check(m.s[Minute.KEY].rows.size()==Minute.MAX_ROWS and Model.valid_systems(m.s),"the oldest drills make room")

func heard(run: Dictionary, index: int, key: String) -> bool:
	return Minute.play(run)[index].events.any(func(event): return event[1]==key)

func what_people_do() -> void:
	var near:=Vector2i(3,0)
	var middle:=Vector2i(8,0)
	var back:=Vector2i(13,0)
	# Two of the crew, the second a passer-on, one far away, and the contractor at the back.
	var said: Dictionary=drill([near,middle,back,Vector2i(19,0)],["leave"])
	check(heard(said,0,"heard") and heard(said,1,"told") and heard(said,2,"garbled"),"news goes from person to person and loses something on the way")
	check(Minute.result(said).next=="back","and the drill names the people at the back")
	said=drill([near,Vector2i(5,0),back,Vector2i(19,0)],["leave","back"])
	said.smoke=[9,9]
	check(heard(said,2,"runner") and heard(said,3,"runner") and Minute.result(said).out==4-1,"somebody sent to the back brings the whole message, and the one who stands still is left: %s" % Minute.result(said).out)
	said.said=["leave","back","fear"]
	check(heard(said,0,"frozen") and heard(said,0,"steadied") and Minute.result(said).out==4,"hearing that you are worried too gets that person moving")
	said.said=["leave","back","still"]
	check(heard(said,0,"named") and Minute.result(said).out==4,"so does their own name")
	errands()
	ways_out()
	var quiet: Dictionary=drill([near,near],[],["crew_busy"])
	check(Minute.play(quiet)[0].start==30 and Minute.play(quiet)[1].out==-1,"without a word the crew finishes first, and the contractor waits for the end of a break")
	check(Minute.result(quiet).next=="leave","the first sentence is what is missing")
	quiet.said=["leave"]
	check(Minute.play(quiet)[0].out<15 and Minute.play(quiet)[1].out<15,"a clear sentence within earshot reaches both")
	quiet.said=["calm"]
	check(Minute.play(quiet)[0].out>20 and heard(quiet,0,"slow"),"a long soft sentence costs time")
	quiet.said=["wait"]
	check(Minute.result(quiet).out==0 and heard(quiet,0,"waits"),"who is told to wait waits")
	quiet.said=["wait","leave"]
	check(Minute.result(quiet).out==2,"until told to leave")
	quiet.said=["contractor"]
	check(Minute.play(quiet)[1].out>0 and Minute.play(quiet)[0].start==30,"a name reaches one person")
	quiet.said=["allout"]
	check(Minute.result(quiet).claimed==2,"everybody is out, said too early, is set against who was inside")
	quiet.said=["leave","rumour"]
	check(Minute.result(quiet).rumour_at>0 and Minute.result(quiet).facts_at<0 and Minute.result(quiet).next=="rumour","a rumour without facts is named")
	# The crew went by itself: everybody is out and the call is complete, but nobody said leave.
	var alone: Dictionary=drill([near,near,near,near],["contractor","still","what","where","who"])
	check(Minute.result(alone).out==4 and Minute.result(alone).facts.size()==3 and Minute.result(alone).next=="leave","a minute without the order to leave is not good")
	var m2=business()
	Minute.start(m2)
	m2.s[Minute.KEY].minute=alone
	Minute.finish(m2)
	check(m2.s[Minute.KEY].rows.back().missed==0 and not Series.good(m2.s[Minute.KEY].rows.back()),"nor does it hold")
	check(Minute.texts().minute.say.rumour.to=="street","what only the street hears is not offered as a word to everybody")
	quiet.said=["leave"]
	check(Minute.result(quiet).next=="facts","then the call")
	quiet.said=["leave","what","where","who"]
	var good: Dictionary=Minute.result(quiet)
	check(good.next=="good" and good.facts_at>0 and good.facts.size()==3 and good.early+good.late==26 and good.last<60,"everybody out and three facts")
	check(Minute.where(quiet.people[0],good.people[0],0)==[3,0] and Minute.where(quiet.people[0],good.people[0],60)==null,"the replay starts at their place and ends outside")
	var far: Dictionary=drill([Vector2i(90,0),near],["leave"])
	check(Minute.result(far).out==1 and heard(far,0,"own") and heard(far,0,"inside") and Minute.valid_minute(far,0),"on a big floor a minute is not enough, and the save stays small")
	for m in [said,quiet,far]: for life in Minute.play(m): for event in life.events: check(Minute.texts().minute.events.has(event[1]) and event[0]<=60,"every event has its words: "+event[1])

func at_second(run: Dictionary, index: int, second: int):
	return Minute.where(run.people[index],Minute.play(run)[index],second)

## Who is sent to the back is inside, hears you, walks there and out again, and nobody goes past the smoke.
func errands() -> void:
	# After "leave" the nearest would be out at 0:10. Sent at 0:06, that person stays for the sentence and goes the other way.
	var run: Dictionary=drill([Vector2i(3,0),Vector2i(8,0),Vector2i(13,0)],["leave"])
	run.smoke=[9,9]
	check(Minute.play(run)[0].out==10 and Minute.runner(run)==0,"the nearest can be sent while still inside")
	run.said=["leave","back"]
	var life: Dictionary=Minute.play(run)[0]
	check(range(6,13).all(func(second): return at_second(run,0,second)==[3,0]) and at_second(run,0,14)==[5,0],"from where they are at that second")
	check(life.events.map(func(event): return event[1])==["alarm_free","heard","sent","turns","out"],"with a line for each step: %s" % str(life.events))
	var told_at: int=Minute.play(run)[2].events.filter(func(event): return event[1]=="runner")[0][0]
	check(Minute.reach(Vector2i(int(at_second(run,0,told_at)[0]),0),Vector2i(13,0))<=1 and told_at==12+9,"the word arrives when they do: %d" % told_at)
	check(life.out==told_at+12 and at_second(run,0,life.out-1)==[1,0] and at_second(run,0,life.out)==null,"and it costs them the way there and back: %d" % life.out)
	for index in 3: for second in range(0,60): check(at_second(run,index,second)!=null or at_second(run,index,second+1)==null,"nobody comes back in")
	# Later on everybody near is out or out of hearing, and nobody can be sent.
	run.said=["leave",Minute.LISTEN]
	check(Minute.runner(run)==-1 and not Minute.offered(run,"back"),"nobody is sent back in")
	# An older save may have said it all the same.
	run.said=["leave",Minute.LISTEN,"back"]
	check(Minute.valid_minute(run,0) and Minute.meant(run,"back")=="" and not Minute.play(run).any(func(one): return one.has("walk") or one.events.any(func(event): return event[1]=="runner")),"and an older save with such a sentence loads, and nobody hears it")
	var beyond: Dictionary=drill([Vector2i(9,0),Vector2i(10,0),Vector2i(11,0)])
	check(Minute.runner(beyond)==-1,"who cannot hear you cannot be sent")
	beyond.people[0].cell=[6,0]
	check(Minute.runner(beyond)==0,"at six tiles they can")
	beyond.turn={"hour":"now","detail":"loud","away":""}
	check(Minute.runner(beyond)==-1,"but not beside a loud machine")
	var smoky: Dictionary=drill([Vector2i(3,0),Vector2i(5,0),Vector2i(13,0)],["back"])
	smoky.smoke=[8,1]
	corridor(smoky,14,[[0,0]])
	check(not heard(smoky,2,"runner") and heard(smoky,0,"smoke") and range(60).all(func(second): return at_second(smoky,0,second)==null or at_second(smoky,0,second)[0]<7),"nobody walks past the smoke")
	var m=business()
	Minute.start(m)
	m.s[Minute.KEY].minute=beyond
	check(Minute.say(m,"back").contains("can hear you") and beyond.said.is_empty(),"and the sentence is refused without a cost")

func near_smoke(run: Dictionary) -> bool:
	return range(run.people.size()).any(func(index): return range(60).any(func(second):
		var at=at_second(run,index,second)
		return at!=null and Minute.reach(Minute.tile(at),Minute.tile(run.smoke))<=1))

## Nobody walks out through the smoke either: by the other door where there is one, else cut off and the next point.
func ways_out() -> void:
	# A door at 0,0 and one at 20,0: whoever is told at 13,0 has the second one nearer, and the smoke is in between.
	var run: Dictionary=drill([Vector2i(3,0),Vector2i(13,0),Vector2i(2,0)],["back","leave"])
	run.people[1].merge({"far":7,"path":straight(Vector2i(13,0),Vector2i(20,0))},true)
	run.smoke=[16,1]
	check(heard(run,1,"runner") and not near_smoke(run),"nobody is shown walking through the smoke: %s" % str(Minute.play(run)[0]))
	check(at_second(run,0,Minute.play(run)[0].out-1)==[1,0],"the one you sent goes back the way they came")
	check(heard(run,1,"cut") and Minute.play(run)[1].out==-1 and Minute.result(run).next=="cut" and Minute.result(run).out==2,"who has no other way is cut off, and that is the next point: %s" % str(Minute.play(run)[1]))
	run.said=["leave"]
	check(heard(run,1,"cut") and Minute.play(run)[1].start==-1,"also without a word")
	run.people[0].merge({"cell":[17,0],"far":17,"path":straight(Vector2i(17,0),Vector2i.ZERO)},true)
	check(not Minute.play(run)[0].cut,"who stands beside it when the alarm sounds may walk away from it")
	run.you=[17,0]
	run.people[0].merge({"cell":[19,0],"far":19,"path":straight(Vector2i(19,0),Vector2i.ZERO)},true)
	run.said=[]
	check(Minute.runner(run)!=0,"who is cut off is not sent anywhere")
	# On a real floor: every machine in turn, people at their places.
	var m=business()
	for minute in 12:
		m.tick()
		for id in ["now","break"]:
			Minute.start(m,{"hour":id,"detail":"none"})
			var real: Dictionary=m.s[Minute.KEY].minute
			real.said=["leave","back"]
			check(wrong_walk(real,real.doors,covered(m))=="","nobody walks into it on the floor: %s %d" % [id,minute])
			check(not Minute.play(real).any(func(life): return life.cut),"and on the first floor nobody is cut off: %s %d" % [id,minute])
			check(Model.valid_systems(m.s),"the drill is valid")
	# Smoke beside the nearer door, so the way is to the other one; with one door that person is cut off.
	var hall: Dictionary=corridor({},20,[[0,0],[19,0]])
	var doors: Array=[Vector2i(0,0),Vector2i(19,0)]
	var one=func(smoke: Array, to: Array) -> Dictionary: return Minute.person("P","crew_free",Vector2i(4,0),Minute.search(hall,smoke,to),Minute.search(hall,[],to))
	check(one.call([30,30],doors).path.back()==[0,0],"without smoke the nearer door")
	check(one.call([1,0],doors).path.back()==[19,0] and not Minute.enters([1,0],one.call([1,0],doors)),"with smoke there the other one")
	check(Minute.enters([1,0],one.call([1,0],[Vector2i(0,0)])),"and with one door that person is cut off")

## One row of free tiles with these doors.
func corridor(run: Dictionary, wide: int, doors: Array) -> Dictionary:
	run.floor=["".join(range(wide).map(func(x): return String.chr(97+(1 if x<wide-1 else 0)+(4 if x>0 else 0))))]
	run.doors=doors
	return run

# What follows measures the walks that the replay draws, with its own distances and none of the functions that look for the way.

## The tiles of each machine: the ones on which nothing else can be placed (simulation.gd:blocked).
func covered(m) -> Array:
	return m.s.stations.map(func(station): return m.station_cells(station))

## In the smoke of the machine that stands at the alarm, however much of it the drill knows; a made-up drill has one tile.
func in_smoke(run: Dictionary, at: Array, machines: Array=[]) -> bool:
	var first: Array=run.smoke[0] if run.smoke[0] is Array else run.smoke
	var burning: Array=[Vector2i(int(first[0]),int(first[1]))]
	for cells in machines: if burning[0] in cells: burning=cells
	return burning.any(func(cell): return absi(int(at[0])-cell.x)<=1 and absi(int(at[1])-cell.y)<=1)

func steps_between(a: Array, b: Array) -> int:
	return absi(int(a[0])-int(b[0]))+absi(int(a[1])-int(b[1]))

## The tiles that are drawn for somebody, second by second, until they are out.
func drawn(run: Dictionary, index: int) -> Array:
	var life: Dictionary=Minute.play(run)[index]
	return range(61).map(func(second): return Minute.where(run.people[index],life,second)).filter(func(at): return at!=null)

## The first thing wrong in the drawn minute, "" for none: a step into the smoke, a jump, a walk over a machine, an exit without a door.
func wrong_walk(run: Dictionary, doors: Array, machines: Array=[]) -> String:
	var lives: Array=Minute.play(run)
	for index in lives.size():
		var last: Array=run.people[index].cell
		for second in range(61):
			var at=Minute.where(run.people[index],lives[index],second)
			if at==null:
				if not doors.any(func(door): return steps_between(last,door)<=1): return "%s is out without a door at 0:%02d from %s" % [run.people[index].name,second,last]
				break
			if steps_between(last,at)>1: return "%s jumps from %s to %s" % [run.people[index].name,last,at]
			if in_smoke(run,at,machines) and not in_smoke(run,last,machines): return "%s walks into the smoke at %s, 0:%02d" % [run.people[index].name,at,second]
			if at!=last and machines.any(func(cells): return Vector2i(int(at[0]),int(at[1])) in cells): return "%s walks over a machine at %s" % [run.people[index].name,at]
			last=at
	return ""

## The operator stands one tile from the machine that smokes, and goes round it although the way past it is shorter.
func the_way_round() -> void:
	for place in [[[8,7],[9,7]],[[8,2],[8,1]]]:
		var m=business()
		m.s.stations.resize(3)
		m.s.stations[2].cell=place[0]
		for station in m.s.stations: station.rotation=0
		var run: Dictionary={}
		for turn in 3:
			for worker in m.s.workers: worker.cell=place[1]
			Minute.start(m)
			run=Minute.data(m).minute
			if run.smoke==[place[0]]: break
		check(run.smoke==[place[0]],"the alarm is at the third machine: %s" % str(run.smoke))
		run.said=["leave"]
		var walk: Array=drawn(run,0)
		check(walk[0]==place[1] and walk.filter(func(at): return at!=place[1] and in_smoke(run,at)).size()<=1 and wrong_walk(run,run.doors,covered(m))=="","out of the smoke at once and round it: %s %s" % [walk,wrong_walk(run,run.doors,covered(m))])
	# Nine tiles of smoke and somebody in the middle of one side: the clear tile beside them, not the door behind the smoke.
	var site: Dictionary={"floor":range(9).map(func(_y): return "p".repeat(12)),"doors":[[0,4]]}
	var goes: Array=Minute.way(Minute.search(site,[6,4],[Vector2i(0,4)]),Vector2i(7,4))
	check(goes[0]==[8,4] and goes.size()==13 and goes.filter(func(at): return in_smoke({"smoke":[6,4]},at)).is_empty(),"away from the smoke first, then round it: %s" % str(goes))

## The second reader's floor: two doors, smoke beside the first. Who is sent never comes back through it.
func the_way_back() -> void:
	for doors in [[[0,0],[22,0]],[[0,0]]]:
		for known in [true,false]:
			for stands in [4,5]: # in the smoke, and one step clear of it
				var run: Dictionary=drill([Vector2i(stands,0),Vector2i(16,0),Vector2i(2,0)],["what","back","leave","where","who"],["crew_busy","crew_busy"])
				run.smoke=[3,1]
				if doors.size()>1:
					run.people[1].merge({"far":6,"path":straight(Vector2i(16,0),Vector2i(22,0))},true)
					run.people[0].merge({"far":22-stands,"path":straight(Vector2i(stands,0),Vector2i(22,0))},true)
				if known: corridor(run,23,doors)
				var where: String="%d doors, from %d, %s" % [doors.size(),stands,"floor known" if known else "older save"]
				check(Minute.valid_minute(run,0) and wrong_walk(run,doors)=="","nobody comes back through the smoke: %s: %s" % [where,wrong_walk(run,doors)])
				if doors.size()==1: check(Minute.result(run).next!="good","and with one door it is no good drill: "+where)
				elif stands==5: check(Minute.play(run)[0].has("walk") and drawn(run,0).back()==[21,0],"out by the clear door: %s %s" % [where,drawn(run,0)])
				else: check(not Minute.play(run)[0].has("walk"),"who stands in the smoke is sent nowhere: "+where)

## The only door is beside the only machine: that is said before the drill, and nobody has failed one.
func no_way_out() -> void:
	var m=business()
	m.s.stations.resize(1)
	m.s.stations[0].cell=[1,5]
	check(Minute.start(m)==Minute.NO_WAY and Minute.hindrance(m)==Minute.NO_WAY and not Minute.data(m).has("minute") and Minute.data(m).rows.is_empty(),"no drill, no row, and the reason")
	L.select_locale("es")
	check(L.t(Minute.NO_WAY)!=Minute.NO_WAY,"also in Spanish")
	L.select_locale("en")
	m.s.stations[0].cell=[6,2]
	check(Minute.hindrance(m)=="" and Minute.start(m).contains("alarm sounds"),"with the machine moved the drill is held")
	# A second machine where smoke shuts nobody in: the alarm is always there.
	var two=business()
	two.s.stations.resize(2)
	two.s.stations[0].cell=[1,5]
	two.s.stations[1].cell=[8,2]
	for turn in 4:
		Minute.start(two)
		check(Minute.data(two).minute.smoke==[[8,2]] and not Minute.play(Minute.data(two).minute).any(func(life): return life.cut),"the alarm is where nobody is shut in")
	# The second door locked would leave only the one in the smoke: then the series does not ask for it.
	m.s.stations[0].cell=[1,5]
	m.s.site={"width":m.site_width(),"height":m.site_height(),"receiving":[0,5],"dispatch":[m.site_width()-1,5]}
	check(Minute.hindrance(m)=="" and Minute.start(m).contains("alarm sounds") and Minute.data(m).minute.you==[m.site_width()-1,5],"with a second door there is a drill, led from the clear one")
	check(not "door" in Series.details(m),"and that door is not locked in a drill")

## Floor 12 x 10 with these machines [cell, rotation, footprint], one door and everybody at their machine.
func floor_with(door: Array, machines: Array):
	var m=business()
	m.s.site={"width":12,"height":10,"receiving":door,"dispatch":door}
	m.s.stations.resize(machines.size())
	for index in machines.size():
		m.s.stations[index].merge({"cell":machines[index][0],"rotation":machines[index][1],"footprint":machines[index][2]},true)
	for index in m.s.workers.size():
		var at: Vector2i=m.service_cell(index%machines.size())
		m.s.workers[index].cell=[at.x,at.y]
	return m

## The second reader's floors with a machine of several tiles: smoke stands round all of it, not round its first corner.
func large_machines() -> void:
	var m=floor_with([0,5],[[[5,4],0,[3,2]],[[9,2],0,[1,1]],[[9,7],0,[1,1]]])
	check(m.valid_layout() and Minute.start(m).contains("alarm sounds"),"a floor with a large machine")
	var run: Dictionary=Minute.data(m).minute
	check(run.smoke==[[5,4],[6,4],[7,4],[5,5],[6,5],[7,5]] and run.people[2].cell==[9,8],"the alarm is at the large machine: %s" % str(run.smoke))
	for said in [["leave"],["back","leave"],["leave","back"]]:
		run.said=said.filter(func(id): return Minute.offered(run,id))
		check(wrong_walk(run,run.doors,covered(m))=="","nobody walks along the machine that smokes: %s %s" % [said,wrong_walk(run,run.doors,covered(m))])
	check(drawn(run,2).all(func(at): return not in_smoke(run,at,covered(m))),"the third operator goes round it: %s" % str(drawn(run,2)))
	# b) Its operator stands against its front, in the smoke, two tiles from its first corner too.
	for at in [[5,6],[7,6],[8,5]]:
		for person in run.people: person.cell=at
		run.said=[]
		run.you=[7,8]
		check(Minute.runner(run)==-1,"who stands at the machine that smokes is not sent farther in: %s" % str(at))
	# The replay shows the smoke on the same tiles.
	var replay=Replay.new(m,run)
	var shown: Array=replay.smoke
	replay.free()
	for y in 10: for x in 12: check((Vector2i(x,y) in shown)==in_smoke(run,[x,y],covered(m)),"smoke in the replay at %d,%d" % [x,y])
	# c) The far end of the machine touches the only door.
	m=floor_with([11,5],[[[8,5],0,[3,1]]])
	check(m.valid_layout() and Minute.start(m)==Minute.NO_WAY and not Minute.data(m).has("minute"),"the blocked door is named")
	# A machine of an odd shape: no smoke in the corner that it leaves free.
	m=floor_with([0,5],[[[6,1],0,[4,4]]])
	m.s.stations[0].shape=["####","#...","#...","#..."]
	Minute.start(m)
	check(Minute.data(m).minute.smoke.size()==7 and Minute.smoky(Minute.data(m).minute.smoke,Vector2i(9,1)) and not Minute.smoky(Minute.data(m).minute.smoke,Vector2i(9,4)),"smoke follows the tiles that the machine covers")
	check(Model.valid_systems(m.s),"and such a drill can be saved")

## The second reader's closed corner at 11,0: no way leads out of it, so nobody takes a break there, and nobody is drilled there.
func closed_corner() -> void:
	var m=floor_with([0,5],[[[10,0],0,[1,1]],[[11,1],1,[1,1]],[[5,2],0,[1,1]]])
	for turn in 30: m.s.minute+=1
	for index in 3: m.s.workers[index].cell=[[10,1],[10,1],[5,3]][index]
	m.s.workers.resize(3)
	check(m.valid_layout() and Minute.start(m,{"hour":"break","detail":"none"}).contains("alarm sounds"),"a break beside the closed corner")
	var run: Dictionary=Minute.data(m).minute
	check(run.smoke==[[10,0]] and run.people.all(func(one): return one.cell!=[11,0]),"nobody sits where no way leads out: %s" % str(run.people.map(func(one): return one.cell)))
	run.said=["leave"]
	check(wrong_walk(run,run.doors,covered(m))=="","and nobody walks over a machine: "+wrong_walk(run,run.doors,covered(m)))
	for worker in m.s.workers: worker.cell=[11,0]
	check(Minute.start(m)==Minute.NO_WAY,"with somebody shut in there, that comes first")

## Floors of every kind: nobody walks into the smoke whatever is said, and on each of them some play is good.
func many_floors() -> void:
	var plays: Array=[]
	for extra in [[],["contractor"],["back"],["still"],["fear"],["back","contractor"],["back","still"],["back","fear"],["contractor","still"],["contractor","fear"],["still","fear"]]:
		for order in orders(["leave"]+extra): plays.append(order+["what","where","who"])
	var seen: Dictionary={"floors":0,"refused":0,"large":0,"two doors":0,"beside the door":0,"starts in the smoke":0,"sent":0,"break":0,"locked":0,"odd shape":0}
	for seed_of in 24:
		var chance:=RandomNumberGenerator.new()
		chance.seed=seed_of
		var m=business()
		var wide: int=[12,12,16,20][seed_of%4]
		var tall: int=[10,10,12,14][seed_of%4]
		m.s.site={"width":wide,"height":tall,"receiving":[0,5],"dispatch":[wide-1,chance.randi_range(0,tall-1)] if seed_of%2==1 else [0,5]}
		if seed_of%6==0: m.s.stations.resize(1)
		for attempt in 400:
			for index in m.s.stations.size():
				var station: Dictionary=m.s.stations[index]
				station.cell=[chance.randi_range(0,wide-2),chance.randi_range(0,tall-2)]
				station.rotation=chance.randi_range(0,3)
				station.footprint=[[1,1],[2,1],[2,2],[3,2]][chance.randi_range(0,3)]
				station.erase("shape")
				if station.footprint==[3,2] and index%2==0: station.shape=["###","#.."]
			if seed_of%3==0: m.s.stations[0].cell=[1,5]
			for index in m.s.workers.size():
				var at: Vector2i=m.service_cell(index%m.s.stations.size())
				m.s.workers[index].cell=[at.x,at.y]
			if m.valid_layout(): break
		if not m.valid_layout(): continue
		seen.floors+=1
		var doors: Array=[m.s.site.receiving,m.s.site.dispatch]
		var changes: Array=[{},{"hour":"break","detail":"none"}]
		if doors[0]!=doors[1]: changes.append({"hour":"now","detail":"door"})
		for turn in m.s.stations.size()*changes.size():
			var change: Dictionary=changes[turn%changes.size()]
			var open: Array=[doors[0]] if change.get("detail","")=="door" else doors
			var said: String=Minute.start(m,change)
			if said==Minute.NO_WAY:
				seen.refused+=1
				check(seed_of%6==0,"only where the one machine stands at the one door: floor %d %s" % [seed_of,change])
				continue
			var run: Dictionary=Minute.data(m).minute
			if m.s.stations.any(func(station): return station.footprint!=[1,1]): seen.large+=1
			if m.s.stations.any(func(station): return station.has("shape")): seen["odd shape"]+=1
			if open.size()>1 and doors[0]!=doors[1]: seen["two doors"]+=1
			if seed_of%3==0: seen["beside the door"]+=1
			if change.get("hour","")=="break": seen["break"]+=1
			if change.get("detail","")=="door": seen.locked+=1
			if run.people.any(func(one): return in_smoke(run,one.cell,covered(m))): seen["starts in the smoke"]+=1
			var good: bool=false
			for play in plays:
				if good and not "back" in play: continue # the walks of the others are the same in every play
				run.said=[]
				for id in play: if Minute.offered(run,id): run.said.append(id)
				if Minute.used(run).words>Minute.WORDS: continue
				if run.said.has("back"): seen.sent+=1
				var fault: String=wrong_walk(run,open,covered(m))
				if fault!="":
					check(false,"floor %d, %s, %s: %s" % [seed_of,change,run.said,fault])
					break
				good=good or Minute.result(run).next=="good"
			check(good,"some play is good on floor %d, %s, smoke at %s, people at %s, you at %s" % [seed_of,change,run.smoke,run.people.map(func(one): return one.cell),run.you])
			run.said=[]
	check(seen.values().all(func(many): return many>0) and seen.floors==24,"every kind of floor was there: %s" % str(seen))

func orders(list: Array) -> Array:
	if list.size()<2: return [list]
	var out: Array=[]
	for first in list: for rest in orders(list.filter(func(one): return one!=first)): out.append([first]+rest)
	return out

func who_is_here() -> void:
	var m=business()
	var crew: int=m.s.workers.size()
	m.s.workers[0].break_until=m.s.minute+20
	Minute.start(m)
	check(m.s[Minute.KEY].minute.people[0].kind=="crew_break" and m.s[Minute.KEY].minute.people.size()==crew+1,"who is on a break is still in the building")
	m.s.workers[0].personal_leave=[[0,600]]
	m.s.workers[1].incident_absences=[[0,600]]
	Minute.start(m)
	check(m.s[Minute.KEY].minute.people.size()==crew-1,"who is on leave or sick is not")
	m.s.workers[2].departed=0
	Minute.start(m)
	check(m.s[Minute.KEY].minute.people.size()==crew-2,"nor is who has left the company")
	check(Minute.data(m).minute.people.all(func(one): return one.name!=m.s.workers[2].name),"by name")
	for worker in m.s.workers: worker.departed=0
	check(Minute.start(m).contains("Nobody from the crew"),"no drill with nobody")
	var empty=business()
	empty.s.stations.clear()
	check(Minute.start(empty).contains("Place a machine") and not empty.s.get(Minute.KEY,{}).has("minute"),"nor on an empty floor")
	var guest=business()
	Authority.add_contractor(guest,"Ola Berg","Ola Service",[0])
	Authority.sign(guest,0,true)
	Minute.start(guest)
	check(Minute.data(guest).minute.people.back().name=="Ola Berg","a contractor who is signed in plays the part")

func saves() -> void:
	var m=business()
	check(Minute.valid_state(m.s),"an older save has no such section")
	Minute.start(m)
	Minute.say(m,"leave")
	var copy=Model.new()
	copy.s=JSON.parse_string(JSON.stringify(m.s))
	check(Model.valid_systems(copy.s),"a save in the middle of the minute is valid")
	check(Minute.say(copy,"what")=="Said." and Minute.say(m,"what")=="Said." and JSON.stringify(Minute.play(copy.s[Minute.KEY].minute))==JSON.stringify(Minute.play(m.s[Minute.KEY].minute)),"and goes on the same after loading")
	# Before the smoke stood round the whole machine, a save kept one tile.
	var older: Dictionary=copy.s.duplicate(true)
	older[Minute.KEY].minute.smoke=older[Minute.KEY].minute.smoke[0]
	check(older[Minute.KEY].minute.smoke.size()==2 and Model.valid_systems(older) and JSON.stringify(Minute.play(older[Minute.KEY].minute))==JSON.stringify(Minute.play(copy.s[Minute.KEY].minute)),"an older save with one tile of smoke goes on")
	for turn in 200: m.tick()
	check(Minute.say(m,"where")=="Said." and Minute.valid_state(m.s),"a minute left open goes on later in the shift")
	check(Sites.FLOOR_KEYS.has(Minute.KEY),"a second site has its own drills")
	for broken in [["said",["leave","leave"]],["said",["nothing like it"]],["said",["leave","calm","what","where","who"]],["people",[]],["you",[0]],["smoke",[]],["smoke",[[0]]],["smoke",[[1,2],3]],["closed",1],["at",99999],["machine",""],["floor",["xyz"]],["floor",[]],["doors",[]],["doors",[[0]]]]:
		var bad: Dictionary=copy.s.duplicate(true)
		bad[Minute.KEY].minute[broken[0]]=broken[1]
		check(not Model.valid_systems(bad),"refused: %s %s" % broken)
	for broken in [["kind","ghost"],["name",""],["path",[[0,0]]],["cell",[-1,0]],["far",-1]]:
		var bad: Dictionary=copy.s.duplicate(true)
		bad[Minute.KEY].minute.people[0][broken[0]]=broken[1]
		check(not Model.valid_systems(bad),"refused person: %s" % broken[0])
	var source: String=FileAccess.get_file_as_string("res://game/sim/first_minute.gd")
	check(not source.contains("rand") and not source.contains("res://game/ui"),"no chance and no interface in the model")

func named(what: String) -> Button:
	return game.report_links.get_node_or_null(what)

func key(code: int) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=down
		root.push_input(event)
		await process_frame
		await process_frame

func screen() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var m=business()
	game.model=m
	game.ghost=m.copy_model()
	for turn in 25: m.tick()
	game.refresh()
	open_tab("Emergency drills")
	press("Practise the first minute")
	await process_frame
	await process_frame
	check(page().contains("This is a drill") and page().contains("Draft, not reviewed") and page().contains("assumptions"),"a player who opens it knows that it is a drill: "+page())
	named("Alarm").grab_focus()
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	check(m.s[Minute.KEY].minute.said.is_empty() and page().contains("0:00 of 1:00"),"a second Enter on the alarm says nothing")
	named("Say_leave").grab_focus()
	await key(KEY_ENTER)
	await key(KEY_ENTER)
	check(m.s[Minute.KEY].minute.said==["leave"] and named("Say_leave").disabled and page().contains("33 of 40 words left"),"one press says one sentence: "+page())
	check(page().contains("WHAT YOU SEE FROM THE DOOR") and not page().contains("PRACTISE NEXT"),"during the minute only what can be seen from the door")
	# Back to the tab, on with the shift, and back into the same minute.
	press("Emergency drills")
	check(page().contains("NEXT DRILL"),"back to the drills: "+page().left(80))
	m.tick()
	press("Practise the first minute")
	check(page().contains("33 of 40 words left"),"the minute waits for the player")
	named("RunOut").pressed.emit()
	await process_frame
	check(page().contains("WHAT EACH PERSON DID") and page().contains("PRACTISE NEXT") and m.s.workers.all(func(worker): return page().contains(str(worker.name))),"every person's minute is written out")
	var replay=game.session_panels.briefing.get_children().filter(func(part): return part is Replay)[0]
	check(replay.second==0 and replay.outside()==0,"the replay starts with everybody inside")
	for turn in 14: named("StepOn").pressed.emit()
	check(replay.second==60 and replay.outside()==Minute.result(m.s[Minute.KEY].minute).out and replay.tooltip_text.contains("60"),"and ends with who was out")
	named("StepBack").pressed.emit()
	check(replay.second==55,"step by step")
	named("PlayMinute").pressed.emit()
	check(replay.second==0 and replay.moving.is_running(),"or as a film")
	game.reduced_motion=true
	named("PlayMinute").pressed.emit()
	check(replay.second==0 and replay.moving.is_running(),"which jumps in steps with reduced motion")
	named("StepOn").pressed.emit()
	check(replay.second==5 and not replay.moving.is_running(),"a step stops the film")
	await process_frame
	replay.queue_redraw()
	await process_frame
	check(replay.custom_minimum_size.y>100 and replay.size.x>200,"the floor has room: %s" % replay.size)
	# A floor with no clear way out says so in place of the button, here and in the series.
	var kept: Array=m.s.stations
	m.s.stations=[kept[0].duplicate(true)]
	m.s.stations[0].cell=[1,5]
	press("Repeat until it holds")
	await process_frame
	check(page().contains("no clear way out") and named("NextAlarm")==null,"said before the next drill: "+page())
	press("Emergency drills")
	press("Practise the first minute")
	await process_frame
	check(page().contains("no clear way out") and named("Alarm")==null,"and on the page of the minute: "+page())
	m.s.stations=kept
	root.size=Vector2i(844,390)
	for frame in 4: await process_frame
	var pages=game.operations_desk.safety_management
	pages.open_drills()
	press("Practise the first minute")
	for frame in 4: await process_frame
	named("Alarm").pressed.emit()
	for frame in 4: await process_frame
	check(links().all(func(button): return button.size.x<=game.report_scroll.size.x+1.0) and named("Say_what").size.y*root.get_final_transform().get_scale().y>=24.0,"on a phone every sentence fits and can be pressed: %s" % named("Say_what").size)
	L.select_locale("es")
	pages.open_drills()
	press(L.t("Practise the first minute"))
	check(page().contains("SIMULACRO · humo en") and links().any(func(button): return button.text.contains("Parad todo")),"in Spanish: "+page())
	named("RunOut").pressed.emit()
	for leftover in ["WHAT EACH","The call","Words:"," is out","hears"]: check(not page().contains(leftover),"no English left: "+leftover)
	L.select_locale("en")
	root.size=Vector2i(1440,900)
