extends "res://tests/test_case.gd"
## ACC-6251 (#1627): some shifts end with a short scene at somebody's home, chosen from what happened, without a score, and it can be switched off.
const Model=preload("res://game/sim/simulation.gd")
const Evenings=preload("res://game/sim/evenings.gd")
const Ui=preload("res://game/ui/evening_ui.gd")
const Thanks=preload("res://game/sim/recognition.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const People=preload("res://game/sim/people.gd")
const Validation=preload("res://game/sim/save_validation.gd")
const L=preload("res://game/ui/localization.gd")

var game

func settle() -> void:
	for frame in 4: await process_frame

func run() -> void:
	L.install()
	L.select_locale("en")
	texts()
	choice()
	nights()
	sometimes()
	saves()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	var kept=game.shell.settings.get_value("gameplay","evening_scenes",true)
	await screen()
	await small()
	game.shell.settings.set_value("gameplay","evening_scenes",kept)
	game.shell.save_settings()
	game.queue_free()
	await settle()
	if failures.is_empty(): print("PASS: %d evening checks: what a shift left behind is shown at home, without a score, and only if the player wants it." % checks)
	quit(0 if failures.is_empty() else 1)

func texts() -> void:
	var scenes: Dictionary=Ui.scenes()
	check(scenes.size()==6 and Evenings.ORDER.size()==6 and Evenings.ORDER.all(func(id): return scenes.has(id)),"six scenes, one for each thing that can happen: "+str(scenes.keys()))
	for id in scenes:
		for part in ["because","text"]:
			for lang in ["en","es"]:
				var words: String=str(scenes[id][part].get(lang,""))
				check(words.contains("{name}"),"%s %s %s is about a person" % [id,part,lang])
				check(RegEx.create_from_string("\\d|%").search(words)==null,"%s %s %s has no figure: %s" % [id,part,lang,words])
				check(RegEx.create_from_string("(?i)\\b(ill|illness|sick|doctor|therap\\w*|depress\\w*|burnout|medic\\w*|enferm\\w*|médic\\w*|depres\\w*|terap\\w*|should see|deberías)\\b").search(words)==null,"%s %s %s names no illness and gives no advice: %s" % [id,part,lang,words])
		check(scenes[id].text.en.split(" ").size()<=70,"%s is short: %d words" % [id,scenes[id].text.en.split(" ").size()])

	# The same scene stands for a school play, an appointment, keys and a way home from hospital: it may not say how that went.
	for lang in ["en","es"]:
		var told: String=str(scenes.declined.text[lang])
		check(RegEx.create_from_string("(?i)went ahead|without|next time|se hizo|\\bsin\\b|próxima vez").search(told)==null,"a refused wish is told as true for every wish in the game: "+told)

func shop(campaign: bool=false) -> Model:
	var model=Model.new()
	model.start_business(1,1,campaign)
	model.s.release_paused=true
	for minute in 5: model.tick()
	return model

func finish(model) -> void:
	while not model.shift_ended(): model.tick()

func request(model, who: int, yes: bool) -> void:
	model.Wellbeing.ensure(model)
	model.s.workers[who].wellbeing.request={"shift":int(model.s.business.shift),"text":"collecting keys for a new flat","start":int(model.s.minute)+1,"end":int(model.s.minute)+20,"status":"pending"}
	model.Wellbeing.respond_request(model,who,yes)

func happen(model, id: String, who: int) -> void:
	match id:
		"hard_talk": Talk.hold(model,who,"performance","forceful")
		"thanked":
			model.s.jobs[who].merge({"finished":int(model.s.minute),"last_operator":who},true)
			Thanks.say(model,who,Thanks.deeds(model,who)[0],"helped",Thanks.PREFERENCES[who])
		"declined": request(model,who,false)
		"time_off": request(model,who,true)
		"worn_out":
			while int(model.s.minute)<model.shift_limit()-1: model.tick()
			model.s.workers[who].wellbeing.fatigue=990
		"overtime": People.approve_overtime(model,who,30)

func last(model) -> Dictionary: return Evenings.tonight(model)

func choice() -> void:
	var quiet=shop()
	finish(quiet)
	check(last(quiet).is_empty() and not quiet.s.has(Evenings.KEY),"an ordinary shift has no scene and leaves nothing in the save: "+str(last(quiet)))
	for id in Evenings.ORDER:
		var model=shop()
		happen(model,id,1)
		check(last(model).is_empty(),"%s: not before the shift is over" % id)
		finish(model)
		check(last(model).get("id")==id and last(model).get("name")==model.s.workers[1].name,"%s leads to its own scene, about the person it happened to: %s" % [id,last(model)])
		var again=shop()
		happen(again,id,1)
		finish(again)
		check(last(again)==last(model),"and a replay tells the same one")
	var both=shop()
	happen(both,"overtime",2)
	happen(both,"hard_talk",1)
	finish(both)
	check(last(both).id=="hard_talk","one scene a day, the rarer thing first: "+str(last(both)))
	var wrong=shop()
	wrong.s.jobs[1].merge({"finished":5,"last_operator":1},true)
	Thanks.say(wrong,1,Thanks.deeds(wrong,1)[0],"helped","private")
	finish(wrong)
	check(last(wrong).is_empty(),"a thank-you that did not land is not told at home")
	var kind=shop()
	Talk.hold(kind,1,"performance","listen_first")
	finish(kind)
	check(last(kind).is_empty(),"nor is a talk that went well called a hard one")
	var open=Model.new()
	open.start_business(1)
	happen(open,"overtime",1)
	open.s.mode="sandbox"
	for job in open.s.jobs: job.status="Delivered"
	Evenings.advance(open)
	check(open.is_sandbox() and open.shift_ended() and not open.s.has(Evenings.KEY),"a sandbox has no end of the day, and no scene")
	var gone=shop()
	happen(gone,"overtime",1)
	gone.s.workers[1].departed={"minute":int(gone.s.minute),"shift":1,"cause":"test"}
	while int(gone.s.minute)<gone.shift_limit(): gone.s.minute+=1
	Evenings.choose(gone)
	check(not gone.s.has(Evenings.KEY),"nobody looks into the home of somebody who has left")
	var same=shop()
	happen(same,"overtime",1)
	same.s.minute=same.shift_limit()
	var shop_before: Dictionary=same.s.duplicate(true)
	Evenings.choose(same)
	check(same.s.has(Evenings.KEY),"a scene is chosen")
	same.s.erase(Evenings.KEY)
	check(same.s==shop_before,"and nothing else in the shop changes")
	var lesson=shop()
	lesson.s.business.authored_day=true
	happen(lesson,"overtime",1)
	finish(lesson)
	check(last(lesson).is_empty(),"a day that was written for a role stays as it was written")

## Who works through the night is not at home in the evening.
func nights() -> void:
	for also in [false,true]:
		var model=shop(true)
		happen(model,"hard_talk",1)
		if also: happen(model,"overtime",2)
		finish(model)
		check(last(model).id=="hard_talk","the day ends at Jules's home")
		for index in 2: model.s.workers[index].skills=[0,1]
		check(model.Delegation.appoint(model,"floor",1,0,500).contains("Jules"),"Jules leads the night")
		check(model.start_night()=="" and 1 in model.s.business.night.crew and 2 not in model.s.business.night.crew,"with a small crew: "+str(model.s.business.get("night")))
		finish(model)
		check(model.night_over() and last(model).get("name","")==(model.s.workers[2].name if also else ""),"nobody is at home who worked all night (somebody else has a scene: %s): %s" % [also,last(model)])
		check(model.state_problem().is_empty(),"and it can be saved: "+model.state_problem())

## Overtime for everybody, shift after shift: some evenings, not all, and not the same scene each time.
func sometimes() -> void:
	var told: Array=[]
	var model=shop()
	finish(model)
	for shift in range(1,11):
		model.s.business.shift=shift
		for who in 2: if People.overtime_minutes(model.s.workers[who],shift)==0: model.s.workers[who].get_or_add("overtime_log",[]).append({"shift":shift,"minutes":30})
		Evenings.choose(model)
		told.append(last(model).get("id",""))
		Evenings.choose(model)
	check(Evenings.REPEAT==6 and told.find("overtime",1)==6 and told.count("overtime")==2 and told[0]=="overtime" and told[1]=="" and told.slice(1,1+Evenings.REPEAT).count("overtime")<=1,"the same scene comes back only after a while: "+str(told))
	model.s.business.shift=20
	model.s.workers[0].overtime_log.append({"shift":20,"minutes":30})
	Evenings.choose(model)
	model.s.business.shift=21
	model.s.workers[0].wellbeing.request={"shift":21,"status":"declined"}
	Evenings.choose(model)
	check(last(model).is_empty(),"never two evenings in a row")

func saves() -> void:
	var model=shop()
	check(Evenings.valid_state(model.s),"a save from before this is sound")
	happen(model,"overtime",1)
	finish(model)
	var state=Validation.normalize(JSON.parse_string(JSON.stringify(model.s)))
	check(Model.broken_system(state).is_empty() and model.state_problem().is_empty(),"and one with an evening can be saved: %s %s" % [Model.broken_system(state),model.state_problem()])
	for damage in [func(t): t[0].id="x",func(t): t[0].id=3,func(t): t[0].shift=99,func(t): t[0].name=5,func(t): t[0]="x",func(t): t[0].erase("name")]:
		var broken: Dictionary=state.duplicate(true)
		damage.call(broken[Evenings.KEY])
		check(not Evenings.valid_state(broken),"a damaged entry is refused: "+str(broken[Evenings.KEY]))

func part(key: String) -> Control: return game.session_panels.comparison.find_child(key,true,false)

func evening(id: String) -> void:
	var model=shop(true)
	happen(model,id,1)
	finish(model)
	game.model=model
	game.ghost=model.copy_model()
	game.show_report()
	await settle()

func screen() -> void:
	root.size=Vector2i(1440,900)
	game.shell.settings.set_value("gameplay","evening_scenes",true)
	for lang in ["en","es"]:
		L.select_locale(lang)
		for id in Evenings.ORDER:
			await evening(id)
			var words: String=part("Evening").text if part("Evening")!=null else ""
			check(words.contains(Ui.scenes()[id].text[lang].format({"name":"Jules"})) and words.contains(Ui.scenes()[id].because[lang].format({"name":"Jules"})),"%s %s is on the report, with what led to it: %s" % [id,lang,words])
			check(words.contains(L.t(Ui.DRAFT)) and (lang=="en" or L.t(Ui.DRAFT)!=Ui.DRAFT),"and says that nobody has reviewed it")
	L.select_locale("en")
	var before: String=JSON.stringify(game.model.s)
	check(part("EveningOff").focus_mode==Control.FOCUS_ALL,"the switch takes the keyboard")
	part("EveningOff").grab_focus()
	part("EveningOff").pressed.emit()
	await settle()
	check(part("Evening")==null and part("EveningOff")==null and root.gui_get_focus_owner()!=null,"one press and it is gone, and the keyboard is still somewhere")
	check(JSON.stringify(game.model.s)==before,"the shop is the same with and without the scenes")
	game.show_report()
	await settle()
	check(part("Evening")==null,"and it stays away")
	game.shell.open_settings()
	await settle()
	var row: Array=game.shell.menu_box.find_children("*","Button",true,false).filter(func(b): return b.text=="Evenings at home after a shift: Off")
	check(row.size()==1,"Settings has the switch")
	if row.size()==1: row[0].pressed.emit()
	await settle()
	check(Ui.wanted(game),"and it brings them back")
	for yes in [false,true]:
		Ui.want(game,yes)
		var disk:=ConfigFile.new()
		check(disk.load(game.shell.SETTINGS_PATH)==OK and disk.get_value("gameplay","evening_scenes",null)==yes,"the switch stands on the disk: %s" % yes)
	game.shell.enter_session()
	game.show_report()
	await settle()
	check(part("Evening")!=null,"on the same report")
	game.business_action("next_business_shift")
	await settle()
	check(Evenings.tonight(game.model).is_empty(),"the next shift starts without last night's scene")

## The smallest window with the largest text in Spanish: nothing is cut, and the switch is reached.
func small() -> void:
	L.select_locale("es")
	root.size=Vector2i(800,600)
	game.shell.settings.set_value("accessibility","menu_text_size",game.shell.MENU_TEXT_SIZES.back())
	game.shell.apply_settings()
	game.layout_floor_toolbar()
	for id in Evenings.ORDER:
		await evening(id)
		var label: Label=part("Evening")
		var room: Rect2=game.report_scroll.get_global_rect()
		check(label!=null and label.is_visible_in_tree() and label.get_line_count()==label.get_visible_line_count() and label.get_global_rect().position.x>=room.position.x-1 and label.get_global_rect().end.x<=room.end.x+1,"%s: every line is there and none is cut: %s in %s" % [id,label.get_global_rect() if label!=null else null,room])
		game.report_scroll.ensure_control_visible(part("EveningOff"))
		await settle()
		check(room.grow(1).encloses(part("EveningOff").get_global_rect()),"%s: the switch is whole: %s in %s" % [id,part("EveningOff").get_global_rect(),room])
	L.select_locale("en")
