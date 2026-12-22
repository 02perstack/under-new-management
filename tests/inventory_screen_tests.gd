extends SceneTree
## The inventory ledger, zone and dock pages on small windows, in
## Spanish, and by keyboard. The pages are the real clipboard in the real game (main.tscn); keys are pushed
## through the viewport like a player's keyboard.
##
## ACC-242 MF-001 HF-26  ledger, zone and dock pages fit 640 × 360, 800 × 600 and 1440 × 900 in English
##                       and Spanish: the panel stays on screen, no text or button is cut off, every
##                       action stays reachable by scrolling to it.
## ACC-243 MF-003        Spanish pages leave no English UI text behind (data names such as items, zones,
##                       suppliers, crew and Job numbers excepted) and use one purchase-line name (OC).
## ACC-244 MF-002 MF-005 Tab and arrow keys walk every ledger and dock action in order, Enter opens the
##                       dock and returns to the ledger, a key-opened dialog cancels with Escape, and
##                       focus stays inside the clipboard throughout.

const Scenario=preload("res://game/sim/scenario_io.gd")
const L=preload("res://game/ui/localization.gd")

const WINDOWS=[Vector2i(640,360),Vector2i(800,600),Vector2i(1440,900)]
## Names the scenario authors (never translated). Pack words "case" and "length" are not data: they are
## shown through the game's vocabulary.
const DATA=["BRKT@1","BRKT@2","BAR@1","VALVE@3","PANEL@1","GLUE@1","TAPE@1","Northside","Rapid Parts","Tape Co","Valve Co","Steel Co",
	"Dock","Rack A","Hold","Returns","Kit","Line","FG","Mara","Jules","Ren","Sam","Lee","Kai","Planner",
	"Panel batch","Precision enclosure","Mounting plate batch","Guard panel batch","Job"]
## English words that are also correct Spanish, or that name data.
const SAME=["plan","total","not","kit","kits","min"]

var failures: Array[String]=[]
var reported: Dictionary={}
var proved: Array[String]=[]
var checks: int=0

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	checks+=1
	if not condition:
		failures.append(message)
		if not reported.has(message):
			reported[message]=true
			printerr("CHECK FAILED: "+message)

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func key(code: Key, shift: bool=false) -> void:
	for down in [true,false]:
		var event=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.shift_pressed=shift
		event.pressed=down
		root.push_input(event)
		await settle(1)

func focus() -> Control:
	return root.gui_get_focus_owner()

# ---------------------------------------------------------------- scenario (same book as inventory_surface_tests.gd)

func ledger_block() -> Dictionary:
	return {"items":{
		"BRKT@1":{"unit":"ea","packs":{"case":12},"suppliers":[{"id":"Northside","lead_minutes":240,"unit_cost":4,"approved":true},{"id":"Rapid Parts","lead_minutes":20,"unit_cost":6,"approved":true}],"reorder":{"point":200,"quantity":100}},
		"BRKT@2":{"unit":"ea","packs":{"case":12}},
		"BAR@1":{"unit":"m","packs":{"length":6}},
		"VALVE@3":{"unit":"ea","inspect":true},
		"PANEL@1":{"unit":"ea"},
		"GLUE@1":{"unit":"l"},
		"TAPE@1":{"unit":"ea","reorder":{"point":50,"quantity":900},"suppliers":[{"id":"Tape Co","lead_minutes":60,"unit_cost":2,"approved":true}]}},
		"zones":[{"id":"Dock","kind":"receiving","capacity":200,"cell":[0,5]},{"id":"Rack A","kind":"raw","capacity":300,"cell":[3,5]},
			{"id":"Hold","kind":"quarantine","capacity":40,"cell":[0,7]},{"id":"Returns","kind":"returns","capacity":100,"cell":[0,9]},
			{"id":"Kit","kind":"kitting","capacity":20,"cell":[5,5]},{"id":"Line","kind":"lineside","capacity":50,"cell":[6,3]},
			{"id":"FG","kind":"finished","capacity":100,"cell":[10,5]}],
		"orders":[{"supplier":"Northside","item":"BRKT@1","ordered":100,"unit_cost":4,"window":[100,160],"jobs":["Job 1","Job 2"]},
			{"supplier":"Valve Co","item":"VALVE@3","ordered":20,"unit_cost":30,"window":[0,500],"jobs":["Job 3"]},
			{"supplier":"Steel Co","item":"BAR@1","ordered":30,"unit_cost":9,"window":[100,200],"jobs":["Job 4"]}],
		"opening":[{"item":"BRKT@2","quantity":100,"zone":"Rack A"},{"item":"GLUE@1","quantity":5,"zone":"Rack A","expires_at":30},{"item":"TAPE@1","quantity":10,"zone":"Rack A"}]}

