extends "res://tests/test_case.gd"
## Floor callouts follow the Larger floor text setting.
##
## ACC-240 PX-028  Larger floor text on at launch: the first callouts are made at the larger size and each
##                 box is measured for it, so no callout text is trimmed.
## ACC-241 PX-028  Larger floor text toggled mid-session (both ways): existing callout labels and their boxes
##                 follow, compared off and on in the same window; no text is cut off or trimmed.

const Model=preload("res://game/sim/simulation.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Status=preload("res://game/ui/status_vocabulary.gd")

var proved: Array[String]=[]

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func run() -> void:
	for window in [Vector2i(1440,900),Vector2i(800,600)]:
		await journey(window,true)
		await journey(window,false)
	root.size=Vector2i(1440,900)
	if failures.is_empty():
		print("PASS: callout text %d checks: %s." % [checks,"; ".join(proved)])
		quit(0)
	else:
		print("FAIL: %d of %d callout text checks failed." % [failures.size(),checks])
		quit(1)

func write_setting(on: bool) -> void:
	var config=ConfigFile.new()
	config.load("user://shell_settings.cfg")
	config.set_value("accessibility","floor_text",on)
	config.save("user://shell_settings.cfg")

## #62: what a small window adds to every floor label, whatever the setting says; nothing at full size.
func small_window(game) -> int: return maxi(0,game.hud.least_text-15)

## Starts a game with a stopped machine selected and returns the live callout measurements.
func start(window: Vector2i, on_launch: bool):
	root.size=window
	write_setting(on_launch)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.name="Callout text"
	var error: String=game.start_workplace_case(JSON.stringify(data))
	check(error.is_empty(),"the scenario loads: "+error)
	if game.shell.is_open(): game.shell.enter_session()
	await settle()
	check((game.floor_text_extra()>small_window(game))==on_launch,"the setting is %s at launch" % ("on" if on_launch else "off"))
	for index in game.model.s.stations.size(): game.model.s.stations[index].stop_work=true
	game.hud_panels.focus_station(0)
	game.report_panel.hide()
	await settle(2)
	return game

func measure(game, label: String) -> Dictionary:
	game.floor_callouts.update()
	var found: Dictionary={"shown":0,"font":0,"width":0.0,"height":0.0,"texts":[]}
	for spot in game.floor_callouts.labels+[game.floor_callouts.overflow_label]:
		if not spot.visible: continue
		found.shown+=1
		var need: Vector2=spot.get_combined_minimum_size()
		found.font=spot.get_theme_font_size("font_size")
		found.texts.append(spot.text.replace("\n"," · "))
		# The widest one-line callout: a long selected line may use two lines instead.
		if not spot.text.begins_with("Selected"): found.width=maxf(found.width,spot.size.x)
		found.height=maxf(found.height,spot.size.y)
		check(spot.get_theme_font_size("font_size")==Status.CALLOUT_FONT+game.floor_text_extra(),"%s: callout font follows the setting (%d)" % [label,spot.get_theme_font_size("font_size")])
		check(spot.text_overrun_behavior==TextServer.OVERRUN_NO_TRIMMING,"%s: callout text is not trimmed with an ellipsis" % label)
		check(spot.size.x>=need.x-0.5 and spot.size.y>=need.y-0.5,"%s: the box %s holds its text %s (%s)" % [label,str(spot.size),str(need),spot.text])
		check(spot.get_line_count()==spot.text.split("\n").size() and spot.get_visible_line_count()==spot.get_line_count(),"%s: every line is visible (%s)" % [label,spot.text])
		check(game.get_viewport_rect().encloses(Rect2(spot.position,spot.size)),"%s: the callout stays on screen" % label)
	check(found.shown>0,"%s: at least one callout is shown" % label)
	return found

func toggle(game, on: bool) -> void:
	game.shell.settings.set_value("accessibility","floor_text",on)
	game.apply_floor_text(2 if on else 0)
	await settle(2)

func journey(window: Vector2i, on_launch: bool) -> void:
	var name: String="%d×%d %s at launch" % [window.x,window.y,"on" if on_launch else "off"]
	var game=await start(window,on_launch)
	var first: Dictionary=measure(game,name+" first")
	await toggle(game,not on_launch)
	var second: Dictionary=measure(game,name+" toggled")
	var large: Dictionary=first if on_launch else second
	var small: Dictionary=second if on_launch else first
	check(large.font>small.font and small.font==Status.CALLOUT_FONT+small_window(game),"%s: larger text uses a larger callout font (%d vs %d)" % [name,large.font,small.font])
	check(large.texts==small.texts,"%s: larger text shows the same callouts (%s vs %s)" % [name,str(large.texts),str(small.texts)])
	check(large.width>small.width and large.height>small.height,"%s: the larger boxes grew with the text (%s vs %s)" % [name,str([large.width,large.height]),str([small.width,small.height])])
	await toggle(game,on_launch)
	measure(game,name+" restored")
	proved.append("%s: font %d→%d, boxes %dx%d→%dx%d" % [name,small.font,large.font,small.width,small.height,large.width,large.height])
	game.queue_free()
	await settle()
	write_setting(false)
