extends "res://tests/test_case.gd"
## #1690 (ACC-6066): a player can say from Settings where the game stops them. The text asks for the place and the equipment,
## carries the build and the display settings, holds nothing of the save, and leaves the game only through the clipboard.
## Limitation: headless, with a stand-in for the clipboard. Nobody has filled in the form with assistive technology.

const L=preload("res://game/ui/localization.gd")
const Barrier=preload("res://game/ui/barrier_report.gd")
const SECRET="Sentinel Person 7731"

var game
var copied: Array=[]

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func key(code: Key, shift: bool=false) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.shift_pressed=shift
		event.pressed=down
		root.push_input(event)
	await settle(2)

func dialog() -> ConfirmationDialog: return game.shell.get_node_or_null("BarrierReport")

func run() -> void:
	L.install()
	Barrier.copy=func(text): copied.append(text)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.launch_business(1)
	game.model.s.workers[0].name=SECRET
	game.shell.settings.set_value("accessibility","menu_text_size",24)
	game.shell.settings.set_value("accessibility","floor_text",1)
	for locale in ["en","es"]:
		L.select_locale(locale)
		game.shell.settings.set_value("accessibility","locale",locale)
		game.shell.open_settings()
		await settle()
		var button: Array=game.shell.menu_box.find_children("*","Button",true,false).filter(func(item): return item.text=="Something stops me from playing…") # the button itself translates it
		check(button.size()==1 and L.has_spanish(button[0].text),"Settings offers it in "+locale)
		button[0].pressed.emit()
		await settle()
		var box: TextEdit=dialog().find_child("Barrier",true,false)
		for question in Barrier.QUESTIONS:
			check(L.has_spanish(question) and box.text.contains(L.t(question)),"it asks: "+L.t(question))
		for fact in [str(ProjectSettings.get_setting("application/config/version")),OS.get_name(),"%d × %d" % [root.size.x,root.size.y],locale,L.t("Extra large"),L.t("Large")]:
			check(box.text.contains(fact),"it carries %s: %s" % [fact,box.text])
		check(not box.text.contains(SECRET) and not box.text.contains(OS.get_user_data_dir()),"nothing of the save and no folder is in it")
		check(dialog().gui_get_focus_owner()==box,"the keyboard starts in the text")
		await key(KEY_TAB)
		check(dialog().gui_get_focus_owner()!=box and dialog().visible,"Tab leaves it")
		box.text+="\nxyz"
		dialog().get_ok_button().pressed.emit()
		await settle()
		check(dialog().visible and copied.back()==Barrier.FORM+"\n\n"+box.text,"what the player wrote is copied with the address, and the window stays")
		check(dialog().find_child("Told",true,false).text==L.t("Copied, with the address. Nothing was sent."),"and the game says so")
		await key(KEY_ESCAPE)
		check(dialog()==null or not dialog().visible,"Escape closes it")
		await settle()
	L.select_locale("en")
	var code: String=FileAccess.get_file_as_string("res://game/ui/barrier_report.gd")
	for sender in ["HTTPRequest","HTTPClient","StreamPeer","PacketPeer","WebSocket","shell_open","OS.get_environment","parse_save","portable_save"]:
		check(not code.contains(sender),"the code has no "+sender)
	Barrier.copy=DisplayServer.clipboard_set # the stand-in goes with this script
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: barrier report %d checks: ACC-6066" % checks)
	quit(0 if failures.is_empty() else 1)
