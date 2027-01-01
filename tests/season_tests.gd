extends "res://tests/test_case.gd"
## #1719: linked cases tell one story, each player finds other clues, a question needs the clues of several, and the makers answer ideas.
const Pack=preload("res://game/sim/content_pack.gd")
const Campaign=preload("res://game/sim/player_campaign.gd")
const Season=preload("res://game/sim/season.gd")
const CaseLibrary=preload("res://game/sim/case_library.gd")
const L=preload("res://game/ui/localization.gd")
const ID="who-was-here"

var game

func run() -> void:
	data()
	refusals()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await play()
	await next_part()
	await next_player()
	await reordered()
	await alone_in_spanish()
	await make()
	if failures.is_empty(): print("PASS: %d checks: a season links cases into one story, shares its clues out, asks a question that needs several players, keeps ideas and answers, and goes on with a later part (ACC-6083)." % checks)
	game.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)

func example() -> Dictionary:
	return Pack.parse(FileAccess.get_file_as_string(CaseLibrary.FOLDER.path_join(ID+".json"))).get("pack",{})

func data() -> void:
	var season: Dictionary=example().season
	check(Season.players(season)==3 and example().campaign.stages.size()==3,"the example has three cases and clues for three players")
	for stage in example().campaign.stages:
		var seen: Array=range(1,4).map(func(player): return Season.clues(season,stage,player).values())
		check(seen.all(func(list): return list.size()==1) and seen[0]!=seen[1] and seen[1]!=seen[2],stage+": each player sees one clue, and another one than the others")
		check(Season.clues(season,stage,Season.ALONE).size()==3,stage+": somebody who plays alone sees all")
	check(Season.solves(season,"scenario-1"," 30  Minutes ") and Season.solves(season,"scenario-2","SÁM") and not Season.solves(season,"scenario-2","Ren") and not Season.solves(season,"scenario-3","30"),"capitals, accents and spaces do not matter, the answer does")
	check(season.cases.values().all(func(part): return part.answers.all(func(mark): return mark.length()==64)),"the file does not show its answers")

func refusals() -> void:
	var ways: Array=[
		["does not know",func(pack): pack.season.script_text="x"],
		["does not know",func(pack): pack.season.cases["scenario-1"].secret="x"],
		["does not play",func(pack): pack.season.cases["scenario-9"]={}],
		["600",func(pack): pack.season.opening="x".repeat(601)],
		["players 1 to 4",func(pack): pack.season.cases["scenario-1"].clues["5"]="x"],
		["needs an answer",func(pack): pack.season.cases["scenario-1"].erase("answers")],
		["accepted answers",func(pack): pack.season.cases["scenario-1"].answers=["Sam"]],
		["two players",func(pack): pack.season.cases["scenario-1"].clues={"2":"x"}],
		["idea and an answer",func(pack): pack.season.ideas=[{"idea":"x"}]],
		["web addresses",func(pack): pack.season.more="https://example.org"],
		["Only a campaign",func(pack): pack.erase("campaign"); pack.version=1]]
	for way in ways:
		var pack: Dictionary=example()
		way[1].call(pack)
		check(Pack.validate_pack(pack).get("error","").contains(way[0]),way[0]+": "+Pack.validate_pack(pack).get("error","(accepted)"))
	var context: Dictionary=Campaign.context_for(example(),0,[],3)
	check(context.player==3 and not Campaign.context_for(example(),0,[]).has("player"),"the shift remembers which player this is")

func dialogs(title: String) -> Array:
	return game.find_children("*","ConfirmationDialog",true,false).filter(func(dialog): return dialog.title==title and not dialog.is_queued_for_deletion())

func link(text: String) -> Button:
	var found: Array=game.report_links.get_children().filter(func(node): return node is Button and node.text.begins_with(L.t(text)) and not node.is_queued_for_deletion())
	return null if found.is_empty() else found[0]

func press(text: String) -> void:
	var button: Button=link(text)
	check(button!=null,"there is a button "+text)
	if button!=null: button.pressed.emit()
	await process_frame

func start(player: int) -> void:
	var problem: String=game.casual_mode.PlayerCampaignUi.start(game,ID)
	check(problem.is_empty(),problem)
	var ask: ConfirmationDialog=dialogs(L.t("Who was here in the night?"))[0]
	var pick: OptionButton=ask.find_child("SeasonPlayer",true,false)
	check(pick.item_count==4,"three players, or one alone")
	pick.select(player)
	ask.confirmed.emit()
	await process_frame

