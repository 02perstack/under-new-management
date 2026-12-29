extends RefCounted
## #1690: a player whom the game stops can say where, from Settings. The text asks for the place and the equipment and takes the
## build and the display settings with it. It holds nothing of the save and nothing about the person, and the game sends nothing.

const L=preload("res://game/ui/localization.gd")

const FORM="https://github.com/02perstack/under-new-management/issues/new?template=access_barrier.yml"
## The lines the player fills in, in the order of the form.
const QUESTIONS=["Where in the game:","What stops you:","What you play with:","What it does to you (stops, slows, annoys, makes ill):","A way past it, if you found one:"]

## Replaced by tests only: a computer without a screen has no clipboard.
static var copy: Callable=DisplayServer.clipboard_set

## The settings that decide what the player sees and hears. Nothing else is read.
static func facts(game) -> Array[String]:
	var shell=game.shell
	var steps: Array=["Standard","Large","Extra large"]
	var window: Vector2i=game.get_window().size
	return [
		"%s: %s" % [L.t("Game version"),ProjectSettings.get_setting("application/config/version")],
		"%s: %s" % [L.t("System"),OS.get_name()],
		"%s: %d × %d" % [L.t("Window size"),window.x,window.y],
		"%s: %s" % [L.t("Language"),TranslationServer.get_locale()],
		L.f("Menu text: %s",L.t(steps[shell.MENU_TEXT_SIZES.find(shell.menu_text_size())])),
		L.f("Floor text: %s",L.t(steps[shell.floor_text_step()])),
		L.f("Motion: %s",L.t("Reduced" if game.reduced_motion else "Smooth")),
		L.f("Grid contrast: %s",L.t("High" if game.strong_grid else "Normal")),
	]

static func text(game) -> String:
	return "\n\n".join(QUESTIONS.map(func(line): return L.t(line)+" "))+"\n\n"+"\n".join(facts(game))

static func open(game) -> void:
	var dialog:=ConfirmationDialog.new()
	dialog.name="BarrierReport"
	dialog.title=L.t("Something stops me from playing")
	dialog.ok_button_text=L.t("Copy the text")
	dialog.dialog_hide_on_ok=false
	var body:=VBoxContainer.new()
	dialog.add_child(body)
	var note:=Label.new()
	note.text=L.t("Fill in the lines, copy the text and paste it into the form at the address below. The game sends nothing. The form is public: you do not have to say who you are or why you play this way.")
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x=640
	body.add_child(note)
	var box:=TextEdit.new()
	box.name="Barrier"
	box.text=text(game)
	box.accessibility_name=note.text
	box.tab_input_mode=false
	box.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
	box.custom_minimum_size=Vector2(640,300)
	body.add_child(box)
	var address:=LineEdit.new()
	address.name="Address"
	address.text=FORM
	address.editable=false
	address.accessibility_name=L.t("Address of the form")
	body.add_child(address)
	var told:=Label.new()
	told.name="Told"
	told.accessibility_live=AccessibilityServer.LIVE_POLITE
	body.add_child(told)
	dialog.confirmed.connect(func():
		copy.call(FORM+"\n\n"+box.text)
		told.text=L.t("Copied, with the address. Nothing was sent."))
	dialog.canceled.connect(dialog.queue_free)
	game.shell.add_child(dialog)
	dialog.popup_centered(Vector2i(680,480))
	box.grab_focus.call_deferred()
