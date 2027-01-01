extends "res://tests/focus_rules_tests.gd"
## #1804 (ACC-6402): two rules of WCAG 2.2 that the report called "not tested".
##  - 3.2.2: changing a field, a tick, a slider or a list of choices opens and closes nothing, starts nothing and keeps the focus
##    in its row, also where the page is built again, on five menu pages, the top bar, Build and five panels.
##  - 1.4.13: a hint stays while the pointer rests, Escape takes it away without moving the pointer, and it closes when the
##    pointer moves onto it. That last point fails the rule, and the report says so and why.
## Limitation: headless. Dialogs of their own, the planner and the lessons are not covered.

var changed: Dictionary={}
var tried: Array=[]

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.launch_business(1)
	await settle()
	await screens(game,"")
	for kind in ["list","tick","number","text"]: check(int(changed.get(kind,0))>0,"ACC-6402: 3.2.2: a %s was tried" % kind)
	for caption in ["Display","Window size","Frame limit","Floor pictures","Menu text","Floor text","Language","Currency symbol"]: check(caption in tried,"ACC-6402: 3.2.2: %s was tried, of %s" % [caption,tried])
	await hints(game)
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: input rules %d checks: ACC-6402" % checks)
	quit(0 if failures.is_empty() else 1)

## The factory may change with a field, so only the screen counts here: what runs, what is open and where the focus is.
func place(game) -> Array:
	return state(game).slice(1)

## Where a field stands, as the shell remembers it: a page that is built again has new fields in the same places.
func spot(node: Node, field: Node) -> Array:
	var path: Array=[]
	while field!=node:
		path.push_front(field.get_index(true))
		field=field.get_parent()
	return path

func at_spot(node: Node, path: Array) -> Control:
	for index in path:
		if index>=node.get_child_count(true): return null
		node=node.get_child(index,true)
	return node as Control

func kind_of(field: Control) -> String:
	return "list" if field is OptionButton else "tick" if field is CheckBox or field is CheckButton else "number" if field is Range or field.get_parent() is SpinBox else "text" if field is LineEdit or field is TextEdit else ""

func walk(game, node: Node, where: String) -> void:
	for path in reached(node).filter(func(field): return kind_of(field)!="").map(func(field): return spot(node,field)):
		var field: Control=at_spot(node,path)
		check(field!=null and field.is_visible_in_tree() and kind_of(field)!="","ACC-6402: 3.2.2: %s: the field at %s is still there after the one before it" % [where,path])
		if field==null or kind_of(field)=="": continue
		var kind: String=kind_of(field)
		var called: String="%s: %s %s" % [where,kind,field.accessibility_name if not field.accessibility_name.is_empty() else str(field.name)]
		if kind!="list":
			await change(game,node,path,called,-1)
			continue
		var first: int=field.selected
		var other: int=range(field.item_count).filter(func(i): return i!=first and not field.is_item_disabled(i)).reduce(func(_a,b): return b,-1)
		if other<0: continue
		tried.append(field.accessibility_name)
		await change(game,node,path,called,other)
		if first>=0: await change(game,node,path,called+" (back)",first) # fullscreen, for one, switches the window size off

## One change by the player, and then the same place on the screen, with the focus in the same row. The page may have been built again.
func change(game, node: Node, path: Array, called: String, choice: int) -> void:
	var field: Control=at_spot(node,path)
	if field==null or kind_of(field)=="": return check(false,"ACC-6402: 3.2.2: %s is gone" % called)
	field.grab_focus()
	await settle(2)
	var kind: String=kind_of(field)
	var before: Array=place(game)
	match kind:
		"list":
			field.select(choice)
			field.item_selected.emit(choice)
		"tick": field.button_pressed=not field.button_pressed
		"number":
			var number: Range=field if field is Range else field.get_parent()
			number.value=number.value-number.step if number.value>number.min_value else number.value+number.step
		"text":
			var key:=InputEventKey.new()
			key.keycode=KEY_1
			key.unicode=49
			key.pressed=true
			root.push_input(key,true)
	await settle(3)
	changed[kind]=int(changed.get(kind,0))+1
	check(place(game)==before,"ACC-6402: 3.2.2: %s changes the screen: %s, then %s" % [called,before,place(game)])
	var owner: Control=root.gui_get_focus_owner()
	check(owner!=null and owner==at_spot(node,path),"ACC-6402: 3.2.2: %s keeps the focus in its row, now %s" % [called,owner])

func hint() -> Window:
	for window in root.get_embedded_subwindows(): if window.visible and window.theme_type_variation=="TooltipPanel": return window
	return null

func point_at(at: Vector2) -> void:
	var event:=InputEventMouseMotion.new()
	event.position=at
	event.global_position=at
	root.push_input(event)

func rest_on(control: Control) -> void:
	point_at(Vector2(700,450))
	await settle()
	point_at(control.get_global_rect().get_center())
	for frame in 400:
		if hint()!=null: return
		await create_timer(0.01).timeout

func hints(game) -> void:
	var button: Button=game.optional_toolbar[0]
	await rest_on(button)
	check(hint()!=null,"ACC-6402: 1.4.13: a hint appears where the pointer rests")
	if hint()==null: return
	await create_timer(3.0).timeout
	check(hint()!=null,"ACC-6402: 1.4.13: the hint stays while the pointer rests")
	var on_hint: Vector2=Vector2(hint().position)+Vector2(hint().size)/2.0
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.keycode=KEY_ESCAPE
		key.pressed=down
		root.push_input(key)
		await settle(2)
	check(hint()==null,"ACC-6402: 1.4.13: Escape takes the hint away while the pointer rests")
	game.shell.close_menu()
	await rest_on(button)
	check(hint()!=null,"ACC-6402: 1.4.13: the hint comes back")
	point_at(on_hint)
	await create_timer(0.3).timeout
	check(hint()==null,"ACC-6402: 1.4.13: the hint can now be pointed at, so docs/ACCESSIBILITY_REPORT.md is out of date")
