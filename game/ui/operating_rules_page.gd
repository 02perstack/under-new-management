extends "res://game/ui/desk_page.gd"
## #1296: the OPERATING RULES clipboard, opened from Delegation: each material's rule, its firing history and switch.

const Rules=preload("res://game/sim/operating_rules.gd")
const Delegation=preload("res://game/sim/delegation.gd")
const BELOW=[2,4,8,16]
const LIMITS=[0,500,1000,2000,5000]

var back: Callable
var drafts: Dictionary={}

func open() -> void:
	begin("OPERATING RULES","delegation")
	var lines: Array=[L.t("OPERATING RULES"),L.t("A rule buys through the Dock lead's authority and limit. Anything over either limit is escalated and nothing is bought.")]
	if Delegation.acting(model(),Rules.ROLE).is_empty(): lines.append(L.t("Nobody can act as Dock lead, so a firing will be escalated."))
	for kind in model().MATERIALS.size():
		var name: String=L.t(model().MATERIALS[kind])
		var entry: Dictionary=Rules.rule(model(),kind)
		var key: int=kind
		if not drafts.has(kind): drafts[kind]={"below":int(entry.get("below",BELOW[1])),"limit":int(entry.get("limit",LIMITS[2]))}
		var draft: Dictionary=drafts[kind]
		lines.append("")
		if entry.is_empty(): lines.append(L.f("%s · no rule",name))
		else: lines.append(L.f("%s · %s · when free stock is below %d, order up to %s",[name,L.t("on" if entry.on else "off"),int(entry.below),L.money(int(entry.limit))]))
		lines.append("  "+L.f("Draft: below %d, up to %s (an order costs %s)",[draft.below,L.money(draft.limit),L.money(model().material_quote(kind,0))]))
		var next_below: int=next(BELOW,draft.below)
		link(L.f("%s: below %d",[name,next_below]),func():
			drafts[key].below=next_below
			open())
		var next_limit: int=next(LIMITS,draft.limit)
		link(L.f("%s: up to %s",[name,L.money(next_limit)]),func():
			drafts[key].limit=next_limit
			open())
		link(L.f("Set the %s rule",name),func(): act(Rules.set_rule(model(),key,drafts[key].below,drafts[key].limit),open))
		if not entry.is_empty() and entry.on: link(L.f("Switch off the %s rule",name),func(): act(Rules.switch_off(model(),key),open))
		for row in entry.get("firings",[]).slice(-4):
			lines.append("    "+(L.f("Minute %d: ordered for %s",[int(row.minute),L.money(int(row.cost))]) if row.result=="ordered" \
				else L.f("Minute %d: escalated, %s",[int(row.minute),L.dynamic(str(row.note))])))
	link(L.t("Agree a signal to stop"),func(): main.preparation_page.show_signal())
	if back.is_valid(): link(L.t("Back to delegation"),back)
	finish(lines)

static func next(values: Array, current: int) -> int:
	return values[(values.find(current)+1)%values.size()]
