extends "res://tests/test_case.gd"

## #132: the class market's authority, its saved state (ACC-1610, ACC-1611, ACC-1612) and its network host
## (ACC-1613), reached over a real local connection, and its #1015 security fixes (ACC-2300).
const Session=preload("res://game/sim/market_session.gd")
const Host=preload("res://game/market_host.gd")
const Market=preload("res://game/sim/market.gd")
const ROUND=2

var folder: String="user://market_session_tests"

func run() -> void:
	clear()
	authority()
	saved_state()
	network()
	clear()
	if failures.is_empty(): print("PASS: market session %d checks: ACC-1610 ACC-1611 ACC-1612 ACC-1613 ACC-2300 " % checks)
	quit(0 if failures.is_empty() else 1)

func clear() -> void:
	for sub in ["a","b","c","d"]:
		var path: String=folder.path_join(sub)
		if not DirAccess.dir_exists_absolute(path): continue
		for name in DirAccess.get_files_at(path): DirAccess.remove_absolute(path.path_join(name))

func code_of(session, firm: int, role: String) -> String:
	for code in session.codes:
		if session.codes[code]==[firm,role]: return code
	return ""

func send(session, code: String, changes: Dictionary, id: String="c1", extra: Dictionary={}) -> Dictionary:
	var firm: int=session.codes[code][0]
	return session.handle({"code":code,"action":"decide","id":id,"round":session.rounds+1,"revision":session.revisions[firm],"changes":changes}.merged(extra,true))

func play(session) -> void:
	session.handle({"code":session.host_code,"action":"run","round":session.rounds+1})
	while not session.running.is_empty(): session.step()

## Everything the market holds, as text, so two markets compare exactly.
func state(session) -> String:
	return var_to_str([session.rounds,session.market.step,session.market.report,
		session.market.firms.map(func(firm): return [firm.model.s,firm.price,firm.markets,firm.checks,firm.passes]),session.drafts,session.revisions])

func authority() -> void:
	check(Session.open(folder.path_join("a"),31,0) is String and Session.open(folder.path_join("a"),20,11) is String and Session.open(folder.path_join("a"),1,0) is String,"A market holds 2 to 30 firms.")
	var thirty=Session.open(folder.path_join("d"),27,3,0,ROUND)
	check(thirty.market.firms.size()==30 and thirty.codes.size()==81,"Thirty firms open, each team with a code per role.")
	var session=Session.open(folder.path_join("a"),2,1,7,ROUND)
	var sales: String=code_of(session,0,"sales")
	var ops: String=code_of(session,0,"operations")
	var before: String=state(session)
	for bad in [null,[],"x",{},{"code":sales},{"code":"nope","action":"view"},{"code":sales,"action":"run","round":1},{"code":session.host_code,"action":"decide"}]:
		check(not session.handle(bad).ok,"A malformed or unknown request is refused.")
	check(not send(session,sales,{"supplier":0}).ok and not send(session,ops,{"price":800}).ok,"A role changes only its own choices.")
	for bad in [{"price":0},{"price":8.5},{"price":"800"},{"price":{"object":1}},{"markets":[0,0]},{"markets":[9]},{"markets":"all"},{}]:
		check(not send(session,sales,bad).ok,"A wrong value is refused.")
	check(not send(session,ops,{"upgrade":999}).ok and not send(session,ops,{"fixture":1}).ok,"A machine that is not there is refused.")
	check(not send(session,sales,{"price":800},"x".repeat(41)).ok,"A long command id is refused.")
	check(not send(session,sales,{"price":800},"c0",{"round":2}).ok and not send(session,sales,{"price":800},"c0",{"revision":3}).ok,"A closed round or a stale revision is refused.")
	check(state(session)==before,"Refusals change nothing.")
	var first: Dictionary=send(session,sales,{"price":800},"c1")
	check(first.ok and first.revision==1 and session.drafts[0].price==800,"A valid decision is accepted.")
	check(send(session,sales,{"price":800},"c1",{"revision":0})==first and session.revisions[0]==1,"The same command again has no second effect.")
	check(not send(session,sales,{"price":900},"c1").ok and session.drafts[0].price==800,"A used command id cannot carry another change.")
	var team: Dictionary=session.handle({"code":sales,"action":"view"})
	var mate: Dictionary=session.handle({"code":ops,"action":"view"})
	check(team.draft==mate.draft and team.table==mate.table and team.firm==1,"Team mates see one firm.")
	check(not var_to_str(team).contains(session.host_code) and not var_to_str(team).contains(code_of(session,1,"sales")),"A team never sees another code.")
	var rival: Dictionary=session.handle({"code":code_of(session,1,"sales"),"action":"view"})
	check(rival.draft.price==900 and rival.table==team.table,"Another firm sees the public table, not this team's decision.")
	check(session.handle({"code":session.host_code,"action":"run","round":1}).ok,"The instructor runs the round.")
	check(not session.handle({"code":session.host_code,"action":"run","round":1}).ok,"Pressed twice, it runs once.")
	# #153: two classes are two folders, and the code alone decides whose market is reached.
	check([sales,session.host_code].all(func(code): return thirty.handle({"code":code,"action":"view","folder":folder.path_join("a")}).reason==thirty.handle({"code":"nope","action":"view"}).reason),
		"Another class's codes are refused like codes that never existed.")
	check(not send(session,sales,{"price":700},"late").ok,"No decision lands while the round runs.")
	check(send(session,sales,{"price":800},"c1",{"revision":0})==first,"A retry after the lock still gets its first reply.")
	while not session.running.is_empty(): session.step()
	check(session.rounds==1 and session.market.step==ROUND and session.market.firms[0].price==800,"The round runs its shifts with the team's price.")
	check(not session.handle({"code":session.host_code,"action":"run","round":1}).ok,"A finished round does not run again.")
	check(session.handle({"code":sales,"action":"view"}).table.all(func(row): return row.orders!=null),"Every firm's result is public after the round.")
	play(session)
	check(session.market.firms[0].price==800 and session.rounds==2,"A choice nobody sends stays as it was.")

