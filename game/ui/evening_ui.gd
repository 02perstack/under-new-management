extends RefCounted
## #1627: the scene at home under the shift report (evenings.gd), with what led to it, its draft note and a button that switches all of them
## off. The switch is a setting of this computer and changes nothing in the shop.
const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const Evenings=preload("res://game/sim/evenings.gd")
const PATH="res://game/data/evening_scenes.json"
const DRAFT="A draft that an AI tool wrote. Nobody has reviewed it."

static func scenes() -> Dictionary: return JSON.parse_string(FileAccess.get_file_as_string(PATH)).scenes

static func wanted(game) -> bool: return game.shell.settings.get_value("gameplay","evening_scenes",true)

static func want(game, yes: bool) -> void:
	game.shell.settings.set_value("gameplay","evening_scenes",yes)
	game.shell.store_settings()

static func report(game) -> void:
	var row: Dictionary=Evenings.tonight(game.model)
	if row.is_empty() or not wanted(game): return
	var scene: Dictionary=scenes()[row.id]
	var lang: String="es" if L.spanish() else "en"
	var page: Node=game.session_panels.comparison
	var label: Label=game.session_panels.note(page,"\n\n".join([L.t("THE SAME EVENING"),str(scene.because[lang]).format(row),str(scene.text[lang]).format(row),L.t(DRAFT)]),UiTheme.CREAM)
	label.name="Evening"
	var off:=Button.new()
	off.name="EveningOff"
	off.text=L.t("Show no more evenings at home")
	off.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	off.pressed.connect(func():
		want(game,false)
		for part in [label,off]:
			page.remove_child(part)
			part.queue_free()
		game.report_back.grab_focus()
		game.set_status(L.t("No more evenings at home. Settings brings them back.")))
	page.add_child(off)