func finish() -> void:
	await process_frame # the page in front of the shift takes the focus first
	while not game.session_ended():
		game.model.tick()
		game.ghost.tick()
	game.show_report()
	await process_frame

func told() -> String:
	return game.report_text.text

func play() -> void:
	await start(2)
	check(game.report_panel.visible and told().contains("Three Mondays") and told().contains("the saw is warm"),"the story comes before the shift: "+told())
	await press("To the shift")
	check(not game.report_panel.visible and game.model.s[Campaign.KEY].player==2 and game.model.validate_state(),"the shift waits behind the story")
	game.show_report()
	check(not told().contains("The gate writes down"),"no clue before the shift ends")
	await finish()
	check(told().contains("The gate writes down every card") and not told().contains("New blade. 5:40") and not told().contains("coffee cup"),"player 2 sees one clue: "+told())
	check(told().contains("A question for all of you: How many minutes") and told().contains("At noon the three of them"),"the question and the rest of the story stand in the report")
	await press("Answer the question of the season")
	var field: LineEdit=game.report_links.find_child("SeasonAnswer",true,false)
	check(field!=null and told().contains("The gate writes down") and not told().contains("New blade"),"the question shows the player's own clues only")
	field.text="ten"
	field.text_submitted.emit("ten")
	check(link("Try this answer")!=null and not told().contains("Half an hour"),"a wrong answer costs nothing")
	field.text="Thirty minutes"
	await press("Try this answer")
	check(told().contains("You answered it.") and told().contains("Half an hour for a blade"),"the right answer opens a piece of the story: "+told())
	await press("What the makers answered")
	check(told().contains("Could Sam have left a note?") and told().contains("That is why the label hangs"),told())
	game.inspector_history.back(game)
	await process_frame
	await press("Write an idea for the makers")
	var idea: ConfirmationDialog=dialogs("Write an idea for the makers")[0]
	idea.confirmed.emit()
	check(idea.find_children("*","FileDialog",true,false).is_empty(),"an empty idea is not saved")
	idea.find_child("SeasonIdea",true,false).text="Paint a second rectangle."
	idea.confirmed.emit()
	var path: String=ProjectSettings.globalize_path("user://idea.txt")
	idea.find_children("*","FileDialog",true,false).back().file_selected.emit(path)
	await process_frame
	var saved: String=FileAccess.get_file_as_string(path)
	check(saved.contains("Paint a second rectangle.") and saved.contains("After scenario 1 of 3") and game.status.text.contains("Nothing was sent"),saved)
	DirAccess.remove_absolute(path)
	game.show_report()
	await process_frame
	game.session_panels.primary_action.pressed.emit()
	await process_frame
	check(int(game.model.s[Campaign.KEY].stage)==1 and game.model.s[Campaign.KEY].player==2 and told().contains("swarf") and not told().contains("Three Mondays"),"the next case goes on with the same player and its own story")
	await finish()
	await press("Answer the question of the season")
	check(told().contains("The gate writes down") and told().contains("four hundred kilometres"),"earlier clues stay with the player")
	game.show_report()
	await process_frame
	game.session_panels.primary_action.pressed.emit()
	await finish()
	check(told().contains("This is the end of the story") and told().contains("Campaign complete"),told())

## A season comes out in parts: a newer file goes on where the player stands.
func next_part() -> void:
	var longer: Dictionary=example()
	longer.scenarios.append({"id":"scenario-4","name":"Week 4: a letter","scenario":longer.scenarios[0].scenario.duplicate(true)})
	longer.campaign.stages.append("scenario-4")
	longer.season.cases["scenario-4"]={"before":"A letter lies on the saw."}
	check(Pack.install(JSON.stringify(longer)).get("installed",false),"a later part has the same identifier and replaces the first")
	game.show_report()
	await process_frame
	check(told().contains("Next: Week 4: a letter.") and not told().contains("This is the end of the story") and not told().contains("Campaign complete"),told())
	game.session_panels.primary_action.pressed.emit()
	await process_frame
	check(int(game.model.s[Campaign.KEY].stage)==3 and told().contains("A letter lies on the saw.") and game.model.validate_state(),"the story goes on without starting again")
	await finish()
	check(told().contains("This is the end of the story"),"the end moves along")
	check(Pack.remove(ID).is_empty(),"the example comes back when the longer file goes")

