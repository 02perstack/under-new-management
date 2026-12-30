extends "res://game/ui/desk_page.gd"
## #1600: the messages beside the alert inbox. The list names only the sender and the mark; reading one costs one of the few looks a
## shift has room for. The filter works by sender, and the evening shows what it kept away.

const Messages=preload("res://game/sim/message_desk.gd")
const Standards=preload("res://game/sim/standards_drift.gd")
const SENDER_NAMES={"customers":"Customers","suppliers":"Suppliers","crew":"The crew","office":"Office and software"}
const LEVEL_NAMES={"all":"everything","marked":"only what is marked urgent","none":"nothing"}

static func said(item: Dictionary) -> String:
	var words: String=Messages.KINDS[item.kind][3]
	return L.f(words,[L.dynamic(item.who)]) if words.contains("%s") else L.t(words)

func from(item: Dictionary) -> String:
	return "%s · %s" % [L.dynamic(model().clock_at(int(item.minute))),L.t(SENDER_NAMES[Messages.KINDS[item.kind][0]])]+(" · "+L.t("marked urgent") if Messages.KINDS[item.kind][1] else "")

func open() -> void:
	begin("MESSAGES","messages")
	var held: Dictionary=Messages.book(model())
	var lines: Array=[L.t("Some of these matter, and most do not. The mark comes from the sender, not from you.")]
	if held.is_empty(): lines.append(L.t("No messages yet. The first ones come with the second shift."))
	else:
		lines.append(L.f("You have time to read %d messages this shift. Left: %d.",[Messages.READS,Messages.READS-int(held.reads)]))
		lines.append(L.t("Alerts are not messages: stoppages and safety stops always reach you."))
		var items: Array=Messages.inbox(model())
		if items.is_empty(): lines.append(L.t("Nothing has come in this shift."))
		else: heading("Read")
		for item in items:
			if not item.read: link(from(item),func(): act(Messages.read(model(),item),open)).set_meta("message",item.kind)
			else:
				lines.append("")
				lines.append(from(item)+"\n"+said(item))
				if item.kind=="lapse": lines.append(L.f("They mean this: %s",[L.t(Standards.LAPSES[int(item.about)][1])]))
				if item.done: lines.append(L.t("Done."))
				elif Messages.usable(model(),item): link(L.t("Accept the later time") if item.kind=="later" else L.t("Go and put it right together"),func(): act(Messages.use(model(),item),open))
		heading("Your filter")
		for sender in Messages.SENDERS:
			var level: String=Messages.level(model(),sender)
			var next: String=Messages.LEVELS[(Messages.LEVELS.find(level)+1)%Messages.LEVELS.size()]
			var button: Button=link(L.f("%s: %s",[L.t(SENDER_NAMES[sender]),L.t(LEVEL_NAMES[level])]),func():
				Messages.set_level(model(),sender,next)
				open())
			button.tooltip_text=L.f("Change to: %s",[L.t(LEVEL_NAMES[next])])
			button.set_meta("sender",sender)
	link(L.t("Alert inbox"),main.alert_inbox.show_inbox)
	finish(lines)

## The part of the evening page about messages.
static func evening_lines(model) -> Array:
	var rest: Dictionary=Messages.evening(model)
	var lines: Array=[]
	for part in ["kept","unread"]:
		if rest[part].is_empty(): continue
		var worth: Array=rest[part].filter(func(item): return Messages.KINDS[item.kind][2])
		lines.append("")
		lines.append(L.f("Messages your filter kept away: %d. Of these, %d mattered." if part=="kept" else "Messages you left unread: %d. Of these, %d mattered.",[rest[part].size(),worth.size()]))
		for item in worth: lines.append("  • "+L.t(SENDER_NAMES[Messages.KINDS[item.kind][0]])+": "+said(item)+(" "+L.f("They meant this: %s",[L.t(Standards.LAPSES[int(item.about)][1])]) if item.kind=="lapse" else ""))
		for item in rest[part]: if item not in worth: lines.append("  – "+L.t(SENDER_NAMES[Messages.KINDS[item.kind][0]])+": "+said(item))
	return lines