func scenario() -> Dictionary:
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.name="Inventory ledger"
	data.stations=[{"kind":0,"x":2,"y":2},{"kind":1,"x":8,"y":2},{"kind":2,"x":8,"y":7},{"kind":3,"x":5,"y":7}]
	data.workers.append({"name":"Lee","skills":[7],"x":5,"y":8,"hourly_wage":30,"role":"logistics"})
	data.workers.append({"name":"Kai","skills":[7],"x":6,"y":8,"hourly_wage":30,"role":"logistics"})
	data.inventory_ledger=ledger_block()
	data.scheduling={"release":{"kind":"all","limit":0},"dispatch":"fifo","assignment":"first_qualified"}
	return data


# ---------------------------------------------------------------- run

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=WINDOWS[2]
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var error: String=game.start_workplace_case(JSON.stringify(scenario()))
	check(error.is_empty(),"the inventory scenario loads: "+error)
	if not error.is_empty():
		finish()
		return
	if game.shell.is_open(): game.shell.enter_session()
	await settle()
	var surface=game.inventory_surface
	# Some stock, a substitution, a received truck and a staffed dock make every page show real rows.
	surface.receive(1,70)
	surface.approve("BRKT@2","BRKT@1")
	surface.reserve_kit("Job 1","BRKT@2",10,"BRKT@1")
	game.model.s.minute=120
	surface.send_receiver("Kai")
	var fitted: int=0
	for locale in ["en","es"]:
		L.select_locale(locale)
		for window in WINDOWS:
			root.size=window
			await settle(3)
			for page in ["ledger","zone","dock"]:
				await show(game,surface,page)
				fitted+=await fit(game,"%s %d×%d %s" % [page,window.x,window.y,locale])
	proved.append("ACC-242 ledger, zone and dock pages fit 640×360, 800×600 and 1440×900 in English and Spanish (%d page checks: panel on screen, text and buttons uncut, last action reachable)" % fitted)
	L.select_locale("en")
	root.size=WINDOWS[2]
	await settle(3)
	await language(game,surface)
	for window in [WINDOWS[0],WINDOWS[1]]: await keyboard(game,surface,window)
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	game.queue_free()
	await settle()
	finish()

func finish() -> void:
	L.select_locale("en")
	for id in ["ACC-242","ACC-243","ACC-244"]:
		check(proved.any(func(text): return text.begins_with(id)),"%s was proved (the run did not stop early)" % id)
	if failures.is_empty():
		print("PASS: inventory screens %d checks: %s." % [checks,"; ".join(proved)])
		quit(0)
	else:
		print("FAIL: %d of %d inventory screen checks failed." % [failures.size(),checks])
		quit(1)

func show(_game, surface, page: String) -> void:
	match page:
		"ledger": surface.open_ledger()
		"zone": surface.open_zone("Rack A")
		"dock": surface.open_dock()
	await settle(4)

func links(game) -> Array:
	return game.report_links.get_children().filter(func(node): return node is Button and node.is_visible_in_tree())

func snapshot(game) -> Dictionary:
	return {"lines":Array(game.report_text.text.split("\n")),"links":links(game).map(func(button): return button.text)}

# ---------------------------------------------------------------- ACC-242 fit

func cut(button: Button) -> String:
	if button.size.x<button.get_combined_minimum_size().x-0.5: return "%s is narrower than its text" % button.text
	if button.size.y<button.get_combined_minimum_size().y-0.5: return "%s is shorter than its text" % button.text
	if button.text_overrun_behavior!=TextServer.OVERRUN_NO_TRIMMING and button.autowrap_mode==TextServer.AUTOWRAP_OFF:
		var style=button.get_theme_stylebox("normal")
		var width: float=button.get_theme_font("font").get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,button.get_theme_font_size("font_size")).x+style.get_margin(SIDE_LEFT)+style.get_margin(SIDE_RIGHT)
		if width>button.size.x+1: return "%s is truncated" % button.text
	return ""

