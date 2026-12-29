extends "res://tests/test_case.gd"

## #230, #151, #153: the class save host on the provider's own computer. A portable save exported by the game
## in browser X is stored and opened by the game in browser Y (ACC-2340); a stale upload never replaces a newer
## save and a retried upload has one effect (ACC-2341); invalid saves change nothing (ACC-2342); the instructor's
## roster adds and revokes learner codes (ACC-2343); one class or learner cannot reach another's save (ACC-2344);
## the store reopens from disk (ACC-2345); it all works over a real local connection (ACC-2346), and every word of it has Spanish (ACC-2347).
const Store=preload("res://game/sim/save_store.gd")
const Host=preload("res://game/save_host.gd")
const MarketHost=preload("res://game/market_host.gd")
const L=preload("res://game/ui/localization.gd")

var folder: String="user://save_host_tests"
var game

func run() -> void:
	clear()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.model.start_business(1)
	for step in 30: game.model.tick()
	game.save_name.text="Señora's shift"
	var text: String=game.portable_save_text()
	central(text)
	conflict_retry(text)
	roster()
	isolation(text)
	reopen(text)
	network(text)
	spanish()
	clear()
	if failures.is_empty(): print("PASS: save host %d checks: ACC-2340 ACC-2341 ACC-2342 ACC-2343 ACC-2344 ACC-2345 ACC-2346 ACC-2347 " % checks)
	quit(0 if failures.is_empty() else 1)

func clear() -> void:
	for sub in ["a","b","c","d","e"]:
		var path: String=folder.path_join(sub)
		if not DirAccess.dir_exists_absolute(path): continue
		for name in DirAccess.get_files_at(path): DirAccess.remove_absolute(path.path_join(name))

## A class with `count` learner codes.
func made(sub: String, count: int=2):
	var store=Store.open(folder.path_join(sub))
	store.handle({"code":store.host_code,"action":"add","count":count})
	return store

func codes(store) -> Array:
	return store.learners.keys()

func upload(store, code: String, text: String, base: int, id: String, replace: bool=false) -> Dictionary:
	return store.handle({"code":code,"action":"save","id":id,"revision":base,"save":text,"replace":replace})

## The page retries a refused upload with the same id; only a Replace press may store it over the newer save.
func conflict_retry(text: String) -> void:
	var store=made("e")
	var a1: String=codes(store)[0]
	check(upload(store,a1,text,0,"u1")=={"ok":true,"revision":1},"A save is on the class server as revision 1.")
	var mine: String=text.replace("Señora's shift","Retry shift")
	check(upload(store,a1,mine,0,"r1").get("conflict")==true,"A stale upload is refused with the newer revision.")
	check(upload(store,a1,mine,1,"r1").get("conflict")==true and store.handle({"code":a1,"action":"load"})=={"ok":true,"revision":1,"save":text},"Uploading again after a conflict keeps the newer save.")
	check(upload(store,a1,mine,1,"r1",true)=={"ok":true,"revision":2} and store.handle({"code":a1,"action":"load"}).save==mine,"Replace stores the learner's save over the newer one.")

func central(text: String) -> void:
	var store=made("a")
	var a1: String=codes(store)[0]
	check(store.handle({"code":a1,"action":"load"})=={"ok":true,"revision":0,"save":""},"A new learner has no save yet.")
	# Browser X saves; browser Y loads the same text and the game opens it.
	check(upload(store,a1,text,0,"u1")=={"ok":true,"revision":1},"A valid save is stored as revision 1.")
	var loaded: Dictionary=store.handle({"code":a1,"action":"load"})
	check(loaded.revision==1 and loaded.save==text,"Another browser loads the same save.")
	var opened: Dictionary=game.parse_save_text(loaded.save)
	check(not opened.is_empty() and opened.current.minute==30 and opened.name=="Señora's shift","The game opens the loaded save.")
	# A lost reply: the same upload again has no second effect; the same id for other content is refused.
	check(upload(store,a1,text,0,"u1")=={"ok":true,"revision":1},"A retried upload gets its first reply.")
	var other: String=text.replace("Señora's shift","Other shift")
	check(not upload(store,a1,other,1,"u1").ok,"An upload id cannot be reused for another save.")
	# Browser Y, still on revision 0, is refused and revision 1 is kept.
	var stale: Dictionary=upload(store,a1,other,0,"y1")
	check(stale.get("conflict")==true and stale.revision==1 and store.handle({"code":a1,"action":"load"}).save==text,"A stale upload never replaces the newer save.")
	check(upload(store,a1,other,1,"y1",true)=={"ok":true,"revision":2} and store.handle({"code":a1,"action":"load"}).save==other,"After seeing revision 1 the learner may choose to replace it.")
	for bad in ["not json","{}",JSON.stringify({"version":2,"current":{}}),text.replace("\"cash\":","\"cash\":\"x\",\"was\":"),"x".repeat(Store.MAX_SAVE_BYTES+1)]:
		check(not upload(store,a1,bad,2,"bad").ok and store.handle({"code":a1,"action":"load"}).save==other,"An invalid save is refused and the stored save is kept.")
	for bad in [null,[],{},{"code":a1},{"code":a1,"action":"save"},{"code":a1,"action":"save","id":"x".repeat(41),"revision":2,"save":text},
			{"code":a1,"action":"save","id":"z","revision":"2","save":text},{"code":a1,"action":"save","id":"z","revision":2,"save":{"current":1}},{"code":a1,"action":"roster"}]:
		check(not store.handle(bad).ok,"A malformed request is refused.")
	check(store.handle({"code":a1,"action":"load"}).revision==2,"Refused requests change nothing.")

