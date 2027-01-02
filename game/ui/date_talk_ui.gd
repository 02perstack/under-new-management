extends "res://game/ui/emergency_rehearsal_ui.gd"
## #1671: the page of a talk about a later date (date_talk.gd), opened from the order and from Daily management. While the
## talk runs it shows only what was said and signs with how sure they are; the limit and the fears stand there once it is over.

const Talk=preload("res://game/sim/date_talk.gd")
const SAY={"ask":"\"What happens at your end if the date moves?\"","door":"\"You need not answer now. What could you decide on your own?\"","promise":"\"If anything changes again, you hear it from me first.\"","blame":"\"I will tell your boss that your date was wrong from the start.\""}
const SIGNS={"blame":"\"Somebody will ask me why I did not see this coming.\"","gift":"\"They say here that I let suppliers do as they like.\"","again":"\"I cannot come to my boss with a second new date.\""}
const FEARS={"blame":"to look as if they had not been watching the order","gift":"to look as if they gave the date away for nothing","again":"to stand there again if the new date is missed too"}
const MOODS=["at ease","careful","under pressure","cornered","with their back to the wall"]
const THEIR_WORDS={"letter":"They can show the written reason.","cut":"They can show a lower price.","credit":"They can show what comes back if the date is missed again."}

var order: int=-1

func desk_title() -> String:
	return ""

## The link to the talk on another page, when there is a talk to hold or to look back at. `later`: simulation.gd:later_date.
func offer_link(id: int, later: Dictionary, from: Callable) -> void:
	var job: Dictionary=model().s.jobs[id]
	var label: String=""
	if not later.has("error") and Talk.possible(model(),job): label="Order %02d: go on with the talk about the date" if job.has("date_talk") else "Order %02d: talk about the date first"
	elif job.has("date_talk"): label="Order %02d: look back at the talk about the date"
	if not label.is_empty(): main.report_dialogs.report_navigation_link(L.f(label,[id+1]),from,func(): open(id))

func open(id: int) -> void:
	order=id
	show_talk()

func clock(minute: int) -> String:
	return model().clock_at(minute)

## What the player says or offers, in words: a button before, a line of the talk afterwards.
func words_of(move: String, due: int, price: int) -> String:
	match move:
		"letter": return L.f("Offer %s, with a written reason for their boss",[clock(due)])
		"cut": return L.f("Offer %s, with %s off the price",[clock(due),L.money(Talk.discount(price))])
		"credit": return L.f("Offer %s, and %s back if that is missed too",[clock(due),L.money(Talk.credit(price))])
		"ultimatum": return L.f("\"You take %s, or nobody here works on it.\"",[clock(due)])
	return L.t(SAY[move])

func show_talk() -> void:
	var job: Dictionary=model().s.jobs[order]
	var talk: Dictionary=Talk.of(job)
	var later: Dictionary=model().later_date(order)
	var name: String=Talk.contact(job)
	begin("A TALK ABOUT A DATE","date_talk")
	main.report_text.set_meta("story",true)
	var lines: Array=[L.f("Order %02d · %s · promised for %s · price %s",[order+1,job.customer,clock(int(talk.due)),L.money(int(talk.price))]),
		L.f("You talk with %s, who plans the deliveries there. Their own boss asks about every date they move.",[name]),""]
	if talk.end!="": ending(talk,job,name,lines)
	elif later.has("error") or not Talk.possible(model(),job): lines.append_array([L.t("This talk cannot go on now."),L.t(later.get("error","This talk is over."))])
	else: during_talk(talk,later,name,lines)
	link(L.t("Back"),func(): if not main.inspector_history.back(main): main.report_dialogs.inspect_order(order))
	finish(lines)

func during_talk(talk: Dictionary, later: Dictionary, name: String, lines: Array) -> void:
	var due: int=int(later.due)
	lines.append(L.f("You expect to finish at %s. By contract the customer takes %s for %s less. That way stays open until they break off the talk.",[clock(due-Talk.MARGIN),clock(due),L.money(int(later.discount))]))
	if talk.steps.is_empty():
		lines.append_array(["",L.f("Nobody here wants to lose face, so you hear hints. About 3 in 4 signs of a fear are right, and a time can be off by %d minutes. About 1 in 4 of your questions is heard as a reproach.",[Talk.GIVE_OR_TAKE]),
			L.f("A planner can move a date by %d to %d minutes alone. The more cornered they are, the less they can accept, and then both sides lose.",[Talk.LIMIT_FROM,Talk.LIMIT_TO])])
	else: said(talk,name,lines)
	lines.append_array(["",L.f("How %s seems: %s",[name,L.t(MOODS[int(talk.cornered)])]),L.f("They have time for %d more: a sentence or an offer.",[Talk.TURNS-talk.steps.size()])])
	heading("Say something")
	for move in Talk.USES:
		if Talk.can(talk,move): once(words_of(move,due,int(talk.price)),"Say_"+str(move),func(): act(Talk.say(model(),order,move),show_talk))
	heading(L.f("Offer a date with %d minutes to spare",[Talk.MARGIN]))
	for move in Talk.ANSWERS: once(words_of(move,due,int(talk.price)),"Spare_"+str(move),func(): act(Talk.say(model(),order,move),show_talk))
	heading("Offer a date with no time to spare")
	for move in Talk.ANSWERS: once(words_of(move,due-Talk.MARGIN,int(talk.price)),"Tight_"+str(move),func(): act(Talk.say(model(),order,move,false),show_talk))
	if not talk.steps.is_empty():
		heading("Leave the talk")
		once(L.t("Thank them and leave it open"),"Leave",func(): act(Talk.leave(model(),order),show_talk))

