extends "res://tests/test_case.gd"
## #1948, ACC-6530: a gallery of finished places. A picture without the menus is kept with a name, the date and the results;
## an entry opens as a copy; a damaged or foreign file is named and left alone; a full gallery says so; deleting asks.

const Gallery=preload("res://game/sim/place_gallery.gd")
const GalleryUi=preload("res://game/ui/gallery_ui.gd")
const PictureFile=preload("res://game/sim/picture_file.gd")
const Model=preload("res://game/sim/simulation.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Trial=preload("res://game/sim/layout_trial.gd")
const Tools=preload("res://game/planner/layout_tools.gd")
const SiteLook=preload("res://game/sim/site_look.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")
const FOLDER="user://gallery_test"

func run() -> void:
	L.install()
	clear(FOLDER)
	clear(Gallery.FOLDER)
	clear("user://earlier_plans")
	kept_and_read_back()
	who_left_stays_away()
	every_floor_opens()
	damaged_files_are_named()
	full_says_so()
	pictures_are_measured_first()
	await from_the_floor()
	await the_plan_that_gave_way()
	await nothing_goes_without_a_word()
	await broken_text_comes_back()
	await the_window_fits()
	clear(FOLDER)
	clear(Gallery.FOLDER)
	if failures.is_empty(): print("PASS: ACC-6530 place gallery %d checks" % checks)
	quit(0 if failures.is_empty() else 1)

func settle(frames: int=3) -> void:
	for frame in frames: await process_frame

func clear(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder): return
	for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))

func photo(width: int=1440, height: int=900) -> Image:
	var image=Image.create_empty(width,height,false,Image.FORMAT_RGB8)
	for x in width: image.fill_rect(Rect2i(x,0,1,height),Color.from_hsv(float(x)/width,0.7,0.8))
	return image

func bay() -> Model:
	var model=Model.new()
	set_cash(model,60000)
	check(Placement.place(model,"r10",Vector2i(4,0)).begins_with("Placed"),"a room is placed")
	check(SiteLook.set_room(model,model.s.site.rooms[0],"floor","tile") and SiteLook.set_colour(model,2),"it gets a look")
	return model

func kept_and_read_back() -> void:
	var model=bay()
	for minute in 40: model.tick()
	var before: String=JSON.stringify(model.s)
	var kept: Dictionary=Gallery.keep("  Bay 4 — “new”  ",model,photo(),FOLDER)
	check(kept.has("path") and JSON.stringify(model.s)==before,"keeping a place changes nothing in the shift: "+str(kept))
	var found: Dictionary=Gallery.read_all(FOLDER)
	check(found.places.size()==1 and found.skipped.is_empty(),"one place is there")
	var place: Dictionary=found.places[0]
	check(place.name=="Bay 4 — “new”" and place.date.begins_with(Time.get_date_string_from_system()),"with its name and its date: "+place.date)
	check(int(place.results.minute)==40 and int(place.results.orders)==model.s.jobs.size() and int(place.results.cash)==int(model.s.cash) and int(place.results.machines)==model.s.stations.size(),"and the results of that moment: "+str(place.results))
	check(place.picture.get_size()==Vector2i(960,600),"the picture is made smaller and keeps its shape: "+str(place.picture.get_size()))
	check(FileAccess.get_file_as_bytes(place.path).size()<Gallery.MAX_BYTES/4,"and needs little room")
	var plan: Dictionary=JSON.parse_string(place.plan)
	check(plan.stations.size()==model.s.stations.size() and plan.site.rooms.size()==1 and plan.site.rooms[0].look.floor=="tile" and int(plan.site.look.colour)==2,"the plan has the machines, the room and its look")
	var played: Dictionary=Scenario.parse(place.plan)
	check(played.has("model"),"and can be played: "+str(played.get("error","")))
	check(Gallery.keep("Bay 4 — “new”",model,photo(),FOLDER).path!=kept.path and Gallery.read_all(FOLDER).places.size()==2,"the same name in the same minute is a second entry, not a replacement")
	check(Gallery.keep("   ",model,photo(),FOLDER).has("error") and Gallery.keep("No picture",model,null,FOLDER).has("error") and Gallery.read_all(FOLDER).places.size()==2,"no name or no picture is refused")
	check(Gallery.remove(kept.path) and Gallery.read_all(FOLDER).places.size()==1,"one is deleted, the other stays")

