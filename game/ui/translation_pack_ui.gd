extends RefCounted
## Settings page for translation packs (#154): install one, remove one, or save a template to translate.

const Packs=preload("res://game/ui/translation_pack.gd")
const L=preload("res://game/ui/localization.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")

static func open(shell) -> void:
	var dialog=AcceptDialog.new()
	dialog.title="Translation packs"
	dialog.ok_button_text="Close"
	dialog.theme=UiTheme.build()
	shell.game.add_child(dialog)
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var limit=Label.new()
	limit.text=L.f("Install up to %d language packs.",[Packs.MAX_PACKS])
	body.add_child(limit)
	var picker=OptionButton.new()
	picker.name="InstalledPacks"
	picker.accessibility_name="Installed languages"
	body.add_child(picker)
	var note=Label.new()
	note.name="TranslationNote"
	note.custom_minimum_size=Vector2(460,60)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var remove=Button.new()
	remove.name="RemovePack"
	remove.text="Remove selected language"
	var refresh=func():
		picker.clear()
		for pack in Packs.installed():
			picker.add_item("%s (%s)" % [pack.name,pack.locale])
			picker.set_item_metadata(picker.item_count-1,pack.locale)
		remove.disabled=picker.item_count==0
	var apply=func(text: String):
		var result: Dictionary=Packs.install(text)
		if result.has("error"):
			note.text=result.error
			return
		L.load_packs()
		note.text=L.f("%s installed. Choose it with the Language button.",result.name)
		refresh.call()
	var add=func(key: String, caption: String, action: Callable):
		var button=Button.new()
		button.name=key
		button.text=caption
		button.pressed.connect(action)
		body.add_child(button)
	add.call("OpenPack","Open translation pack…",func(): Exchange.open_json(dialog,Packs.MAX_BYTES,func(outcome: Dictionary):
		if outcome.has("error"): note.text=outcome.error
		else: apply.call(outcome.text)))
	add.call("SaveTemplate","Save translation template…",func():
		var text: String=Packs.template(L.TABLES,Packs.case_texts(shell.game.model))
		Exchange.save_json(dialog,"translation-template.json",text,func(outcome: Dictionary): note.text=outcome.get("error",L.t("Template saved."))))
	body.add_child(remove)
	remove.pressed.connect(func():
		var locale: String=picker.get_item_metadata(picker.selected)
		Packs.remove(locale)
		L.load_packs()
		if TranslationServer.get_locale()==locale:
			shell.settings.set_value("accessibility","locale","en")
			shell.store_settings()
		refresh.call())
	body.add_child(note)
	var close=func():
		dialog.queue_free()
		if shell.screen=="settings": shell.open_settings()
	dialog.confirmed.connect(close)
	dialog.canceled.connect(close)
	dialog.close_requested.connect(close)
	refresh.call()
	dialog.popup_centered()
