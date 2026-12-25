extends "res://game/market_host.gd"

## #209: one factory shared by two to six players on their own network. It runs only when a player presses "Start" on its
## page in the game, or starts the game with `-- --coop-host`. Everybody plays in a web browser; this window keeps the one
## true factory. The HTTP plumbing, limits and headers are the class market host's (market_host.gd).

const Coop=preload("res://game/sim/coop_session.gd")
const CoopPage=preload("res://game/coop_page.gd")
const ProblemCard=preload("res://game/ui/shift_problem_card.gd")
const COOP_FLAG="--coop-host"
const COOP_PORT=8912
const FOLDER="user://shared_factory"

## key=value pairs, from the command line or from the page in the game.
var chosen: Dictionary={"players":"2","difficulty":"1","port":str(COOP_PORT),"folder":FOLDER,"lang":"","bind":"*"}

static func shared_requested(args: PackedStringArray=OS.get_cmdline_user_args()) -> bool: return COOP_FLAG in args

## A new factory never writes over the old one: its folder is renamed and stays in the game's data folder.
static func put_aside(folder: String=FOLDER) -> bool:
	if not FileAccess.file_exists(folder.path_join("factory.save")): return true
	return DirAccess.rename_absolute(folder,"%s-%d" % [folder,int(Time.get_unix_time_from_system())])==OK

## Replaces the game scene with the host. `set` overrides the options of the command line.
static func share(game: Node, given: Dictionary={}) -> void:
	game.set_process(false)
	game.hide() # its last frame would draw a floor it has not got
	var host=load("res://game/coop_host.gd").new()
	host.chosen.merge(given,true)
	game.get_tree().root.add_child.call_deferred(host)
	game.queue_free()

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var pair: PackedStringArray=arg.split("=",true,1)
		if pair.size()==2 and chosen.has(pair[0]): chosen[pair[0]]=pair[1]
	L.install()
	if not chosen.lang.is_empty(): L.select_locale(chosen.lang)
	Engine.max_fps=30
	var opened=Coop.open(chosen.folder,chosen.players.to_int(),chosen.difficulty.to_int())
	var problem: String=opened if opened is String else ""
	if problem.is_empty():
		session=opened
		if start(chosen.port.to_int(),chosen.bind)!=OK: problem="The port cannot be opened. Is a host already running?"
	var lines: Array=[L.t(problem),ProjectSettings.globalize_path(chosen.folder)]
	if problem.is_empty():
		lines=[L.t("The shared factory is open. Keep this window open while you play."),
			L.f("Everybody opens this in a web browser: %s",", ".join(Array(IP.get_local_addresses()).filter(private_address).map(func(a): return "http://%s:%d" % [a,server.get_local_port()]))),""]
		for i in session.codes.size(): lines.append(L.f("Player %d (%s): %s",[i+1,", ".join(session.duties(i).map(func(duty): return L.t(CoopPage.DUTY_NAMES[duty]))),session.codes[i]]))
		lines.append_array([L.f("To watch only: %s",session.watch_code),"",L.t("Give each player their own code. Next time the same codes open the same factory."),
			L.t("Use it only on a network you trust: codes and decisions travel unencrypted.")])
	for line in lines: print(line)
	var box=VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,32)
	box.add_theme_constant_override("separation",16)
	var label=Label.new()
	label.text="\n".join(lines)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)
	if problem.is_empty(): button(box,"Play on this computer",func(): OS.shell_open("http://localhost:%d" % server.get_local_port())).grab_focus.call_deferred()
	button(box,"Back to the game",func():
		get_tree().change_scene_to_file("res://main.tscn")
		queue_free())
	add_child(box)
	if not problem.is_empty() and DisplayServer.get_name()=="headless": get_tree().quit(1)

func button(box: Container, text: String, action: Callable) -> Button:
	var made=Button.new()
	made.text=L.t(text)
	made.custom_minimum_size=Vector2(260,44)
	made.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	made.pressed.connect(action)
	box.add_child(made)
	return made

func _process(delta: float) -> void:
	if session==null: return
	session.step(delta)
	poll()

func _exit_tree() -> void:
	super()
	if session!=null: session.save()

func page() -> String: return CoopPage.html()

## The same answer in the host's language, with the chapter and tomorrow's problem as the game itself words them.
func translated(answer: Dictionary) -> Dictionary:
	var copy: Dictionary=answer.duplicate(true)
	if copy.has("reason"): copy.reason=L.dynamic(copy.reason)
	if not copy.has("machines"): return copy
	var model=session.model
	copy.save_problem=L.t(copy.save_problem)
	for row in copy.machines: row.merge({"name":L.dynamic(row.name),"state":L.t(row.state)},true)
	for row in copy.crew: row.merge({"task":L.dynamic(row.task),"skills":row.skills.map(func(skill): return L.t(skill))},true)
	for row in copy.orders: row.merge({"name":L.job(row.name),"status":L.dynamic(row.status)},true)
	for row in copy.stock+copy.kinds: row.name=L.t(row.name)
	copy.suppliers=copy.suppliers.map(func(name): return L.dynamic(name))
	for row in copy.done: row.text=L.f("Agreed: %s",L.t(CoopPage.SHARED_NAMES[row.text.trim_prefix("agreed:")])) if row.text.begins_with("agreed:") else L.dynamic(row.text)
	var chapter: Dictionary=model.Chapters.brief(model)
	copy.goal=L.t(chapter.title)+". "+L.dynamic(chapter.commitment) if not chapter.is_empty() else ""
	var problem: Dictionary=session.Problems.tomorrow(model)
	copy.tomorrow="" if problem.is_empty() else " ".join(ProblemCard.announcement(model,problem))
	copy.answers=[] if problem.is_empty() else ProblemCard.ANSWERS[problem.kind].keys().map(func(id): return {"id":id,"name":ProblemCard.label_of(model,problem,id),"cost":session.Problems.price(model,problem,id),"chosen":problem.answer==id})
	for option in copy.answers: if copy.proposal.get("what")=="answer" and option.id==copy.proposal.answer: copy.proposal.merge({"name":option.name,"cost":option.cost}) # whoever agrees reads to what
	return copy