func who_left_stays_away() -> void:
	var model=Model.new()
	var gone: String=model.s.workers[1].name
	model.s.workers[1].departed={"minute":3,"shift":1,"cause":"left the company"}
	var names: Array=JSON.parse_string(Gallery.plan_of(model,"Later")).workers.map(func(worker): return worker.name)
	check(int(Gallery.results_of(model).crew)==model.s.workers.size()-1 and names.size()==model.s.workers.size()-1 and not names.has(gone),"who left is not counted and not in the copy: "+str(names))

## Every floor the game ships, at its start and in the middle of a shift, gives a plan the designer opens.
func every_floor_opens() -> void:
	var tried: int=0
	for file in DirAccess.get_files_at("res://Training"):
		if not file.ends_with(".json"): continue
		var text: String=FileAccess.get_file_as_string("res://Training/"+file)
		var case: Dictionary=Scenario.parse(text)
		if case.has("error"): continue
		for minutes in [0,45]:
			for minute in minutes: case.model.tick()
			var plan: String=Gallery.plan_of(case.model,"A copy")
			check(Scenario.draft_problem(plan).is_empty(),"%s opens in the designer: %s" % [file,Scenario.draft_problem(plan)])
			var again: Dictionary=Scenario.parse(plan)
			check(again.has("model"),"%s at minute %d can be played: %s" % [file,minutes,again.get("error","")])
			if again.has("model"): check(again.model.s.stations.size()==case.model.s.stations.size() and again.model.s.workers.size()==case.model.s.workers.size() and again.model.s.get("links",[]).size()==case.model.s.get("links",[]).size(),"%s keeps its machines, crew and belts" % file)
		tried+=1
	check(tried>10,"many floors were tried: %d" % tried)

func damaged_files_are_named() -> void:
	var good: Dictionary=Gallery.read_all(FOLDER).places[0]
	var text: String=FileAccess.get_file_as_string(good.path)
	var data: Dictionary=JSON.parse_string(text)
	var bad: Dictionary={"notes.txt":"hello","cut.json":text.left(text.length()/2),"save.json":JSON.stringify({"version":1,"current":{}}),"list.json":"[1,2]","empty.json":"","huge.json":"x".repeat(Gallery.MAX_BYTES+1)}
	var change=func(key: String, value) -> String: return JSON.stringify(data.merged({key:value},true))
	bad["name.json"]=change.call("name",["a"])
	bad["date.json"]=change.call("date","yesterday")
	bad["results.json"]=change.call("results",{"shift":"many"})
	bad["plan.json"]=change.call("plan","{}")
	bad["version.json"]=change.call("version",2)
	bad["letters.json"]=change.call("picture","not a picture!!!")
	bad["text.json"]=change.call("picture",Marshalls.raw_to_base64("just some words".to_utf8_buffer()))
	bad["wide.json"]=change.call("picture",Marshalls.raw_to_base64(photo(1200,40).save_jpg_to_buffer()))
	for file in bad:
		var out=FileAccess.open(FOLDER.path_join(file),FileAccess.WRITE)
		out.store_string(bad[file])
		out.close()
	var found: Dictionary=Gallery.read_all(FOLDER)
	check(found.places.size()==1 and found.places[0].path==good.path,"only the real place is loaded: %d" % found.places.size())
	var names: Array=bad.keys()
	names.sort()
	found.skipped.sort()
	check(found.skipped==names,"every other file is named: "+str(found.skipped))
	check(FileAccess.get_file_as_string(FOLDER.path_join("notes.txt"))=="hello" and FileAccess.get_file_as_string(FOLDER.path_join("save.json"))==bad["save.json"],"and stays as it is")
	for file in bad: DirAccess.remove_absolute(FOLDER.path_join(file))

func full_says_so() -> void:
	var model=Model.new()
	var first: String=Gallery.read_all(FOLDER).places[0].path
	for index in Gallery.LIMIT-1: check(Gallery.keep("Place %d" % index,model,photo(64,40),FOLDER).has("path"),"place %d fits" % index)
	var files: PackedStringArray=DirAccess.get_files_at(FOLDER)
	var refused: Dictionary=Gallery.keep("One more",model,photo(64,40),FOLDER)
	check(refused.get("error","").contains("24") and refused.error.contains("full"),"a full gallery says so: "+str(refused))
	check(DirAccess.get_files_at(FOLDER)==files and FileAccess.file_exists(first),"and deletes nothing")
	var clock: int=Time.get_ticks_msec()
	Gallery.read_all(FOLDER)
	clock=Time.get_ticks_msec()-clock
	check(clock<3000,"a full gallery opens in %d ms" % clock)

