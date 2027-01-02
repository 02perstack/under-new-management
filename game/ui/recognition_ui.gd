extends RefCounted
## #1624: the page SAY THANK YOU (recognition.gd). The supervisor picks a person, what was good, why it mattered and where to say it. The
## page answers with what could be seen afterwards, never with a figure. A wish that somebody dares to voice a week later is answered here.
const L=preload("res://game/ui/localization.gd")
const Thanks=preload("res://game/sim/recognition.gd")
const Prep=preload("res://game/sim/shift_preparation.gd")
const IntentUi=preload("res://game/ui/intent_ui.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")
const WHYS={"none":"Say nothing more","helped":"What it did for somebody","better":"That it was better than the others"}
const PLACES={"private":"Alone, a few steps away","public":"In front of the crew"}
## What it did for somebody, by the kind of work.
const HELPED={"order":"The customer gets what we promised, on the day we promised it.","help":"Now the work does not stand still when one of you is away.",
	"spoke":"We could look at it before something worse happened.","idea":"That helps everybody who works there after you."}
const LIKES={"public":"“In front of everybody, please. Then the others know it too.”","private":"“Tell me quietly, please. When everybody looks at me, I only want it to be over.”"}
const BETTER_ONE="{name} looks at the floor. The other one looks away. Nobody says anything."
const SEEN={
	"vague":"{name} says thank you and waits a moment, as if something more should come. Nothing does, and {name} goes back to work.",
	"no_reason":"{name} nods and knows which work you mean. Why it mattered stays open.",
	"better_public":"{name} looks at the floor. Two of the others look at each other. Nobody says anything.",
	"better_private":"{name} nods slowly. “Better than who?”",
	"public_right":"It is quiet for a moment, then somebody claps. {name} says nothing and stands there a little longer than necessary.",
	"public_wrong":"{name} nods quickly and looks for something to do with both hands. The words were right. With everybody watching they were too much.",
	"private_right":"{name} says nothing at first. Then: “I did not think that anybody had seen it.”",
	"private_wrong":"{name} smiles and looks round. Nobody else has heard it.",
}

static func open(game, who: int=-1) -> void:
	show(game,who)

static func worker_name(model, who: int) -> String: return str(model.s.workers[who].name)

## The words themselves, built from what the shop recorded.
static func words(model, deed: Dictionary, why: String) -> String:
	var parts: Array=[]
	match deed.kind:
		"order": parts.append(L.f("Order %02d was finished in time, and you did the last step.",[int(deed.ref)+1]))
		"help": parts.append(L.f("You showed %s how this step is done: %s.",[deed.name,L.t(model.TYPES[int(deed.ref)])]))
		"spoke": parts.append(L.f("You spoke up about what you saw here: %s.",[L.dynamic(deed.name)]))
		"idea": parts.append(L.t("You came to us with an idea: %s.") % L.dynamic(deed.name))
		_: return L.t("Good work. Thank you.")
	if why=="helped": parts.append(L.t(HELPED[deed.kind]))
	if why=="better": parts.append(L.t("You did that better than the others."))
	return " ".join(parts)

static func show(game, who: int, problem: String="") -> void:
	var model=game.model
	game.clear_report_links()
	game.session_panels.set_report_style("CREW CLIPBOARD")
	game.session_panels.report_header.text=L.t("Say thank you").to_upper()
	game.report_text.set_meta("story",true)
	var lines: Array=[L.dynamic(problem)]
	var crew: Array=Prep.crew(model)
	if who not in crew: who=crew[0] if not crew.is_empty() else -1
	var no: String=Thanks.refusal(model,who)
	lines.append(L.t("Good work that nobody mentions looks like work that nobody saw. Name what was good and why it mattered. Some people like to hear it in front of the others, and some do not."))
	if no!="": lines.append(L.dynamic(no))
	if who>=0 and model.s.has("business"):
		if no=="": form(game,who,crew,lines)
		lines.append_array(earlier(model,who))
	game.report_text.text="\n\n".join(lines.filter(func(line): return line!=""))
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()

