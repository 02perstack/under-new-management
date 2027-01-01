extends "res://tests/test_case.gd"
## ACC-6508 (#62): whatever page is open has the screen and the input to itself. The mouse is moved for real: every button of the page answers
## at its middle, nothing of the floor is drawn or can be pressed on the page's place, Tab stays in it, and Escape brings the floor and its focus back.

const L=preload("res://game/ui/localization.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const Workshop=preload("res://game/ui/workshop_session_ui.gd")
const ExercisePage=preload("res://game/ui/live_exercise_page.gd")
const OralExam=preload("res://game/ui/oral_exam_ui.gd")
const ClassFolder=preload("res://game/ui/class_folder_ui.gd")
const Challenge=preload("res://game/ui/answer_challenge.gd")
const Season=preload("res://game/ui/season_ui.gd")
const WINDOWS=[Vector2i(1440,900),Vector2i(960,600),Vector2i(800,600),Vector2i(844,390)]

var game
var seen: Dictionary={}

func settle(frames: int=4) -> void:
	for frame in frames: await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	for plain in [true,false]:
		game.shell.settings.set_value("accessibility","locale","en" if plain else "es")
		game.shell.settings.set_value("accessibility","floor_text",not plain)
		game.shell.apply_settings()
		for window in WINDOWS:
			root.size=window
			await settle()
			await floor_with_everything()
			await lens_words("%s %s" % [window,"en" if plain else "es large"])
			await every_overlay("%s %s" % [window,"en" if plain else "es large"],overlays().keys())
			if window.x in [960,844]: continue
			check(Workshop.start(game,Workshop.Session.prepared(0)).is_empty(),"a workshop session starts")
			await settle()
			for dialog in game.find_children("SessionBriefPage","AcceptDialog",true,false): dialog.free()
			if game.ghost==null: game.fork_baseline(true)
			await every_overlay("%s %s, a workshop runs:" % [window,"en" if plain else "es large"],["report","business","stock","people","help","save","experiment","board","catalogue"])
			await preparation("%s %s, a team prepares:" % [window,"en" if plain else "es large"])
			game.get_node("WorkshopSession").free()
			game.shell.start_guide()
			await settle()
			await every_overlay("%s %s, the first shift is explained:" % [window,"en" if plain else "es large"],["report","help","save","people"])
			game.shell.stop_guide()
			await floor_with_everything()
			game.hud.hunts[0].start()
			await settle()
			check(game.hud.hunts[0].bar.is_visible_in_tree(),"a walk has its bar on the floor")
			await every_overlay("%s %s, a walk is under way:" % [window,"en" if plain else "es large"],["report","business","stock","save","experiment","my earlier tests"])
			game.hud.hunts[0].close()
	if failures.is_empty(): print("PASS: ACC-6508 overlays %d checks" % checks)
	quit(0 if failures.is_empty() else 1)

## A fresh campaign with a Ghost, a promise, alerts and a fault, so that every control the floor can show is there.
func floor_with_everything() -> void:
	game.launch_business(1)
	game.shell.enter_session()
	game.fork_baseline(true)
	game.model.s.stations[0].broken=true
	game.floor_camera.set_floor_view(1)
	game.refresh()
	await settle()

## ACC-6509: the line that explains a view of the floor is whole on its plate and clear of the buttons around it.
func lens_words(place: String) -> void:
	var legend: Label=game.overlay_legend
	for view in range(1,game.FLOOR_LEGENDS.size()):
		game.floor_camera.set_floor_view(view)
		await settle(2)
		var plate: Rect2=legend.get_global_rect()
		check(legend.is_visible_in_tree() and root.get_visible_rect().encloses(plate) and legend.get_visible_line_count()==legend.get_line_count(),"%s: the words of view %d are whole on the screen: %s" % [place,view,plate])
		for control in game.hud.rail+game.hud.top_buttons+[game.hud.speed_box,game.hud.worker_card,game.hud.minimap,game.hud.camera_box]:
			if control.is_visible_in_tree(): check(not control.get_global_rect().intersects(plate),"%s: the words of view %d are clear of %s: %s, %s" % [place,view,name_of(control),plate,control.get_global_rect()])
	game.floor_camera.set_floor_view(1)

## ACC-6510: a team that prepares to take its hands off looks at pages to do so, and the time that is left stays beside every one of them.
func preparation(place: String) -> void:
	var session: Node=game.get_node("WorkshopSession")
	session.live.prepare(30,20)
	for id in overlays():
		if id=="products": continue # a case sells none
		var page: Control=overlays()[id][0]
		overlays()[id][1].call()
		await settle(6)
		var name: String="%s %s" % [place,id]
		check(page.is_visible_in_tree(),name+": opens")
		for part in ["SessionClock","PauseTimer","CrewInstructions"]:
			var control: Control=session.find_child(part,true,false)
			check(control.is_visible_in_tree() and root.get_visible_rect().encloses(control.get_global_rect()),"%s: %s stays on the screen: %s" % [name,part,control.get_global_rect()])
		check(session.clock.text.contains(session.live.countdown()) and session.clock.text.contains("19:"),name+": the countdown and the time of the workshop are read: "+session.clock.text)
		var bar: Rect2=session.panel.get_global_rect()
		for control in page.find_children("*","BaseButton",true,false):
			var seen_part: Rect2=in_view(control,page)
			if control.is_visible_in_tree() and minf(seen_part.size.x,seen_part.size.y)>2.0: check(not seen_part.grow(-1).intersects(bar),"%s: %s %s is clear of the bar %s, page %s" % [name,name_of(control),in_view(control,page),bar,page.get_global_rect()])
		game.hud.close_panels()
		game.report_panel.hide()
		game.build_catalogue.hide()
		if game.build_mode: game.set_build_mode(false)
		game.inspector_history.clear()
		await settle()
	game.open_people()
	await settle()
	session.live.prep_left=1
	await settle()
	check(session.live.locked() and session.panel.visible and not game.people_panel.visible and session.live.state.text.contains("20"),place+" at zero the page closes and the bar says who has the controls: "+session.live.state.text)
	session.live.reveal()

func overlays() -> Dictionary:
	return {"report":[game.report_panel,game.show_report],"business":[game.business_panel,game.open_business],"stock":[game.inventory_panel,game.open_inventory],"people":[game.people_panel,game.open_people],
		"finance":[game.report_panel,game.finance_surface.open_desk],"help":[game.help_panel,game.help_panel.show],"save":[game.save_panel,game.open_save_panel.bind(true)],"products":[game.product_panel,game.product_panel.open],
		"experiment":[game.experiment_panel,game.open_experiment],"board":[game.debrief_board,game.debrief_board.open],"catalogue":[game.build_catalogue,game.open_build_catalogue],
		"live exercise":[game.report_panel,func(): ExercisePage.show(game)],"oral questions":[game.report_panel,func(): OralExam.of_shift(game,"")],
		"class folder":[game.report_panel,func(): ClassFolder.read(game,"user://",  "latest",game.show_report)],
		"season":[game.report_panel,func(): Season.page(game,"Text"); game.open_detail_report()],
		"challenge":[game.report_panel,func(): Challenge.open(game,Challenge.fields("lesson",{},"Title",["One"]),game.show_report)],
		"my earlier tests":[game.report_panel,func(): game.experiment_ui.OwnTest.show_log(game.experiment_ui)]}

func shown_floor() -> Array:
	return game.hud.rail+game.hud.top_buttons+game.hud.camera_buttons+[game.play_button,game.hud.minimap,game.hud.crew_box,game.hud.ghost_button,game.hud.happening_button,game.alerts_button,game.hud.goals_box,game.hud.overlay_box,game.hud.walls_box]

func hidden_floor() -> Array: return [game.floor_painter.show_ghost,game.wall_view.mode,game.floor_view,game.pan,game.model.s.stations.size()]

func press(code: Key, control: bool=false) -> void:
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.keycode=code
		key.physical_keycode=code
		key.ctrl_pressed=control
		key.pressed=down
		root.push_input(key)

func under_mouse(point: Vector2) -> Control:
	var event:=InputEventMouseMotion.new()
	event.position=root.get_final_transform()*point
	event.global_position=event.position
	root.push_input(event)
	return root.gui_get_hovered_control()

func name_of(control) -> String:
	if control==null: return "the floor"
	return "%s '%s'" % [control.name if not str(control.name).begins_with("@") else control.get_class(),str(control.get("text")).left(24)]

func every_overlay(place: String, ids: Array) -> void:
	for id in ids:
		var page: Control=overlays()[id][0]
		game.play_button.grab_focus()
		game.pan=Vector2(30,0)
		var before: Array=shown_floor().map(func(control): return control.is_visible_in_tree())
		game.hud.change_marker.mark({"cell":[6,4],"finished":1,"due":2,"id":0}) # an order has just left
		overlays()[id][1].call()
		await settle(6)
		var name: String=place+" "+id
		if not page.is_visible_in_tree():
			check(false,name+": opens")
			continue
		owns(name,page)
		var floor_as_it_was: Array=hidden_floor()
		for key in [KEY_G,KEY_W,KEY_V,KEY_HOME,KEY_Z]: press(key,key==KEY_Z)
		check(floor_as_it_was==hidden_floor(),"%s: no key changes the floor behind it: %s %s" % [name,floor_as_it_was,hidden_floor()])
		for step in 40:
			var tab:=InputEventAction.new()
			tab.action="ui_focus_next"
			tab.pressed=true
			root.push_input(tab)
			var focus: Control=root.gui_get_focus_owner()
			if focus==null or not page.is_ancestor_of(focus):
				check(false,"%s: Tab stays in the page, not on %s" % [name,name_of(focus)])
				break
		for times in 6:
			if not page.is_visible_in_tree() and not game.hud.desk_open() and not game.build_mode: break
			press(KEY_ESCAPE)
			await settle()
		check(not page.is_visible_in_tree() and not game.hud.desk_open() and not game.build_mode,name+": Escape closes it")
		game.hud.close_panels()
		if game.build_mode: game.set_build_mode(false)
		if game.shell.is_open():
			check(false,name+": Escape does not open the pause menu")
			game.shell.enter_session()
		game.inspector_history.clear()
		await settle()
		var focused: Control=root.gui_get_focus_owner()
		check(focused!=null and focused.is_visible_in_tree(),"%s: the focus is on the floor again: %s" % [name,name_of(focused)])
		var after: Array=shown_floor().map(func(control): return control.is_visible_in_tree())
		check(before==after,"%s: the floor controls are back: %s %s" % [name,before,after])

## The part of a control that the scroll areas around it show.
func in_view(control: Control, page: Control) -> Rect2:
	var shown: Rect2=control.get_global_rect()
	var above: Node=control.get_parent()
	while above!=page:
		if above is ScrollContainer: shown=shown.intersection(above.get_global_rect())
		above=above.get_parent()
	return shown

func owns(name: String, page: Control) -> void:
	var at: Rect2=page.get_global_rect()
	var screen: Rect2=root.get_visible_rect()
	check(screen.grow(1).encloses(at),"%s: is on the screen: %s" % [name,at])
	var lost: Dictionary={}
	for x in range(1,12):
		for y in range(1,12):
			var hit: Control=under_mouse(at.position+at.size*Vector2(x,y)/12.0)
			if hit==null or hit!=page and not page.is_ancestor_of(hit): lost[name_of(hit)]=int(lost.get(name_of(hit),0))+1
	check(lost.is_empty(),"%s: the mouse meets only the page: %s" % [name,lost])
	for control in game.find_children("*","Control",true,false):
		if not control.is_visible_in_tree() or control==page or page.is_ancestor_of(control) or control.is_ancestor_of(page) or control.modulate.a==0.0: continue
		if not (control is BaseButton or control is Label or control is PanelContainer): continue
		if control is Label and control.text.is_empty() or minf(control.size.x,control.size.y)<3.0: continue
		# A page that fills the screen hides what is behind it; any other page would cut it in half.
		if at.encloses(control.get_global_rect()) and page.is_greater_than(control): continue
		if control.get_global_rect().grow(-1).intersects(at): check(false,"%s: %s %s does not stand on the page's place %s" % [name,name_of(control),control.get_global_rect(),at])
	var parts: Array=page.find_children("*","Control",true,false).filter(func(part): return (part is BaseButton or part is Label and not part.text.is_empty()) and part.is_visible_in_tree() and str(part.name)!="PanelClose" and part.modulate.a>0.0)
	for one in parts.size():
		for two in range(one+1,parts.size()):
			if parts[one].is_ancestor_of(parts[two]): continue
			var shared: Rect2=parts[one].get_global_rect().intersection(parts[two].get_global_rect())
			if shared.size.x>2.0 and shared.size.y>5.0 and in_view(parts[one],page).intersects(in_view(parts[two],page)): check(false,"%s: %s %s and %s %s do not cover each other" % [name,name_of(parts[one]),parts[one].get_global_rect(),name_of(parts[two]),parts[two].get_global_rect()])
	for button in page.find_children("*","BaseButton",true,false):
		if not button.is_visible_in_tree(): continue
		var box: Rect2=button.get_global_rect()
		var scroller: Node=button.get_parent()
		while scroller!=page and not scroller is ScrollContainer: scroller=scroller.get_parent()
		var clip: Rect2=scroller.get_global_rect() if scroller is ScrollContainer else screen
		check(box.position.x>=clip.position.x-1 and box.end.x<=clip.end.x+1,"%s: %s is not cut at the side: %s in %s" % [name,name_of(button),box,clip])
		if not clip.has_point(box.get_center()): continue
		var hit: Control=under_mouse(box.get_center())
		check(hit!=null and (hit==button or button.is_ancestor_of(hit)),"%s: %s answers at its middle, not %s" % [name,name_of(button),name_of(hit)])