func fit(game, label: String) -> int:
	var view: Rect2=game.get_viewport_rect().grow(0.5)
	var panel: Control=game.report_panel
	var scroll: ScrollContainer=game.report_scroll
	var text: Label=game.report_text
	var count: int=0
	check(panel.visible,"%s: the clipboard is open" % label)
	check(view.encloses(panel.get_global_rect()),"%s: the clipboard stays on screen %s in %s" % [label,str(panel.get_global_rect()),str(view)])
	check(panel.get_global_rect().encloses(scroll.get_global_rect().grow(-0.5)),"%s: the page area stays inside the clipboard (%s in %s)" % [label,str(scroll.get_global_rect()),str(panel.get_global_rect())])
	check(text.get_global_rect().end.x<=scroll.get_global_rect().end.x+1,"%s: the page text is not wider than its area" % label)
	check(text.get_visible_line_count()+text.lines_skipped==text.get_line_count() and text.size.y>=text.get_combined_minimum_size().y-0.5,"%s: every line of the page is laid out (%d of %d)" % [label,text.get_visible_line_count(),text.get_line_count()])
	var area: Rect2=scroll.get_global_rect()
	check(area.size.x>=200 and area.size.y>=60,"%s: the page area is usable (%s)" % [label,str(area.size)])
	for button in links(game):
		count+=1
		var problem: String=cut(button)
		check(problem.is_empty(),"%s: %s" % [label,problem])
		var rect: Rect2=button.get_global_rect()
		check(rect.position.x>=area.position.x-1 and rect.end.x<=area.end.x+1,"%s: %s stays inside the page area sideways" % [label,button.text])
	var all: Array=links(game)
	if all.is_empty(): return count
	# Every action can be scrolled to: the last one, once focused, sits inside the visible page area.
	all.back().grab_focus()
	await settle(3)
	var last: Rect2=all.back().get_global_rect()
	check(last.position.y>=area.position.y-1 and last.end.y<=area.end.y+1,"%s: the last action is scrolled into view %s in %s" % [label,str(last),str(area)])
	scroll.scroll_vertical=0
	return count+1

# ---------------------------------------------------------------- ACC-243 language

func strip_data(text: String) -> String:
	var names: Array=DATA.duplicate()
	names.sort_custom(func(a,b): return a.length()>b.length())
	for name in names: text=text.replace(name," ")
	return RegEx.create_from_string("\\b[A-Z][A-Z0-9-]* rev \\d+").sub(text," ",true)  # a part code reads the same in both languages

func words(text: String) -> Array:
	var found: Array=[]
	for match in RegEx.create_from_string("[A-Za-z]{3,}").search_all(strip_data(text)): found.append(match.get_string().to_lower())
	return found

func language(game, surface) -> void:
	var english: Dictionary={}
	var spanish: Dictionary={}
	for locale in ["en","es"]:
		L.select_locale(locale)
		for page in ["ledger","zone","dock"]:
			await show(game,surface,page)
			(english if locale=="en" else spanish)[page]=snapshot(game)
	L.select_locale("en")
	var vocabulary: Dictionary={}
	for page in english:
		for line in english[page].lines+english[page].links:
			for word in words(line): vocabulary[word]=true
	var left: Dictionary={}
	for page in spanish:
		check(spanish[page].lines.size()==english[page].lines.size() and spanish[page].links.size()==english[page].links.size(),"%s: the Spanish page has the same rows as the English page" % page)
		for line in spanish[page].lines+spanish[page].links:
			for word in words(line):
				if vocabulary.has(word) and word not in SAME: left[word]=page+": "+line.strip_edges()
			check(not RegEx.create_from_string("\\bPO \\d").search(line) and not RegEx.create_from_string("\\bea\\b").search(line),"%s: one purchase-line name and no English unit abbreviation in: %s" % [page,line])
	for word in left: check(false,"English left in the Spanish page: '%s' (%s)" % [word,left[word]])
	proved.append("ACC-243 Spanish ledger, zone and dock pages leave no English UI text (%d words compared)" % vocabulary.size())

