extends RefCounted
## #1544: a learner who doubts an answer prepares a public issue from the result page, and the newest decision about a lesson stands
## there for the next learner. The page shows every word before the browser opens. Nothing is kept, and no name, record or saved
## game goes in: the learner writes the reason in the browser, after signing in there.
## Decisions live in the lesson: "challenges": [{"date": "2027-01-31", "issue": 123, "decision": {"en","es"}}], never with a person's name.

const L=preload("res://game/ui/localization.gd")
const Text=preload("res://game/sim/module_text.gd")
const Reviews=preload("res://game/sim/review_register.gd")
const Network=preload("res://game/network_policy.gd")
const FORM="https://github.com/02perstack/under-new-management/issues/new?template=answer_challenge.yml"
const LINK="Challenge this answer"

## The fields of .github/ISSUE_TEMPLATE/answer_challenge.yml that the game fills in.
static func fields(subject: String, entry: Dictionary, title: String, chosen: Array, version: String="") -> Dictionary:
	return {"lesson":"%s (%s)" % [title,subject],
		"version":"%stext %s, game %s" % ["" if version.is_empty() else version+", ",Reviews.digest(entry),str(ProjectSettings.get_setting("application/config/version"))],
		"chosen":"\n".join(chosen)}

static func address(said: Dictionary) -> String:
	return FORM+"&title="+("Challenge: "+said.lesson).uri_encode()+said.keys().reduce(func(out, key): return out+"&%s=%s" % [key,str(said[key]).uri_encode()],"")

## The newest decision, "" when nobody has decided anything about this lesson.
static func decision(entry: Dictionary) -> String:
	var newest: Dictionary=entry.get("challenges",[]).reduce(func(best, one): return one if best.is_empty() or str(one.date)>=str(best.date) else best,{})
	if newest.is_empty(): return ""
	return "%s\n%s" % [L.f("A learner challenged an answer of this lesson. Decided on %s, issue #%d:",[str(newest.date),int(newest.issue)]),Text.pick(newest.decision,"es" if L.spanish() else "en")]

## The page between the result and the browser. `back` draws the result again; after a painful scene `leave` leads out of it.
static func open(game, said: Dictionary, back: Callable, leave: Callable=Callable()) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("CHALLENGE")
	game.session_panels.other_floor=true
	game.session_panels.directory=true
	game.session_panels.report_header.text=L.t(LINK)
	game.report_text.text="\n\n".join([
		L.t("This opens a public form on GitHub in your browser. The form starts with the text below. The game adds nothing else, sends nothing itself and keeps nothing."),
		L.t("Lesson")+"\n"+said.lesson,L.t("Version")+"\n"+said.version,L.t("Chosen answer")+"\n"+said.chosen,
		L.t("Reason")+"\n"+L.t("Empty. You write it in the form: what seems wrong, and how the work is really done."),
		L.t("Everybody can read the form, and you need a GitHub account. Leave out the name of any person or employer, and anything from an incident record.")])
	game.inspector_history.guard("")
	var link: Button=game.report_link(L.t("Open the public form in the browser"),func(): pass)
	link.pressed.connect(func():
		var problem: String=Network.open_link(address(said))
		game.set_status(L.t("The form is open in your browser.") if problem.is_empty() else L.t(problem)))
	game.report_link(L.t("Back to the result"),back)
	if leave.is_valid(): game.report_link(L.t("Leave this scene now"),leave).name="LeaveScene"
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()