func pictures_are_measured_first() -> void:
	for size in [Vector2i(640,400),Vector2i(31,977)]:
		check(PictureFile.size_of(photo(size.x,size.y).save_png_to_buffer())==size and PictureFile.size_of(photo(size.x,size.y).save_jpg_to_buffer())==size,"the size is read from the first bytes: %s" % size)
	var png: PackedByteArray=photo(8,8).save_png_to_buffer()
	png[16]=0x7f # says it is two thousand million pixels wide
	check(PictureFile.read(png,4096)=={"error":"size"},"a picture that says it is huge is refused before it is decoded")
	for bytes in [PackedByteArray(),PackedByteArray([0xff]),PackedByteArray([0xff,0xd8,0xff,0xe0]),png.slice(0,20),"GIF89a and more words".to_utf8_buffer(),PackedByteArray([0xff,0xd8,0xff,0xff,0xff,0xff,0xff,0xff,0xff,0xff,0xff,0xff])]:
		check(PictureFile.size_of(bytes)==Vector2i.ZERO,"%d bytes that are no picture" % bytes.size())

func button(node: Node, name: String) -> Button: return node.find_child(name,true,false)

func from_the_floor() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var title: AcceptDialog=GalleryUi.open(game)
	check(button(title,"TakePicture").disabled,"without a factory there is nothing to take a picture of")
	title.free()
	game.restart()
	game.shell.enter_session()
	Tools.write_library([Tools.from_model(game.model,"Mine")])
	var library: String=FileAccess.get_file_as_string(Tools.LIBRARY_PATH)
	check(game.save_game(0,"Before"),"a save is there")
	var save: String=FileAccess.get_file_as_string(game.SAVE_PATH)
	var state: String=JSON.stringify(game.model.s)
	# The way in: Settings, Display and accessibility.
	game.shell.open_pause()
	game.shell.open_settings()
	game.shell.open_display_settings()
	game.shell.menu_box.get_children().filter(func(node): return node is Button and node.text=="Gallery of finished places")[0].pressed.emit()
	await settle()
	var dialog: AcceptDialog=game.get_node("Gallery")
	check(not game.shell.is_open() and root.gui_get_focus_owner()==null or not button(dialog,"TakePicture").disabled,"the gallery opens over the floor")
	check(button(dialog,"TakePicture").has_focus(),"the keyboard is on the first button")
	button(dialog,"TakePicture").pressed.emit()
	await settle()
	check(game.floor_camera.photo_hidden.size()>0 and not game.play_button.is_visible_in_tree() and not game.has_node("Gallery"),"the picture is taken without the menus")
	game.floor_camera.leave_photo_mode()
	check(not game.floor_camera.photo_for.is_valid(),"Escape takes no picture, and the next photo goes to the photo folder again")
	GalleryUi.take_picture(game)
	game.floor_camera.finish_photo(photo())
	game.floor_camera.finish_photo(photo()) # Enter twice
	await settle()
	check(game.play_button.is_visible_in_tree() and game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Keep this place").size()==1,"the menus are back and one window asks for the name")
	var asking: ConfirmationDialog=game.get_node("KeepPlace")
	var name_input: LineEdit=asking.find_child("PlaceName",true,false)
	name_input.text=""
	asking.confirmed.emit()
	check(not asking.find_child("Problem",true,false).text.is_empty() and Gallery.read_all().places.is_empty(),"no name: it says so and stays open")
	name_input.text="The finished hall"
	asking.confirmed.emit()
	await settle()
	check(Gallery.read_all().places.size()==1 and game.status.text.contains("The finished hall"),"it is in the gallery: "+game.status.text)
	check(not DirAccess.dir_exists_absolute("user://photos") or DirAccess.get_files_at("user://photos").is_empty(),"and not a second time in the photo folder")
	# A copy, with a plan of the player in the designer.
	var mine: Dictionary=JSON.parse_string(Scenario.template())
	mine.name="My own plan"
	Trial.keep(JSON.stringify(mine))
	var entry: String=FileAccess.get_file_as_string(Gallery.read_all().places[0].path)
	dialog=GalleryUi.open(game)
	button(dialog,"OpenCopy").pressed.emit()
	await settle()
	check(dialog.get_node("Ask").title=="Open the copy","the question says what it is about: "+dialog.get_node("Ask").title)
	check(dialog.get_node("Ask").dialog_text.contains("My own plan") and JSON.parse_string(Trial.kept()).name=="My own plan","the plan in the designer does not give way without a question")
	dialog.get_node("Ask").get_ok_button().pressed.emit()
	await settle()
	var editor: Control=game.find_children("SiteEditor","",true,false)[0]
	check(JSON.parse_string(editor.source.text).name=="The finished hall" and editor.feedback.text.contains("copy"),"the copy is open in the designer: "+editor.feedback.text)
	var draft: Dictionary=editor.read_draft()
	draft.stations.pop_back()
	editor.write_draft(draft)
	check(FileAccess.get_file_as_string(Gallery.read_all().places[0].path)==entry,"a change to the copy leaves the entry as it is")
	check(FileAccess.get_file_as_string(Tools.LIBRARY_PATH)==library and FileAccess.get_file_as_string(game.SAVE_PATH)==save and JSON.stringify(game.model.s)==state,"the library, the save and the factory on the floor are the same")
	editor.undo_button.pressed.emit()
	editor.undo_button.pressed.emit()
	check(JSON.parse_string(editor.source.text).name=="My own plan" and JSON.parse_string(Trial.kept()).name=="My own plan","Undo brings the own plan back")
	game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Site designer")[0].canceled.emit()
	await settle()
	# Delete asks first.
	dialog=GalleryUi.open(game)
	button(dialog,"Delete").pressed.emit()
	await settle()
	check(dialog.get_node("Ask").dialog_text.contains("The finished hall") and dialog.get_node("Ask").get_cancel_button().has_focus(),"deleting asks first, and Enter does not delete")
	dialog.get_node("Ask").get_cancel_button().pressed.emit()
	await settle()
	check(Gallery.read_all().places.size()==1,"No keeps it")
	button(dialog,"Delete").pressed.emit()
	await settle()
	dialog.get_node("Ask").get_ok_button().pressed.emit()
	await settle()
	check(Gallery.read_all().places.is_empty() and game.has_node("Gallery") and game.get_node("Gallery").find_child("Place*",true,false)==null,"yes deletes it, and the page shows it")
	game.get_node("Gallery").free()
	game.queue_free()
	await settle()

func close_designer(game) -> void:
	game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Site designer")[0].canceled.emit()
	await settle()

## The plan that a copy replaced can be had back after many edits, after another copy and after the designer was closed.
func the_plan_that_gave_way() -> void:
	clear("user://earlier_plans")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.restart()
	game.shell.enter_session()
	check(Gallery.keep("A hall",game.model,photo(64,40)).has("path"),"a place is kept")
	var copy: String=Gallery.read_all().places[0].plan
	var mine: Dictionary=JSON.parse_string(Scenario.template())
	mine.name="W".repeat(60)
	var own: String=JSON.stringify(mine)
	Trial.keep(own)
	for visit in 2:
		game.open_site_setup(copy)
		await settle()
		var editor: Control=game.find_children("SiteEditor","",true,false)[0]
		for edit in 40:
			var draft: Dictionary=editor.read_draft()
			draft.name="Edit %d of visit %d" % [edit,visit]
			editor.write_draft(draft)
		await close_designer(game)
	for look in [["en",Vector2i(1440,900)],["es",Vector2i(800,600)],["en",Vector2i(960,600)]]:
		game.shell.settings.set_value("accessibility","locale",look[0])
		game.shell.settings.set_value("accessibility","floor_text",1)
		game.shell.apply_settings()
		root.size=look[1]
		await settle()
		game.open_site_setup()
		await settle()
		root.find_child("NewPlan",true,false).pressed.emit()
		await settle(8)
		var start: AcceptDialog=root.find_child("LayoutStart",true,false)
		var rows: Array=start.find_children("Earlier_*","Button",true,false)
		check(rows.size()==(2 if look[0]=="en" and look[1].x==1440 else 3) and rows.map(func(row): return row.text).has(mine.name),"%s: every plan that gave way is there: %s" % [look,rows.map(func(row): return row.text)])
		if rows.is_empty(): return
		var row: Button=rows.filter(func(entry): return entry.text==mine.name)[0]
		var scroll: ScrollContainer=start.find_children("*","ScrollContainer",true,false)[0]
		for control in row.get_parent().get_children(): check(control.get_global_rect().end.x<=scroll.get_global_rect().end.x+1,"%s: %s is cut at the right" % [look,control.name])
		check(Rect2(Vector2.ZERO,root.get_visible_rect().size).encloses(Rect2(start.position,start.size)),"%s: the window is on the screen" % str(look))
		row.pressed.emit()
		await settle()
		check(root.find_child("ScenarioJSON",true,false).text==own and Trial.kept()==own,"%s: it comes back as it was" % str(look))
		await close_designer(game)
	# Opened again and deleted from the list: then the designer has the only one, and it is put aside once more.
	game.open_site_setup()
	await settle()
	var editor: Control=game.find_children("SiteEditor","",true,false)[0]
	for visit in 2:
		root.find_child("NewPlan",true,false).pressed.emit()
		await settle()
		var start: AcceptDialog=root.find_child("LayoutStart",true,false)
		var row: Button=start.find_children("Earlier_*","Button",true,false).filter(func(entry): return entry.text==mine.name)[0]
		if visit==0:
			row.pressed.emit()
			await settle()
			continue
		row.get_parent().get_node("DeleteEarlier").pressed.emit()
		await settle()
		check(start.get_node("Ask").title=="Delete","the question has a title of its own")
		check(Trial.earlier().size()==3 and start.get_node("Ask").get_cancel_button().has_focus(),"nothing goes before the answer")
		start.get_node("Ask").get_ok_button().pressed.emit()
		await settle()
		check(Trial.earlier().size()==2 and start.find_children("Earlier_*","Button",true,false).size()==2,"deleting asks and takes one away")
		start.find_child("StartEmpty",true,false).pressed.emit()
		await settle()
	check(Trial.earlier().any(func(entry): return entry.plan==own),"a plan whose file was deleted is put aside again")
	# A plan that cannot be put aside stays.
	clear("user://earlier_plans")
	DirAccess.remove_absolute("user://earlier_plans")
	FileAccess.open("user://earlier_plans",FileAccess.WRITE).close()
	var draft: Dictionary=editor.read_draft()
	draft.name="Cannot be written"
	editor.write_draft(draft)
	check(not editor.open_plan(copy) and JSON.parse_string(editor.source.text).name=="Cannot be written" and editor.feedback.text.contains("stays"),"it says so and nothing is replaced: "+editor.feedback.text)
	DirAccess.remove_absolute("user://earlier_plans")
	await close_designer(game)
	game.queue_free()
	await settle()

## Repairs r2-D4: a plan whose text was broken by hand, a browser that stores nothing, plans with one name, foreign files.
func nothing_goes_without_a_word() -> void:
	clear("user://earlier_plans")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.restart()
	game.shell.enter_session()
	game.shell.settings.set_value("accessibility","locale","en")
	game.shell.apply_settings()
	Trial.keep(Scenario.template())
	game.open_site_setup()
	await settle()
	var editor: Control=game.find_children("SiteEditor","",true,false)[0]
	var draft: Dictionary=editor.read_draft()
	for broken in ["{ a slip of the pen"," ".repeat(Scenario.MAX_TEXT+1)]:
		draft.name="Before %d" % broken.length()
		editor.write_draft(draft)
		var good: String=editor.source.text
		editor.source.text=broken
		check(editor.open_plan(Scenario.template(),true,"Said by the caller.") and Trial.earlier().any(func(entry): return entry.plan==good),"the last version that worked is put aside")
		check(editor.feedback.text.begins_with("Said by the caller.") and editor.feedback.text.contains("last version that worked"),"and that is said: "+editor.feedback.text)
		editor.undo_button.pressed.emit()
		check(editor.source.text==broken,"Undo brings the text back as it was typed")
		editor.open_plan(good)
	# The same name twice, and files that are no plans.
	clear("user://earlier_plans")
	for file in [["plan_2027-01-02T09-15_001.json","Twin",1],["plan_2027-01-02T16-40-05_001.json","Twin",2]]:
		draft.name=file[1]
		draft.orders[0].due=100+file[2]
		store("user://earlier_plans/"+file[0],JSON.stringify(draft))
	store("user://earlier_plans/damaged.json",JSON.stringify(draft).left(200))
	store("user://earlier_plans/other.json","{\"name\":\"No plan\",\"stations\":[]}")
	store("user://earlier_plans/vast.json"," ".repeat(Scenario.MAX_TEXT*4+1))
	check(Trial.earlier().size()==2,"only plans that can be opened are offered: %d" % Trial.earlier().size())
	editor.stored=func(_tree, _path, answer: Callable): answer.call(false) # a browser with a blocked storage
	root.find_child("NewPlan",true,false).pressed.emit()
	await settle()
	var start: AcceptDialog=root.find_child("LayoutStart",true,false)
	var texts: Array=start.find_children("*","Label",true,false).map(func(label): return label.text)
	for time in ["2027-01-02 09:15","2027-01-02 16:40:05"]: check(texts.any(func(text): return text.contains(time)),"the row says when: "+time)
	check(texts.any(func(text): return text.contains("damaged.json") and text.contains("other.json") and text.contains("vast.json")),"files that are no plans are named")
	var rows: Array=start.find_children("Earlier_*","Button",true,false)
	check(rows.size()==2 and rows[0].accessibility_name!=rows[1].accessibility_name and rows[0].accessibility_name.contains("16:40:05"),"a screen reader tells them apart")
	var delete: Button=rows[0].get_parent().get_node("DeleteEarlier")
	check(delete.accessibility_name.contains("16:40:05"),"and their Delete: "+delete.accessibility_name)
	delete.pressed.emit()
	await settle()
	check(start.get_node("Ask").dialog_text.contains("2027-01-02 16:40:05"),"the question names the time: "+start.get_node("Ask").dialog_text)
	start.get_node("Ask").canceled.emit()
	await settle()
	draft.name="Edited"
	editor.write_draft(draft)
	rows[0].pressed.emit()
	await settle()
	check(editor.feedback.text.contains("did not store") and editor.feedback.text.contains("Undo edit"),"a browser that stores nothing says so beside the rest: "+editor.feedback.text)
	await close_designer(game)
	clear("user://earlier_plans")
	game.queue_free()
	await settle()

## Round 2, last repairs: also when there is nothing to put aside, and when the designer is closed with a text that is no plan.
func broken_text_comes_back() -> void:
	clear("user://earlier_plans")
	DirAccess.remove_absolute(Trial.KEPT)
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.restart()
	game.shell.enter_session()
	for locale in ["en","es"]:
		game.shell.settings.set_value("accessibility","locale",locale)
		game.shell.apply_settings()
		var undo: String=L.t("Undo edit")
		var texts: Array=["{ a slip of the pen"," ".repeat(Scenario.MAX_TEXT+1)]
		# Nothing works yet, the last version is the new plan, or it is a template that needs no copy.
		for way in ["none","same","template"]:
			for broken in texts:
				Trial.keep(Scenario.template())
				game.open_site_setup()
				await settle()
				var editor: Control=game.find_children("SiteEditor","",true,false)[0]
				if way=="none": DirAccess.remove_absolute(Trial.KEPT)
				if way=="template": editor.known_plan=Scenario.template()
				editor.source.text=broken
				var other: Dictionary=JSON.parse_string(Scenario.template())
				other.name="Another"
				var said: String=""
				check(editor.open_plan(Scenario.template() if way=="same" else JSON.stringify(other),true,"Said by the caller."),"the plan opens")
				said=editor.feedback.text
				check(said.begins_with("Said by the caller.") and said.length()>40 and said.contains(undo) and Trial.earlier().is_empty(),"%s, %s: the text that gave way is named: %s" % [locale,way,said])
				editor.undo_button.pressed.emit()
				check(editor.source.text==broken,"and Undo brings it back")
				await close_designer(game)
		for broken in texts:
			Trial.keep(Scenario.template())
			game.open_site_setup()
			await settle()
			var editor: Control=game.find_children("SiteEditor","",true,false)[0]
			editor.source.text=broken
			editor.source.text_changed.emit()
			await close_designer(game)
			for visit in 2:
				game.open_site_setup()
				await settle()
				editor=game.find_children("SiteEditor","",true,false)[0]
				check(editor.source.text==broken,"%s: the closed designer opens with the text as it was typed" % locale)
				check(editor.feedback.text.contains(undo) and editor.feedback.text.contains(L.t("Edit scenario JSON")),"and says so: "+editor.feedback.text)
				if visit==0: await close_designer(game)
			editor.undo_button.pressed.emit()
			check(editor.source.text==Scenario.template(),"Undo goes back to the version that worked")
			await close_designer(game)
			game.open_site_setup()
			await settle()
			editor=game.find_children("SiteEditor","",true,false)[0]
			check(editor.source.text==Scenario.template() and editor.feedback.text.is_empty(),"and then there is nothing more to say: "+editor.feedback.text)
			# a browser with a blocked storage: the joined sentence is in the language of the game
			editor.stored=func(_tree, _path, answer: Callable): answer.call(false)
			var draft: Dictionary=editor.read_draft()
			draft.name="Mine"
			editor.write_draft(draft)
			editor.open_plan(Scenario.template(),true,"Said by the caller.")
			check(editor.feedback.text=="Said by the caller. "+L.t("The browser did not store the file, because its storage is full or blocked. It is gone when you close this page.") and editor.feedback.text.contains("El navegador")==(locale=="es"),"%s: %s" % [locale,editor.feedback.text])
			await close_designer(game)
			clear("user://earlier_plans")
	L.select_locale("en")
	game.queue_free()
	await settle()

func store(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(text)
	file.close()

func the_window_fits() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.restart()
	game.shell.enter_session()
	clear(Gallery.FOLDER)
	Gallery.keep("W".repeat(60),game.model,photo())
	Gallery.keep("Two",game.model,photo(390,844))
	var foreign=FileAccess.open(Gallery.FOLDER.path_join("a file with a very long name that somebody else put here.json"),FileAccess.WRITE)
	foreign.store_string("x")
	foreign.close()
	for locale in ["en","es"]:
		for large in [0,1]:
			game.shell.settings.set_value("accessibility","locale",locale)
			game.shell.settings.set_value("accessibility","floor_text",large)
			game.shell.apply_settings()
			for window in [Vector2i(1440,900),Vector2i(960,600),Vector2i(800,600)]:
				root.size=window
				await settle()
				for page in 2:
					var place: String="%s %s %d page %d" % [window,locale,large,page]
					var dialog: AcceptDialog=GalleryUi.open(game) if page==0 else GalleryUi.ask_name(game,photo())
					await settle(8)
					var screen:=Rect2(Vector2.ZERO,root.get_visible_rect().size)
					check(screen.encloses(Rect2(dialog.position,dialog.size)),"%s: on the screen: %s in %s" % [place,Rect2(dialog.position,dialog.size),screen])
					var close: Rect2=dialog.get_ok_button().get_global_rect()
					check(Rect2(Vector2.ZERO,dialog.size).encloses(close),"%s: and so is its button: %s" % [place,close])
					var scroll: ScrollContainer=dialog.find_children("*","ScrollContainer",true,false)[0]
					for control in scroll.find_children("*","Control",true,false):
						if control.is_visible_in_tree() and control.get_parent() is Container and not control.get_parent() is ScrollContainer and not control is ScrollBar: check(control.get_global_rect().end.x<=scroll.get_global_rect().end.x+1,"%s: %s is cut at the right" % [place,control.name])
					var last: Control=(scroll.find_children("Delete","Button",true,false).back() if page==0 else scroll.find_child("PlaceName",true,false))
					last.grab_focus()
					await settle()
					check(scroll.get_global_rect().grow(1).encloses(last.get_global_rect()),"%s: the last control scrolls into sight" % place)
					if page==0: check(dialog.find_child("Skipped",true,false).text.contains("somebody else"),"%s: the foreign file is named" % place)
					if locale=="es": for label in dialog.find_children("*","Label",true,false): check(not label.text.contains(" places ") and not label.text.contains("orders"),"%s: in Spanish: %s" % [place,label.text])
					dialog.free()
					await settle()
	game.queue_free()
	await settle()