# ---------------------------------------------------------------- ACC-244 keyboard

func in_panel(game) -> bool:
	return focus()!=null and game.report_panel.is_ancestor_of(focus())

func visible_in_page(game, control: Control) -> bool:
	var area: Rect2=game.report_scroll.get_global_rect()
	var rect: Rect2=control.get_global_rect()
	return rect.position.y>=area.position.y-1 and rect.end.y<=area.end.y+1

func find_link(game, text: String) -> Button:
	for button in links(game):
		if button.text==text: return button
	return null

func keyboard(game, surface, window: Vector2i) -> void:
	var label: String="%d×%d" % [window.x,window.y]
	root.size=window
	await settle(3)
	await show(game,surface,"ledger")
	check(in_panel(game),"%s: opening the ledger puts keyboard focus inside the clipboard" % label)
	var all: Array=links(game)
	check(all.size()>20,"%s: the ledger offers its actions (%d)" % [label,all.size()])
	# Tab walks every action and keeps scrolling the page to the focused one.
	var seen: Dictionary={}
	var start: Control=focus()
	for step in 200:
		if focus() in all: seen[focus()]=true
		check(in_panel(game),"%s: Tab step %d stays inside the clipboard" % [label,step])
		# The page opens with focus on its first action below the text (shared clipboard behaviour);
		# from the first key press on, the focused action must be in view.
		if step>0 and focus() in all: check(visible_in_page(game,focus()),"%s: the focused action %s is in view" % [label,focus().text])
		await key(KEY_TAB)
		if focus()==start: break
	check(seen.size()==all.size(),"%s: Tab reached %d of %d actions" % [label,seen.size(),all.size()])
	# Down and Up step through the actions in the order they are listed.
	all[0].grab_focus()
	await settle(2)
	for index in range(1,6):
		await key(KEY_DOWN)
		check(focus()==all[index],"%s: Down moves to action %d (%s)" % [label,index,all[index].text])
	for index in range(4,-1,-1):
		await key(KEY_UP)
		check(focus()==all[index],"%s: Up moves back to action %d" % [label,index])
	# Enter on Dock appointments opens the dock; Enter on Inventory ledger comes back.
	var dock: Button=find_link(game,"Dock appointments")
	dock.grab_focus()
	await settle(2)
	await key(KEY_ENTER)
	await settle(3)
	check(game.report_text.text.begins_with("DOCK APPOINTMENTS") and in_panel(game),"%s: Enter opens the dock page and focus stays in the clipboard" % label)
	var back: Button=find_link(game,"Inventory ledger")
	check(back!=null,"%s: the dock page offers the ledger" % label)
	if back!=null:
		back.grab_focus()
		await settle(2)
		await key(KEY_ENTER)
		await settle(3)
		check(game.report_text.text.begins_with("INVENTORY LEDGER") and in_panel(game),"%s: Enter returns to the ledger" % label)
	# A form opened with the key cancels with Escape, and focus is not lost.
	var hold: Button=find_link(game,"Hold Lot 1…")
	if hold==null: hold=find_link(game,"Move Lot 1…")
	check(hold!=null,"%s: a lot action is offered" % label)
	if hold!=null:
		hold.grab_focus()
		await settle(2)
		await key(KEY_ENTER)
		await settle(3)
		var forms: Array=game.get_children().filter(func(node): return node is ConfirmationDialog and not node.is_queued_for_deletion() and node.visible)
		check(forms.size()==1,"%s: Enter on a lot action opens one form" % label)
		if forms.size()==1:
			var form: ConfirmationDialog=forms[0]
			await key(KEY_ESCAPE)
			await settle(3)
			check(not is_instance_valid(form) or form.is_queued_for_deletion() or not form.visible,"%s: Escape cancels the form" % label)
		check(game.report_panel.visible and in_panel(game),"%s: after the form closes the clipboard still has keyboard focus (focus: %s)" % [label,str(focus())])
	proved.append("ACC-244 Tab, arrows, Enter and Escape drive the ledger and dock at %s" % label)
