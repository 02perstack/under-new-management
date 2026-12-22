extends SceneTree
## ACC-021: build catalogue accessibility. Real key events drive tabs, cards, the detail panel and
## Place; every focusable control has a thick focus ring that its scroll area does not clip; selected
## tab, filter and card are marked by text, not colour alone; large text wraps without clipping or
## leaving the screen at 800 × 600 and 1920 × 1200, in English and in Spanish.

const UiTheme=preload("res://game/ui/ui_theme.gd")
const Catalogue=preload("res://game/sim/workplace_catalogue.gd")
const Templates=preload("res://game/sim/planner_equipment_templates.gd")
const L=preload("res://game/ui/localization.gd")
const SitePlacement=preload("res://game/sim/site_placement.gd")

var failures: Array[String]=[]
var reported: Dictionary={}


func _initialize() -> void:
	call_deferred("run")


func check(condition: bool, message: String) -> void:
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


func run() -> void:
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.restart()
	await settle()
	await keyboard_checks(game)
	await focus_ring_checks(game)
	await colour_checks(game)
	for window in [Vector2i(1440,900),Vector2i(1152,720),Vector2i(960,600)]:
		for locale in ["en","es"]: await page_checks(game,window,locale)
	for window in [Vector2i(800,600),Vector2i(1920,1200)]:
		for locale in ["en","es"]:
			await large_text_checks(game,window,locale)
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	game.queue_free()
	await settle()
	if failures.is_empty():
		print("PASS: catalogue keyboard journey (tabs, arrows across cards, Enter to Place, Escape back, Place by key), unclipped focus rings, text-and-colour selection marks, and large text without clipping at 800×600 and 1920×1200 in English and Spanish.")
		quit(0)
	else:
		print("FAIL: %d catalogue accessibility checks failed." % failures.size())
		quit(1)


func open(game, tab: String=""):
	game.open_build_catalogue(tab)
	await settle(4)
	return game.build_catalogue


func keyboard_checks(game) -> void:
	game.model.s.cash=maxf(game.model.s.cash,200000.0)
	var screen=await open(game,"stage:0")
	check(focus()==screen.tab_buttons["stage:0"],"catalogue opens on the current stage tab")
	await key(KEY_DOWN)
	check(focus()==screen.tab_buttons["stage:1"],"Down moves to the next category tab")
	await key(KEY_ENTER)
	await settle(2)
	check(screen.tab=="stage:1" and screen.cards.size()==Catalogue.machines(1).size(),"Enter on a tab shows that stage's machines")
	await key(KEY_RIGHT)
	check(focus()==screen.cards[0] and screen.selected==0,"Right moves from the tab to the selected card")
	await key(KEY_RIGHT)
	check(focus()==screen.cards[1] and screen.selected==1,"Right moves along the card row and selects")
	var spec: Array=Templates.all_process()[screen.cards[1].get_meta("template")]
	check(screen.detail_name.text==spec[0],"focusing a card fills the detail panel")
	var columns: int=screen.grid.columns
	if screen.cards.size()>1+columns:
		await key(KEY_DOWN)
		check(focus()==screen.cards[1+columns],"Down moves to the card below")
		await key(KEY_UP)
		check(focus()==screen.cards[1],"Up moves back to the card above")
	await key(KEY_UP)
	check(focus()==screen.filter_buttons[0],"Up from the first card row reaches the filters")
	await key(KEY_DOWN)
	check(focus()==screen.cards[0],"Down from the filters reaches the first card")
	await key(KEY_LEFT)
	check(focus()==screen.tab_buttons["stage:1"],"Left from the first column returns to the current tab")
	await key(KEY_RIGHT)
	await key(KEY_ENTER)
	await settle(2)
	check(focus()==screen.place_button,"Enter on a card moves to Place")
	check(screen.detail_panel.is_ancestor_of(focus()) if focus()!=null else false,"Place is inside the detail panel")
	await key(KEY_ESCAPE)
	check(screen.visible and focus()==screen.cards[screen.selected],"Escape in the detail panel returns to the card without closing")
	screen.cards[columns-1].grab_focus()
	await settle(1)
	await key(KEY_RIGHT)
	check(focus()==screen.place_button,"Right from the last card in a row reaches Place")
	screen.cards[0].grab_focus()
	await settle(1)
	await key(KEY_ENTER)
	await settle(2)
	spec=Templates.all_process()[screen.cards[0].get_meta("template")]
	check(focus()==screen.place_button and not screen.place_button.disabled,"Place is focused and enabled for an affordable machine")
	await key(KEY_ENTER)
	await settle(2)
	check(not screen.visible and game.pending_template==spec,"Enter on Place hands the machine to the floor placement tool")
	game.cancel_tool()
	game.set_build_mode(false)
	# Tab cycle covers categories, filters, cards, detail and header controls and wraps.
	screen=await open(game,"site:rooms")
	var visits: Array=[]
	var control: Control=screen.tab_buttons["site:rooms"]
	for step in 300:
		visits.append(control)
		control=control.find_next_valid_focus()
		if control==null or control==screen.tab_buttons["site:rooms"]: break
	for item in screen.tab_buttons.values()+screen.cards+[screen.place_button,screen.search,screen.done_button,screen.filter_buttons[0]]:
		check(visits.has(item),"Tab reaches %s" % item.name)
	screen.tab_buttons["site:rooms"].grab_focus()
	await key(KEY_RIGHT)
	await key(KEY_ENTER)
	await settle(2)
	# Site rows are placed on the floor directly; the planner stays a second button.
	check(focus()==screen.place_button and screen.place_button.text==L.f("Place · $%s",screen.group_digits(SitePlacement.price(str(screen.selected_entry().site.id)))),"site rows reach the priced Place action by keyboard")
	check(screen.planner_button.is_visible_in_tree() and screen.planner_button.text==L.t("Open site planner…"),"the site planner action stays beside Place")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	check(not screen.visible,"Escape outside the detail panel closes the catalogue")
	game.set_build_mode(false)


