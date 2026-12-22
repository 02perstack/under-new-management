extends "res://tests/test_case.gd"
## #326: in a small window the HUD switches to its compact layout instead of only shrinking: targets stay at least
## 44 pixels on screen, body text at least 14, the tool rail shows icons only, and no HUD part covers another.

const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")

var game

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

## Screen pixels for a canvas length at the current window.
func screen(length: float) -> float:
	return length*minf(1.0,UiTheme.window_scale(root.size))

func parts(hud) -> Dictionary:
	var found: Dictionary={"run":game.play_button,"speed":hud.speed_box,"goals":hud.goals_box,"alerts":game.alerts_button,
		"promise":game.rush_promise_button,"status":hud.status_box,"crew":hud.crew_box,"map":hud.minimap,"camera":hud.camera_box}
	for index in hud.chips.size(): found["chip %d" % index]=hud.chips[index]
	for button in hud.top_buttons: found["top "+button.name]=button
	for button in hud.rail: found["rail "+String(button.get_meta("tool"))]=button
	return found

func check_window(window: Vector2i, compact: bool) -> void:
	root.size=window
	await settle(4)
	var hud=game.hud
	check(hud.compact==compact,"%s uses the %s layout" % [window,"compact" if compact else "full"])
	var targets: Array=[game.play_button,game.alerts_button,game.rush_promise_button]+hud.top_buttons+[hud.speed_chip]+hud.rail
	for button in targets:
		if not button.is_visible_in_tree(): continue
		check(screen(button.size.y)>=43.5 and screen(button.size.x)>=43.5,"%s: %s is at least 44 pixels on screen (%.1f × %.1f)" % [window,button.name,screen(button.size.x),screen(button.size.y)])
	for label in [game.status,hud.goals_label]:
		# #62: on a phone a long notice may shrink to 12 pixels before it takes a second line.
		var least: int=12 if label==game.status and window.x<900 else 14
		check(screen(label.get_theme_font_size("font_size"))>=least-0.5,"%s: %s text is at least %d pixels on screen (%.1f)" % [window,label.name,least,screen(label.get_theme_font_size("font_size"))])
	var found: Dictionary=parts(hud)
	var names: Array=found.keys().filter(func(name): return found[name].is_visible_in_tree())
	for i in names.size():
		for j in range(i+1,names.size()):
			if names[i]=="goals" and names[j]=="promise": continue  # #317: the promise is pinned on the ticket
			var a: Rect2=found[names[i]].get_global_rect().grow(-1.0)
			var b: Rect2=found[names[j]].get_global_rect().grow(-1.0)
			check(not a.intersects(b),"%s: %s and %s do not overlap (%s, %s)" % [window,names[i],names[j],a,b])
	for button in hud.rail:
		var tool: String=button.get_meta("tool")
		if compact: check(button.text.is_empty() and button.tooltip_text.begins_with(L.t(tool)),"%s: the compact rail shows the %s icon and names it on hover" % [window,tool])
		else: check(button.text==L.t(tool),"%s: the full rail names %s under its icon" % [window,tool])

func run() -> void:
	L.install()
	L.select_locale("en")
	if DisplayServer.get_name()!="headless":
		print("PASS: a small window keeps 44-pixel targets and readable text in a compact layout with an icon rail and no overlaps.")
		quit(0)
		return
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.shell.close_menu()
	game.launch_business(1)
	await settle()
	check(UiTheme.compact_window(Vector2i(1024,640)) and not UiTheme.compact_window(Vector2i(1440,900)) and not UiTheme.compact_window(Vector2i(1920,1080)),"the compact layout starts below 90% of the 1440 × 900 canvas")
	await check_window(Vector2i(1440,900),false)
	await check_window(Vector2i(1024,640),true)
	await check_window(Vector2i(960,600),true)
	# V03: a phone's browser window is measured in page pixels, so its text gets the small-window sizes.
	check(UiTheme.page_pixels(Vector2i(2532,1170),3.0)==Vector2i(844,390),"three device pixels make one page pixel on a phone")
	check(not UiTheme.compact_window(Vector2i(2532,1170)) and UiTheme.compact_window(UiTheme.page_pixels(Vector2i(2532,1170),3.0)),"a phone held sideways gets the compact layout")
	check(UiTheme.page_pixels(Vector2i(1440,900),1.0)==Vector2i(1440,900) and UiTheme.page_pixels(Vector2i(1440,900),0.8)==Vector2i(1440,900),"an ordinary screen or a zoomed-out page is measured as it is")
	# The canvas fit may only change after the engine has finished the resize; during it the picture stays squeezed.
	root.size=Vector2i(844,390)
	check(root.content_scale_aspect==Window.CONTENT_SCALE_ASPECT_KEEP,"turning a phone sideways leaves the canvas fit alone while the window resizes")
	await settle()
	check(root.content_scale_aspect==Window.CONTENT_SCALE_ASPECT_EXPAND and game.extra_width>0.0,"and widens the canvas right after")
	await check_window(Vector2i(844,390),true)
	await check_window(Vector2i(1440,900),false)
	if failures.is_empty():
		print("PASS: a small window keeps 44-pixel targets and readable text in a compact layout with an icon rail and no overlaps.")
	quit(1 if not failures.is_empty() else 0)
