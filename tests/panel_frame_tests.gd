extends "res://tests/test_case.gd"
## ACC-5864 (G-193): every floor panel has the same frame, whatever it looks like: close at the top right, Back at the bottom
## left and the report's main action at the bottom right.

const L=preload("res://game/ui/localization.gd")

func settle(frames: int=6) -> void:
	for frame in frames: await process_frame

func inside(control: Control) -> bool:
	return root.get_visible_rect().grow(1).encloses(control.get_global_rect())

func click(at: Vector2) -> void:
	for pressed in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=pressed
		event.position=root.get_screen_transform()*at
		event.global_position=event.position
		root.push_input(event)
		await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.close_menu()
	game.launch_business(1)
	await settle()
	var opened: Dictionary={
		"report":[game.report_panel,game.show_report],"business":[game.business_panel,game.hud_panels.open_business],
		"stock":[game.inventory_panel,game.hud_panels.open_inventory],"crew":[game.people_panel,game.hud_panels.open_people],
		"save":[game.save_panel,func(): game.open_save_panel(true)],"product":[game.product_panel,game.product_panel.open],
		"experiment":[game.experiment_panel,game.experiment_panel.show],"guide":[game.help_panel,game.help_panel.show]}
	for size in [Vector2i(1440,900),Vector2i(960,600),Vector2i(1920,1080)]:
		root.size=size
		await settle()
		for key in opened:
			var panel: PanelContainer=opened[key][0]
			var name: String="%s at %d" % [key,size.x]
			game.hud.close_panels()
			opened[key][1].call()
			await settle()
			check(panel.visible,name+" opens")
			var close: Button=panel.find_child("PanelClose",true,false)
			var box: Rect2=panel.get_global_rect()
			var spot: Rect2=close.get_global_rect()
			check(close.is_visible_in_tree() and inside(close),"%s: the close button is on the screen: %s" % [name,spot])
			check(absf(spot.get_center().x-box.end.x)<=spot.size.x*0.6 and absf(spot.get_center().y-box.position.y)<=spot.size.y*0.6,"%s: at the top right corner: %s in %s" % [name,spot,box])
			var backs: Array=panel.find_children("*","Button",true,false).filter(func(button): return button.get_meta("pinned_back",false))
			check(backs.size()==1 and backs[0].get_global_rect().get_center().x<box.get_center().x and backs[0].get_global_rect().get_center().y>box.get_center().y,name+": Back is at the bottom left")
			await click(spot.get_center())
			await settle(2)
			check(not panel.visible,name+": a click on it closes the panel")

	# The report's main action.
	root.size=Vector2i(1440,900)
	game.show_report()
	await settle()
	var source=Button.new()
	source.text="Continue to next shift"
	root.add_child(source)
	game.session_panels.pin_report_action(source)
	await settle()
	var main_action: Rect2=game.session_panels.primary_action.get_global_rect()
	var back: Rect2=game.report_back.get_global_rect()
	var report: Rect2=game.report_panel.get_global_rect()
	check(main_action.position.x>back.end.x and absf(main_action.end.y-back.end.y)<=8 and report.end.x-main_action.end.x<60,"the main action is at the bottom right, on the line of Back: %s, %s in %s" % [main_action,back,report])

	# From a page inside the report, Back goes one page back and the close button goes to the floor.
	game.report_panel.hide()
	game.show_report()
	game.inspector_history.push(game,func(): game.show_report(),game.report_back)
	game.report_panel.find_child("PanelClose",true,false).pressed.emit()
	check(not game.report_panel.visible and not game.inspector_history.back(game),"the close button forgets the pages behind it")
	# From the menu, the close button goes back to the menu; a day in progress asks first, as Back does.
	const Days=preload("res://game/ui/role_day_ui.gd")
	var day: String="production_operator"
	game.shell.open_title()
	game.shell.open_learning(func(host): Days.show_start(host,day))
	await settle()
	game.report_panel.find_child("PanelClose",true,false).pressed.emit()
	await settle()
	check(not game.report_panel.visible and game.shell.is_open() and game.shell.screen=="door_Learn","closing a role day from the menu returns to the menu: "+str(game.shell.screen))
	game.shell.open_learning(func(host): Days.show_start(host,day))
	Days.show_day(game,day,[0])
	await settle()
	game.report_panel.find_child("PanelClose",true,false).pressed.emit()
	await settle()
	var asked: Array=game.find_children("*","ConfirmationDialog",true,false).filter(func(dialog): return dialog.visible)
	check(game.report_panel.visible and asked.size()==1 and asked[0].title=="Leave this day?","a day in progress is not thrown away without asking: %d" % asked.size())
	if asked.size()==1: asked[0].get_ok_button().pressed.emit()
	await settle()
	check(not game.report_panel.visible and game.shell.screen=="door_Learn","after yes the menu is back")

	# In Spanish no English is left between the words of the Products panel, for either kind of contract.
	L.select_locale("es")
	for contract in ["Repeat","Custom"]:
		game.model.s.business.contract=contract
		game.product_panel.refresh_preview()
		for word in ["Cutting","Assembly","Inspection","Sheet stock","Metal fabrication","orders"]:
			check(not game.product_panel.detail.text.contains(word),"%s products in Spanish show %s: %s" % [contract,word,game.product_panel.detail.text])
	L.select_locale("en")
	if failures.is_empty(): print("PASS: panel frame, %d checks: one close button, one Back and one place for the main action." % checks)
	quit(0 if failures.is_empty() else 1)
