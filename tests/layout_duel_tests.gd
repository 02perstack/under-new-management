extends "res://tests/test_case.gd"
## ACC-7140 to ACC-7143 (#1668): a tested layout goes to another player as a file, both layouts are played here with the same
## demand, a better layout becomes the one to beat, and the demand changes after each win.
const Duel=preload("res://game/sim/layout_duel.gd")
const DuelUi=preload("res://game/planner/layout_duel_ui.gd")
const LayoutTest=preload("res://game/sim/layout_trial.gd")
const Scenario=preload("res://game/sim/scenario_io.gd")
const TestPanel=preload("res://game/planner/layout_trial_panel.gd")
const L=preload("res://game/ui/localization.gd")
const STRAIGHT=[0,1,2] # the machines stand in the order of the work
const CROSSED=[1,0,2] # the assembly comes first
const SAVED="user://layout_duel_test.json"
var game
var editor

func settle(frames: int=5) -> void:
	for frame in frames: await process_frame

func clean() -> void:
	for path in [Duel.PATH,Duel.PATH+".previous",SAVED]: if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	Duel.current={}
	TestPanel.last={}

func copy(value): return JSON.parse_string(JSON.stringify(value))

## A hall with three machines in a row between the entry and the exit.
func hall(kinds: Array) -> Dictionary:
	var draft: Dictionary=JSON.parse_string(Scenario.template())
	draft.name="Secret plant"
	draft.site.dispatch=[11,5]
	draft.site.mask=range(10).map(func(_row): return "............")
	for worker in draft.workers: worker.skills=[0,1,2]
	draft.orders=["Panel batch","Bracket batch","Shelf batch","Cover batch"].map(func(name): return {"name":name,"material":0,"units":2,"due":215,"price":801,"setup":0,"route":[0,1,2]})
	draft.stations=[[kinds[0],2],[kinds[1],6],[kinds[2],9]].map(func(row): return {"kind":row[0],"x":row[1],"y":3})
	return copy(draft)

func played(draft: Dictionary) -> Dictionary: return LayoutTest.run(JSON.stringify(draft))

func challenge_of(kinds: Array) -> Dictionary: return Duel.begin(played(hall(kinds)))

## The plan of a challenge with other machines.
func answer(challenge: Dictionary, kinds: Array) -> Dictionary:
	var draft: Dictionary=challenge.start.duplicate(true)
	draft.stations=hall(kinds).stations
	return draft

func words(node: Node) -> String:
	return "\n".join(node.find_children("*","",true,false).filter(func(part): return (part is Label or part is Button) and part.is_visible_in_tree()).map(func(part): return part.atr(part.text)))

func run() -> void:
	L.install()
	L.select_locale("en")
	clean()
	demand()
	files()
	contest()
	kept()
	await page()
	await small_windows()
	clean()
	if failures.is_empty(): print("PASS: %d layout duel checks: a file, one demand for both, another demand after a win." % checks)
	quit(0 if failures.is_empty() else 1)

func demand() -> void:
	var plan: Dictionary=hall(STRAIGHT)
	var before: Dictionary=plan.duplicate(true)
	var choices: Array=Duel.demands(plan)
	check(choices.map(func(row): return row.id)==["first","small","skip","skip","swap"] and choices.map(func(row): return int(row.changed))==[0,4,2,2,4],"the demands these orders allow: %s" % [choices.map(func(row): return [row.id,row.changed])])
	check(plan==before,"the first orders stay as they are")
	for row in choices:
		check(row.orders.reduce(func(sum,order): return sum+int(order.units),0)==8 and row.orders.reduce(func(sum,order): return sum+int(order.price),0)==3204,"%s: the same pieces for the same money" % row.id)
	check(choices[1].orders.size()==8 and choices[2].orders!=choices[3].orders,"smaller orders are more orders, and two halves of the orders can skip the assembly")
	for number in [1,42,9999]:
		var turns: Array=range(1,41).map(func(at): return Duel.turn(number,at,choices.size()))
		check(turns[0]==0 and range(39).all(func(index): return turns[index]!=turns[index+1]),"number %d: the first round has the first orders, and every win changes the demand: %s" % [number,turns])
		check(range(choices.size()).all(func(choice): return turns.slice(1).has(choice)),"number %d: every demand comes round, the first orders too" % number)
	# The same layouts change places when the demand changes: this is why no layout stays the best.
	var figures:=func(kinds: Array, orders: Array) -> Dictionary: return played(hall(kinds).merged({"orders":orders},true))
	var straight: Array=choices.map(func(row): return figures.call(STRAIGHT,row.orders))
	for index in range(1,choices.size()): check(["on_time","minutes","steps"].any(func(key): return straight[index][key]!=straight[0][key]),"%s: the demand is felt on the floor" % choices[index].id)
	var first: Dictionary=Duel.decide({"held":figures.call(CROSSED,choices[0].orders)},straight[0])
	var swapped: Dictionary=Duel.decide({"held":figures.call(CROSSED,choices[4].orders)},straight[4])
	check(first.get("winner",-1)==1 and swapped.get("winner",-1)==0,"the better layout for the first orders is the weaker one when the work turns round: %s, %s" % [first,swapped])
	var fixed: Dictionary=hall(STRAIGHT)
	for order in fixed.orders: order.merge({"units":1.0,"route":[0.0,2.0]},true)
	check(Duel.begin(played(fixed)).get("error","").contains("cannot change"),"orders that allow no other demand make no challenge")
	var hard: Dictionary=hall(STRAIGHT)
	for order in hard.orders: order.setup=2.0
	check(not Duel.demands(hard).any(func(row): return row.id=="skip"),"an order with a complex setup keeps its assembly")