func saved_state() -> void:
	var kept=Session.open(folder.path_join("b"),2,1,7,ROUND)
	var sales: String=code_of(kept,0,"sales")
	var accepted: Dictionary=send(kept,sales,{"price":820})
	send(kept,code_of(kept,0,"operations"),{"fixture":true},"f1")
	play(kept)
	send(kept,sales,{"price":840},"c2")
	var reopened=Session.open(folder.path_join("b"),5,5,99,9)
	check(not reopened is String and reopened.teams==2 and reopened.shifts==ROUND and reopened.codes==kept.codes and reopened.host_code==kept.host_code,"A saved session keeps its own setup and codes.")
	check(state(reopened)==state(kept),"The reopened market is the saved one.")
	check(send(reopened,sales,{"price":820},"c1",{"revision":0})==accepted,"Command receipts survive a restart.")
	play(kept)
	play(reopened)
	check(state(reopened)==state(kept),"Both play the next round alike.")
	# A host stopped in the middle of a round reopens at the last finished one.
	kept.handle({"code":kept.host_code,"action":"run","round":kept.rounds+1})
	kept.step()
	var resumed=Session.open(folder.path_join("b"))
	check(resumed.rounds==2 and resumed.running.is_empty() and resumed.market.step==2*ROUND,"A half-run round is not published.")
	var file=FileAccess.open(folder.path_join("b").path_join("market.save"),FileAccess.WRITE)
	file.store_string("not a market")
	file.close()
	check(Session.open(folder.path_join("b")) is String and FileAccess.get_file_as_string(folder.path_join("b").path_join("market.save"))=="not a market","An unreadable session is refused and left as it is.")

## One request over a real connection; the host is polled by hand. `rest` follows a moment later.
func request(host, text: String, rest: String="") -> String:
	var peer=StreamPeerTCP.new()
	peer.connect_to_host("127.0.0.1",host.server.get_local_port())
	var sent: bool=false
	var got:=PackedByteArray()
	var start: int=Time.get_ticks_msec()
	while Time.get_ticks_msec()-start<5000:
		peer.poll()
		host.poll()
		if peer.get_status()==StreamPeerTCP.STATUS_CONNECTED:
			if not sent:
				peer.put_data(text.to_utf8_buffer())
				sent=true
			elif not rest.is_empty() and Time.get_ticks_msec()-start>100:
				peer.put_data(rest.to_utf8_buffer())
				rest=""
			if peer.get_available_bytes()>0: got.append_array(peer.get_data(peer.get_available_bytes())[1])
		elif sent: break
		OS.delay_msec(1)
	return got.get_string_from_utf8()

func api(host, body: String, type: String="application/json") -> String:
	return request(host,"POST /api HTTP/1.1\r\nHost: 127.0.0.1:8910\r\nContent-Type: %s\r\nContent-Length: %d\r\n\r\n%s" % [type,body.length(),body])

func look(host, code: String) -> Dictionary:
	var answer: String=api(host,JSON.stringify({"code":code,"action":"view"}))
	return JSON.parse_string(answer.get_slice("\r\n\r\n",1))