## Focus ring: thick, contrasting outline outside the control, never clipped by a scroll area.
func ring_ok(control: Control) -> String:
	var style=control.get_theme_stylebox("focus")
	if not style is StyleBoxFlat: return "%s has no flat focus style" % control.name
	if style.border_width_left<3 or (style.draw_center and not control is LineEdit): return "%s focus ring is too thin or filled" % control.name
	if style.border_color.get_luminance()>0.45: return "%s focus colour lacks contrast on paper" % control.name
	var ring: Rect2=control.get_global_rect().grow_individual(style.expand_margin_left,style.expand_margin_top,style.expand_margin_right,style.expand_margin_bottom)
	var parent: Node=control.get_parent()
	while parent!=null and parent is Control:
		if parent is ScrollContainer:
			var clip: Rect2=parent.get_global_rect()
			if ring.position.x<clip.position.x-0.5 or ring.end.x>clip.end.x+0.5:
				return "%s focus ring is clipped sideways by %s" % [control.name,parent.name]
		parent=parent.get_parent()
	return ""


func focus_ring_checks(game) -> void:
	for tab in ["stage:0","stage:5","site:storage"]:
		var screen=await open(game,tab)
		var controls: Array[Control]=[]
		screen.collect_focus(screen,controls)
		check(controls.size()>=screen.tab_buttons.size()+screen.cards.size()+2,"catalogue has its focusable controls on %s" % tab)
		for control in controls:
			var problem: String=ring_ok(control)
			check(problem.is_empty(),problem)
		for card in screen.cards.slice(0,screen.grid.columns):
			var style=card.get_theme_stylebox("focus")
			var clip: Rect2=screen.card_scroll.get_global_rect()
			check(card.get_global_rect().position.y-style.expand_margin_top>=clip.position.y-0.5,"top-row card ring is not clipped at the top of the card area")
		screen.close()
		game.set_build_mode(false)
		await settle()