func files() -> void:
	var made: Dictionary=challenge_of(CROSSED)
	check(not made.has("error"),"a finished layout becomes a challenge: %s" % made.get("error",""))
	if made.has("error"): return
	var text: String=JSON.stringify(Duel.file_of(made),"\t")
	var back: Dictionary=Duel.read(text)
	check(not back.has("error") and back.held==made.held and back.start==made.start and back.round==1,"the file opens as the same challenge: %s" % back.get("error",""))
	check(not text.contains("on_time") and not text.contains("held") and not text.contains("Secret plant"),"the file holds no results and no name that somebody typed for the plan")
	var own: Dictionary=played(back.start)
	check(Duel.MEASURES.all(func(measure): return int(back.held[measure[0]])==int(own[measure[0]])),"the figures to beat are those of the simulation")
	var changed:=func(change: Callable) -> String:
		var data: Dictionary=JSON.parse_string(text)
		change.call(data)
		return Duel.read(JSON.stringify(data)).get("error","")
	for row in [
		[func(data): data.format="work-in-motion-content-pack","not a layout challenge"],
		[func(data): data.version=2,"newer version"],
		[func(data): data.held={"on_time":4},"damaged"],
		[func(data): data.erase("budget"),"damaged"],
		[func(data): data.number=0,"damaged"],
		[func(data): data.number=1.5,"damaged"],
		[func(data): data.round="2","damaged"],
		[func(data): data.round=1000,"damaged"],
		[func(data): data.plan="x","damaged"],
		[func(data): data.budget=1,"cost more"],
		[func(data): data.plan.links=[],"plain plans only"],
		[func(data): data.plan.site.underlay={},"plain plans only"],
		[func(data): data.plan.workers[0].role="lead","plain plans only"],
		[func(data): data.plan.orders="x","plain plans only"],
		[func(data): data.plan.orders[0].name="res://main.tscn","plain plans only"],
		[func(data): data.plan.stations[0].process_minutes=1,"own settings"],
		[func(data): data.plan.stations.pop_back(),"cannot run"],
		[func(data): data.plan.orders[0].units=-3,"cannot run"]]:
		var said: String=changed.call(row[0])
		check(said.contains(row[1]) and L.has_spanish(said),"a changed file is refused with its reason (%s): %s" % [row[1],said])
	check(Duel.read("{oops").error.contains("not a layout challenge") and Duel.read("[]").error.contains("not a layout challenge") and Duel.read(" ".repeat(Duel.MAX_BYTES+1)).error.contains("too large"),"broken and oversized files are refused")
	var open_order: Dictionary=played(hall(STRAIGHT))
	open_order.out=3
	check(Duel.begin(open_order).error.contains("Not every order left"),"a layout that is not finished is not saved")

