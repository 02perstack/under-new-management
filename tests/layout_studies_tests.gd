extends "res://tests/test_case.gd"

## ACC-6150 to ACC-6154: what a layout designer can ask of a tested plan before it is built.
const LayoutTest=preload("res://game/sim/layout_trial.gd")
const BadDays=preload("res://game/sim/layout_bad_days.gd")
const Strain=preload("res://game/sim/layout_strain.gd")
const BadDaysDialog=preload("res://game/planner/layout_bad_days_dialog.gd")
const Panel_=preload("res://game/planner/layout_trial_panel.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const L=preload("res://game/ui/localization.gd")

var game
var editor

func wait(frames: int=3) -> void:
	for frame in frames: await process_frame

## The starting plan, with promises that an ordinary day keeps.
func plan() -> Dictionary:
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	draft.site.dispatch=[11.0,8.0]
	for order in draft.orders: order.due=215.0
	return draft

func test(draft: Dictionary) -> Dictionary: return LayoutTest.run(JSON.stringify(draft))

func bad_days() -> void:
	check(BadDays.DAYS.size()>BadDays.CHOSEN,"There is something to choose: %d days for ten places." % BadDays.DAYS.size())
	var usual: Dictionary=test(plan())
	check(not usual.has("error") and usual.on_time==usual.orders,"The ordinary day goes well: %d of %d." % [usual.on_time,usual.orders])
	var start: int=Time.get_ticks_msec()
	var rows: Array=BadDays.DAYS.map(func(day): return BadDays.run_day(day[0],usual))
	print("%d bad days in %d ms: %s" % [rows.size(),Time.get_ticks_msec()-start,rows.map(func(row): return "%s %s %d/%d %s" % [row.id,"breaks" if row.breaks else "stands",row.on_time,row.orders,row.get("error","")])])
	for row in rows:
		check(not row.brief.is_empty() and row.breaks==(row.has("error") or row.orders-row.on_time>usual.orders-usual.on_time),"%s: a day breaks the plan exactly when more orders are late than usual." % row.id)
	check(rows.any(func(row): return row.breaks) and rows.any(func(row): return not row.breaks),"The days tell plans apart: some break this one and some do not.")
	var first: Dictionary=BadDays.first_break(rows)
	check(rows.slice(0,rows.find(first)).all(func(row): return not row.breaks),"The first break is the first in the order they ran.")
	check(BadDays.first_break(rows.filter(func(row): return not row.breaks)).is_empty(),"A plan that stands every day has no first break.")
	check(JSON.stringify(BadDays.run_day("aisle",usual))==JSON.stringify(BadDays.run_day("aisle",usual)),"The same day gives the same result.")
	var changed=func(id: String) -> Dictionary: return BadDays.prepare(id,usual).draft
	check(changed.call("demand").orders.size()==8 and changed.call("demand").stock[0]==16+9,"Double demand doubles the orders and brings its material.")
	check(changed.call("double").orders.back().name=="Precision enclosure" and changed.call("double").orders.size()==5,"The double order is the largest one.")
	var worst: int=BadDays.busiest_machine(usual)
	check(changed.call("machine_hour").stations[worst].outages==[[40,100]] and changed.call("machine_day").stations[worst].outages==[[0,220]],"The busiest machine is the one that stops.")
	var away: Array=BadDays.busiest_people(usual)
	check(changed.call("people").workers.filter(func(worker): return worker.has("incident_absences")).map(func(worker): return worker.name)==range(4).filter(func(index): return index in away.slice(0,2)).map(func(index): return usual.people[index]),"The two busiest people are away.")
	check(changed.call("slow").process_minutes==[12,21,9],"Slow work takes half as long again.")
	var held={"outages":[[10.0,50.0],[90.0,95.0],[150.0,160.0]]}
	BadDays.stop(held,"outages",40,100)
	check(held.outages==[[10,100],[150,160]],"A stop joins the stops that the plan already has: %s" % [held.outages])
	var pallet: Dictionary=BadDays.prepare("aisles",usual)
	check(usual.walked.has(pallet.cell) and pallet.draft.site.mask.reduce(func(sum,row): return sum+row.count("#"),0)==2,"Two walked tiles are blocked, the busiest first.")
	# One way through a wall: with a pallet in it, half of the floor cannot be reached.
	var narrow: Dictionary=plan()
	narrow.site.mask=range(10).map(func(row): return "......#....." if row!=4 else "............")
	var gate: Dictionary=test(narrow)
	check(not gate.has("error"),"The floor with one gap works on an ordinary day: %s" % gate.get("error",""))
	var cut: Dictionary=BadDays.run_day("aisle",{"plan":gate.plan,"walked":{Vector2i(6,4):50},"stations":gate.stations,"crew":gate.crew,"frames":gate.frames,"people":gate.people,"orders":gate.orders,"on_time":gate.on_time})
	check(cut.breaks and cut.has("error") and cut.cell==Vector2i(6,4),"The only way through is a day that breaks the plan, and it names the tile.")

func open_designer() -> void:
	DirAccess.remove_absolute(LayoutTest.KEPT)
	Panel_.last={}
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await wait()
	game.reduced_motion=true
	game.open_site_setup()
	await wait()
	editor=game.find_children("SiteEditor","",true,false)[0]
	editor.test_button.pressed.emit()
	await wait()

func shown(where: Node) -> String:
	return "\n".join(where.find_children("*","Label",true,false).filter(func(label): return label.is_visible_in_tree()).map(func(label): return label.text))

## Opens one of the windows behind the result with its button.
func study(key: String) -> Window:
	var opener: Button=editor.test.find_child("Open"+key,true,false)
	opener.grab_focus()
	opener.pressed.emit()
	await wait(6)
	return editor.find_child(key,true,false)

## Every control of a window stays inside it and on the screen in the three window sizes.
func fits(key: String) -> void:
	for size in [Vector2i(1440,900),Vector2i(960,600),Vector2i(1920,1080)]:
		root.size=size
		await wait()
		var window: Window=await study(key)
		var screen: Vector2=root.get_visible_rect().size
		check(Rect2(Vector2.ZERO,screen).encloses(Rect2(window.position,window.size)),"%s fits at %s: %s in %s" % [key,size,Rect2(window.position,window.size),screen])
		check(window.get_ok_button().get_global_rect().end.y<=window.size.y,"%s: Close is in reach at %s" % [key,size])
		window.confirmed.emit()
		await wait()
	root.size=Vector2i(1440,900)
	await wait()

func bad_days_window() -> void:
	BadDaysDialog.chosen=[]
	var window: Window=await study("BadDays")
	check(window!=null and window.boxes.size()==BadDays.DAYS.size() and BadDaysDialog.chosen.size()==10 and not window.go.disabled,"Ten days are chosen to begin with.")
	window.boxes.rush.button_pressed=false
	check(window.go.disabled and window.count.text=="9 of 10 chosen","Nine days do not run: %s" % window.count.text)
	window.boxes.demand.button_pressed=true
	check(not window.go.disabled and "rush" not in BadDaysDialog.chosen and "demand" in BadDaysDialog.chosen,"Another day takes the place.")
	window.run()
	for frame in 60:
		if window.outcome.find_child("FirstBreak",true,false)!=null: break
		await process_frame
	await wait()
	var broken: Dictionary=BadDays.first_break(editor.test.days.rows)
	check(editor.test.days.rows.size()==10 and not broken.is_empty() and window.outcome.find_child("FirstBreak",true,false).text.contains(BadDays.name_of(broken.id)),"The headline names the first day that breaks the plan.")
	check(shown(window.outcome).count("Breaks")+shown(window.outcome).count("Stands")==10,"Every day says in words whether the plan stood.")
	check(window.scroller.has_focus(),"The keyboard reads on from the result.")
	var down=InputEventAction.new()
	down.action="ui_page_down"
	down.pressed=true
	window.scroller.scroll_vertical=0
	window.scroll_by_key(down)
	check(window.scroller.scroll_vertical>0,"The keyboard scrolls through the days.")
	var where: Button=window.outcome.find_child("ShowBreak",true,false)
	check((where!=null)==broken.has("cell"),"A day about one place can show it.")
	if where!=null:
		where.pressed.emit()
		await wait()
		check(editor.grid.marked==broken.cell,"Show me where marks the tile on the plan.")
	else: window.canceled.emit()
	await wait()
	check(root.gui_get_focus_owner()!=null or editor.get_viewport().gui_get_focus_owner().name=="OpenBadDays","The keyboard goes back to where it was.")
	window=await study("BadDays")
	check(window.outcome.find_child("FirstBreak",true,false)!=null and not window.boxes.rush.button_pressed,"The result and the choice are still there.")
	window.confirmed.emit()
	await wait()
	await fits("BadDays")

## What a shift asks of a person: sight, reach and walking, counted from the same frames that the plan shows.
func strain() -> void:
	var wall={Vector2i(2,2):true}
	check(Strain.clear({},Vector2i(0,0),Vector2i(5,3),true) and not Strain.clear(wall,Vector2i(0,2),Vector2i(4,2),false),"Nothing in the way is a clear view, a wall is not.")
	check(Strain.clear(wall,Vector2i(1,2),Vector2i(2,3),false) and not Strain.clear(wall,Vector2i(1,2),Vector2i(2,3),true),"A corner that is only touched hides the person who steps out, not the one who stands there.")
	check(Strain.hides({"kind":0,"name":"Cold saw"}) and not Strain.hides({"kind":2,"name":"Final audit table"}),"People see over a low table and not over a tall machine.")
	var film: Dictionary=test(plan())
	var study: Dictionary=Strain.study(film)
	check(study.people.map(func(person): return person.totals.walk).reduce(func(sum,count): return sum+count,0)==film.steps,"The steps of all people are the steps of the test.")
	check(study.people.size()==film.crew and study.people[0].name=="Mara","Everybody has a shift of their own.")
	# By hand: one person alone in a hall, at a machine three tiles long.
	var lone: Dictionary=plan()
	lone.workers=[{"name":"Mara","skills":[0,1,2],"x":1,"y":8,"hourly_wage":30}]
	lone.stations[0].footprint=[3,1]
	var alone: Dictionary=test(lone)
	check(not alone.has("error"),"One person can run the plan: "+str(alone.get("error","")))
	var only: Dictionary=Strain.study(alone)
	var mara: Dictionary=only.people[0]
	var stand: Vector2i=alone.stations[0].cell
	check(only.machines[stand].far==2 and mara.places[stand].reach>0 and mara.places[stand].reach==mara.places[stand].work,"Every minute at the long machine is a long reach: %s" % [mara.places[stand]])
	check(mara.totals.alone>=mara.totals.walk+mara.totals.work and mara.totals.blind==0,"Nobody sees her in any minute she walks or works, and nobody comes round a corner.")
	var worst: Array=Strain.worst(mara.places)
	check(worst.size()==3 and range(1,3).all(func(index): return Strain.score(mara.places[worst[index-1]])>=Strain.score(mara.places[worst[index]])),"Three worst places, the worst first: %s" % [worst])
	check(maxi(absi(worst[0].x-worst[1].x),absi(worst[0].y-worst[1].y))>1,"Two tiles side by side are one place.")
	check(Strain.reasons(only,stand,mara.places[stand]).size()>=2,"The place says every reason.")
	# Two people on both sides of a corner: whoever steps there cannot see the other coming.
	var frames: Array=[]
	for minute in 5: frames.append({"crew":[[Vector2(minute,1),"Moving",false],[Vector2(2,3-mini(minute,1)),"Moving",false]],"busy":[],"out":0})
	var hall: Dictionary=plan()
	hall.site.mask=range(10).map(func(row): return ".#.........." if row==2 else "............")
	var met: Dictionary=Strain.study({"plan":JSON.stringify(hall),"frames":frames,"crew":2,"people":["Ana","Bo"]})
	check(met.people[0].places[Vector2i(2,1)].blind==1 and met.people[0].totals.blind==1,"One blind corner, where somebody comes out from behind the wall: %s" % [met.people[0].places])

func walk_window() -> void:
	var window: Window=await study("Walk")
	check(window!=null and window.who.item_count==4,"Everybody's shift can be walked.")
	for frame in 3000:
		if window.scene!=null: break
		await process_frame
	await wait()
	check(window.scene!=null and window.marks!=null,"The plan stands there in 3D.")
	if window.scene==null: return
	window.who.item_selected.emit(1)
	for minute in [0,17,40,18,int(window.result.minutes)]:
		window.time.value=minute
		await wait(1)
		var there: Vector2=window.result.frames[minute].crew[1][0]
		check(Vector2(window.model.cell_vec(window.model.s.workers[1].cell))==there,"Minute %d of the walk is minute %d of the test." % [minute,minute])
		check(is_equal_approx(window.camera.position.y,1.65) and window.camera.position.is_equal_approx(Vector3(there.x*window.scene.tile,1.65,there.y*window.scene.tile)),"The camera is at the eyes of Jules in minute %d." % minute)
	check(not window.scene.figures["crew:1"].node.visible and window.scene.figures["crew:0"].node.visible,"You do not stand in front of your own eyes; the others are there.")
	var signs: Array=window.marks.get_children().filter(func(node): return node is Label3D)
	var worst: Array=Strain.worst(window.study.people[1].places)
	check(signs.size()==worst.size() and signs[0].text.contains(Strain.LABELS[Strain.main_kind(window.study.people[1].places[worst[0]])]),"The worst places carry a sign in words, not only a colour.")
	check(window.marks.get_child_count()-signs.size()*2==window.study.people[1].places.values().filter(func(place): return place.walk>0).size(),"Every tile that is walked is marked.")
	check(range(1,worst.size()+1).all(func(index): return window.list.find_child("Stand%d" % index,true,false)!=null),"The list names the worst places.")
	window.list.find_child("Stand1",true,false).pressed.emit()
	await wait(1)
	check(Vector2i(window.at(window.minute))==worst[0] and int(window.time.value)==window.minute,"Stand there goes to the place.")
	var heading: float=window.camera.rotation.y
	window.find_child("LookLeft",true,false).pressed.emit()
	check(is_equal_approx(wrapf(window.camera.rotation.y-heading,-PI,PI),PI/4),"The head turns.")
	window.go_to(0)
	window.play.pressed.emit()
	check(window.minute==1 and not window.playing,"With movement off, one press is one minute.")
	editor.test.still=false
	window.play.pressed.emit()
	check(window.playing and window.play.text=="Pause","With movement on, the shift runs.")
	window._process(0.3)
	check(window.along<1.0 or window.minute>1,"And the walk moves.")
	window.play.pressed.emit()
	editor.test.still=true
	window.list.find_child("Mark1",true,false).pressed.emit()
	await wait()
	check(editor.grid.marked==worst[0],"Show on the plan marks the place.")
	await fits("Walk")

## With Spanish chosen no English is left in the windows.
func in_spanish() -> void:
	L.select_locale("es")
	for day in BadDays.DAYS: check(L.has_spanish(day[1]),"Spanish for: "+day[1])
	var usual: Dictionary=test(plan())
	for day in BadDays.DAYS:
		var english: String=BadDays.prepare(day[0],usual).brief
		L.select_locale("en")
		check(BadDays.prepare(day[0],usual).brief!=english,"%s is told in Spanish: %s" % [day[0],english])
		L.select_locale("es")
	L.select_locale("en")

func run() -> void:
	root.size=Vector2i(1440,900)
	L.install()
	bad_days()
	strain()
	in_spanish()
	await open_designer()
	await bad_days_window()
	await walk_window()
	game.queue_free()
	await wait()
	if failures.is_empty(): print("PASS: layout studies %d checks: ACC-6150 ACC-6151" % checks)
	quit(0 if failures.is_empty() else 1)
