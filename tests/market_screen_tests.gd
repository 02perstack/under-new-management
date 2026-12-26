extends "res://tests/test_case.gd"

## A student runs a firm in the market from the main menu (#166, ACC-964).
const MarketPanel=preload("res://game/ui/market_panel.gd")
const L=preload("res://game/ui/localization.gd")

var shell

func settle() -> void:
	for frame in 3: await process_frame

func button(text: String) -> Button:
	for child in shell.page_bar.get_children()+shell.menu_box.get_children():
		if child is Button and child.text.begins_with(text): return child
	return null

func controls(type) -> Array:
	return (shell.menu_box.get_children()+shell.page_bar.get_children()).filter(func(child): return is_instance_of(child,type))

func press(key: Key) -> void:
	for down in [true,false]:
		var event=InputEventKey.new()
		event.keycode=key
		event.physical_keycode=key
		event.pressed=down
		root.push_input(event)
	await settle()

func start() -> void:
	shell.open_door("Play")
	await settle()
	button(L.t("Market")).pressed.emit()
	await settle()
	check(shell.screen=="market_year","The Play door opens the year (G-175).")
	button(L.t("All figures and your own decisions")).pressed.emit()
	await settle()

## A restart asks first once a shift has been played (#166).
func restart() -> void:
	button("Restart from the same opening").pressed.emit()
	await settle()
	for child in shell.get_children():
		if child is ConfirmationDialog: child.get_ok_button().pressed.emit()
	await settle()

func run() -> void:
	MarketPanel.folder="user://market_screen_tests_%d" % Time.get_ticks_usec()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	shell=game.shell
	await start()
	check(shell.screen=="market" and shell.has_meta("market"),"One press away stands the page with every figure.")
	var market=shell.get_meta("market")
	check(market.firms.size()==4 and market.firms[0].policy.is_empty() and market.firms.slice(1).all(func(firm): return not firm.policy.is_empty()),
		"One learner and three rivals.")

	button("Run next shift").pressed.emit()
	await settle()
	var level: Dictionary=market.report.firms[0].duplicate()
	var table: Array=shell.menu_box.get_node("MarketTable").get_children().map(func(item): return item.text)
	check(table.size()==7*5 and table[7+2]==str(level.orders) and table[7+4]==str(level.sales) and table[7+6]==MarketPanel.money(level.cash),
		"The table shows the market's own result.")

	await restart()
	market=shell.get_meta("market")
	check(market.step==0 and market.report.is_empty(),"Restart gives the same opening.")
	button("Run next shift").pressed.emit()
	await settle()
	check(market.report.firms[0]==level,"The same decisions replay to the same result.")

	await restart()
	market=shell.get_meta("market")
	controls(LineEdit)[0].text="700"
	button("Run next shift").pressed.emit()
	await settle()
	check(market.firms[0].price==700 and market.report.firms[0].share>level.share,
		"A lower price raises the student's share (%.2f to %.2f)." % [level.share,market.report.firms[0].share])

	market.firms[0].model.s.cash=0.0
	var before: int=market.step
	controls(OptionButton)[0].select(2)
	button("Run next shift").pressed.emit()
	await settle()
	check(market.step==before and controls(Label).any(func(item): return item.text.contains("Insufficient cash")),
		"A refused decision shows the reason and does not advance.")
	# G-171, G-172: the reason stands beside Run, both outside the scrolling part, and what the player chose stays.
	controls(CheckBox)[0].button_pressed=true
	controls(OptionButton)[1].select(1)
	controls(LineEdit)[0].text="812"
	for run in ["Run next shift","Play a year"]:
		button(run).pressed.emit()
		await settle()
		check(market.step==before and shell.page_bar.get_node("Said").is_visible_in_tree() and shell.page_bar.get_node("Said").text.contains("Insufficient cash"),run+" says why beside the button.")
		check(controls(CheckBox)[0].button_pressed and controls(OptionButton)[1].selected==1 and controls(LineEdit)[0].text=="812" and not shell.has_meta("market_busy"),run+" keeps the choices it refused.")
	controls(CheckBox)[0].button_pressed=false
	controls(OptionButton)[1].select(0)
	check(shell.shell_panel.get_global_rect().encloses(button("Run next shift").get_global_rect()) and shell.menu_scroll.size.y>150,"Run and the rest of the page are both in view (%d high)." % shell.menu_scroll.size.y)

	controls(LineEdit)[0].text="free"
	button("Run next shift").pressed.emit()
	await settle()
	check(market.step==before and controls(Label).any(func(item): return item.text.contains("Price must be")),"A price that is not a number is refused.")

	# Keyboard only: focus starts on a button, Tab reaches the price and Enter runs the step.
	await restart()
	market=shell.get_meta("market")
	var price: LineEdit=controls(LineEdit)[0]
	var reached: Dictionary={}
	for tabs in 20:
		await press(KEY_TAB)
		var owner=root.gui_get_focus_owner()
		if owner!=null: reached[owner]=true
	check(reached.has(price) and reached.has(button("Run next shift")) and reached.has(controls(CheckBox)[0]),"Tab reaches the price, the fixture and Run.")
	button("Run next shift").grab_focus()
	await press(KEY_ENTER)
	check(market.step==1,"Enter on Run advances the market.")
	var mine: Dictionary=market.report.firms[0]
	check(shell.message.text.contains("Last shift: you won %d orders, delivered %d" % [mine.orders,mine.sales]),"The note under the page gives the result, as the tables are above the scroll.")
	await press(KEY_ENTER)
	check(market.step==2,"Focus stays on Run, so Enter again runs the next shift.")

	for page in ["market","market_standings"]:
		for escape in [false,true]:
			# A previous visit to Settings from pause can leave a stale return target.
			shell.return_screen=shell.PAUSE if escape else shell.TITLE
			await start()
			if page=="market_standings":
				button("League table").pressed.emit()
				await settle()
			check(shell.screen==page and shell.back_button.is_visible_in_tree(),"Back is available on "+page)
			if escape:
				await press(KEY_ESCAPE)
			else:
				shell.back_button.pressed.emit()
				await settle()
			check(shell.screen==("market_year" if page=="market" else "market"),("Escape" if escape else "Back")+" goes back one page from "+page)

	L.select_locale("es")
	MarketPanel.open(shell)
	await settle()
	check(button("Ejecutar el siguiente turno")!=null and shell.heading.text=="Mercado","The screen is in Spanish.")
	shell.settings.set_value("accessibility","menu_text_size",24) # what a 960x600 window shows at the normal size
	MarketPanel.open(shell)
	await settle()
	var view: Rect2=root.get_visible_rect()
	check(shell.menu_box.size.x<=shell.menu_scroll.size.x and view.encloses(shell.shell_panel.get_global_rect()),"The Spanish page fits: %s in %s, panel %s." % [shell.menu_box.size,shell.menu_scroll.size,shell.shell_panel.get_global_rect()])
	L.select_locale("en")
	if failures.is_empty(): print("PASS: market screen %d checks: ACC-964 " % checks)
	quit(0 if failures.is_empty() else 1)