## #1015: the fixes of docs/SECURITY_REVIEW_MARKET.md.
func security(host) -> void:
	for named in ["evil.example","evil.example:8910","192.168.1.5.evil.example",""]:
		check(request(host,"GET / HTTP/1.1\r\nHost: %s\r\n\r\n" % named).begins_with("HTTP/1.1 421"),"A site renamed to this computer is refused: '%s'." % named)
	for typed in ["localhost:8910","[::1]:8910","10.0.0.2"]:
		check(request(host,"GET / HTTP/1.1\r\nHost: %s\r\n\r\n" % typed).begins_with("HTTP/1.1 200"),"An address typed as a number is served: %s." % typed)
	check(request(host,"GET / HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n").contains("frame-ancestors 'none'"),"No other site can frame the page.")
	check(request(host,"GET / HTTP/1.1\r\nHo","st: 127.0.0.1\r\n\r\n").begins_with("HTTP/1.1 200"),"A request that arrives in pieces is still answered.")
	var held: Array=[]
	for i in Host.MAX_PER_ADDRESS+4:
		var peer=StreamPeerTCP.new()
		peer.connect_to_host("127.0.0.1",host.server.get_local_port())
		held.append(peer)
	var start: int=Time.get_ticks_msec()
	while Time.get_ticks_msec()-start<2000:
		for peer in held: peer.poll()
		host.poll()
		OS.delay_msec(5)
	check(host.clients.size()==Host.MAX_PER_ADDRESS,"One computer holds at most %d connections: %d." % [Host.MAX_PER_ADDRESS,host.clients.size()])
	for peer in held: peer.disconnect_from_host()
	host.poll()
	host.clients.clear()

func network() -> void:
	var host=Host.new()
	host.session=Session.open(folder.path_join("c"),2,0,3,ROUND)
	host.warned=true
	check(host.start(0,"127.0.0.1")==OK,"The host listens when started.")
	var a: String=code_of(host.session,0,"sales")
	var b: String=code_of(host.session,1,"sales")
	var page: String=request(host,"GET / HTTP/1.1\r\nHost: 127.0.0.1:8910\r\n\r\n")
	check(page.begins_with("HTTP/1.1 200") and page.contains("Class market") and not page.contains(host.session.host_code) and not page.contains(a),"The page is served and holds no code.")
	# #1015: the review accepts 'unsafe-inline' only while no outside text can reach the page as markup.
	for sink in ["innerHTML","outerHTML","insertAdjacentHTML","document.write"]:
		check(not page.contains(sink),"The page writes text only, never markup: %s." % sink)
	check(request(host,"GET /market.save HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n").begins_with("HTTP/1.1 404"),"No file is served.")
	check(api(host,"{}","text/plain").begins_with("HTTP/1.1 415"),"A form from another site is refused.")
	check(api(host,"{").begins_with("HTTP/1.1 400") and api(host,"x".repeat(Host.MAX_BODY+1)).begins_with("HTTP/1.1 413"),"A broken or oversized body is refused.")
	check(request(host,"GET / HTTP/1.1\r\nX: "+"x".repeat(Host.MAX_HEAD)).begins_with("HTTP/1.1 431"),"Endless headers are refused.")
	check(api(host,"[".repeat(2000)).begins_with("HTTP/1.1 400"),"Deep nesting is refused.")
	check(api(host,JSON.stringify({"code":"zz","action":"view"})).contains("\"ok\":false"),"An unknown code learns nothing.")
	security(host)
	var before_a: Dictionary=look(host,a)
	var change: Dictionary={"code":a,"action":"decide","id":"n1","round":int(before_a.round),"revision":int(before_a.revision),"changes":{"price":810}}
	check(api(host,JSON.stringify(change)).contains("\"revision\":1"),"A decision arrives over the network.")
	api(host,JSON.stringify({"code":host.session.host_code,"action":"run","round":1}))
	while not host.session.running.is_empty(): host.session.step()
	# Both clients dropped with each request; they join again and see the same market.
	var after_a: Dictionary=look(host,a)
	var after_b: Dictionary=look(host,b)
	check(after_a.round==2 and after_b.round==2 and after_a.table==after_b.table and after_a.table.size()==2,"Two clients see the same market after reconnecting.")
	var again=Host.new()
	again.session=Session.open(folder.path_join("c"))
	again.warned=true
	again.start(0,"127.0.0.1")
	check(look(again,a).table==after_a.table and look(again,b).table==after_b.table,"They see it too after the host restarts.")
	var near: Array=["127.0.0.1","::1","10.1.2.3","172.16.0.9","172.31.255.1","192.168.1.20","169.254.3.4","fe80::1","fd12:3456::1"]
	var far: Array=["8.8.8.8","172.15.0.1","172.32.0.1","100.64.0.1","2001:db8::1","192.169.0.1"]
	check(near.all(Host.local_peer) and not far.any(Host.local_peer),"Only this computer and private networks are served.")
	check(Host.options(PackedStringArray(["--market-host","teams=6","port=9000","junk=1"])).teams=="6" and not Host.requested(PackedStringArray([])),"The host starts only on request.")
	host.server.stop()
	again.server.stop()
	host.free()
	again.free()
