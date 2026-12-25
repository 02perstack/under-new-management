extends SceneTree
const Localization=preload("res://game/ui/localization.gd")

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var shell=game.shell
	shell.settings.set_value("accessibility","locale","es")
	shell.store_settings()
	shell.open_title()
	await process_frame
	assert(TranslationServer.get_locale().begins_with("es"))
	assert(TranslationServer.translate("New game")=="Nueva partida")
	assert(TranslationServer.translate("%d waiting")=="%d en espera")
	assert(TranslationServer.translate("Export portable save…")=="Exportar partida portátil…")
	assert(TranslationServer.translate("Untranslated fallback")=="Untranslated fallback")
	var failures: Array[String]=await sweep(game)
	if not failures.is_empty():
		for failure in failures: printerr("FAIL: "+failure)
		quit(1)
		return
	shell.open_title()
	await process_frame
	var title=game.model.s.duplicate(true)
	assert(not Localization.select_locale("../../invalid"))
	assert(game.model.s==title)
	shell.settings.load(shell.SETTINGS_PATH)
	shell.apply_settings()
	assert(TranslationServer.get_locale().begins_with("es"))
	shell.settings.set_value("accessibility","locale","en")
	shell.store_settings()
	shell.open_title()
	assert(TranslationServer.translate("New game")=="New game")
	game.queue_free()
	await process_frame
	print("PASS: ACC-2656 Spanish floor status, order status, machine names, crew tips, hire refusal, guide steps and settings; title menu fits with a save.")
	# #1004: one of a thing is singular; numbers that name something, and pairs, keep their words.
	for pair in [["1 orders are late","1 order is late"],["1 batches out","1 batch out"],["at least 1 new qualifications","at least 1 new qualification"],["11 orders","11 orders"],["0 of 1 orders","0 of 1 orders"],["Shift 1 orders","Shift 1 orders"],["order O1 lots L2","order O1 lots L2"],["2 × 1 tiles","2 × 1 tiles"],["3 SEALANT@1 held","3 SEALANT rev 1 held"],["planner@example.com","planner@example.com"]]:
		assert(Localization.show(pair[0])==pair[1],Localization.show(pair[0]))
	Localization.select_locale("es")
	for pair in [["1 pedidos abiertos","1 pedido abierto"],["1 unidades","1 unidad"],["al menos 1 cualificaciones nuevas","al menos 1 cualificación nueva"],["21 pedidos abiertos","21 pedidos abiertos"],["Turno 1 pedidos","Turno 1 pedidos"]]:
		assert(Localization.show(pair[0])==pair[1],Localization.show(pair[0]))
	Localization.select_locale("en")
	# A first launch follows the computer or browser; the stored choice above has already been shown to win.
	assert(Localization.system_locale("es")=="es" and Localization.system_locale("en")=="en" and Localization.system_locale("fr")=="en")
	print("PASS: Spanish primary-menu/save pilot, English fallback, persisted locale, safe switching and unchanged simulation.")
	quit()

func shown(node: Control) -> String:
	return node.atr(str(node.text))

func page_texts(shell) -> Array:
	return shell.menu_box.find_children("*","Control",true,false).filter(func(node): return (node is Label or node is Button) and not node is OptionButton).map(shown)

