extends "res://tests/test_case.gd"
## ACC-4380 to ACC-4385: a hazard lesson opens the 3D model of the machine or place it is about, and comes back unchanged.
const Ui=preload("res://game/ui/plant_hazard_ui.gd")
const Scene=preload("res://game/render/workshop_3d_scene.gd")
const LegalBasis=preload("res://game/sim/safety_basis.gd")
const L=preload("res://game/ui/localization.gd")
const LINK="Look at it in 3D"
## Lessons with no model that truly fits. Pinned, so a new lesson needs a decision here or in Ui.MODELS.
const WITHOUT=["heat-and-deadline","fatigue-in-roster","bullying-report","biological-exposure","injury-response","fire-evacuation-lead","severe-weather-plan","contractor-onboarding","refuse-pressure-to-skip","slip-hazard-source","protective-equipment-fit","flammable-storage","radiation-source-control","young-worker-induction","lone-work-arrangement","electrical-hazard","confined-space","hot-work"]

var game

func key(code: int) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	root.push_input(event)
	event=event.duplicate()
	event.pressed=false
	root.push_input(event)

func frames(count: int=3) -> void:
	for frame in count: await process_frame

func link() -> Button:
	for button in game.report_links.get_children():
		if button.text==L.t(LINK) and not button.is_queued_for_deletion(): return button
	return null

func run() -> void:
	L.install()
	L.select_locale("en")
	links()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.launch_business(1)
	game.shell.enter_session()
	await frames()
	check(not game.shell.is_open(),"no menu covers the workshop")
	await there_and_back()
	await movement()
	await small_windows()
	missing_models()
	Scene.unload()
	game.queue_free()
	await process_frame
	print("PASS: lesson 3D (%d checks)" % checks if failures.is_empty() else "FAIL: %s" % "\n".join(failures))
	quit(0 if failures.is_empty() else 1)

## Each link names a lesson and a model that exist, every lesson was decided, and no lesson's sources moved.
func links() -> void:
	var ids: Array=Ui.cases().map(func(entry): return str(entry.id))
	for id in Ui.MODELS:
		check(id in ids,"%s is a lesson" % id)
		check(Scene.records().has(Ui.MODELS[id]),"%s's model %s is in models.json" % [id,Ui.MODELS[id]])
		var node: Node3D=Scene.make(Ui.MODELS[id])
		check(node!=null and not node.find_children("*","MeshInstance3D",true,false).is_empty(),"%s's model opens" % id)
		if node!=null: node.free()
	L.select_locale("es")
	for id in Ui.MODELS:
		var bulk: Vector3=Scene.size_of(Ui.MODELS[id])
		var model:=AABB(Vector3(-bulk.x*0.5,0,-bulk.z*0.5),bulk).grow(0.35)
		check(Ui.DANGERS.has(id) and Ui.DANGERS[id][0].all(func(box): return model.encloses(box)) and L.has_spanish(Ui.DANGERS[id][1]),"%s has a danger on its model, in both languages" % id)
	L.select_locale("en")
	for id in ids: check(Ui.MODELS.has(id)!=(id in WITHOUT),"%s has a model or is listed as having none" % id)
	for entry in Ui.cases(): check(LegalBasis.unchanged(entry),"%s keeps its recorded sources" % entry.id)

## Before and after answering: the lesson's words are beside the model, and Escape or the button returns to the same page.
func there_and_back() -> void:
	var entry: Dictionary=Ui.find_case("noise-exposure",Ui.player_cases())
	for chosen in [-1,1]:
		Ui.show_case(game,entry.id,chosen)
		await frames()
		var page: String=game.report_text.text
		var answers: Array=game.report_links.get_children().map(func(button): return button.text)
		check(link()!=null,"the lesson offers its model (answer %d)" % chosen)
		link().pressed.emit()
		await frames()
		var view=game.view_3d
		check(view.showing.id=="m13" and view.showing.node.visible and view.scene.figures.is_empty(),"only the lesson's own model is shown")
		var words: Array=view.find_children("*","Label",true,false).filter(func(label): return label.is_visible_in_tree()).map(func(label): return label.text)
		check(entry.title in words and entry.situation in words,"the lesson's title and situation are beside it")
		check(words.any(func(text): return text.contains("Example model: Punch press") and text.contains("Drafts: nobody has reviewed their technical accuracy.")),"it says the model is an example and an unreviewed draft")
		var back: Button=view.bar.get_child(0)
		if chosen<0: danger(view)
		check(back.text=="Back to lesson" and back.has_focus(),"the way back has the focus")
		var seen: Array=[]
		for step in 12:
			key(KEY_TAB)
			var focused: Control=root.gui_get_focus_owner()
			check(view.is_ancestor_of(focused) and focused.is_visible_in_tree(),"Tab stays in the view")
			if not focused in seen: seen.append(focused)
		check(seen.size()==view.bar.get_children().filter(func(stop): return stop.visible).size(),"Tab reaches every button (%d)" % seen.size())
		key(KEY_DOWN)
		check(view.is_ancestor_of(root.gui_get_focus_owner()),"an arrow key does not move the focus to the lesson behind")
		if chosen<0: key(KEY_ESCAPE)
		else: back.pressed.emit()
		await frames()
		check(game.view_3d==null and not is_instance_valid(view),"the 3D view closes")
		check(game.report_panel.visible and game.report_text.text==page and game.report_links.get_children().map(func(button): return button.text)==answers,"the same lesson is there with its answer state (answer %d)" % chosen)
		check(link().has_focus(),"the focus is back on the link")
	Ui.show_case(game,"bullying-report",-1,Ui.player_cases(),true) # past its warning
	check(link()==null,"a lesson with no fitting model has no link")