## Everything that was said so far, and how it was heard.
func said(talk: Dictionary, name: String, lines: Array) -> void:
	lines.append("")
	var before: int=Talk.START
	var threatened: bool=false
	for at in talk.steps.size():
		var row: Dictionary=talk.steps[at]
		var mood: int=int(row.mood)
		lines.append("→ "+words_of(row.say,int(row.heard),int(talk.price)))
		var last: bool=at==talk.steps.size()-1
		lines.append("  %s: %s" % [name,reply(row,last and talk.end=="deal",mood>before,threatened)])
		if row.say=="ask": lines.append("  "+L.f("Perhaps they fear %s. About 3 in 4 such signs are right.",[L.t(FEARS[Talk.FEARS[int(row.heard)]])]))
		if mood!=before: lines.append("  "+L.f("They seem %s now.",[L.t(MOODS[mood])]))
		before=mood
		if row.say=="ultimatum": threatened=true

func reply(row: Dictionary, agreed: bool, worse: bool, threatened: bool) -> String:
	if agreed: return L.t("\"Agreed.\"") if row.say!="ultimatum" else L.t("\"Then I have no choice.\"")
	match row.say:
		"ask": return (L.t("\"Is that a reproach?\"")+" " if worse else "")+L.t(SIGNS[Talk.FEARS[int(row.heard)]])
		"door": return L.f("\"With nobody pressing me, perhaps around %s.\" That can be %d minutes off.",[clock(int(row.heard)),Talk.GIVE_OR_TAKE])
		"promise": return L.t("\"You also told me that was your last word.\"") if threatened else L.t("\"Thank you. That helps me here.\"")
		"ultimatum": return L.t("\"Nobody gets a signature from me like that.\"")
		"blame": return L.t("\"Then we both write down who said what.\"")
	if Talk.covers(model(),model().s.jobs[order],row.say): return L.t("\"That would help me, but I cannot sign that date today.\"")
	return L.t("\"And what do I show my boss?\"")

## The end: what was agreed, what the other side feared, how near its limit it was, and who can defend it.
func ending(talk: Dictionary, job: Dictionary, name: String, lines: Array) -> void:
	var move: String=str(talk.steps.back().say)
	match talk.end:
		"deal":
			lines.append(L.f("AGREED: %s instead of %s, for %s less. By contract it would have cost %s.",[clock(int(talk.agreed)),clock(int(talk.due)),L.money(int(talk.discount)),L.money(roundi(int(talk.price)*model().DailyManagement.RENEGOTIATE_PERCENT/100.0))]))
			if move=="credit": lines.append(L.f("If that date is missed too, %s goes back to the customer.",[L.money(Talk.credit(int(talk.price)))]))
		"broken":
			lines.append(L.f("NO DEAL: they broke off. The date stays %s, and the contract way is closed.",[clock(int(talk.due))]))
			lines.append(L.f("You lose: the order was expected at %s, and after its date it pays %s less.",[clock(int(talk.expected)),L.money(int(talk.price)-roundi(int(talk.price)*model().MARKET_LATE_PERCENT/100.0))]))
			lines.append(L.t("They lose: the batch comes late, and they have no new date to show their boss."))
		"left": lines.append(L.t("NO DEAL YET: you left it open. Nobody lost face, and the contract way is still there."))
		"time": lines.append(L.t("NO DEAL YET: they had to go. The contract way is still there."))
	said(talk,name,lines)
	lines.append_array(["",L.t("WHAT YOU COULD NOT SEE")])
	for fear in Talk.fears(model(),job): lines.append("  "+L.f("They feared %s.",[L.t(FEARS[fear])]))
	var limit: int=Talk.limit(model(),job)
	var cornered: int=int(talk.cornered)
	lines.append("  "+L.f("Their own limit was %s, %d minutes after the first date, with nobody pressing them.",[clock(int(talk.due)+limit),limit]))
	if cornered>0: lines.append("  "+L.f("They were %s at the end. That took %d minutes off it.",[L.t(MOODS[cornered]),Talk.PRESSURE*cornered]))
	if talk.end=="deal":
		if move!="ultimatum" and not Talk.covers(model(),job,move): lines.append("  "+L.f("Your offer answered no fear of theirs. That took %d more minutes off.",[Talk.UNCOVERED]))
		var left: int=Talk.allowance(model(),job,move,cornered)-int(talk.agreed)+int(talk.due)
		lines.append("  "+(L.t("The deal was exactly at the edge of what they could sign.") if left==0 else L.f("The deal was %d minutes inside what they could sign.",[left])))
		lines.append_array(["",L.t("WHO CAN DEFEND IT")])
		lines.append("  "+L.f("%s, to their boss: %s",[name,L.t(THEIR_WORDS[move]) if Talk.theirs(model(),job) else L.t("They have nothing to show for it, or they gave in under pressure.")]))
		lines.append("  "+(L.f("You, to your bank: the date has %d minutes to spare.",[int(talk.agreed)-int(talk.expected)]) if Talk.yours(talk) else L.t("You, to your bank: the date has no time to spare. One small delay breaks it.")))
		if Talk.theirs(model(),job) and Talk.yours(talk): lines.append("  "+L.t("Both sides can defend this, so it is likely to last."))
	if int(talk.goodwill)!=0: lines.append("  "+L.f("Goodwill %+d: it moves the price of their next offer by %+d%%.",[int(talk.goodwill),int(talk.goodwill)*model().Wellbeing.GOODWILL_PERCENT]))
	if cornered>=Talk.AGREES_BADLY: lines.append(L.t("The corner made it worse for both: they could accept less, and they will remember it."))
