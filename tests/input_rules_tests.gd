extends "res://tests/focus_rules_tests.gd"
## #1804 (ACC-6402): two rules of WCAG 2.2 that the report called "not tested".
##  - 3.2.2: changing a field, a tick, a slider or a list of choices opens and closes nothing, starts nothing and keeps the focus,
##    on the menus, the top bar, Build and five panels.
##  - 1.4.13: a hint stays while the pointer rests, Escape takes it away without moving the pointer, and it closes when the
##    pointer moves onto it. That last point fails the rule, and the report says so.
## Limitation: headless. Dialogs of their own, the planner and the lessons are not covered.

var changed: Dictionary={}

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
	await hints(game)
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: input rules %d checks: ACC-6402" % checks)
	quit(0 if failures.is_empty() else 1)

## The factory may change with a field, so only the screen counts here: what runs, what is open and where the focus is.
func place(game) -> Array:
	return state(game).slice(1)

func walk(game, node: Node, where: String) -> void:
	for field in reached(node):
		if not is_instance_valid(field) or not field.is_visible_in_tree(): continue
		var kind: String="list" if field is OptionButton else "tick" if field is CheckBox or field is CheckButton else "number" if field is Range or field.get_parent() is SpinBox else "text" if field is LineEdit or field is TextEdit else ""
		if kind=="": continue
		field.grab_focus()
		await settle(2)
		var before: Array=place(game)
		var called: String="%s: %s %s" % [where,kind,field.name]
		match kind:
			"list":
				var other: int=range(field.item_count).filter(func(i): return i!=field.selected and not field.is_item_disabled(i)).reduce(func(_a,b): return b,-1)
				if other<0: continue
				field.select(other)
				field.item_selected.emit(other)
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
		check(owner!=null and (owner==field or not is_instance_valid(field)),"ACC-6402: 3.2.2: %s keeps the focus, now %s" % [called,owner])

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
