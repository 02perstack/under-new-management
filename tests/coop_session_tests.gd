extends "res://tests/test_case.gd"

## #209: one factory run by several players. Its authority, duties and shared decisions; the same tile asked for twice;
## watchers; the saved factory; and the whole of it over a real local connection.
const Coop=preload("res://game/sim/coop_session.gd")
const Host=preload("res://game/coop_host.gd")
const Page=preload("res://game/coop_page.gd")
const L=preload("res://game/ui/localization.gd")
const FOLDER="user://coop_session_tests"
var sent: int=0

func run() -> void:
	clear()
	duties()
	one_tile()
	shared()
	resume()
	network()
	clear()
	if failures.is_empty(): print("PASS: shared factory %d checks: duties, one tile asked for twice, shared decisions, watchers, continuity and network." % checks)
	quit(0 if failures.is_empty() else 1)

func clear() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	for sub in DirAccess.get_directories_at(FOLDER):
		for name in DirAccess.get_files_at(FOLDER.path_join(sub)): DirAccess.remove_absolute(FOLDER.path_join(sub).path_join(name))

## What player `player` (from 0) sends; every call is a command of its own unless `id` says otherwise.
func ask(session, player: int, request: Dictionary, id: String="") -> Dictionary:
	sent+=1
	return session.handle({"code":session.codes[player],"id":id if not id.is_empty() else "c%d" % sent}.merged(request))

func build(kind: int, to: Array) -> Dictionary: return {"action":"do","what":"build","kind":kind,"to":to}

func duties() -> void:
	check(Coop.open(FOLDER.path_join("a"),1) is String and Coop.open(FOLDER.path_join("a"),7) is String,"two to six players")
	var two=Coop.open(FOLDER.path_join("a"),2)
	check(two.duties(0)==["floor","crew"] and two.duties(1)==["supply"],"two players share out all three duties")
	var six=Coop.open(FOLDER.path_join("b"),6)
	check(range(6).map(six.duties)==[["floor"],["supply"],["crew"],["floor"],["supply"],["crew"]],"six players hold each duty twice")
	var three=Coop.open(FOLDER.path_join("c"),3)
	var cash: int=three.model.s.cash
	check(not ask(three,1,build(0,[1,4])).ok and not ask(three,2,build(0,[1,4])).ok and three.model.s.cash==cash,"a player without the duty changes nothing")
	check(ask(three,0,build(0,[1,4])).ok and three.model.s.stations.size()==1,"the player with the duty builds")
	check(ask(three,1,{"action":"do","what":"buy","kind":0,"supplier":0}).ok and three.model.s.supply.incoming.size()==1,"another one buys material")
	check(ask(three,2,{"action":"do","what":"limit","to":5}).ok and three.model.s.cap==5 and not ask(three,2,{"action":"do","what":"limit","to":5}).ok,"a third one sets the limit, once")
	check(ask(three,2,{"action":"do","what":"train","person":0}).ok and three.model.s.workers[0].training>0,"and teaches people")
	check(ask(three,0,{"action":"do","what":"move","at":[1,4],"to":[2,4]}).ok and three.model.s.stations[0].cell==[2,4],"a machine is moved by the tile it stands on")
	check(not ask(three,1,{"action":"do","what":"service","at":[1,4]}).ok,"and is no longer found where it was")
	check(three.view(-1).done.map(func(line): return line.by)==[1,3,3,2,1],"everybody reads who did what: %s" % [three.view(-1).done])
	check(ask(three,0,{"action":"do","what":"sell","at":[2,4]}).ok and three.model.s.stations.is_empty(),"a machine is sold")
	for bad in [{"action":"do"},{"action":"do","what":"build"},{"action":"do","what":"build","kind":99,"to":[3,4]},{"action":"do","what":"build","kind":0,"to":[3.5,4]},{"action":"do","what":"build","kind":0,"to":"3,4"},{"action":"do","what":"build","kind":0,"to":[3,4],"turn":9},
		{"action":"do","what":["build"]},{"action":"nothing"},{"action":"propose","what":"sell"},{"action":"reply","proposal":1,"yes":true},{"action":"stop"}]:
		var before: String=var_to_str(three.model.s)
		var answer: Dictionary=ask(three,0,bad)
		check(not answer.ok and not str(answer.reason).is_empty() and var_to_str(three.model.s)==before,"refused with a reason, and nothing changed: %s" % [bad])
	for bad in [null,[],"x",{},{"code":three.codes[0]},{"code":"nope","action":"view"},{"code":three.codes[0],"action":"stop"},{"code":three.codes[0],"action":"stop","id":"x".repeat(41)}]: check(not three.handle(bad).ok,"not a request: %s" % [bad])