## An answer belongs to one playing of a case: the next player at this computer, or a replay, finds the question open.
func next_player() -> void:
	for player in [3,2]:
		await start(player)
		await press("To the shift")
		await finish()
		check(told().contains("A question for all of you") and not told().contains("You answered it.") and not told().contains("Half an hour for a blade"),"player %d starts without the answer: " % player+told())
		await press("Answer the question of the season")
		game.report_links.find_child("SeasonAnswer",true,false).text="30 minutes"
		await press("Try this answer")
		check(told().contains("Half an hour for a blade"),told())
	var kept: Dictionary=JSON.parse_string(JSON.stringify(game.model.s[Campaign.KEY]))
	check(kept.solved==true and Campaign.valid({Campaign.KEY:kept,"workplace":{}}),"the answer is saved with the shift")
	kept.solved="yes"
	check(not Campaign.valid({Campaign.KEY:kept,"workplace":{}}),"and nothing else may stand there")

## A newer file with another order, while a shift of the second case is open: the page tells about the case on the screen.
func reordered() -> void:
	game.show_report()
	await process_frame
	game.session_panels.primary_action.pressed.emit()
	await process_frame
	await press("To the shift")
	await finish()
	var before: String=told()
	check(before.contains("four hundred kilometres"),"the second case: "+before)
	await press("Answer the question of the season")
	var asked: String=told()
	var moved: Dictionary=example()
	moved.campaign.stages=["scenario-1","scenario-3","scenario-2"]
	for clue in moved.season.cases["scenario-3"].clues: moved.season.cases["scenario-3"].clues[clue]="A clue of a case not played yet."
	check(Pack.install(JSON.stringify(moved)).get("installed",false),"the other order is installed")
	game.show_report()
	await process_frame
	check(told().contains("four hundred kilometres"),"the clue of the case that was played: "+told())
	await press("Answer the question of the season")
	check(told()==asked,"its question, with the clues found so far: "+told())
	# A case that is no longer in the file has no story, rather than that of another one.
	var changed: Dictionary=example()
	changed.scenarios[1].name="Another case"
	changed.scenarios[1].scenario=changed.scenarios[0].scenario.duplicate(true)
	check(Pack.install(JSON.stringify(changed)).get("installed",false),"a file with another second case is installed")
	game.show_report()
	await process_frame
	check(not told().contains("A question for all of you") and link("Answer the question of the season")==null,told())
	check(Pack.remove(ID).is_empty(),"the example comes back")

func alone_in_spanish() -> void:
	L.select_locale("es")
	await start(0)
	check(told().contains("Tres lunes") and not game.model.s[Campaign.KEY].has("player"),told())
	await finish()
	for words in ["Hoja nueva","La puerta apunta","vaso de café","¿Cuántos minutos"]: check(told().contains(words),words+" in "+told())
	await press("Answer the question of the season")
	game.report_links.find_child("SeasonAnswer",true,false).text="Treinta"
	await press("Try this answer")
	check(told().contains("Media hora"),told())
	# The cases after the first also gather earlier clues; opening the question must not write them into the season.
	for stage in [1,2]:
		game.session_panels.primary_action.pressed.emit()
		await process_frame
		await finish()
		var report: String=told()
		await press("Answer the question of the season")
		check(told().contains("Hoja nueva") and told().contains("La puerta apunta"),"somebody alone keeps every earlier clue: "+told())
		game.inspector_history.back(game)
		await process_frame
		check(told()==report and not told().contains("scenario-"),"the report is the same after a look at the question: "+told())
	L.select_locale("en")

## As the button of the dialog does it: it hides the dialog first.
func accept(dialog: ConfirmationDialog) -> void:
	dialog.hide()
	dialog.confirmed.emit()