func roster() -> void:
	var store=Store.open(folder.path_join("b"))
	var host: String=store.host_code
	check(store.handle({"code":host,"action":"roster"})=={"ok":true,"instructor":true,"learners":[]},"A new class has no learner codes.")
	for bad in [0,51,1.5,"2",null]: check(not store.handle({"code":host,"action":"add","count":bad}).ok,"Adding 1 to 50 codes at a time.")
	var added: Dictionary=store.handle({"code":host,"action":"add","count":3})
	check(added.ok and added.learners.size()==3 and added.learners.all(func(row): return row.code.length()==10 and not row.revoked),"The instructor adds learner codes.")
	var b1: String=added.learners[0].code
	check(store.handle({"code":b1,"action":"add","count":1}).ok==false and store.handle({"code":b1,"action":"revoke","learner":b1}).ok==false,"A learner code cannot change the roster.")
	check(store.handle({"code":host,"action":"revoke","learner":b1}).learners[0].revoked and not store.handle({"code":host,"action":"revoke","learner":"nope"}).ok,"The instructor revokes a code.")
	var refused: Dictionary=store.handle({"code":b1,"action":"load"})
	check(refused==store.handle({"code":"0123456789","action":"load"}),"A revoked code is refused like a code that never existed.")
	check(not store.handle({"code":host,"action":"load"}).ok,"The instructor code holds no save.")
	for i in 9: store.handle({"code":host,"action":"add","count":50})
	check(store.learners.size()==453 and not store.handle({"code":host,"action":"add","count":48}).ok,"A class holds at most 500 codes.")

func isolation(text: String) -> void:
	var a=Store.open(folder.path_join("a"))
	var c=made("c")
	var a1: String=codes(a)[0]
	var a2: String=codes(a)[1]
	var c1: String=codes(c)[0]
	check(not c.handle({"code":a1,"action":"load"}).ok and not c.handle({"code":a.host_code,"action":"roster"}).ok,"Another class's codes are refused.")
	# Naming another learner or class in the request does not change whose save is reached.
	check(a.handle({"code":a2,"action":"load","learner":a1,"class":"a"}).revision==0,"A learner reaches only their own save.")
	check(upload(a,a2,text,0,"u1").revision==1 and a.handle({"code":a1,"action":"load"}).revision==2,"One learner's save never touches another's.")
	check(c.handle({"code":c1,"action":"load"}).revision==0,"A class in another folder is untouched.")

func reopen(text: String) -> void:
	var again=Store.open(folder.path_join("a"))
	var a1: String=codes(again)[0]
	check(again.handle({"code":a1,"action":"load"}).revision==2 and upload(again,a1,text,0,"u1")=={"ok":true,"revision":1},"The class reopens with its saves and receipts.")
	var revoked=Store.open(folder.path_join("b"))
	check(not revoked.handle({"code":codes(revoked)[0],"action":"load"}).ok,"A revoked code stays revoked after a restart.")
	var path: String=folder.path_join("d")
	DirAccess.make_dir_recursive_absolute(path)
	var file=FileAccess.open(path.path_join("roster.save"),FileAccess.WRITE)
	file.store_string("not a roster")
	file.close()
	check(Store.open(path) is String and FileAccess.get_file_as_string(path.path_join("roster.save"))=="not a roster","An unreadable class is refused and left as it is.")