func one_tile() -> void:
	var six=Coop.open(FOLDER.path_join("d"),6)
	var cash: int=six.model.s.cash
	var first: Dictionary=ask(six,0,build(0,[3,4]),"same")
	var spent: int=cash-int(six.model.s.cash)
	var second: Dictionary=ask(six,3,build(1,[3,4]),"same")
	check(first.ok and not second.ok and second.reason.contains("Choose free floor tiles") and six.model.s.stations.size()==1,"two players want one tile: one builds, the other reads why not: %s" % [second])
	check(spent==int(Coop.Model.PRICES[0]) and cash-int(six.model.s.cash)==spent,"and it is paid for once")
	check(ask(six,0,build(0,[3,4]),"same").ok and six.model.s.stations.size()==1 and cash-int(six.model.s.cash)==spent,"the same command sent again has its first answer and no second effect")
	check(not ask(six,0,build(0,[5,4]),"same").ok,"its id cannot carry another change")

func shared() -> void:
	var two=Coop.open(FOLDER.path_join("e"),2)
	for entry in [[0,[1,4]],[1,[3,4]],[2,[5,4]]]: ask(two,0,build(entry[0],entry[1]))
	for lot in 2: ask(two,1,{"action":"do","what":"buy","kind":0,"supplier":0})
	check(not ask(two,0,{"action":"propose","what":"next"}).ok,"the next shift waits for the end of this one")
	check(ask(two,0,{"action":"propose","what":"start"}).ok and not two.running,"a proposal alone starts nothing")
	check(not ask(two,1,{"action":"propose","what":"start"}).ok,"one question at a time")
	var n: int=two.proposal.n
	check(not ask(two,0,{"action":"reply","proposal":n,"yes":true}).ok and not two.running,"nobody agrees with themselves")
	check(ask(two,1,{"action":"reply","proposal":n,"yes":false}).ok and two.proposal.is_empty() and not two.running,"a no closes it")
	ask(two,0,{"action":"propose","what":"start"})
	check(not ask(two,1,{"action":"reply","proposal":n,"yes":true}).ok,"an answer to the old question does not count")
	check(ask(two,1,{"action":"reply","proposal":two.proposal.n,"yes":true}).ok and two.running,"the second player agrees and the clock runs")
	two.step(5.0)
	check(int(two.model.s.minute)==10,"two minutes a second: %d" % two.model.s.minute)
	check(two.handle({"code":two.watch_code,"action":"view"}).running and not two.handle({"code":two.watch_code,"action":"stop","id":"w"}).ok and two.running,"a watcher sees it run and cannot stop it")
	check(ask(two,1,{"action":"stop"}).ok and not two.running,"any player stops it")
	ask(two,1,{"action":"propose","what":"start"})
	ask(two,0,{"action":"reply","proposal":two.proposal.n,"yes":true})
	two.seen={}
	two.step(1.0)
	check(not two.running,"it stops when nobody is there")
	two.running=true
	while two.running:
		two.seen={0:Time.get_ticks_msec()}
		two.step(5.0)
	check(two.model.shift_ended() and two.model.s.completed>0,"the shift closes with orders delivered: %d" % two.model.s.completed)
	var page=Host.new()
	page.session=two
	var before=two.model.s.get("harm")
	two.model.s.erase("harm")
	check(page.translated(two.view(0)).paid=="","ACC-6252: nobody paid, so the page says nothing")
	two.model.HarmCheck.note(two.model,0,"worn",-1,"",1)
	check(page.translated(two.view(-1)).paid.contains(str(two.model.s.workers[0].name)) and page.CoopPage.html().find('id="paid"')<page.CoopPage.html().find('id="clock"'),"players and watchers read who paid, above the figures")
	# The same finished campaign, once with and once without somebody who paid: only the clean one says "won".
	var real=two.model
	two.model=real.copy_model()
	two.model.s.erase("harm")
	two.model.s.business.erase("chapters")
	two.model.s.business.sector=two.model.SECTORS.size()-1
	two.model.s.completed=two.model.delivery_target()
	two.model.s.late=0
	two.model.s.cash=50000
	check(two.model.business_goal_met() and two.view(0).won and two.view(-1).won,"fixture: the goal is met and nobody paid, so the campaign is won")
	two.model.HarmCheck.note(two.model,0,"worn",-1,"",1)
	check(two.model.business_goal_met() and not two.view(0).won and not two.view(-1).won,"somebody paid, so no player and no watcher reads that it is won")
	two.model=real
	two.model.s.erase("harm")
	if before!=null: two.model.s.harm=before
	page.free()
	var problem: Dictionary=two.Problems.tomorrow(two.model)
	if not problem.is_empty():
		var id: String=two.Problems.ANSWERS[problem.kind].keys()[-1]
		ask(two,0,{"action":"propose","what":"answer","answer":id})
		var host=Host.new()
		host.session=two
		var told: Dictionary=host.translated(two.view(1)).proposal
		check(told.get("name","")==host.ProblemCard.label_of(two.model,problem,id) and int(told.get("cost",-1))==two.Problems.price(two.model,problem,id),"whoever agrees reads which answer and what it costs: %s" % told)
		host.free()
		ask(two,1,{"action":"reply","proposal":two.proposal.n,"yes":true})
		check(two.Problems.tomorrow(two.model).answer==id,"tomorrow's problem is a shared decision")
	ask(two,0,{"action":"propose","what":"next"})
	check(ask(two,1,{"action":"reply","proposal":two.proposal.n,"yes":true}).ok and int(two.model.s.business.shift)==2,"the next shift opens together")
	ask(two,0,{"action":"propose","what":"expand"})
	ask(two,1,{"action":"reply","proposal":two.proposal.n,"yes":true})
	check(two.model.s.business.project==0 and two.done[0].text.contains("Expansion needs trust"),"what the rules refuse is told to everybody: %s" % [two.done[0]])

