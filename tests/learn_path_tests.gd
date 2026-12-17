extends "res://tests/test_case.gd"
## PF-70 and PF-72: the Learn door leads to the guided shift, the case files and the draft method modules,
## and the last two open over the floor, not behind a campaign report link.
const L=preload("res://game/ui/localization.gd")

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func cards(shell) -> Array[String]:
	var found: Array[String]=[]
	for child in shell.menu_box.get_children():
		if child is Button: found.append(child.text.split("\n")[0])
	return found

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()=="headless": root.size=Vector2i(1440,900)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var shell=game.shell
	shell.open_door("Learn")
	await settle()
	var learn: Array[String]=cards(shell)
	check(learn.has("Guided First Shift") and learn.has("Case files") and learn.has("Method modules (draft, not reviewed)"),"Learn lists the guided shift, case files and method modules: %s" % str(learn))
	shell.open_learning(preload("res://game/ui/method_cases_ui.gd").show_list)
	await settle()
	check(not shell.visible and game.report_panel.visible,"Case files open over the floor, with the menu closed.")
	check(game.report_text.text.contains("Case files"),"The report is the case file list.")
	shell.open_door("Learn")
	await settle()
	L.select_locale("es")
	shell.open_door("Learn")
	await settle()
	check(cards(shell).has("Casos prácticos"),"Spanish names the case files card.")
	L.select_locale("en")
	if failures.is_empty(): print("PASS: learn path %d checks: PF-70 PF-72" % checks)
	quit(0 if failures.is_empty() else 1)
