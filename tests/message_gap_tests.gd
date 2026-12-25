extends "res://tests/test_case.gd"
## ACC-1440 (#14): a placed site item previews its connections, access and affected work; the commit matches it and one undo restores it.
## ACC-1441 (#75): editor length boxes and engine-translated labels follow the unit settings.

const Model=preload("res://game/sim/simulation.gd")
const Placement=preload("res://game/sim/site_placement.gd")
const Warehouse=preload("res://game/sim/warehouse.gd")
const Advice=preload("res://game/ui/refusal_advice.gd")
const EventText=preload("res://game/sim/event_text.gd")
const L=preload("res://game/ui/localization.gd")
const LengthBox=preload("res://game/ui/length_box.gd")
const ShippingEditor=preload("res://game/planner/scenario_shipping_editor.gd")

func run() -> void:
	site_preview()
	await site_screen()
	units()
	await currency_labels()
	await changed_numbers()
	wording()
	await advice()
	event_templates()
	if failures.is_empty(): print("PASS: message gaps.")
	quit(0 if failures.is_empty() else 1)

func site_preview() -> void:
	var model=Model.new()
	model.start_business(1)
	Warehouse.configure(model,{"intake_capacity":40,"transfer_minutes":4,"opening_locations":[-1,-1,-1],"locations":[{"name":"Rack A","cell":[5,8],"capacity":20}]})
	set_cash(model,60000)
	var cell=Vector2i(4,1)
	var before: Dictionary=model.s.duplicate(true)
	var preview: Dictionary=Placement.site_preview(model,"s00",cell)
	var text: String=Placement.site_preview_text(preview)
	check(model.s==before,"ACC-1440 previewing changes nothing")
	check(preview.access==Vector2i(4,2) and preview.steps>=0 and text.contains("64-unit") and text.contains("steps from receiving"),"ACC-1440 connections, access and affected work: "+text)
	var cash: float=model.s.cash
	check(Placement.place(model,"s00",cell).begins_with("Placed") and model.s.supply.warehouse.locations.back().cell==[4,2],"ACC-1440 the commit uses the previewed access tile")
	var uid: int=int(model.s.site_items[0].uid)
	var removal: String=Placement.removal_text(Placement.removal_preview(model,-1,uid))
	check(removal.contains("64-unit") and removal.contains("credit") and not removal.contains("such machine"),"ACC-1440 removing it names what the site loses: "+removal)
	check(Placement.undo(model)=="Layout change undone." and model.s.cash==cash and not model.s.has("site_items"),"ACC-1440 one undo restores floor and cash")
	model.s.workers[0].path=[[4,1]]
	check(Placement.site_preview_text(Placement.site_preview(model,"s00",cell)).contains("1 person(s) rerouted"),"ACC-1440 the preview says who is rerouted")
	check(Placement.site_preview(model,"s00",cell).people==1,"ACC-1440 a person walking through the footprint is counted")
	var crane: Dictionary=Placement.site_preview(model,"h07",model.cell_vec(model.s.stations[0].cell),0,Vector2i(3,3))
	check(crane.machines>=1 and Placement.site_preview_text(crane).contains("under it"),"ACC-1440 a crane bay names the machines under it")

func site_screen() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.restart()
	set_cash(game.model,60000)
	game.begin_site_build("s00")
	game.hover=Vector2i(4,1)
	game.update_placement()
	check(game.build_hint.text.contains("steps from receiving"),"ACC-1440 the floor tool shows it: "+game.build_hint.text)

## ACC-1441 (#75): editor length boxes and engine-translated labels follow the unit settings.
func units() -> void:
	L.feet=true
	var box=SpinBox.new()
	box.max_value=2000
	box.value=120
	LengthBox.apply(box)
	check(box.suffix=="ft" and is_equal_approx(box.value,3.94) and LengthBox.cm(box)==120,"ACC-1441 120 cm shows as 3.94 ft and reads back 120 cm: %f" % box.value)
	for value in range(1,2001):
		LengthBox.set_cm(box,value)
		if LengthBox.cm(box)!=value:
			check(false,"ACC-1441 %d cm does not survive the box" % value)
			break
	box.free()
	# A whole editor read back in feet gives the same stored centimetres as in metres.
	var forms: Array=[]
	for feet in [false,true]:
		L.feet=feet
		var editor=ShippingEditor.new()
		root.add_child(editor)
		var scenario: Dictionary={"orders":[{"name":"Frame","product":0}],"timeline":[]}
		scenario.shipping=ShippingEditor.DEFAULT_CONFIG.duplicate(true)
		scenario.shipping.carrier={"deck_length_cm":240,"door_width_cm":110,"door_height_cm":130,"payload_kg":500}
		editor.setup(null,scenario,null)
		forms.append(editor.config_from_form())
		editor.free()
	check(forms[0]==forms[1] and int(forms[1].carrier.door_width_cm)==110,"ACC-1441 the shipping editor saves the same lengths in feet: "+str(forms))
	L.feet=false