static func form(game, who: int, crew: Array, lines: Array) -> void:
	var model=game.model
	var name: String=worker_name(model,who)
	var links: Node=game.report_links
	var names: Dictionary={}
	for at in crew: names[str(at)]=worker_name(model,at)
	var person: OptionButton=IntentUi.picker(game,"Person",L.t("Who"),names,str(who))
	person.item_selected.connect(func(index): show(game,int(person.get_item_metadata(index))))
	for offer in Thanks.offers(model): if offer.who==who: wish(game,who,offer.said,lines)
	if Thanks.knows(model,who): lines.append(L.f("How %s likes to be thanked: %s",[name,L.t(LIKES[model.s.workers[who][Thanks.KEY].likes])]))
	else:
		lines.append(L.f("You have not asked %s how they like to be thanked.",[name]))
		button(game,"AskHow",L.f("Ask %s how they like to be thanked",[name]),func(): answered(game,who,Thanks.ask(model,who),L.t("You asked.")))
	if Thanks.thanked_today(model,who):
		lines.append(L.f("You have thanked %s in this shift.",[name]))
		return
	var deeds: Array=Thanks.deeds(model,who)+[Thanks.VAGUE]
	if deeds.size()==1: lines.append(L.f("The records of this shift and the last one name nothing that %s did alone. Wait until there is something to name.",[name]))
	var choices: Dictionary={}
	for at in deeds.size():
		var key: String="%s:%d" % [deeds[at].kind,deeds[at].ref]
		choices[key if not choices.has(key) else "%s:%d" % [key,at]]=words(model,deeds[at],"none") # the same step shown to two people
	var deed: OptionButton=IntentUi.picker(game,"Deed",L.t("What was good"),choices,choices.keys()[0])
	deed.clip_text=true # an idea can be 80 characters long
	var why: OptionButton=IntentUi.picker(game,"Why",L.t("What you add"),WHYS,"none")
	ProjectPanel.add_label(links,L.t("The records do not show yet what this did for somebody."))
	var proof: Label=links.get_child(-1)
	proof.name="NoProof"
	var allow:=func(at: int):
		var shown: bool=Thanks.supports(model,who,deeds[at])
		why.set_item_disabled(WHYS.keys().find("helped"),not shown)
		if not shown and why.get_selected_metadata()=="helped": why.select(0)
		proof.visible=not shown
	deed.item_selected.connect(allow)
	allow.call(0)
	var place: OptionButton=IntentUi.picker(game,"Place",L.t("Where you say it"),PLACES,"private")
	ProjectPanel.add_label(links,L.f("Everybody who hears it stops working for %d minutes.",[Thanks.TALK_MINUTES]))
	button(game,"SayThanks",L.t("Say it"),func(): answered(game,who,Thanks.say(model,who,deeds[deed.selected],why.get_selected_metadata(),place.get_selected_metadata()),L.t("You said it.")))

static func wish(game, who: int, rec: Dictionary, lines: Array) -> void:
	var model=game.model
	var name: String=worker_name(model,who)
	lines.append(L.f("%s has a wish and wants to talk to you.",[name])+"\n"+L.t("“I would like to learn a step that I cannot do yet. I have watched the others do it, so I will need less time.”")
		+"\n"+L.f("On shift %d you said: “%s” Without that, %s would not have asked.",[int(rec.shift),words(model,rec.deed,rec.why),name]))
	button(game,"WishYes",L.t("Yes: start the practice with a colleague now"),func(): answered(game,who,Thanks.answer(model,who,true),L.f("%s starts to practise.",[name])))
	button(game,"WishNo",L.t("No, not at the moment"),func(): answered(game,who,Thanks.answer(model,who,false),L.f("%s nods. “All right. I only wanted to ask.”",[name])))

static func button(game, key: String, label: String, action: Callable) -> void:
	var made: Button=game.report_link(label,action)
	made.name=key
	made.alignment=HORIZONTAL_ALIGNMENT_LEFT
	made.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

static func answered(game, who: int, refused: String, done: String) -> void:
	show(game,who,refused)
	game.answer(refused,done)

## What was said to this person before, the newest first, and what could be seen.
static func earlier(model, who: int) -> Array:
	var rows: Array=Thanks.said(model,who).duplicate()
	rows.reverse()
	return rows.map(func(rec):
		var key: String=Thanks.seen(model.s.workers[who],rec)
		var seen: String=L.t(BETTER_ONE if key=="better_public" and int(rec.heard)==1 else SEEN[key]).format({"name":worker_name(model,who)})
		return L.f("Shift %d, %s. You said: “%s”",[int(rec.shift),L.t("in front of the crew" if rec.place=="public" else "alone with you"),words(model,rec.deed,rec.why)])+"\n"+seen)