func make() -> void:
	Pack.remove("my-season") # left by a run that stopped halfway
	var saved: Array=[]
	var builder: ConfirmationDialog=game.casual_mode.PlayerCampaignUi.open_builder(game,game,func(id): saved.append(id))
	var at=func(key: String): return builder.find_child(key,true,false)
	at.call("CampaignName").text="My season"
	check(at.call("StoryOfCase").disabled,"a story belongs to a chosen scenario")
	at.call("AddInstalled").pressed.emit()
	at.call("AddInstalled").pressed.emit()
	at.call("StoryOfCase").pressed.emit()
	var story: ConfirmationDialog=builder.find_children("*","ConfirmationDialog",true,false).filter(func(dialog): return dialog.title=="Story and clues").back()
	for pair in [["StoryBefore","Rain."],["Clue1","A red door."],["StoryQuestion","Which door?"],["StoryAnswers","red; the red one"]]: story.find_child(pair[0],true,false).text=pair[1]
	accept(story)
	await process_frame
	builder.confirmed.emit()
	check(at.call("CampaignFeedback").text.contains("at least two players") and saved.is_empty(),at.call("CampaignFeedback").text)
	at.call("StoryOfCase").pressed.emit()
	story=builder.find_children("*","ConfirmationDialog",true,false).filter(func(dialog): return dialog.title=="Story and clues" and not dialog.is_queued_for_deletion()).back()
	check(story.find_child("Clue1",true,false).text=="A red door." and story.find_child("StoryAnswers",true,false).text.is_empty(),"the form comes back filled in, without the answers")
	story.find_child("Clue2",true,false).text="No other door is open."
	accept(story)
	at.call("StoryOfSeason").pressed.emit()
	var whole: ConfirmationDialog=builder.find_children("*","ConfirmationDialog",true,false).filter(func(dialog): return dialog.title=="The season").back()
	whole.find_child("SeasonOpening",true,false).text="One week of rain."
	whole.find_child("SeasonIdeas",true,false).text="Add a window = Yes, in part two\nnot an answer"
	accept(whole)
	at.call("MoveUp").pressed.emit()
	builder.confirmed.emit()
	check(at.call("CampaignFeedback").text.contains("idea and an answer") and saved.is_empty(),"an idea without an answer is not thrown away in silence: "+at.call("CampaignFeedback").text)
	at.call("StoryOfSeason").pressed.emit()
	whole=builder.find_children("*","ConfirmationDialog",true,false).filter(func(dialog): return dialog.title=="The season" and not dialog.is_queued_for_deletion()).back()
	check(whole.find_child("SeasonIdeas",true,false).text.contains("not an answer"),"it is still in the form")
	whole.find_child("SeasonIdeas",true,false).text="Add a window = Yes, in part two"
	accept(whole)
	await process_frame
	builder.confirmed.emit()
	await process_frame
	check(saved==["my-season"],at.call("CampaignFeedback").text if saved.is_empty() else str(saved))
	var pack: Dictionary=Pack.load_installed().packs.filter(func(row): return row.id=="my-season")[0]
	check(pack.season.opening=="One week of rain." and pack.season.ideas==[{"idea":"Add a window","answer":"Yes, in part two"}] and pack.season.cases.keys()==["scenario-1"],"the story moves with its scenario: "+str(pack.season))
	check(Season.solves(pack.season,"scenario-1","The red one") and pack.season.cases["scenario-1"].clues.size()==2,"answers and clues are in the file")
	# Editing keeps the story of an existing season.
	builder=game.casual_mode.PlayerCampaignUi.open_builder(game,game,func(id): saved.append(id),pack)
	builder.find_child("CampaignName",true,false).text="My season, again"
	builder.confirmed.emit()
	await process_frame
	var again: Dictionary=Pack.load_installed().packs.filter(func(row): return row.id=="my-season")[0]
	check(again.name=="My season, again" and again.season==pack.season,"an edit loses nothing of the story")
	# A new answer changes only its own line: the others keep both languages.
	var both: Dictionary=example().season
	var first: Dictionary=both.ideas[0].duplicate(true)
	whole=game.casual_mode.PlayerCampaignUi.SeasonUi.edit_season(root,both)
	whole.find_child("SeasonIdeas",true,false).text+="\nA cat? = Next part"
	accept(whole)
	check(both.ideas==[first,{"idea":"A cat?","answer":"Next part"}],"an answered idea keeps its Spanish: "+str(both.ideas))
	# Answers typed without a question are kept, so that the check can name what is missing.
	var part: Dictionary={}
	story=game.casual_mode.PlayerCampaignUi.SeasonUi.edit_case(root,"A case",part)
	story.find_child("StoryAnswers",true,false).text="red"
	accept(story)
	check(part.get("answers",[]).size()==1,"typed answers do not vanish")
	Pack.remove("my-season")
	await process_frame
