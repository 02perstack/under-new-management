extends Node

## #132: the class market on the instructor's own computer. It runs only when the game is started with
## `-- --market-host` (see docs/CLASSROOM.md); the game never opens a port otherwise. Students use a web
## browser on the same network. Plain HTTP, no accounts: a join code is the only authority.
## Requests are untrusted: bounded in size and time, two paths, ASCII JSON bodies, no object decoding.

const Session=preload("res://game/sim/market_session.gd")
const Page=preload("res://game/market_page.gd")
const L=preload("res://game/ui/localization.gd")
const Network=preload("res://game/network_policy.gd")
const FLAG="--market-host"
const DEFAULT_PORT=8910
const MAX_CLIENTS=256
## One computer cannot take every place: a browser opens about six at a time (#1015).
const MAX_PER_ADDRESS=16
const MAX_HEAD=4096
const MAX_BODY=4096
const TIMEOUT_MS=10000
## #1808: what an eavesdropper can do, in plain words. Every host shows it before it opens anything.
const RISK="This session is not encrypted. Anybody on the same network can read the codes, what players decide and any save they send, and can act with a code they have read. Use it only on a private network that you trust. Never use it on public or guest Wi-Fi, or where people do confidential work."
## Written only without a window, because then there is no other place to show the codes. They are never printed: Godot copies that to a log.
const CODES_FILE="codes.txt"

var session
## Largest request body; game/save_host.gd allows a whole save.
var max_body: int=MAX_BODY
## Host names answered besides numeric addresses and localhost, lower case: the name a reverse proxy forwards.
var allowed_hosts: PackedStringArray=[]
var server:=TCPServer.new()
## {peer, in: PackedByteArray, out: PackedByteArray, since}
var clients: Array=[]
## Set once the warning was on the screen, or printed when there is no window. No port opens before that.
var warned: bool=false

static func requested(args: PackedStringArray=OS.get_cmdline_user_args()) -> bool:
	return FLAG in args

## key=value pairs after the flag.
static func options(args: PackedStringArray) -> Dictionary:
	var found: Dictionary={"teams":"2","rivals":"0","seed":"0","shifts":str(Session.Round.QUARTER_SHIFTS),"port":str(DEFAULT_PORT),
		"folder":"user://market_session","lang":"en","bind":"*"}
	for arg in args:
		var pair: PackedStringArray=arg.split("=",true,1)
		if pair.size()==2 and found.has(pair[0]): found[pair[0]]=pair[1]
	return found

## Replaces the game scene with the host. Closing its window (or the headless process) ends the session.
static func take_over(game: Node) -> void:
	game.set_process(false)
	game.hide() # its last frame would draw a floor it has not got
	var host=load("res://game/market_host.gd").new()
	game.get_tree().root.add_child.call_deferred(host)
	game.queue_free()

func _ready() -> void:
	var chosen: Dictionary=options(OS.get_cmdline_user_args())
	L.install()
	L.select_locale(chosen.lang)
	Engine.max_fps=30
	invite(func():
		var opened=Session.open(chosen.folder,chosen.teams.to_int(),chosen.rivals.to_int(),chosen.seed.to_int(),chosen.shifts.to_int())
		if not take(opened,chosen): return
		tell([L.t("Market host is running. Close this window to stop it."),L.f("Students open: %s",addresses())],
			[L.f("Instructor code: %s",session.host_code)],chosen.folder,
			[L.f("Session folder: %s",ProjectSettings.globalize_path(chosen.folder)),L.t("Use it only on a network you trust: codes and decisions travel unencrypted.")]))

## The warning first; `begin` opens the session. Refused when the administrator switched the network off.
func invite(begin: Callable) -> void:
	if Network.closed():
		fail(Network.CLOSED,"")
		return
	if warned or DisplayServer.get_name()=="headless":
		if not warned: print(L.t(RISK))
		warned=true
		begin.call()
		return
	var box: VBoxContainer=board([L.t(RISK)])
	button(box,"I have read this. Start",func():
		warned=true
		box.free()
		begin.call()).grab_focus.call_deferred()
	leave_button(box)