## #1219: what the playtest saw in English, read back from the real controls in Spanish.
func sweep(game) -> Array[String]:
	var out: Array[String]=[]
	var check=func(ok: bool, what: String):
		if not ok: out.append(what)
	var shell=game.shell
	root.size=Vector2i(1440,900)
	game.launch_business(1)
	shell.enter_session()
	shell.close_menu()
	for i in 8: await process_frame
	check.call(shown(game.status).begins_with("Tu taller está abierto."),"business status: "+shown(game.status))
	for message in ["Fresh shift. Eight orders, four workers, three shared processes.","Recruit during an active business shift.","The available candidates have already joined.","Recruitment requires $480 in cash.","There is no accessible floor tile for a new hire.","Select a machine on the floor first."]:
		game.refuse(message)
		var words: String=shown(game.status)
		check.call(Localization.untranslated_parts(message).is_empty() and words!=message,"status line: "+words)
	# #1219: every fixed message a floor action can return reads in Spanish.
	# Every literal on a line that returns or builds a message, so either/or branches count too.
	var sends=RegEx.create_from_string('\\breturn\\b|"error"|"message"|\\bmessage\\b\\s*(:\\s*String\\s*)?\\+?=|\\brefusal\\s*=')
	# Match every literal (so quotes pair up), then keep the ones that read as sentences.
	var messages=RegEx.create_from_string('"((?:[^"\\\\]|\\\\.)*)"')
	var sentence=RegEx.create_from_string('^ ?[A-Z][a-z]* .{4,}[^ :]$')
	var missing: PackedStringArray=[]
	for file in ["simulation","maintenance","supervised_practice","development_choice"]:
		for source in FileAccess.get_file_as_string("res://game/sim/%s.gd" % file).split("\n"):
			if source.strip_edges().begins_with("#"): continue
			if sends.search(source)==null: continue
			for found in messages.search_all(source):
				var message: String=found.get_string(1).c_unescape()
				if sentence.search(message)!=null and not message.contains("%") and not Localization.untranslated_parts(message.strip_edges()).is_empty(): missing.append(message)
	check.call(missing.is_empty(),"%d floor messages still in English, first: %s" % [missing.size(),"\nMISS ".join(missing)])
	game.set_speed(4)
	check.call(shown(game.status).begins_with("Velocidad"),"speed status: "+shown(game.status))
	game.set_floor_drawer("orders",false)
	game.refresh()
	for i in 4: await process_frame
	check.call(game.order_box.get_children().any(func(button): return button.visible),"the order book lists orders")
	for button in game.order_box.get_children():
		if not button.visible: continue
		for english in ["Backlog","due ","Field enclosure","Workshop module","Sensor housing"]:
			check.call(not button.text.contains(english),"order status: "+button.text.replace("\n"," / "))
	for label in ["THE ORDER BOOK","RELEASE & DISPATCH","YOU","DOOR","Access"]:
		check.call(Localization.t(label)!=label,"label: "+label)
	check.call(game.floor_painter.station_title(game.model.s.stations[0])=="CORTE","machine name on the floor: "+game.floor_painter.station_title(game.model.s.stations[0]))
	for note in ["Jules: no material shortages, queues or failed checks to flag right now.","Ren: 3 batches are queued for Cutting. Check machine and skill availability before releasing more work.","Mara: 2 orders are waiting for materials. Check stock and delivery dates.","Sam: first-pass checks have failed. Look at the affected order's setup history before choosing a countermeasure.","Jules: could I have 120m–180m away for a school appointment?","Jules: I've been on my feet all shift (fatigue 80%). My batches are running 15% slower — a break would help."]:
		var words: String=Localization.dynamic(note)
		check.call(words!=note and not words.contains("could I") and not words.contains("Check ") and not words.contains("Look at"),"crew tip: "+words)
	var caption: Label=game.hud.ontime_caption
	var font: Font=caption.get_theme_font("font")
	var needed: float=font.get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,caption.get_theme_font_size("font_size")).x
	check.call(needed<=caption.size.x,"on-time box: '%s' needs %d of %d" % [caption.text,needed,caption.size.x])
	shell.open_audio_settings()
	for text in page_texts(shell):
		for english in ["Master","volume","sound","Workshop","Music","Effects","Alerts","Muted"]:
			check.call(not text.contains(english),"audio settings: "+text)
	shell.open_controls()
	for text in page_texts(shell)+[shown(shell.heading),shown(shell.message)]:
		for english in ["Controls","Controller:","Reset shortcuts","Tab moves"]:
			check.call(not text.contains(english),"controls settings: "+text)
	shell.start_guide()
	for step in 6:
		game.ghost=game.model.copy_model()
		shell.guide_step=step
		shell.update_guide()
		var words: String=shown(shell.guide_text)
		if words.begins_with("Shift over"): out.append("guide: "+words)
		for english in ["Look at","Move a machine","Run the shift","Compare the","Lesson done","Your call","Assembly at"]:
			check.call(not words.contains(english),"guide step: "+words.replace("\n"," / "))
	shell.stop_guide()
	game.launch_business(1)
	check.call(game.save_game(0),"the isolated profile takes a save")
	shell.open_title()
	for i in 20: await process_frame
	check.call(shell.menu_box.size.y<=shell.menu_scroll.size.y+1,"title menu with a save: %d tall in a %d window" % [shell.menu_box.size.y,shell.menu_scroll.size.y])
	return out
