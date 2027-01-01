extends "res://tests/test_case.gd"

## #1904, ACC-6505: while a machine follows the mouse, arrows show the way of the work and one line says what changes.
## The line is an estimate: it is compared here with whole played shifts.
const Editor=preload("res://game/planner/site_editor.gd")
const Group=preload("res://game/planner/plan_group.gd")
const LayoutTest=preload("res://game/sim/layout_trial.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const L=preload("res://game/ui/localization.gd")

var editor: Editor
var source: TextEdit

func plan() -> Dictionary: return JSON.parse_string(source.text)

func start() -> Dictionary:
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	draft.site.dispatch=[11,8]
	return draft

func open(draft: Dictionary) -> void:
	editor.open_plan(JSON.stringify(draft,"\t"))
	check(Scenario.parse(source.text).has("model"),"The plan starts: %s" % Scenario.parse(source.text).get("error",""))

func work(index: int) -> Vector2i: return Group.work_tile(plan().stations[index])

func key(code: int) -> void:
	var event=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	root.push_input(event)

## #2210
func arrows() -> void:
	open(start())
	editor.use_tool("machine:m50")
	editor.show_note(Vector2i(5,5))
	var here: Vector2i=Group.work_tile(editor.grid.ghost.merged({"x":5,"y":5}))
	check(editor.grid.flow==[[work(0),here],[here,work(2)]],"Work comes from the step before and goes to the step after: %s" % [editor.grid.flow])
	key(KEY_R)
	editor.show_note(Vector2i(5,5))
	check(editor.grid.flow[0][1]!=here,"The arrows follow a turn.")
	editor.show_note(Vector2i(2,2))
	check(editor.grid.flow.is_empty() and not editor.note.text.contains("Estimate"),"Nothing is estimated where it does not fit.")
	editor.use_tool("machine:m00")
	editor.show_note(Vector2i(5,5))
	check(editor.grid.flow[0][0]==editor.grid.receiving_cell(),"The first step gets its work from the entry.")
	editor.grid.tile_at(Vector2i(5,5)).grab_focus()
	for frame in 3: await process_frame
	check(editor.grid.flow.size()==2 and editor.grid.arrows.size()==4,"Both arrows are drawn, each with its dark edge: %d for %s" % [editor.grid.arrows.size(),editor.grid.flow])
	for index in editor.grid.arrows.size():
		var way: Array=editor.grid.flow[int(index/2.0)].map(func(cell): return editor.grid.iso(Vector2(cell)))
		var head: PackedVector2Array=editor.grid.arrows[index]
		check(head[0].distance_to(way[1])<30.0 and head[0].distance_to(way[1])<head[1].distance_to(way[1]) and head[0].distance_to(way[1])<head[2].distance_to(way[1]),"The head points to where the work goes: %s %s" % [way,head])
	editor.use_tool("pick")
	check(editor.grid.flow.is_empty(),"With empty hands there are no arrows.")
	var linked: Dictionary=start()
	linked.stations.append({"kind":1,"x":5,"y":7})
	linked.links=[{"from":[2,3],"to":[5,8],"minutes":1,"capacity":1}]
	open(linked)
	editor.pick(["stations",0])
	editor.grab=Vector2i(2,2)
	editor.point_at(Vector2i(2,4),Vector2.ZERO,"drag")
	check(editor.grid.flow.has([Vector2i(2,5),Vector2i(5,8)]) and editor.note.text.contains("Estimate"),"A dragged machine shows its drawn handoff: %s %s" % [editor.grid.flow,editor.note.text])
	editor.point_at(Vector2i(2,4),Vector2.ZERO,"release")
	editor.pick(["workers",0])
	editor.act("move")
	editor.show_note(Vector2i(6,5))
	check(editor.grid.flow.is_empty(),"A person has no way of the work.")
	editor.use_tool("pick")

## #2211, #2212
func words() -> void:
	open(start())
	var before: String=source.text
	editor.pick(["stations",1])
	editor.act("move")
	var seen: Dictionary={}
	for index in editor.grid.get_child_count():
		var cell=Vector2i(index%editor.grid.columns,int(index/float(editor.grid.columns)))
		var said: String=editor.look_ahead(cell)
		for part in ["less","more","same"]: if said.contains(part): seen[part]=[cell,said]
	check(seen.size()==3,"Good news, bad news and no news are all said: %s" % [seen])
	check(source.text==before,"Looking changes nothing.")
	editor.edit_tile(seen.less[0])
	var model=Scenario.parse(before).model
	var now: Dictionary=LayoutTest.outlook(model,JSON.parse_string(before))
	var then: Dictionary=LayoutTest.outlook(model,plan())
	check(seen.less[1]==L.f("Estimate: %d steps less for each order.",now.steps-then.steps),"The line keeps its word: "+seen.less[1])
	check(LayoutTest.outlook(Scenario.parse(source.text).model,plan())==then and model.s.stations.size()==3,"The estimate of a preview is that of the finished plan, and the shop it uses stays whole.")
	open(start())
	var straight: int=0
	var stops: Array=[model.receiving_cell(),model.service_cell(0),model.service_cell(1),model.service_cell(2),model.dispatch_cell()]
	for stop in 4: straight+=model.path_between(stops[stop],stops[stop+1]).size()
	check(now.steps==straight,"The estimate walks as the crew does: %d, %d." % [now.steps,straight])
	var narrow: Dictionary=editor.read_draft()
	narrow.site.structure=[]
	for y in narrow.site.mask.size():
		if y==5: continue
		narrow.site.mask[y]=str(narrow.site.mask[y]).left(6)+"#"+str(narrow.site.mask[y]).substr(7)
		narrow.site.structure.append({"tile":[6,y],"kind":"wall"})
	open(narrow)
	editor.use_tool("machine:m50")
	var blocked: String=editor.look_ahead(Vector2i(6,5))
	check(blocked.begins_with("Route blocked"),"A machine in the only gap: "+blocked)
	TranslationServer.set_locale("es")
	check(editor.look_ahead(Vector2i(6,5)).begins_with("Camino cortado"),"In Spanish too: "+editor.look_ahead(Vector2i(6,5)))
	TranslationServer.set_locale("en")
	var broken: Dictionary=start()
	broken.stations.resize(1)
	editor.open_plan(JSON.stringify(broken,"\t"))
	editor.use_tool("machine:m50")
	check(editor.look_ahead(Vector2i(6,6)).is_empty() and editor.grid.flow.size()>0,"An unfinished plan has arrows but no estimate.")

## #2213: the machine moved, where to, and what the estimate and the whole shift say about the steps.
func compared() -> void:
	var base: Dictionary=start()
	var model=Scenario.parse(JSON.stringify(base)).model
	var now: int=LayoutTest.outlook(model,base).steps
	var played: int=LayoutTest.run(JSON.stringify(base)).steps
	var agreed: int=0
	var tried: int=0
	for change in [[0,1,6],[0,5,5],[0,9,1],[1,4,5],[1,9,8],[1,1,8],[1,10,1],[2,10,5],[2,1,1],[2,4,8],[2,6,5],[1,6,7]]:
		var other: Dictionary=base.duplicate(true)
		other.stations[change[0]].merge({"x":change[1],"y":change[2]},true)
		var text: String=JSON.stringify(other)
		if not Scenario.parse(text).has("model"): continue
		var guess: int=LayoutTest.outlook(model,other).steps-now
		var real: int=LayoutTest.run(text).steps-played
		tried+=1
		agreed+=int(signi(guess)==signi(real))
		print("Estimate %+d steps an order, played shift %+d steps%s: machine %d to %d, %d" % [guess,real,"" if signi(guess)==signi(real) else " (they disagree)",change[0],change[1],change[2]])
	print("The estimate points the same way as the played shift on %d of %d plans" % [agreed,tried])
	check(tried>=8 and agreed*4>=tried*3,"The estimate points the right way on three plans of four: %d of %d" % [agreed,tried])
	# what the player is told is what was measured
	var told: RegExMatch=RegEx.create_from_string("On (\\d+) of (\\d+) plans in `tests/builder_outlook_tests.gd`").search(FileAccess.get_file_as_string("res://docs/KNOWN_LIMITATIONS.md"))
	check(told!=null and [int(told.get_string(1)),int(told.get_string(2))]==[agreed,tried],"The document says how often: %s, measured %d of %d" % [told.get_string() if told!=null else "nothing",agreed,tried])

func run() -> void:
	L.install()
	root.size=Vector2i(1440,900)
	source=TextEdit.new()
	source.text=Scenario.template()
	root.add_child(source)
	source.hide()
	editor=Editor.new()
	root.add_child(editor)
	editor.setup(source)
	editor.size=Vector2(1200,640)
	for frame in 4: await process_frame
	await arrows()
	words()
	compared()
	if failures.is_empty(): print("PASS: ACC-6505 builder outlook %d checks" % checks)
	quit(0 if failures.is_empty() else 1)