## One request over a real connection; the host is polled by hand.
func request(host, text: String) -> String:
	var peer=StreamPeerTCP.new()
	peer.connect_to_host("127.0.0.1",host.server.get_local_port())
	var sent: int=0
	var bytes: PackedByteArray=text.to_utf8_buffer()
	var got:=PackedByteArray()
	var start: int=Time.get_ticks_msec()
	while Time.get_ticks_msec()-start<20000:
		peer.poll()
		host.poll()
		if peer.get_status()==StreamPeerTCP.STATUS_CONNECTED:
			if sent<bytes.size(): sent+=peer.put_partial_data(bytes.slice(sent))[1]
			if peer.get_available_bytes()>0: got.append_array(peer.get_data(peer.get_available_bytes())[1])
		elif sent>0: break
		OS.delay_msec(1)
	return got.get_string_from_utf8()

func api(host, body: String) -> String:
	return request(host,"POST /api HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Type: application/json\r\nContent-Length: %d\r\n\r\n%s" % [body.length(),body])

## As the page sends it: every non-ASCII character escaped.
func ascii(text: String) -> String:
	var out: String=""
	for c in text: out+=c if c.unicode_at(0)<127 else "\\u%04x" % c.unicode_at(0)
	return out

func answer(raw: String) -> Dictionary:
	return JSON.parse_string(raw.get_slice("\r\n\r\n",1))

func network(text: String) -> void:
	var host=Host.new()
	host.session=made("c")
	host.warned=true
	check(host.start(0,"127.0.0.1")==OK,"The save host listens when started.")
	var c1: String=codes(host.session)[1]
	var page: String=request(host,"GET / HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n")
	check(page.begins_with("HTTP/1.1 200") and page.contains("Class saves") and not page.contains(host.session.host_code) and not page.contains(c1),"The page is served and holds no code.")
	check(request(host,"GET / HTTP/1.1\r\nHost: saves.example.org\r\n\r\n").begins_with("HTTP/1.1 421"),"A host name is refused unless the provider lists it.")
	host.allowed_hosts=PackedStringArray(["saves.example.org"])
	check(request(host,"GET / HTTP/1.1\r\nHost: Saves.Example.org:443\r\n\r\n").begins_with("HTTP/1.1 200") and request(host,"GET / HTTP/1.1\r\nHost: other.example.org\r\n\r\n").begins_with("HTTP/1.1 421"),"A listed host name, as a reverse proxy forwards it, is answered; any other name is still refused.")
	check(request(host,"GET /roster.save HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n").begins_with("HTTP/1.1 404"),"No file is served.")
	check(request(host,"POST /api HTTP/1.1\r\nHost: 127.0.0.1\r\nContent-Type: application/json\r\nContent-Length: %d\r\n\r\n{}" % (host.max_body+1)).begins_with("HTTP/1.1 413"),"An oversized body is refused.")
	var sent: Dictionary=answer(api(host,ascii(JSON.stringify({"code":c1,"action":"save","id":"n1","revision":0,"save":text}))))
	check(sent.get("ok")==true and sent.revision==1,"A whole save arrives over the network.")
	var loaded: Dictionary=answer(api(host,JSON.stringify({"code":c1,"action":"load"})))
	check(loaded.save==text and not game.parse_save_text(loaded.save).is_empty(),"The save comes back exactly and the game opens it.")
	check(answer(api(host,ascii(JSON.stringify({"code":c1,"action":"save","id":"n2","revision":0,"save":text})))).get("conflict")==true,"A stale upload over the network is refused.")
	var market=MarketHost.new()
	check(market.max_body==MarketHost.MAX_BODY,"The class market keeps its own small body limit.")
	market.free()
	host.server.stop()
	host.free()

func spanish() -> void:
	var words: Array=Host.TEXT.filter(func(key): return key!="No")
	# Every reason the store or host can give, read from their source.
	var quoted:=RegEx.create_from_string("(?:refuse|L\\.t|L\\.f|\"reason\":|problem=)\\(?\"([^\"]+)\"")
	for path in ["res://game/sim/save_store.gd","res://game/save_host.gd"]:
		for found in quoted.search_all(FileAccess.get_file_as_string(path)): words.append(found.get_string(1))
	check(words.size()>40,"The words to check were found.")
	for key in words: check(L.untranslated_parts(key).is_empty(),"Spanish for: "+key)
