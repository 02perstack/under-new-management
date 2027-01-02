extends RefCounted
## #1754: one page on one decision, to show an employer: where, the situation, the choice, the reason and what the player
## would do differently. A decision of a shift or a moment of a played role day can fill the boxes; every box can be
## changed or emptied first. Nothing typed here is kept: only the page the player saves leaves the window.
const L=preload("res://game/ui/localization.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const Log=preload("res://game/sim/decision_log.gd")
const Film=preload("res://game/ui/decision_film_ui.gd")
const Liked=preload("res://game/ui/liked_work_ui.gd")
const JournalUi=preload("res://game/ui/practice_journal_ui.gd")
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const FIELDS=[["Where","Where it happened"],["Situation","The situation"],["Choice","What I chose"],["Reason","Why I chose it"],["Change","What I would do differently"]]
const MOST=600 # characters to a box, so that the five stay on one page
const TITLE="How I decided: one example from practice"
const LIMITS="This is practice in a learning game. It is not proof of skill, not a certificate and not a measured aptitude, and no person has reviewed it."

## What can fill the boxes: [{"label", "Where", "Situation", "Choice", "Reason", "options"?}], shift decisions first.
static func decisions(game) -> Array:
	var found: Array=[]
	var rows: Array=Log.rows()
	for index in range(rows.size()-1,-1,-1):
		var row: Dictionary=rows[index]
		var choice: String="; ".join(row.did.map(Film.did_text))
		found.append({"label":L.f("Shift, minute %d: %s",[int(row.minute),choice]),"Where":L.f("A practice shift: %s",[L.dynamic(row.case)]),
			"Situation":"" if row.missed.is_empty() else L.f("On the floor, and I missed it then: %s",["; ".join(row.missed.map(Film.clue_text))]),"Choice":choice,"Reason":row.get("reason","")})
	var roles: Dictionary=RoleDay.roles()
	for id in Liked.played(game):
		for moment in roles[id].moments:
			var title: String=Liked.text(roles[id].title)
			found.append({"label":title+": "+Liked.text(moment.prompt),"Where":L.f("A practice role day: %s",[title]),"Situation":Liked.text(moment.prompt),"Choice":"","Reason":"",
				"options":moment.options.map(func(option): return Liked.text(option.text))})
	return found

static func picker(node_name: String, said: String, items: Array, body: VBoxContainer) -> OptionButton:
	JournalUi.label(said,body).name=node_name+"Label"
	var made:=OptionButton.new()
	made.name=node_name
	made.clip_text=true
	made.fit_to_longest_item=false
	made.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
	made.accessibility_name=said
	made.custom_minimum_size.y=JournalUi.TARGET
	for item in items: made.add_item(item)
	made.get_popup().max_size.x=640
	body.add_child(made)
	return made

static func open(game) -> AcceptDialog:
	var dialog:=AcceptDialog.new()
	dialog.name="EmployerPage"
	dialog.title=L.t("Show an employer how you decided")
	dialog.ok_button_text=L.t("Close")
	var scroll:=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(640,420)
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	var body:=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	dialog.add_child(scroll)
	dialog.confirmed.connect(dialog.queue_free)
	Dialogs.present(game,dialog,Vector2i(700,520))
	JournalUi.label(L.t("Choose one decision. Change any box, and empty a box to leave that part off the page. Nothing here is kept or sent: only the page you save yourself leaves the game."),body)
	var found: Array=decisions(game)
	var which: OptionButton=picker("Which",L.t("Which decision?"),[L.t("I write it myself")]+found.map(func(one): return one.label),body)
	var chose: OptionButton=picker("Chose",L.t("Which did you choose that time? The game does not keep it."),[],body)
	var boxes: Dictionary={}
	var filled: Dictionary={} # what a pick put in a box; a box the player has changed is left alone
	var fill:=func(key: String, value: String):
		if boxes[key].text=="" or boxes[key].text==filled.get(key,""):
			boxes[key].text=value
			filled[key]=value
	var ask_choice:=func(shown: bool):
		chose.visible=shown
		body.get_node("ChoseLabel").visible=shown
	for field in FIELDS:
		JournalUi.label(L.t(field[1]),body)
		var box:=TextEdit.new()
		box.name=field[0]
		box.accessibility_name=L.t(field[1])
		box.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
		box.tab_input_mode=false # Tab goes on to the next control
		box.custom_minimum_size.y=80
		body.add_child(box)
		boxes[field[0]]=box
	ask_choice.call(false)
	which.item_selected.connect(func(at: int):
		var one: Dictionary={} if at==0 else found[at-1]
		for key in ["Where","Situation","Choice","Reason"]: fill.call(key,one.get(key,""))
		chose.clear()
		for item in ([L.t("Not chosen yet")]+one.options if one.has("options") else []): chose.add_item(item)
		ask_choice.call(one.has("options")))
	chose.item_selected.connect(func(at: int): fill.call("Choice","" if at==0 else chose.get_item_text(at)))
	JournalUi.label(L.t("The page is headed and ends like this:"),body)
	JournalUi.label(L.t(TITLE)+"\n"+L.t(LIMITS),body).name="Limits"
	var save: Button=JournalUi.button(L.t("Save the page"),"SavePage",body,func():
		var written: Dictionary={}
		for field in FIELDS: written[field[0]]=boxes[field[0]].text.strip_edges()
		var said: Label=body.get_node("Feedback")
		if written.values().all(func(text): return text==""): said.text=L.t("Write something first.")
		elif written.values().any(func(text): return text.length()>MOST): said.text=L.f("Shorten the text: a box holds at most %d characters.",[MOST])
		else: Exchange.save_text(dialog,"how_i_decided.html",page(written),func(outcome: Dictionary):
			said.text=L.t("File saved." if outcome.get("saved",false) else "The file could not be saved.")))
	JournalUi.label("",body).name="Feedback"
	which.grab_focus.call_deferred()
	return dialog

## One page to print in a browser. An empty part has no heading.
static func page(written: Dictionary) -> String:
	var parts: String="".join(FIELDS.filter(func(field): return written.get(field[0],"")!="").map(func(field): return "<h2>%s</h2><p style=\"white-space:pre-wrap\">%s</p>" % [L.t(field[1]).xml_escape(),written[field[0]].xml_escape()]))
	return "<!DOCTYPE html>\n<html lang=\"%s\"><meta charset=\"utf-8\"><title>%s</title><body><h1>%s</h1>%s<p><em>%s</em></p></body></html>\n" % ["es" if L.spanish() else "en",L.t(TITLE).xml_escape(),L.t(TITLE).xml_escape(),parts,L.t(LIMITS).xml_escape()]