## T-084: the learner finds the danger on the model, with the mouse or with the button.
func danger(view) -> void:
	var said:=func() -> String: return view.danger_note.text
	var click:=func(at: Vector2, to: Vector2) -> void:
		for down in [true,false]:
			var event:=InputEventMouseButton.new()
			event.button_index=MOUSE_BUTTON_LEFT
			event.pressed=down
			event.position=at if down else to
			view._gui_input(event)
	check(said.call()=="Where is the danger? Click on the model." and not view.danger_shown,"the view asks before it shows")
	var place: Vector2=view.danger_places()[0].get_center()
	click.call(place,place+Vector2(40,0))
	check(not view.danger_shown,"turning the model is no answer")
	click.call(Vector2(8,view.size.y-8),Vector2(8,view.size.y-8))
	check(not view.danger_shown and said.call().begins_with("Not there."),"a click beside it says so")
	click.call(place,place)
	check(view.danger_shown and said.call().contains("It rattles when the press runs fast"),"a click on the danger tells what the lesson says about it")

## The model stands still until the player starts it, stops again, and never runs the shift.
func movement() -> void:
	Ui.show_case(game,"noise-exposure")
	link().pressed.emit()
	await frames()
	var view=game.view_3d
	var player: AnimationPlayer=view.showing.player
	check(not player.is_playing() and view.run_button.text=="Start movement" and not view.movement.visible,"the press opens still")
	view.run_button.pressed.emit()
	await frames()
	check(player.is_playing() and player.current_animation=="Stroke" and view.run_button.text=="Stop movement","the button starts it")
	view.bar.get_child(0).release_focus()
	key(KEY_SPACE)
	await frames()
	check(not player.is_playing() and not game.running,"Space stops it, and the shift stays paused")
	view.close()
	await frames()
	game.reduced_motion=true
	link().pressed.emit()
	await frames()
	check(game.view_3d.run_button.disabled and game.view_3d.run_button.text=="Movement off: reduced motion is on","reduced motion keeps the model still and says so")
	game.view_3d.close()
	game.reduced_motion=false
	await frames()
	for row in [["review-skipped-layout",true,true],["near-miss-learning",false,false]]:
		Ui.show_case(game,row[0])
		link().pressed.emit()
		await frames()
		check(game.view_3d.run_button.visible==row[1] and game.view_3d.movement.visible==row[2],"%s offers only the movements its model has" % row[0])
		game.view_3d.close()
		await frames()

## Every linked lesson's words and buttons fit beside the model, in both languages.
func small_windows() -> void:
	var window: Vector2i=root.size
	for size in [Vector2i(1440,900),Vector2i(960,600),Vector2i(844,390)]:
		root.size=size
		await frames()
		for locale in ["en","es"]:
			L.select_locale(locale)
			for id in Ui.MODELS:
				Ui.show_case(game,id,-1,Ui.cases())
				link().pressed.emit()
				await frames()
				var view=game.view_3d
				var panel: Control=view.bar.get_parent().get_parent()
				check(panel.get_combined_minimum_size().y<=view.size.y and view.get_global_rect().grow(1).encloses(panel.get_global_rect()),"%s fits at %s in %s (%s of %s)" % [id,size,locale,panel.get_global_rect(),view.size])
				check(view.holder.get_global_rect().end.x<=panel.get_global_rect().position.x+1 and view.holder.size.x>view.size.x*0.5,"%s: the words do not cover the model at %s in %s" % [id,size,locale])
				if locale=="es": check(view.bar.get_child(0).text=="Volver a la lección" and view.note.text.contains("nadie ha revisado su exactitud técnica"),"%s reads in Spanish" % id)
				view.close()
				await frames(2)
	L.select_locale("en")
	root.size=window
	await frames()

## The browser version ships without the models, so it has no link.
func missing_models() -> void:
	var records: Dictionary=Scene._records
	Scene._records={"other":{}}
	Ui.show_case(game,"noise-exposure")
	check(link()==null and game.report_text.text.contains("shout to be heard"),"without its model the lesson has no link and still opens")
	Scene._records=records