func resume() -> void:
	var kept=Coop.open(FOLDER.path_join("e"))
	ask(kept,0,{"action":"propose","what":"start"})
	ask(kept,1,{"action":"reply","proposal":kept.proposal.n,"yes":true})
	ask(kept,1,{"action":"do","what":"buy","kind":0,"supplier":0},"last")
	var again=Coop.open(FOLDER.path_join("e"),6,2)
	check(not again is String and again.codes==kept.codes and again.watch_code==kept.watch_code and var_to_str(again.model.s)==var_to_str(kept.model.s) and again.done==kept.done,"the factory, its codes and its story are there again")
	check(kept.running and not again.running,"with the clock stopped")
	var cash: int=again.model.s.cash
	check(ask(again,1,{"action":"do","what":"buy","kind":0,"supplier":0},"last").ok and again.model.s.cash==cash,"a command from before is not carried out twice")
	var file=FileAccess.open(FOLDER.path_join("c").path_join("factory.save"),FileAccess.WRITE)
	file.store_string("not a factory")
	file.close()
	check(Coop.open(FOLDER.path_join("c")) is String and FileAccess.get_file_as_string(FOLDER.path_join("c").path_join("factory.save"))=="not a factory","an unreadable factory is refused and left as it is")
	check(Host.put_aside(FOLDER.path_join("e")) and not DirAccess.dir_exists_absolute(FOLDER.path_join("e")),"a new factory does not write over the old one")
	var aside: Array=Array(DirAccess.get_directories_at(FOLDER)).filter(func(name): return name.begins_with("e-"))
	check(aside.size()==1 and Coop.open(FOLDER.path_join(aside[0])).codes==kept.codes and Host.put_aside(FOLDER.path_join("nothing")),"which is kept beside it")
	again.store.folder="user://no_such_folder/at_all"
	unsaved(again,cash)