## ACC-3760, ACC-3761 (#62): turning through a section shows every card whole, each on one page, with its heading once
## and on one line; a small window shows one page, a large one two.
func page_checks(game, window: Vector2i, locale: String) -> void:
	L.select_locale(locale)
	root.size=window
	var screen=await open(game,"stage:0")
	var label: String="%d × %d %s" % [window.x,window.y,locale]
	check(window.x==1152 or screen.grid.columns==(1 if window.x==960 else 2),"pages in view at %s" % label)
	for tab in screen.tab_buttons.keys():
		screen.select_tab(tab)
		await settle(6)
		var seen: Dictionary={}
		for spread in screen.spread_count():
			screen.show_spread(spread)
			await settle(3)
			var view: Rect2=screen.card_scroll.get_global_rect()
			var headings: Dictionary={}
			for card in screen.cards:
				var box: Rect2=card.get_global_rect()
				if not box.intersects(view): continue
				check(view.grow(1).encloses(box),"%s is cut at %s, %s spread %d" % [card.name,label,tab,spread])
				check(not seen.has(card),"%s is on two pages at %s, %s" % [card.name,label,tab])
				seen[card]=true
				var heading: Label=card.find_child("Theme",true,false)
				if heading.text.is_empty(): continue
				check(heading.get_line_count()==1,"heading wraps at %s: %s" % [label,heading.text])
				var place: String="%d %s" % [roundi(box.position.x),heading.text]
				check(not headings.has(place),"heading printed twice on a page at %s: %s" % [label,heading.text])
				headings[place]=true
		check(seen.size()==screen.cards.size(),"every card of %s is on a page at %s: %d of %d" % [tab,label,seen.size(),screen.cards.size()])
		# Moving by keyboard turns to the whole page that holds the card.
		screen.cards.back().grab_focus()
		await settle(2)
		check(screen.card_scroll.get_global_rect().grow(1).encloses(screen.cards.back().get_global_rect()),"focus turns to the last page at %s, %s" % [label,tab])
	screen.close()
	game.set_build_mode(false)
	await settle()


func colour_checks(game) -> void:
	var screen=await open(game,"stage:2")
	for id in screen.tab_buttons:
		var button: Button=screen.tab_buttons[id]
		var marked: bool=button.text.strip_edges().begins_with(screen.SELECTED_MARK.strip_edges())
		check(marked==(id=="stage:2"),"only the selected tab carries the text mark (%s)" % id)
		check(str(button.get("accessibility_name") if "accessibility_name" in button else button.tooltip_text).contains("selected")==(id=="stage:2"),"tab accessible name states selection (%s)" % id)
		if button.has_meta("marker"): check(button.text.contains(L.stage_long(int(id.get_slice(":",1)),Catalogue.stage(int(id.get_slice(":",1))))),"a coloured stage swatch is backed by the stage name")
	for index in screen.filter_buttons.size():
		check(screen.filter_buttons[index].text.begins_with(screen.SELECTED_MARK)==(index==screen.filter),"the active filter is marked in text")
	screen.cards[1].grab_focus()
	await settle(2)
	for index in screen.cards.size():
		var mark: Control=screen.cards[index].find_child("SelectedMark",true,false)
		check(mark!=null and mark.visible==(index==1),"only the selected card shows the Selected tag (card %d)" % index)
		for tag in screen.cards[index].find_child("Tags",true,false).get_children():
			if tag.visible: check(not tag.get_child(0).text.strip_edges().is_empty(),"every coloured tag has text")
	var cash: float=game.model.s.cash
	game.model.s.cash=0
	screen.show_detail()
	check(screen.place_button.disabled and not screen.feedback.text.is_empty(),"a disabled Place states the reason in words")
	# ACC-3760 (V23): a machine out of reach keeps its picture, faded, under a stamp that says why.
	screen.rebuild_cards()
	await settle(6)
	var stamp: Control=screen.cards[0].find_child("Unavailable",true,false)
	var plate: Control=screen.cards[0].find_child("Art",true,false)
	check(stamp!=null and stamp.get_parent()==plate and not stamp.get_child(0).text.is_empty() and plate.get_child(0).modulate.a<0.5,"an item too dear is faded and stamped")
	game.model.s.cash=cash
	screen.rebuild_cards()
	await settle(6)
	check(screen.cards[0].find_child("Unavailable",true,false)==null and screen.cards[0].find_child("Art",true,false).get_child(0).modulate.a==1.0,"an affordable item is neither")
	screen.close()
	game.set_build_mode(false)
	await settle()