func contest() -> void:
	var challenge: Dictionary=challenge_of(CROSSED)
	var same: Dictionary=played(challenge.start)
	check(Duel.broken_rule(challenge,challenge.start,same)=="" and Duel.decide(challenge,same).is_empty() and DuelUi.verdict(challenge,same).begins_with("A draw"),"the same layout is a draw, not a win")
	var draft: Dictionary=answer(challenge,STRAIGHT)
	var better: Dictionary=played(draft)
	var found: Dictionary=Duel.decide(challenge,better)
	check(Duel.broken_rule(challenge,draft,better)=="" and found.get("winner",-1)==1 and DuelUi.verdict(challenge,better).begins_with("Your layout is better. What decided it: "),"a better layout wins: "+DuelUi.verdict(challenge,better))
	var other: Dictionary=challenge_of(STRAIGHT)
	var weaker: Dictionary=played(answer(other,CROSSED))
	check(Duel.decide(other,weaker).get("winner",-1)==0 and DuelUi.verdict(other,weaker).begins_with("The layout to beat is still better."),"a weaker layout is told so without blame: "+DuelUi.verdict(other,weaker))
	# The order of the measures: a late order outweighs every step saved.
	var a: Dictionary={"on_time":3,"out":4,"minutes":90,"steps":100,"cost":500,"orders":4}
	check(Duel.decide({"held":a},a.merged({"on_time":4,"minutes":200,"steps":900,"cost":900},true)).winner==1 and Duel.decide({"held":a},a.merged({"steps":101,"cost":1},true)).winner==0 and Duel.decide({"held":a},a.merged({"cost":499},true)).winner==1,"the first figure that differs decides")
	var rule:=func(change: Callable) -> String:
		var plan: Dictionary=answer(challenge,STRAIGHT)
		change.call(plan)
		return Duel.broken_rule(challenge,plan,better)
	check(rule.call(func(plan): plan.orders.pop_back()).contains("orders") and rule.call(func(plan): plan.workers[0].hourly_wage=1.0).contains("crew") and rule.call(func(plan): plan.site.tile_cm=50.0).contains("hall") and rule.call(func(plan): plan.stations[0].process_minutes=1.0).contains("settings"),"only the machines and where things stand may change")
	check(rule.call(func(plan): plan.workers[0].x=6.0)=="","people may start elsewhere")
	check(Duel.broken_rule(challenge,draft,better.merged({"cost":int(challenge.budget)+1},true)).contains("cost more"),"more machines than the challenge pays for do not count")
	# After the win.
	var following: Dictionary=Duel.next(challenge,better)
	check(not following.has("error") and following.round==2 and following.demand.id!="first" and following.budget==challenge.budget,"the next round has another demand: %s" % [following.get("error",following.get("demand"))])
	if following.has("error"): return
	check(following.plan.stations==draft.stations and following.plan.orders==challenge.plan.orders and following.start.orders!=challenge.start.orders,"the winner is the layout to beat, and the demand is made from the first orders")
	check(Duel.next(challenge,better).start==following.start and Duel.read(JSON.stringify(Duel.file_of(following))).held==following.held,"the next round is the same for everybody")
	check(Duel.decide(following,played(following.start)).is_empty(),"the new layout to beat is played with the new demand")
	for text in DuelUi.DEMANDS.values()+[DuelUi.WIN,DuelUi.RULES]: check(L.has_spanish(text),"Spanish for: "+text)

func kept() -> void:
	var challenge: Dictionary=challenge_of(CROSSED)
	check(Duel.hold(challenge).is_empty() and Duel.hold(challenge).is_empty(),"the open challenge is stored")
	Duel.current={}
	check(Duel.of(challenge.start).get("held",{})==challenge.held,"it is found again after the game was closed")
	check(Duel.of(hall(STRAIGHT)).is_empty() and Duel.of({}).is_empty() and Duel.of({"name":"Layout challenge 1, round 999"}).is_empty(),"another plan belongs to no challenge")
	var file:=FileAccess.open(Duel.PATH,FileAccess.WRITE)
	file.store_string("{oops")
	file.close()
	Duel.current={}
	check(not Duel.of(challenge.start).is_empty(),"a damaged file leaves the version before it")
	clean()

func start_window() -> Window:
	root.find_child("NewPlan",true,false).pressed.emit()
	await settle(8)
	return root.find_child("LayoutStart",true,false)

func test_plan(draft: Dictionary) -> void:
	editor.open_plan(JSON.stringify(draft,"\t"))
	editor.test.still=true
	editor.test.start()
	await settle()