func currency_labels() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	L.currency="€"
	game.selected_station=0
	game.refresh()
	var left: Array=[]
	for node in game.find_children("*","Control",true,false):
		if not node.is_visible_in_tree(): continue
		for text in [str(node.get("text")) if node.get("text")!=null else "",node.tooltip_text]:
			if text.contains("$"): left.append(text)
	check(left.is_empty(),"ACC-1441 no visible floor label keeps the dollar sign: "+str(left))
	check(game.station_relocate_button.text.contains("€"),"ACC-1441 the relocate button follows: "+game.station_relocate_button.text)
	L.currency="$"
	game.queue_free()

## ACC-1442 (#71): a changed delivery figure marks the station behind it.
func changed_numbers() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_shift(false)
	game.hud.sync()
	var marker=game.hud.change_marker
	check(not marker.visible,"ACC-1442 nothing is marked before a figure changes")
	for minute in 220:
		game.model.tick()
		if game.model.s.completed>0: break
	game.hud.sync()
	check(game.model.s.completed>0 and marker.visible and marker.station>=0 and marker.text.contains("delivered"),"ACC-1442 the delivering station is marked: "+marker.text)
	game.reset_shift(false)
	marker.hide()
	game.hud.sync()
	check(not marker.visible,"ACC-1442 a new shift is not a change")
	game.queue_free()

## ACC-1443 (#71): a customer order is never called a "job", and long durations in hours.
func wording() -> void:
	var job=RegEx.create_from_string("\"[^\"\\n]*\\b[Cc]ustomer jobs?\\b[^\"\\n]*\"|\"Job (ticket|details)\"")
	for path in ["res://game/planner/scenario_parts_editor.gd","res://game/ui/floor_hud.gd"]:
		check(job.search(FileAccess.get_file_as_string(path))==null,"ACC-1443 no job wording in "+path)
	L.install()
	L.select_locale("en")
	check(L.f("On break · back in %s.",L.duration(125))=="On break · back in 2h 5m.","ACC-1443 long waits read in hours")
	L.select_locale("es")
	check(L.f("%s waiting before assignment",L.duration(125))=="2h 5m de espera antes de la asignación","ACC-1443 and in Spanish: "+L.f("%s waiting before assignment",L.duration(125)))
	L.select_locale("en")

## ACC-1444 (#69): floor, build, crew and bid refusals say what to do, in both languages.
func advice() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	L.install()
	L.select_locale("en")
	game.refuse("Rooms may not overlap.")
	check(game.status.text=="Rooms may not overlap. Move it, or press [ to make it smaller.","ACC-1444 "+game.status.text)
	check(Advice.add("The site already has 8 dock doors.").ends_with("Dismantle a door first."),"ACC-1444 a filled-in reason is recognised")
	check(Advice.add("Door 1 is in use.").ends_with("try again."),"ACC-1444 a reason that starts with a name is recognised")
	check(Advice.add("Placed it.")=="Placed it.","ACC-1444 other messages pass unchanged")
	L.select_locale("es")
	for reason in Advice.NEXT:
		check(L.t(Advice.NEXT[reason])!=Advice.NEXT[reason],"ACC-1444 Spanish advice for "+reason)
	check(Advice.add(L.t("Rooms may not overlap.")).ends_with(L.t(Advice.NEXT["Rooms may not overlap."])),"ACC-1444 a translated reason is recognised")
	L.select_locale("en")
	game.queue_free()

## ACC-1445 (#83): every formatted event line in the sources reads in Spanish, from a template or an older pattern.
func event_templates() -> void:
	var literal=RegEx.create_from_string("log_event\\(\"((?:[^\"\\\\]|\\\\.)*)\" % ")
	# Built around other text or decimals; these stay as they were.
	var composed: Array=["Order %02d %s","%s (%d crew minutes).","Work order %d: %s %s at %s.","Work order %d waits for %s.","Work order %d: %s started %s at %s, %dm.","Report %d escalated to the %s.","%s: %srepair takes %dm instead of %dm.",
		"%s: work stopped at %s until the item is moved.","%s cleared at %s. Work may continue."]
	L.install()
	L.select_locale("es")
	var found: int=0
	for dir in ["res://game/sim","res://game/ui","res://game/planner","res://game"]:
		for file in DirAccess.get_files_at(dir):
			if not file.ends_with(".gd"): continue
			for hit in literal.search_all(FileAccess.get_file_as_string(dir+"/"+file)):
				var template: String=hit.get_string(1)
				if template in composed or template.contains("%.") or template.contains("%d.%d") or template.contains("%%, morale"): continue
				found+=1
				var sample: String=template.replace("%02d","07").replace("$%d","$700").replace("%d","7").replace("%s","Zed")
				check(L.line(sample)!=sample,"ACC-1445 %s logs an event with no Spanish: %s" % [file,template])
	check(found>=90,"ACC-1445 the scan found the formatted events: %d" % found)
	for template in EventText.TEMPLATES: check(L.t(template)!=template,"ACC-1445 Spanish template for "+template)
	check(L.line("Order 07 delivered late.")=="Pedido 07 entregado tarde.","ACC-1445 "+L.line("Order 07 delivered late."))
	check(L.line("Switched to North Yard.")=="Cambiado a North Yard.","ACC-1445 "+L.line("Switched to North Yard."))
	L.select_locale("en")
	check(L.line("Switched to North Yard.")=="Switched to North Yard.","ACC-1445 English lines are untouched")
