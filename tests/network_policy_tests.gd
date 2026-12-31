extends "res://tests/test_case.gd"
## #1554, #1559 and #1799: one file beside the game closes every port and link; no host opens before its warning; no code is printed;
## and the title says which version this is. The three hosts run for real, on ports of this computer only.
const Network=preload("res://game/network_policy.gd")
const Player=preload("res://game/ui/module_player.gd")
const Shell=preload("res://game/ui/shell.gd")
const L=preload("res://game/ui/localization.gd")
const HOSTS={"res://game/market_host.gd":"class market","res://game/coop_host.gd":"shared factory","res://game/save_host.gd":"class saves"}
const ROOM="user://network_policy_tests"
var opened: Array=[]
var said: Said

## What the game prints, as Godot's own log gets it.
class Said extends Logger:
	var text: String=""
	func _log_message(message: String, _error: bool) -> void: text+=message

func switch(on: bool) -> void:
	if on: FileAccess.open(ROOM.path_join(Network.FILE),FileAccess.WRITE).close()
	else: DirAccess.remove_absolute(ROOM.path_join(Network.FILE))

## Can anybody connect to this port of the computer?
func answers(port: int) -> bool:
	var peer:=StreamPeerTCP.new()
	peer.connect_to_host("127.0.0.1",port)
	for i in 100:
		peer.poll()
		if peer.get_status()!=StreamPeerTCP.STATUS_CONNECTING: break
		OS.delay_msec(5)
	var there: bool=peer.get_status()==StreamPeerTCP.STATUS_CONNECTED
	peer.disconnect_from_host()
	return there

func hosts() -> void:
	for path in HOSTS:
		var name: String=HOSTS[path]
		var host=load(path).new()
		check(host.start(0,"127.0.0.1")==ERR_UNAUTHORIZED and not host.server.is_listening(),name+" does not open before the warning")
		said.text=""
		root.add_child(host) # no window here: _ready prints the warning and then opens on the usual port
		await process_frame
		check(host.warned and host.server.is_listening() and answers(host.server.get_local_port()),name+" opens after the warning")
		var warning: int=said.text.find(L.t(host.RISK))
		check(warning>=0 and warning<said.text.find("http://") or warning>=0 and not said.text.contains("http://"),name+": the warning comes first")
		var folder: String=codes_folder(path)
		var codes: String=FileAccess.get_file_as_string(folder.path_join(host.CODES_FILE))
		var secrets: Array=[host.session.host_code] if "host_code" in host.session else host.session.codes+[host.session.watch_code]
		check(secrets.size()>0 and secrets.all(func(code): return codes.contains(code)),name+": without a window the codes are in a file")
		check(not secrets.any(func(code): return said.text.contains(code)),name+": no code reaches the log")
		var port: int=host.server.get_local_port()
		host.free()
		check(not answers(port),name+" closes with its window")
		switch(true)
		host=load(path).new()
		host.warned=true
		check(host.start(0,"127.0.0.1")==ERR_UNAUTHORIZED and not host.server.is_listening(),name+" stays closed while the setting is on")
		host.free()
		switch(false)

func codes_folder(path: String) -> String:
	return {"res://game/market_host.gd":"user://market_session","res://game/coop_host.gd":"user://shared_factory","res://game/save_host.gd":"user://class_saves"}[path]

## The setting reaches the pages, and the message names it.
func pages() -> void:
	# A host replaces the game before _ready has placed its parts; they must go with it, or the closing game reports leaks as errors.
	var orphans: int=int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	load("res://main.tscn").instantiate().free()
	check(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))==orphans,"a game that never opened leaves nothing behind")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.open_shared_factory()
	var buttons: Callable=func(): return game.shell.menu_box.get_children().filter(func(node): return node is Button and node.text.contains("players") and not node.is_queued_for_deletion()).size()
	check(buttons.call()==4,"the shared factory can be started: %d" % buttons.call())
	check(game.shell.menu_box.get_children().any(func(node): return node is Label and node.text.contains(L.t(game.shell.CoopHost.RISK))),"the page warns before Start")
	switch(true)
	game.shell.open_shared_factory()
	check(buttons.call()==0 and game.shell.menu_box.get_children().any(func(node): return node is Label and node.text.contains(Network.FILE)),"with the setting on it says why there is no Start")
	game.shell.open_title()
	check(game.shell.title_note.text.contains("switched off by the administrator") and not game.shell.title_note.text.contains("\n\n") and game.shell.title_note.text.contains("not a release"),game.shell.title_note.text)
	switch(false)
	game.shell.open_title()
	check(not game.shell.title_note.text.contains("administrator"),"and nothing of it when the setting is off")
	var version: String=str(ProjectSettings.get_setting("application/config/version"))
	check(game.shell.title_note.text.contains(version),"the title shows the version")
	game.queue_free()
	await process_frame

func links() -> void:
	check(Network.open_link("https://example.org/a").is_empty() and opened==["https://example.org/a"],"a link opens")
	switch(true)
	check(Network.open_link("https://example.org/b")==Network.CLOSED and opened.size()==1,"no link starts while the setting is on")
	switch(false)
	# Everything in the game that can open a port or start another program, so that a new one is noticed (docs/DEPLOY.md).
	var found: Dictionary={}
	var risky:=RegEx.create_from_string("shell_open\\(|TCPServer|HTTPRequest\\.new|create_process|OS\\.execute|WebSocketPeer|PacketPeerUDP|UDPServer|ENetMultiplayerPeer|HTTPClient")
	for file in sources("res://game"):
		var count: int=risky.search_all(FileAccess.get_file_as_string(file)).size()
		if count>0: found[file.trim_prefix("res://game/")]=count
	check(found=={"market_host.gd":1,"coop_host.gd":1,"render/real_download.gd":1,"ui/experiment_ui.gd":3},"places that open a port, a program or a link: "+str(found))
	var guide: String=FileAccess.get_file_as_string("res://docs/DEPLOY.md")
	for file in found.keys()+["network_policy.gd","save_host.gd","ui/module_player.gd","ui/answer_challenge.gd"]: check(guide.contains("game/"+file),"docs/DEPLOY.md names game/"+file)

func sources(folder: String) -> Array:
	var out: Array=Array(DirAccess.get_files_at(folder)).filter(func(name): return name.ends_with(".gd")).map(func(name): return folder.path_join(name))
	for sub in DirAccess.get_directories_at(folder): out.append_array(sources(folder.path_join(sub)))
	return out

func versions() -> void:
	for version in ["1.0.0","2.10.3"]: check(Shell.version_mark(version)=="Version %s, release" % version,version)
	for version in ["build20-dev","1.0.0-rc1","1.0","v1.0.0",""]: check(Shell.version_mark(version)=="Version %s, not a release" % version,version)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ROOM)
	check(Network.folder==OS.get_executable_path().get_base_dir(),"the file belongs beside the program")
	Network.folder=ROOM
	Network.opener=func(address): opened.append(address)
	switch(false)
	said=Said.new()
	OS.add_logger(said)
	links()
	versions()
	await hosts()
	await pages()
	OS.remove_logger(said)
	Network.opener=OS.shell_open
	Network.folder=OS.get_executable_path().get_base_dir()
	if failures.is_empty(): print("PASS: network policy %d checks: one file closes ports and links, the warning comes first, no code in the log, and the version is named." % checks)
	else: print("FAIL: %d of %d network policy checks failed." % [failures.size(),checks])
	quit(int(not failures.is_empty()))