## A change that cannot be saved is taken back, so nobody plays on in a factory that is lost at the next start.
func unsaved(session,cash: int) -> void:
	var stations: int=session.model.s.stations.size()
	check(not ask(session,0,build(0,[1,2])).ok and session.model.s.cash==cash and session.model.s.stations.size()==stations,"what cannot be saved does not happen")

func request(host, text: String) -> String:
	var peer=StreamPeerTCP.new()
	peer.connect_to_host("127.0.0.1",host.server.get_local_port())
	var told: bool=false
	var got:=PackedByteArray()
	var start: int=Time.get_ticks_msec()
	while Time.get_ticks_msec()-start<5000:
		peer.poll()
		host.poll()
		if peer.get_status()==StreamPeerTCP.STATUS_CONNECTED:
			if not told:
				peer.put_data(text.to_utf8_buffer())
				told=true
			if peer.get_available_bytes()>0: got.append_array(peer.get_data(peer.get_available_bytes())[1])
		elif told: break
		OS.delay_msec(1)
	return got.get_string_from_utf8()

func api(host, body: Dictionary) -> Dictionary:
	var text: String=JSON.stringify(body)
	return JSON.parse_string(request(host,"POST /api HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Type: application/json\r\nContent-Length: %d\r\n\r\n%s" % [text.length(),text]).get_slice("\r\n\r\n",1))

func network() -> void:
	L.install()
	var host=Host.new()
	host.session=Coop.open(FOLDER.path_join("f"),2)
	host.warned=true
	check(host.start(0,"127.0.0.1")==OK,"the host opens")
	var page: String=request(host,"GET / HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")
	check(page.begins_with("HTTP/1.1 200") and page.contains("Shared factory") and not host.session.codes.any(page.contains) and not page.contains(host.session.watch_code),"the page is served and holds no code")
	var codes: Array=host.session.codes
	check(api(host,{"code":codes[0],"action":"do","id":"n1","what":"build","kind":0,"to":[1,4]}).ok,"a player builds over the network")
	var seen: Dictionary=api(host,{"code":host.session.watch_code,"action":"view"})
	check(seen.ok and seen.player==0 and seen.duties.is_empty() and seen.machines.size()==1 and not str(seen.goal).is_empty(),"a watcher sees it")
	for code in codes+[host.session.watch_code]: check(not JSON.stringify(seen).contains(code),"no view holds a code")
	L.select_locale("es")
	seen=api(host,{"code":codes[1],"action":"view"})
	check(seen.kinds[0].name==L.t("Cutting") and seen.done[0].text!=host.session.done[0].text and seen.goal.contains("Entrega"),"the answer is in the host's language: %s" % [seen.goal])
	check(not api(host,{"code":codes[1],"action":"do","id":"n2","what":"build","kind":0,"to":[1,4]}).reason.contains("duty"),"a refusal too")
	check(Page.html().contains('lang="es"') and Page.html().contains("Fábrica compartida"),"and the page")
	for key in Page.TEXT+Page.DUTY_NAMES.values()+Page.SHARED_NAMES.values(): check(L.has_spanish(key),"the page has Spanish: "+key)
	L.select_locale("en")
	host.server.stop()
	host.session=null
	host.free()