## Keeps the opened session and listens. False when either failed; the reason is then on the screen.
func take(opened, chosen: Dictionary) -> bool:
	if opened is String:
		fail(opened,chosen.folder)
		return false
	session=opened
	if start(chosen.port.to_int(),chosen.bind)==OK: return true
	session=null
	fail("The port cannot be opened. Is a host already running?",chosen.folder)
	return false

func fail(problem: String, folder: String) -> void:
	var lines: Array=[L.t(problem)]
	if not folder.is_empty(): lines.append(ProjectSettings.globalize_path(folder))
	for line in lines: print(line)
	leave_button(board(lines)).grab_focus.call_deferred()
	if DisplayServer.get_name()=="headless": get_tree().quit(1)

## Shows what the host has to say. `codes` are on the screen only, or in a file in the session's own folder when there is no window.
func tell(lines: Array, codes: Array, folder: String, last: Array) -> VBoxContainer:
	for line in lines+last: print(line)
	if DisplayServer.get_name()=="headless":
		var file=FileAccess.open(folder.path_join(CODES_FILE),FileAccess.WRITE)
		if file==null: print(L.t("The codes could not be written to the folder."))
		else:
			file.store_string("\n".join(codes)+"\n")
			file.close()
			print(L.f("The codes are in this file: %s",ProjectSettings.globalize_path(folder.path_join(CODES_FILE))))
	return board(lines+codes+last)

func addresses() -> String:
	return ", ".join(Array(IP.get_local_addresses()).filter(private_address).map(func(a): return "http://%s:%d" % [a,server.get_local_port()]))

func board(lines: Array) -> VBoxContainer:
	var box=VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,32)
	box.add_theme_constant_override("separation",16)
	var label=Label.new()
	label.text="\n".join(lines)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)
	add_child(box)
	return box

func button(box: Container, text: String, action: Callable) -> Button:
	var made=Button.new()
	made.text=L.t(text)
	made.custom_minimum_size=Vector2(260,44)
	made.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	made.pressed.connect(action)
	box.add_child(made)
	return made

## A game that was started as a host would only become one again, so there the button closes it.
func leave_button(box: Container) -> Button:
	if Array(OS.get_cmdline_user_args()).any(func(arg): return arg.ends_with("-host")): return button(box,"Close",get_tree().quit)
	return button(box,"Back to the game",func():
		get_tree().change_scene_to_file("res://main.tscn")
		queue_free())

static func private_address(address: String) -> bool:
	if address.begins_with("10.") or address.begins_with("192.168."): return true
	return address.begins_with("172.") and address.get_slice(".",1).to_int()>=16 and address.get_slice(".",1).to_int()<=31

## This computer, or a private or link-local network (IPv4, or IPv6 unique-local and link-local).
static func local_peer(address: String) -> bool:
	if address=="::1" or address.begins_with("127.") or address.begins_with("169.254.") or private_address(address): return true
	var lower: String=address.to_lower()
	return lower.begins_with("fe8") or lower.begins_with("fe9") or lower.begins_with("fea") or lower.begins_with("feb") or lower.begins_with("fc") or lower.begins_with("fd")

func start(port: int, bind: String="*") -> Error:
	return server.listen(port,bind) if warned and not Network.closed() else ERR_UNAUTHORIZED

func _exit_tree() -> void:
	server.stop()

## One shift a frame, with requests answered between shifts.
func _process(_delta: float) -> void:
	if session==null: return
	session.step()
	poll()

func poll() -> void:
	while server.is_connection_available():
		var peer: StreamPeerTCP=server.take_connection()
		var address: String=peer.get_connected_host()
		# Listening on every adapter must not mean serving a public one: only this computer and private networks.
		if not local_peer(address) or clients.size()>=MAX_CLIENTS or clients.filter(func(c): return c.address==address).size()>=MAX_PER_ADDRESS: peer.disconnect_from_host()
		else: clients.append({"peer":peer,"address":address,"in":PackedByteArray(),"out":PackedByteArray(),"since":Time.get_ticks_msec()})
	for client in clients.duplicate():
		if not serve(client):
			client.peer.disconnect_from_host()
			clients.erase(client)

