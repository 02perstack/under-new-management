extends "res://tests/test_case.gd"
## #1953, ACC-6531: a drawing under the plan, from a file or from the browser: the same limits, checked before anything is
## decoded, and the keys with which the browser test (harness/web_smoke.py) finds the button.

const Editor=preload("res://game/planner/site_editor.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const Units=preload("res://game/sim/units.gd")
const L=preload("res://game/ui/localization.gd")
const KEYS={"Enter":KEY_ENTER,"Tab":KEY_TAB,"Shift+Tab":KEY_TAB}

func run() -> void:
	L.install()
	for name in ["a drawing.png","a drawing_2.png","photo.png","second.png","trace_test.png","half.png","half_2.png","n".repeat(116)+".png","n".repeat(100)+"_2.png"]: DirAccess.remove_absolute(Editor.UNDERLAY_DIR+name)
	await the_same_limits()
	chosen_in_a_browser()
	await found_with_the_keys_of_the_browser_test()
	await the_window_fits()
	if failures.is_empty(): print("PASS: ACC-6531 traced drawing %d checks" % checks)
	quit(0 if failures.is_empty() else 1)

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func drawing(width: int=600, height: int=400) -> Image:
	var image=Image.create_empty(width,height,false,Image.FORMAT_RGB8)
	image.fill(Color.BEIGE)
	return image

func the_same_limits() -> void:
	var source=TextEdit.new()
	root.add_child(source)
	var data: Dictionary=JSON.parse_string(Scenario.template())
	data.site={"width":12,"height":10,"receiving":[0,5],"dispatch":[11,8],"tile_cm":50}
	source.text=JSON.stringify(data)
	var editor=Editor.new()
	root.add_child(editor)
	editor.setup(source)
	var png: PackedByteArray=drawing().save_png_to_buffer()
	var heavy: PackedByteArray=png.duplicate()
	heavy.resize(Editor.MAX_DRAWING+1)
	var vast: PackedByteArray=png.duplicate()
	vast[18]=0x10 # its first bytes now say 4,696 pixels across
	for row in [[heavy,"Choose a local PNG or JPEG under 8 MiB."],[vast,"Choose an image no larger than 4096 × 4096."],["GIF89a".to_utf8_buffer(),"This image could not be opened. Choose a valid PNG or JPEG."],[png.slice(0,20),"This image could not be opened. Choose a valid PNG or JPEG."]]:
		check(editor.use_underlay("trace_test.png",row[0])==row[1],"refused: "+row[1])
		check(editor.underlay==null and not FileAccess.file_exists(Editor.UNDERLAY_DIR+"trace_test.png"),"and nothing is shown or stored")
		if row[0].size()>1000000: continue
		var file=FileAccess.open("user://trace_source.png",FileAccess.WRITE)
		file.store_buffer(row[0])
		file.close()
		check(editor.load_underlay("user://trace_source.png")==row[1],"a file on the desktop gets the same answer")
	check(editor.use_underlay("a drawing.png",png).is_empty() and editor.underlay.get_width()==600,"a PNG lies under the plan")
	check(FileAccess.get_file_as_bytes(Editor.UNDERLAY_DIR+"a drawing.png")==png,"its copy on this computer is the same file")
	check(editor.use_underlay("photo.png",drawing(300,200).save_jpg_to_buffer()).is_empty() and editor.underlay.get_width()==300,"what counts is the picture, not the letters after the dot")
	for name in ["../../first_shift.json","a:b?.png","ä".repeat(200)+".png"]:
		check(editor.use_underlay(name,png).is_empty(),"a strange name is no reason to refuse")
		check(FileAccess.file_exists(Editor.UNDERLAY_DIR+editor.underlay_file),"its copy stays in the folder for drawings: "+editor.underlay_file.left(40))
		check(editor.underlay_file.left(1)==name.get_file().left(1),"under its own name")
		editor.store_underlay()
		check(Units.valid_underlay(JSON.parse_string(source.text).site),"and a plan can hold its name")
		DirAccess.remove_absolute(Editor.UNDERLAY_DIR+editor.underlay_file)
	# Another drawing takes the place of one that the plan already names.
	var first: PackedByteArray=drawing().save_png_to_buffer()
	check(editor.use_underlay("a drawing.png",first).is_empty(),"a drawing is loaded")
	editor.store_underlay()
	check(editor.use_underlay("second.png",drawing(300,300).save_png_to_buffer()).is_empty() and editor.underlay.get_width()==300 and editor.underlay_file=="second.png","a second one replaces it: "+editor.underlay_file)
	var saved: Dictionary=JSON.parse_string(source.text).site.underlay
	check(saved.image=="second.png" and int(saved.width_tenths)==int(saved.depth_tenths) and FileAccess.get_file_as_bytes(Editor.UNDERLAY_DIR+"a drawing.png")==first,"the plan names it in its own shape, and the file of the first is as it was: "+str(saved))
	editor.undo_button.pressed.emit()
	check(editor.underlay.get_width()==600 and editor.underlay_file=="a drawing.png","Undo brings the first one back")
	# Two different drawings with one name: each keeps its own file, and the same one again needs no second.
	var other: PackedByteArray=drawing(500,500).save_png_to_buffer()
	check(editor.use_underlay("a drawing.png",other).is_empty() and editor.underlay_file=="a drawing_2.png" and editor.underlay.get_width()==500,"another drawing with the same name gets a free one: "+editor.underlay_file)
	check(FileAccess.get_file_as_bytes(Editor.UNDERLAY_DIR+"a drawing.png")==first and FileAccess.get_file_as_bytes(Editor.UNDERLAY_DIR+"a drawing_2.png")==other,"and both files are there")
	check(JSON.parse_string(source.text).site.underlay.image=="a drawing_2.png","the plan names the second")
	editor.undo_button.pressed.emit()
	check(editor.underlay.get_size()==Vector2(600,400) and JSON.parse_string(source.text).site.underlay.image=="a drawing.png","Undo shows the first picture in its own shape")
	for row in [[first,"a drawing.png"],[other,"a drawing_2.png"]]: check(editor.use_underlay("a drawing.png",row[0]).is_empty() and editor.underlay_file==row[1],"the same drawing again uses its file: "+editor.underlay_file)
	check(not FileAccess.file_exists(Editor.UNDERLAY_DIR+"a drawing_3.png"),"and no third one is written")
	var long_name: String="n".repeat(116)+".png"
	for bytes in [first,other]: check(editor.use_underlay(long_name,bytes).is_empty() and Units.valid_underlay(JSON.parse_string(source.text).site) and JSON.parse_string(source.text).site.underlay.image==editor.underlay_file,"a plan can hold the free name too: %d" % editor.underlay_file.length())
	# What an earlier, failed write left is no picture: its name is free, and the whole drawing takes its place.
	for rest in [PackedByteArray(),png.slice(0,20)]:
		var half=FileAccess.open(Editor.UNDERLAY_DIR+"half.png",FileAccess.WRITE)
		half.store_buffer(rest)
		half.close()
		check(editor.use_underlay("half.png",png).is_empty() and editor.underlay_file=="half.png" and FileAccess.get_file_as_bytes(Editor.UNDERLAY_DIR+"half.png")==png,"half a file is replaced: "+editor.underlay_file)
	check(not Editor.write_whole(Editor.UNDERLAY_DIR,png) and Editor.write_whole(Editor.UNDERLAY_DIR+"half.png",png),"what was written is read back")
	DirAccess.make_dir_recursive_absolute(Editor.UNDERLAY_DIR+"blocked.png")
	check(editor.use_underlay("blocked.png",png).is_empty() and editor.feedback.text.contains("could not be stored"),"a copy that could not be written is said: "+editor.feedback.text)
	DirAccess.remove_absolute(Editor.UNDERLAY_DIR+"blocked.png")
	editor.queue_free()
	source.queue_free()
	await settle()

class FakeFile extends RefCounted:
	var size: int
	var name: String="plan.png"
class FakeFiles extends RefCounted:
	var file=FakeFile.new()
	func item(_index: int): return file
class FakePicker extends RefCounted:
	var files=FakeFiles.new()

func chosen_in_a_browser() -> void:
	var exchange=Exchange.new()
	var said: Array=[]
	exchange.picture=true
	exchange.max_bytes=Editor.MAX_DRAWING
	exchange.result=func(outcome: Dictionary): said.append(outcome)
	exchange.browser_picker=FakePicker.new()
	exchange.browser_picker.files.file.size=Editor.MAX_DRAWING+1
	exchange.read_browser_selection([])
	check(said==[{"error":"Choose a local PNG or JPEG under 8 MiB."}] and exchange.browser_reader==null,"a file that is too large is refused before it is read: "+str(said))
	exchange.browser_picker=null

## Where the keyboard is: the button in the window in front.
func focused() -> Control:
	var front: Window=root
	for window in root.get_embedded_subwindows(): if window.visible: front=window
	return front.gui_get_focus_owner()

func press(name: String) -> void:
	for down in [true,false]:
		var event=InputEventKey.new()
		event.keycode=KEYS[name]
		event.physical_keycode=KEYS[name]
		event.shift_pressed=name.begins_with("Shift")
		event.pressed=down
		root.push_input(event)
		await settle(4)

func found_with_the_keys_of_the_browser_test() -> void:
	root.size=Vector2i(1440,900)
	var script: String=FileAccess.get_file_as_string("res://harness/web_smoke.py")
	var found: RegExMatch=RegEx.create_from_string("TO_DRAWING = '([^']+)'").search(script)
	check(found!=null,"the browser test names its keys")
	if found==null: return
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle(10)
	load("res://game/ui/calm_start.gd").turn(game.shell,true) # the browser test is a first launch
	game.shell.open_landing()
	await settle(10)
	for key in found.get_string(1).split(" "):
		await press(key)
		for dialog in root.find_children("*","ConfirmationDialog",true,false): # without a display Cancel stands first; in a browser and on Windows OK does
			var ok: Button=dialog.get_ok_button()
			if dialog.get_cancel_button().get_index()<ok.get_index(): ok.get_parent().move_child(dialog.get_cancel_button(),ok.get_index())
	var at: Control=focused()
	check(at!=null and at.name=="LoadDrawing" and not at.disabled,"they end on Load PNG or JPEG: "+str(at))
	game.queue_free()
	await settle()

func the_window_fits() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	for locale in ["en","es"]:
		for large in [0,1]:
			game.shell.settings.set_value("accessibility","locale",locale)
			game.shell.settings.set_value("accessibility","floor_text",large)
			game.shell.apply_settings()
			for window in [Vector2i(1440,900),Vector2i(960,600),Vector2i(800,600)]:
				root.size=window
				await settle()
				game.open_site_setup()
				await settle(6)
				var editor: Control=game.find_children("SiteEditor","",true,false)[0]
				editor.open_underlay_settings()
				await settle(8)
				var place: String="%s %s %d" % [window,locale,large]
				var dialog: AcceptDialog=editor.get_children().filter(func(node): return node is AcceptDialog and node.title=="Plan underlay")[0]
				var screen:=Rect2(Vector2.ZERO,root.get_visible_rect().size)
				check(screen.encloses(Rect2(dialog.position,dialog.size)),"%s: on the screen: %s in %s" % [place,Rect2(dialog.position,dialog.size),screen])
				check(Rect2(Vector2.ZERO,dialog.size).encloses(dialog.get_ok_button().get_global_rect()),"%s: and so is OK" % place)
				var scroll: ScrollContainer=dialog.find_children("*","ScrollContainer",true,false)[0]
				for control in scroll.get_child(0).get_children(): check(control.get_global_rect().end.x<=scroll.get_global_rect().end.x+1,"%s: %s is cut at the right" % [place,control.name])
				var load_button: Button=dialog.find_child("LoadDrawing",true,false)
				load_button.grab_focus()
				await settle()
				check(scroll.get_global_rect().grow(1).encloses(load_button.get_global_rect()),"%s: the button scrolls into sight" % place)
				dialog.free()
				game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Site designer")[0].canceled.emit()
				await settle()
	game.queue_free()
	await settle()