func clipped(control: Control) -> String:
	if control is Label:
		var label: Label=control
		if label.text.strip_edges().is_empty(): return ""
		if label.name=="Does":
			# A two-line card summary; the full text is the card's accessible description and the detail note.
			var card: Node=label
			while card!=null and not card is Button: card=card.get_parent()
			return "" if card!=null and card.tooltip_text.contains(label.text) else "card summary has no full-text equivalent"
		if label.max_lines_visible>0 and label.get_line_count()>label.max_lines_visible: return "%s wraps past %d lines" % [label.text,label.max_lines_visible]
		if label.get_visible_line_count()<mini(label.get_line_count(),label.max_lines_visible if label.max_lines_visible>0 else 1000): return "%s is cut off (%d of %d lines)" % [label.text,label.get_visible_line_count(),label.get_line_count()]
		if label.autowrap_mode==TextServer.AUTOWRAP_OFF:
			var width: float=label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
			if width>label.size.x+1: return "%s is wider than its label" % label.text
	elif control is Button:
		var button: Button=control
		if button.size.y<button.get_combined_minimum_size().y-0.5: return "%s is shorter than its text" % button.name
		if button.size.x<button.get_combined_minimum_size().x-0.5: return "%s is narrower than its text" % button.name
		if button.text_overrun_behavior!=TextServer.OVERRUN_NO_TRIMMING and button.autowrap_mode==TextServer.AUTOWRAP_OFF and not button.text.is_empty():
			var style=button.get_theme_stylebox("normal")
			var width: float=button.get_theme_font("font").get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,button.get_theme_font_size("font_size")).x+style.get_margin(SIDE_LEFT)+style.get_margin(SIDE_RIGHT)
			if width>button.size.x+1: return "%s text '%s' is truncated" % [button.name,button.text]
	return ""


func walk(node: Node, found: Array) -> void:
	for child in node.get_children():
		if child is Control and child.is_visible_in_tree():
			found.append(child)
			walk(child,found)


func large_text_checks(game, window: Vector2i, locale: String) -> void:
	L.select_locale(locale)
	root.size=window
	game.shell.settings.set_value("accessibility","floor_text",true)
	game.apply_floor_text(2)
	game.layout_floor_toolbar()
	await settle(3)
	var label: String="%d × %d %s" % [window.x,window.y,locale]
	var screen=await open(game,"stage:0")
	var logical: Rect2=Rect2(Vector2.ZERO,game.ui.size)
	check(screen.font_extra>0,"large text is on at %s" % label)
	for tab in screen.tab_buttons.keys():
		screen.select_tab(tab)
		await settle(6)
		var shown: Array=[]
		walk(screen,shown)
		for control in shown:
			if control is ScrollBar: continue
			var problem: String=clipped(control)
			check(problem.is_empty(),"%s at %s on %s" % [problem,label,tab])
			if control is Button or control is Label or control is LineEdit:
				var rect: Rect2=control.get_global_rect()
				check(rect.position.x>=logical.position.x-1 and rect.end.x<=logical.end.x+1,"%s stays inside the screen width at %s on %s: %s" % [control.name,label,tab,rect])
		for card in screen.cards:
			var bounds: Rect2=card.get_global_rect().grow(1)
			for part in ["Name","Tags"]:
				var inner: Control=card.find_child(part,true,false)
				check(bounds.encloses(inner.get_global_rect()),"card %s stays inside its card at %s on %s: %s in %s, %d fits left, %s queued" % [part,label,tab,inner.get_global_rect(),bounds,screen.fits_left,screen.fit_queued])
		check(screen.place_button.get_theme_font_size("font_size")>=16,"Place text is enlarged at %s" % label)
		if locale=="es":
			var english: String=str(Catalogue.stage(int(tab.get_slice(":",1))).long) if tab.begins_with("stage:") else ""
			for site_tab in screen.SITE_TABS:
				if "site:"+site_tab[0]==tab: english=site_tab[1]
			check(not screen.title_label.text.is_empty() and screen.title_label.text!=english,"Spanish heading for %s: %s" % [tab,screen.title_label.text])
			for card in screen.cards:
				var row: Dictionary=screen.entries[screen.cards.find(card)]
				var original: String=str(row.machine.name) if row.has("machine") else str(row.site.name)
				check(card.find_child("Name",true,false).text!=original,"Spanish card name for %s" % original)
	screen.close()
	game.set_build_mode(false)
	game.shell.settings.set_value("accessibility","floor_text",false)
	game.apply_floor_text(0)
	await settle()
