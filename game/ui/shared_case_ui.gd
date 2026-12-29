extends RefCounted
## #1703: what the case library says about a shared case, and the form that makes one: it asks for the setting, length, licence and
## maintainer, checks the case and saves it to a file. The game sends nothing.

const L=preload("res://game/ui/localization.gd")
const Pack=preload("res://game/sim/content_pack.gd")
const CaseLibrary=preload("res://game/sim/case_library.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const DialogFit=preload("res://game/ui/dialog_fit.gd")
const Sound=preload("res://game/audio/workshop_audio.gd")

## What a library card needs to know about a pack that says something about itself; {} for every other pack.
static func card(pack: Dictionary) -> Dictionary:
	if not pack.has("about"): return {}
	var shared: bool=CaseLibrary.is_shared(pack)
	return {"about":pack.about,"shared":shared,"checks":CaseLibrary.checks(pack),"maintainer":L.t(pack.about.maintainer) if shared else pack.about.maintainer}

static func about_text(info: Dictionary) -> String:
	if not info.has("about"): return ""
	var about: Dictionary=info.about
	var told: Array=[RoleDay.text(about.setting,L.spanish()),L.f("%d minutes. Licence: %s. Maintainer: %s.",[int(about.minutes),CaseLibrary.LICENCES[about.licence],info.maintainer])]
	if not about.get("made_with",[]).is_empty(): told.append(L.f("Who took part, in their own words: %s",["; ".join(about.made_with)]))
	if info.checks.is_empty(): told.append(L.t("Nobody has checked this case yet."))
	for row in info.checks: told.append(L.f("Checked by %s on %s: %s",[row.name,row.on,RoleDay.text(row.did,L.spanish())]))
	return "\n".join(told)

## The form. `chosen` is the pack that was selected in the library, or "".
static func open_form(game, parent: Window, chosen: String="") -> ConfirmationDialog:
	var offered: Array=CaseLibrary.available()
	var dialog:=ConfirmationDialog.new()
	dialog.title="Share a case"
	dialog.ok_button_text="Check and save…"
	dialog.dialog_hide_on_ok=false
	var scroll:=ScrollContainer.new() # a small window shows a part of the form and follows the keyboard
	scroll.custom_minimum_size=Vector2(600,360)
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	dialog.add_child(scroll)
	var body:=VBoxContainer.new()
	scroll.add_child(body)
	line(body,"The game checks the case and saves it to a file that anybody can import. It sends nothing. The library that comes with the game does not take cases from outside the project yet.")
	var row:=HFlowContainer.new()
	body.add_child(row)
	var which: OptionButton=named(row,OptionButton.new(),"ShareWhich","Case to share")
	which.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
	which.fit_to_longest_item=false
	which.custom_minimum_size.x=300
	var from_file:=Button.new()
	from_file.name="ShareFile"
	from_file.text="Choose a scenario file…"
	from_file.tooltip_text="A scenario you saved in the site designer with Save the plan."
	row.add_child(from_file)
	line(body,"Where does it happen, and what is it about?")
	var setting: TextEdit=named(body,text_box(),"ShareSetting","Where does it happen, and what is it about?")
	var facts:=HFlowContainer.new()
	body.add_child(facts)
	short(facts,"Minutes it takes")
	var minutes: SpinBox=named(facts,SpinBox.new(),"ShareMinutes","Minutes it takes")
	minutes.min_value=5
	minutes.max_value=1200
	minutes.step=5
	minutes.value=30
	short(facts,"Licence of the case")
	var licence: OptionButton=named(facts,OptionButton.new(),"ShareLicence","Licence of the case")
	licence.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
	for id in CaseLibrary.LICENCES:
		licence.add_item(CaseLibrary.LICENCES[id])
		licence.set_item_metadata(licence.item_count-1,id)
	line(body,"With each of these licences everybody may play, change and pass on the case, also for money. Share only what you wrote, or what its authors allow you to share.")
	var keeper: LineEdit=named(body,LineEdit.new(),"ShareMaintainer","Who looks after the case")
	keeper.placeholder_text="Who looks after the case: a name you want to be public"
	keeper.max_length=80
	line(body,"Who took part, one on each line, in the words each of them chose. Leave out everybody who does not want to be named.")
	var people: TextEdit=named(body,text_box(),"SharePeople","Who took part")
	var agreed: CheckBox=named(body,CheckBox.new(),"ShareAgreed","Everybody named here agreed to these words")
	agreed.text="Everybody named here agreed to these words"
	var feedback: Label=line(body,"")
	feedback.name="ShareFeedback"
	feedback.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
	var show_pack=func(index: int):
		dialog.get_ok_button().disabled=index<0
		if index<0: return
		var about: Dictionary=offered[index].get("about",{})
		setting.text=RoleDay.text(about.get("setting",""),L.spanish())
		minutes.value=int(about.get("minutes",30))
		keeper.text=about.get("maintainer","")
		people.text="\n".join(about.get("made_with",[]))
		agreed.button_pressed=about.get("agreed",false)
		if about.has("licence"): licence.select(CaseLibrary.LICENCES.keys().find(about.licence))
	for pack in offered: which.add_item(L.t(pack.name) if CaseLibrary.is_shared(pack) else pack.name)
	var start: int=offered.find_custom(func(pack): return pack.id==chosen)
	if start<0 and not offered.is_empty(): start=0
	if start>=0: which.select(start)
	show_pack.call(start)
	which.item_selected.connect(show_pack)
	from_file.pressed.connect(func(): Exchange.open_json(dialog,Scenario.MAX_TEXT*4,func(result: Dictionary):
		var checked: Dictionary=result if result.has("error") else Scenario.parse(result.text)
		if checked.has("error"):
			feedback.text=Sound.refused(dialog,L.dynamic(checked.error))
			return
		offered.append(CaseLibrary.of_scenario(JSON.parse_string(result.text)))
		which.add_item(offered.back().name)
		which.select(offered.size()-1)
		show_pack.call(offered.size()-1)
		feedback.text=""))
	dialog.confirmed.connect(func():
		var pack: Dictionary=offered[which.selected].duplicate(true)
		var about: Dictionary={"setting":Pack.worded(pack.get("about",{}).get("setting",""),setting.text.strip_edges(),L.spanish()),"minutes":int(minutes.value),
			"licence":licence.get_selected_metadata(),"maintainer":keeper.text.strip_edges()}
		var named_people: Array=Array(people.text.split("\n",false)).map(func(text): return text.strip_edges()).filter(func(text): return not text.is_empty())
		if not named_people.is_empty(): about.merge({"made_with":named_people,"agreed":agreed.button_pressed})
		pack.about=about
		var checked: Dictionary=Pack.validate_pack(pack)
		var found: Array=[checked] if checked.has("error") else CaseLibrary.problems(checked.pack)
		if not found.is_empty():
			feedback.text=Sound.refused(dialog,"\n".join(found.map(func(problem): return L.dynamic(problem.error) if problem.has("error") else (L.f(problem.text,[problem.detail]) if problem.has("detail") else L.t(problem.text)))))
			return
		Exchange.save_json(dialog,pack.id+".json",JSON.stringify(checked.pack),func(result: Dictionary):
			if not result.has("error"): result=Pack.install(JSON.stringify(checked.pack)) # the library remembers what the case says about itself
			if result.has("error"): feedback.text=Sound.refused(dialog,L.dynamic(result.error))
			else:
				dialog.hide()
				dialog.queue_free()
				parent.hide()
				parent.queue_free()
				game.set_status(L.f("%s passed the check and is saved to a file. Anyone can add it with Import scenario pack.",[pack.name]))
				game.casual_mode.open_workshop_library(pack.id)))
	DialogFit.present(parent,dialog,Vector2i(640,560))
	(which if start>=0 else from_file).grab_focus()
	return dialog

static func line(parent: Control, text: String) -> Label:
	var label:=Label.new()
	label.text=text
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x=580
	parent.add_child(label)
	return label

## A few words beside their control.
static func short(parent: Control, text: String) -> void:
	var label:=line(parent,text)
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	label.custom_minimum_size.x=0

static func named(parent: Control, control: Control, key: String, text: String) -> Control:
	control.name=key
	control.accessibility_name=text
	parent.add_child(control)
	return control

static func text_box() -> TextEdit:
	var box:=TextEdit.new()
	box.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
	box.tab_input_mode=false # Tab goes on to the next control, so the keyboard is never stuck here
	box.custom_minimum_size=Vector2(580,64)
	return box
