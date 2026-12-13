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
	print("PASS: Spanish primary-menu/save pilot, English fallback, persisted locale, safe switching and unchanged simulation.")
	quit()
