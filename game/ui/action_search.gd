extends RefCounted
## #1300: find a business action by typing its name. The index is the Business desk itself (its buttons, their
## localised captions, costs and refusals), plus the count and overtime pages the desk does not list.
const L=preload("res://game/ui/localization.gd")
const Desk=preload("res://game/ui/business_desk.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")

## Cost and consequence of the desk actions that carry no note on the desk.
const OTHER={
	"Shift report":"Free · look back at the shift so far.",
	"Save a Ghost":"Free · keeps a copy of the plan to compare a change against.",
	"Products":"Free to look · a new product plan changes next shift's work.",
	"Shift plan":"Free to look · changing the plan changes who works when.",
	"Qualified lead: stop or release selected machine":"Free · a stopped machine does no work until it is released.",
	"Toggle Assembly quality hold":"Free · held Assembly work waits until the hold is cleared.",
	"Review and clear quality hold":"Free to record · Assembly resumes once the hold is cleared.",
	"Pause / resume work release":"Free · paused orders stay in the backlog.",
	"Run the night unattended to 08:00":"The floor runs without you · read the morning report.",
	"Advance to next shift":"Ends this shift · payments fall due and new orders arrive.",
	"Workplace scenario import":"Free · replaces the running game.",
	"Workshop scenario library":"Free to look · opening a case replaces the running game.",
}

## Letters without their Spanish accents, so "nomina" finds "nómina".
static func fold(text: String) -> String:
	var plain: String=text.to_lower()
	for pair in [["á","a"],["é","e"],["í","i"],["ó","o"],["ú","u"],["ü","u"],["ñ","n"]]: plain=plain.replace(pair[0],pair[1])
	return plain

## Every action the manager could open now: {caption, cost, why, search, button (desk) or open (page)}.
static func index(main) -> Array:
	main.localise_toolbar()
	var was: bool=main.business_panel.visible
	main.business_panel.show()
	main.refresh()
	var rows: Array=[]
	for button in main.business_panel.find_children("*","Button",true,false):
		if not button.visible or button.name=="BusinessBack" or button.text.is_empty(): continue
		var key: String=str(button.get_meta("key",button.name))
		# The toolbar is already translated here, so match on the English source it remembers.
		var source: String=str(button.get_meta("source_text",button.text))
		if not OTHER.has(key) and OTHER.has(source): key=source
		var difficulty: bool=button==main.difficulty_button
		if not (button.has_meta("note") or OTHER.has(key) or difficulty): continue
		var cost: String=L.t("Free · applies to the next campaign you start." if difficulty else OTHER.get(key,""))
		var why: String=""
		if button.has_meta("note"):
			var note: Label=button.get_meta("note")
			key=note.get_meta("key")
			cost=L.t(note.get_meta("effect"))
			why=L.t(Desk.blocked(main,key))
		if why.is_empty() and button.disabled: why=button.tooltip_text if not button.tooltip_text.is_empty() else L.t("Not available in this mode.")
		rows.append({"caption":L.t(button.text),"cost":cost,"why":why,"search":fold("%s %s %s" % [L.t(button.text),key,cost]),"button":button})
	main.business_panel.visible=was
	var menu: PopupMenu=main.game_menu.get_popup()
	for at in menu.item_count:
		var id: int=menu.get_item_id(at)
		if menu.is_item_separator(at) or id==19 or not menu.get_item_submenu_node(at)==null: continue # 19 is this search
		var name: String=L.t(menu.get_item_text(at))
		rows.append({"caption":name,"cost":L.t("Also in the Menu."),"why":L.t("Not available now") if menu.is_item_disabled(at) else "","search":fold("%s %s" % [name,menu.get_item_text(at)]),"open":main.handle_game_menu.bind(id)})
	for entry in main.GAME_MENU[main.DESK_MENU][1]:
		if menu.get_item_index(entry[1])>=0: continue
		rows.append({"caption":L.t(entry[0]),"cost":L.t(main.GAME_MENU_TIPS[entry[1]]),"why":"","search":fold("%s %s" % [L.t(entry[0]),entry[0]]),"open":main.handle_game_menu.bind(entry[1])})
	for page in [
		["Change the speed","Free · the + and - keys do the same.","",main.hud.speed_chip.grab_focus],
		["Count stock (inventory ledger)","Free to count · a difference changes what orders can use.",
			"" if main.inventory_surface.has_ledger() else "This site keeps no inventory ledger.",main.inventory_surface.open_ledger],
		["Approve overtime (People desk)","Paid time · overtime costs wages and adds to a person's load.",
			"" if main.model.s.has("business") else "Open a business first.",main.people_surface.open_desk]]:
		var caption: String=L.t(page[0])
		rows.append({"caption":caption,"cost":L.t(page[1]),"why":"" if page[2].is_empty() else L.t(page[2]),"search":fold("%s %s %s" % [caption,page[0],L.t(page[1])]),"open":page[3]})
	return rows

## Every typed word must appear in the caption or cost, in either language's caption.
static func matching(rows: Array, query: String) -> Array:
	var words: PackedStringArray=fold(query).split(" ",false)
	var named: Array=rows.filter(func(row): return Array(words).all(func(word): return word in fold(row.caption)))
	return named+rows.filter(func(row): return not row in named and Array(words).all(func(word): return word in row.search))

## Opens the chosen action where it lives: the desk, on that button, or its own page. Nothing is spent by searching.
static func go(main, row: Dictionary) -> void:
	if row.has("open"):
		row.open.call()
		return
	main.open_business()
	await main.get_tree().process_frame
	await main.get_tree().process_frame # the desk has its height only then
	if not row.button.is_visible_in_tree(): return
	row.button.grab_focus()
	main.business_scroll.ensure_control_visible(row.button)

static func open(main) -> AcceptDialog:
	var rows: Array=index(main)
	main.running=false
	var dialog=AcceptDialog.new()
	dialog.name="ActionSearch"
	dialog.title=L.t("Find an action")
	dialog.ok_button_text=L.t("Close")
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var field=LineEdit.new()
	field.placeholder_text=L.t("Type an action name, for example count or overtime")
	field.accessibility_name=L.t("Find an action")
	body.add_child(field)
	var scroll=ScrollContainer.new()
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size=Vector2(0,120)
	body.add_child(scroll)
	var list=VBoxContainer.new()
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var choose:=func(row: Dictionary):
		dialog.hide()
		dialog.queue_free()
		go(main,row)
	var show:=func(query: String):
		for old in list.get_children():
			list.remove_child(old)
			old.queue_free()
		var found: Array=matching(rows,query)
		if found.is_empty():
			var none=Label.new()
			none.text=L.t("No action matches. Try a shorter word.")
			list.add_child(none)
		for row in found:
			var button=Button.new()
			button.text=row.caption
			button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			button.pressed.connect(choose.bind(row))
			list.add_child(button)
			var note=Label.new()
			note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			note.add_theme_font_size_override("font_size",12*Dialogs.UiTheme.body_size(Dialogs.UiTheme.window_pixels(main.get_window()))/Dialogs.UiTheme.BODY_SIZE)
			note.text=row.cost+("" if row.why.is_empty() else "\n"+L.f("Not now: %s",row.why))
			list.add_child(note)
	field.text_changed.connect(show)
	field.text_submitted.connect(func(query: String):
		var found: Array=matching(rows,query)
		if not found.is_empty(): choose.call(found[0]))
	dialog.confirmed.connect(dialog.queue_free)
	show.call("")
	Dialogs.present(main,dialog,Vector2i(560,520))
	field.grab_focus.call_deferred()
	return dialog