## Reads what has arrived and writes what the peer will take. False when the connection is finished.
func serve(client: Dictionary) -> bool:
	var peer: StreamPeerTCP=client.peer
	peer.poll()
	if peer.get_status()!=StreamPeerTCP.STATUS_CONNECTED: return false
	if client.out.is_empty():
		var waiting: int=mini(peer.get_available_bytes(),MAX_HEAD+max_body+1-client.in.size())
		# Read again only when bytes arrived, so a slow sender costs nothing between them (#1015).
		if waiting>0:
			client.in.append_array(peer.get_data(waiting)[1])
			client.out=respond(client.in)
	if not client.out.is_empty():
		var sent: Array=peer.put_partial_data(client.out)
		if sent[0]!=OK: return false
		client.out=client.out.slice(sent[1])
		if client.out.is_empty(): return false
	return Time.get_ticks_msec()-client.since<TIMEOUT_MS

## The whole reply for the bytes so far, or empty while the request is still arriving.
func respond(bytes: PackedByteArray) -> PackedByteArray:
	if bytes.size()>MAX_HEAD+max_body: return reply(413,"")
	# Everything a browser sends here is ASCII.
	for byte in bytes:
		if byte==0 or byte>127: return reply(400,"")
	var text: String=bytes.get_string_from_ascii()
	var split: int=text.find("\r\n\r\n")
	if split<0: return reply(431,"") if bytes.size()>MAX_HEAD else PackedByteArray()
	var head: PackedStringArray=text.substr(0,split).split("\r\n")
	var headers: Dictionary={}
	for line in head.slice(1):
		headers[line.get_slice(":",0).strip_edges().to_lower()]=line.substr(line.find(":")+1).strip_edges()
	# Only an address typed as a number: a web page that renames its own site to this computer is refused (#1015).
	var host: String=str(headers.get("host",""))
	host=host.trim_prefix("[").get_slice("]",0) if host.begins_with("[") else host.get_slice(":",0)
	if not (host.is_valid_ip_address() or host=="localhost" or host.to_lower() in allowed_hosts): return reply(421,"")
	if head[0].begins_with("GET / "): return reply(200,page(),"text/html")
	if not head[0].begins_with("POST /api "): return reply(404,"")
	# A page on another site cannot send this type without being asked first, and is never answered.
	if not str(headers.get("content-type","")).begins_with("application/json"): return reply(415,"")
	var length: String=headers.get("content-length","")
	if not length.is_valid_int() or length.to_int()<1 or length.to_int()>max_body: return reply(413,"")
	var body: String=text.substr(split+4)
	if body.length()<length.to_int(): return PackedByteArray()
	var json=JSON.new()
	if json.parse(body.substr(0,length.to_int()))!=OK: return reply(400,"")
	var answer: Dictionary=session.handle(json.data)
	return reply(200,JSON.stringify(translated(answer)),"application/json")

func page() -> String:
	return Page.html()

## Names and notes the simulation writes in English, shown in the host's language.
func translated(answer: Dictionary) -> Dictionary:
	var copy: Dictionary=answer.duplicate(true)
	for key in ["reason","save_problem"]:
		if copy.has(key): copy[key]=L.dynamic(copy[key])
	if copy.has("note"): copy.note=L.dynamic(copy.note)
	for key in ["markets","market_names","supplier_names"]: if copy.has(key): copy[key]=copy[key].map(func(name): return L.t(name))
	if copy.has("suppliers"): copy.suppliers=copy.suppliers.map(func(name): return L.t(name))
	for upgrade in copy.get("upgrades",[]): upgrade.name=L.dynamic(upgrade.name)
	name_machines(copy)
	return copy

## The machine of a plan, wherever a plan stands in the answer (#1742).
static func name_machines(value) -> void:
	if value is Dictionary:
		if value.get("machine") is String: value.machine=L.dynamic(value.machine)
		value=value.values()
	if value is Array: for one in value: name_machines(one)

static func reply(status: int, body: String, type: String="text/plain") -> PackedByteArray:
	var content: PackedByteArray=body.to_utf8_buffer()
	var head: String="HTTP/1.1 %d %s\r\nContent-Type: %s; charset=utf-8\r\nContent-Length: %d\r\nConnection: close\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nContent-Security-Policy: default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'self'; frame-ancestors 'none'\r\n\r\n" % [status,"OK" if status==200 else "Refused",type,content.size()]
	var out: PackedByteArray=head.to_utf8_buffer()
	out.append_array(content)
	return out