func page() -> void:
	root.size=Vector2i(1440,900)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.open_site_setup()
	await settle()
	editor=game.find_children("SiteEditor","",true,false)[0]
	# Saved from a tested plan.
	await test_plan(hall(CROSSED))
	var body: Control=editor.test.body
	check(body.find_child("SaveAsChallenge",true,false)!=null and body.find_child("SaveNextChallenge",true,false)==null,"a tested plan can become a challenge")
	body.find_child("SaveAsChallenge",true,false).pressed.emit()
	await settle()
	var note: Label=body.find_child("DuelNote",true,false)
	var pickers: Array=note.find_children("*","FileDialog",true,false)
	check(pickers.size()==1,"the file window opens")
	if pickers.is_empty(): return
	pickers[0].file_selected.emit(ProjectSettings.globalize_path(SAVED))
	await settle()
	var text: String=FileAccess.get_file_as_string(SAVED)
	check(note.text.begins_with("The challenge is saved.") and not Duel.read(text).has("error"),"the challenge is a file: "+note.text)
	# Opened by the other player.
	var window: Window=await start_window()
	var said: String=words(window)
	check(window.find_child("OpenChallenge",true,false)!=null and said.contains("more orders on time, more orders delivered") and said.contains("a draw is not a win"),"what counts as a win is explained before the start")
	var plan_before: String=editor.source.text
	DuelUi.take(window,{"text":"{oops"})
	check(window.find_child("ChallengeNote",true,false).visible and window.find_child("ChallengeNote",true,false).text=="This file is not a layout challenge." and editor.source.text==plan_before,"a wrong file is refused and changes nothing")
	DuelUi.take(window,{"text":text})
	await settle()
	var challenge: Dictionary=Duel.of(JSON.parse_string(editor.source.text))
	check(root.find_child("LayoutStart",true,false)==null and challenge.get("round",0)==1,"the challenge is on the plan")
	if challenge.is_empty(): return
	check(editor.details.find_child("Challenge",true,false).text.contains(L.money(challenge.budget)) and editor.details.find_child("Challenge",true,false).text.contains("the first orders, without a change"),"the task stands beside the plan")
	# A draw, then a win.
	editor.test.start()
	await settle()
	check(body.get_node("Challenge").text.begins_with("A draw") and body.find_child("SaveNextChallenge",true,false)==null and body.find_child("SaveAsChallenge",true,false)==null,"a draw brings no next round")
	await test_plan(answer(challenge,STRAIGHT))
	check(body.get_node("Challenge").text.begins_with("Your layout is better.") and body.get_node("Duel_steps").text.contains(str(int(challenge.held.steps))) and body.get_node("Duel_steps").text.contains(str(int(editor.test.result.steps))),"the win shows the figures of both layouts: "+words(body))
	var following: Dictionary=Duel.next(challenge,editor.test.result)
	check(body.get_node("NextDemand").text.contains(DuelUi.demand(following)),"one sentence says what changes: "+body.get_node("NextDemand").text)
	editor.test.start()
	await settle()
	check(Duel.current.round==1 and body.find_child("PlayNextChallenge",true,false)!=null,"the same win twice is still one win")
	body.find_child("PlayNextChallenge",true,false).pressed.emit()
	await settle()
	check(Duel.current.round==2 and JSON.parse_string(editor.source.text)==following.start and not editor.test.visible,"the next round is on the plan")
	editor.test.start()
	await settle()
	check(body.get_node("Challenge").text.begins_with("A draw") and editor.test.before.is_empty(),"the next round starts from the winner, without a comparison with the old demand")
	var moved: Dictionary=copy(following.start)
	moved.orders.pop_back()
	await test_plan(moved)
	check(body.get_node("Challenge").text.contains("the orders changed") and body.find_child("SaveNextChallenge",true,false)==null,"other orders do not count")

func small_windows() -> void:
	game.shell.settings.set_value("accessibility","locale","es")
	game.shell.settings.set_value("accessibility","floor_text",1)
	game.shell.apply_settings()
	L.select_locale("es")
	for size in [Vector2i(844,390),Vector2i(800,600)]:
		game.get_children().filter(func(node): return node is ConfirmationDialog and node.title=="Site designer")[0].canceled.emit()
		await settle()
		root.size=size
		await settle()
		game.open_site_setup()
		await settle()
		editor=game.find_children("SiteEditor","",true,false)[0]
		var window: Window=await start_window()
		var open: Button=window.find_child("OpenChallenge",true,false)
		var scroll: ScrollContainer=window.find_children("*","ScrollContainer",true,false)[0]
		open.grab_focus()
		await settle()
		check(Rect2(Vector2.ZERO,root.get_visible_rect().size).encloses(Rect2(window.position,window.size)),"the window is on the screen in %s: %s" % [size,Rect2(window.position,window.size)])
		check(open.has_focus() and scroll.get_global_rect().grow(1).encloses(open.get_global_rect()),"the keys reach the button in %s: %s, %s in %s" % [size,open.has_focus(),open.get_global_rect(),scroll.get_global_rect()])
		check(not words(window).contains("another player") and not words(window).contains("orders"),"the window is in Spanish")
		var challenge: Dictionary=challenge_of(CROSSED)
		DuelUi.take(window,{"text":JSON.stringify(Duel.file_of(challenge))})
		await settle()
		await test_plan(answer(challenge,STRAIGHT))
		for name in ["SaveNextChallenge","PlayNextChallenge"]:
			var control: Button=editor.test.body.find_child(name,true,false)
			check(control!=null,"%s is there in %s" % [name,size])
			if control==null: continue
			control.grab_focus()
			await settle()
			check(control.has_focus() and editor.test.get_global_rect().grow(1).encloses(control.get_global_rect()),"the keys reach %s in %s: %s in %s" % [name,size,control.get_global_rect(),editor.test.get_global_rect()])
		check(["layout","orders","better","the demand"].all(func(word): return not words(editor.test.body).to_lower().contains(word)),"the outcome is in Spanish: "+words(editor.test.body))
