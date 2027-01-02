extends RefCounted
## #1668: what the site designer says about a layout challenge: the card under New plan, the task beside the plan, and the
## outcome after a test. The challenge itself is in layout_duel.gd.

const Duel=preload("res://game/sim/layout_duel.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const Sound=preload("res://game/audio/workshop_audio.gd")
const L=preload("res://game/ui/localization.gd")
const WIN="Both layouts play the same shift with the same orders. The first of these that differs decides: more orders on time, more orders delivered, an earlier last order, fewer steps, cheaper machines. If all are the same, it is a draw, and a draw is not a win."
const RULES="You may move, turn, add, remove and exchange machines and choose where people start. After a win the better layout is the one to beat, and the demand changes. It is always made from the first orders, with the same number of pieces, so it does not simply get harder."
const DEMANDS={"first":"The demand: the first orders, without a change.","small":"The demand: orders that come as two smaller ones: %d of %d.",
	"skip":"The demand: orders that skip the assembly: %d of %d.","swap":"The demand: orders that are assembled before they are cut: %d of %d."}

static func demand(challenge: Dictionary) -> String:
	var found: Dictionary=challenge.demand
	return L.t(DEMANDS.first) if found.id=="first" else L.f(DEMANDS[found.id],[found.changed,found.of])

## The task beside the plan, or "" for a plan that is no challenge.
static func task(draft: Dictionary) -> String:
	var challenge: Dictionary=Duel.of(draft)
	if challenge.is_empty(): return ""
	return L.f("Layout challenge %d, round %d",[challenge.number,challenge.round])+"\n"+demand(challenge)+"\n"+L.f("Beat the layout you see here. The machines may cost %s at most. Hall, crew and orders stay as they are.",[L.money(challenge.budget)])

static func line(parent: Control, id: String, text: String) -> Label:
	var made:=Label.new()
	made.name=id
	made.text=text
	made.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(made)
	return made

# ---------------------------------------------------------------- opening a file

static func start_card(dialog) -> void:
	dialog.heading("Or beat another player's layout")
	dialog.card("OpenChallenge","Open a challenge file…","You get their layout and their orders. Make a better one.","","",func(): Exchange.open_json(dialog,Duel.MAX_BYTES,func(file: Dictionary): take(dialog,file)))
	line(dialog.body,"ChallengeNote","").hide()
	for rule in [["ChallengeWin",WIN],["ChallengeRules",RULES]]: line(dialog.body,rule[0],L.t(rule[1])) # under the card, whose button is as tall as its text

static func take(dialog, file: Dictionary) -> void:
	var found: Dictionary=file if file.has("error") else Duel.read(file.text)
	if found.has("error"):
		var note: Label=dialog.body.get_node("ChallengeNote")
		note.text=Sound.refused(dialog,L.dynamic(found.error))
		note.show()
		return
	play(dialog.editor,found,true,demand(found)+" "+L.t("Undo edit brings your earlier plan back."))
	dialog.hide()
	dialog.queue_free()

## Opens a round on the plan. `elsewhere`: the player has it as a file too.
static func play(editor, challenge: Dictionary, elsewhere: bool, said: String) -> void:
	var earlier: Dictionary=Duel.current
	Duel.current=challenge # the page reads it while it draws the plan
	if not editor.open_plan(JSON.stringify(challenge.start,"\t"),elsewhere,said):
		Duel.current=earlier
		return
	editor.test.forget()
	if not Duel.hold(challenge).is_empty(): editor.feedback.text+=" "+L.t("The challenge could not be stored on this device. It is gone when you close the game.")

# ---------------------------------------------------------------- after a test

static func shown(row: Dictionary, id: String) -> String:
	match id:
		"cost": return L.money(int(row.cost))
		"minutes": return L.f("%d min",[int(row.minutes)]) if int(row.out)==int(row.orders) else L.t("Not all out")
	return str(int(row[id]))

static func verdict(challenge: Dictionary, result: Dictionary) -> String:
	var found: Dictionary=Duel.decide(challenge,result)
	if found.is_empty(): return L.t("A draw: every figure is the same. A draw is not a win.")
	var id: String=found.measure[0]
	var mine: String=shown(result,id)
	var theirs: String=shown(challenge.held,id)
	return L.f("Your layout is better. What decided it: %s, %s against %s." if found.winner==1 else "The layout to beat is still better. What decided it: %s, %s against %s.",
		[L.t(found.measure[1]),mine if found.winner==1 else theirs,theirs if found.winner==1 else mine])

## Says how the tested plan did in its challenge. False when it belongs to none.
static func show_outcome(panel, draft: Dictionary) -> bool:
	var challenge: Dictionary=Duel.of(draft)
	if challenge.is_empty(): return false
	var broken: String=Duel.broken_rule(challenge,draft,panel.result)
	line(panel.body,"Challenge",L.t(broken) if not broken.is_empty() else verdict(challenge,panel.result))
	if not broken.is_empty(): return true
	for measure in Duel.MEASURES:
		line(panel.body,"Duel_"+measure[0],L.f("%s: yours %s, the layout to beat %s",[L.t(measure[1]),shown(panel.result,measure[0]),shown(challenge.held,measure[0])]))
	line(panel.body,"DuelRules",L.t(WIN))
	if Duel.decide(challenge,panel.result).get("winner",0)!=1: return true
	var following: Dictionary=Duel.next(challenge,panel.result)
	if following.has("error"):
		line(panel.body,"NextDemand",L.t(following.error))
		return true
	line(panel.body,"NextDemand",L.t("Now your layout is the one to beat, and the demand changes.")+" "+demand(following))
	var row:=HFlowContainer.new()
	panel.body.add_child(row)
	var note: Label=line(panel.body,"DuelNote","")
	panel.editor.tool_button(row,"SaveNextChallenge","Save the next round…").pressed.connect(func(): save(note,following))
	panel.editor.tool_button(row,"PlayNextChallenge","Play the next round here").pressed.connect(func():
		play(panel.editor,following,false,demand(following))
		panel.editor.test_button.grab_focus())
	return true

## "Save as a challenge" for a tested plan that belongs to none.
static func offer(panel, row: Control) -> void:
	if not Duel.of(JSON.parse_string(panel.result.plan)).is_empty(): return
	var note: Label=line(panel.body,"DuelNote","")
	panel.editor.tool_button(row,"SaveAsChallenge","Save as a challenge…").pressed.connect(func():
		var made: Dictionary=Duel.begin(panel.result)
		if made.has("error"): note.text=Sound.refused(panel,L.t(made.error))
		else: save(note,made))

## The file window belongs to the note, so both go together when the page changes.
static func save(note: Label, challenge: Dictionary) -> void:
	Exchange.save_json(note,"layout_challenge_%d_round_%d.json" % [challenge.number,challenge.round],JSON.stringify(Duel.file_of(challenge),"\t"),func(outcome: Dictionary):
		note.text=L.dynamic(outcome.error) if outcome.has("error") else L.t("The challenge is saved. Another player opens the file under New plan. It holds the hall, the orders and the names of the crew."))
