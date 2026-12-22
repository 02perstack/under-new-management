extends "res://game/ui/desk_page.gd"
## #1288: the SUCCESSION PLAN page, opened from Delegation: who is being prepared for each duty, and which
## minutes of the next shift each duty is covered if one named person is away.

const Delegation=preload("res://game/sim/delegation.gd")
const NEXT={
	"untrained":"They need a signed-off process first. Start supervised practice for them on the Crew page.",
	"in practice":"Their practice is running. It needs a sign-off when it ends.",
	"awaiting sign-off":"Sign off their practice on the Crew page.",
	"needs handover":"They have the skill. They still need the holder's time to take over.",
	"in handover":"Neither person is on production until the handover ends.",
	"ready":"They can act when the holder and the backup are both away.",
	"left the company":"Name someone else.",
}

var back: Callable
## The person planned to be away next shift, or -1.
var away: int=-1

func open() -> void:
	begin("SUCCESSION PLAN","delegation")
	var lines: Array=[L.t("SUCCESSION PLAN"),L.t("A successor is prepared to take a duty over. Preparing them costs working minutes now.")]
	var roles: Dictionary=model().s.get(Delegation.KEY,{}).get("roles",{})
	if roles.is_empty(): lines.append(L.t("Nobody holds a duty yet. Appoint leads on the delegation page first."))
	for role in Delegation.ROLE_ORDER:
		if not roles.has(role): continue
		var key: String=role
		var entry: Dictionary=roles[role]
		var title: String=L.t(Delegation.ROLES[role].title)
		var state: String=Delegation.successor_state(model(),role)
		var current: int=int(entry.get("successor",{}).get("worker",-1))
		lines.append("")
		lines.append(L.f("%s · holder %s · backup %s",[title,worker_name(int(entry.holder)),worker_name(int(entry.backup))]))
		if state.is_empty(): lines.append("  "+L.t("No successor named."))
		else: lines.append("  "+L.f("Successor %s: %s. %s",[worker_name(current),L.t(state),L.t(NEXT[state])]))
		if state=="needs handover":
			link(L.f("Hand over %s: %d minutes of %s and %s",[title,Delegation.HANDOVER_MINUTES,worker_name(int(entry.holder)),worker_name(current)]),func(): act(Delegation.start_handover(model(),key),open))
		var next: int=next_person(current,[int(entry.holder)])
		if state!="in handover" and next>=0 and next!=current:
			link(L.f("%s successor: choose %s",[title,worker_name(next)]),func(): act(Delegation.name_successor(model(),key,next),open))
	if not roles.is_empty():
		lines.append("")
		lines.append(L.f("NEXT SHIFT IF %s IS AWAY",worker_name(away)) if away>=0 else L.t("NEXT SHIFT WITH NOBODY EXTRA AWAY"))
		for row in Delegation.duty_cover(model(),[away] if away>=0 else []):
			var by: Array=row.by.keys().map(func(index): return "%s %dm" % [worker_name(index),row.by[index]])
			lines.append("  "+L.f("%s: covered %dm, uncovered %dm",[L.t(Delegation.ROLES[row.role].title),row.covered,row.uncovered])+(" ("+", ".join(by)+")" if not by.is_empty() else ""))
		lines.append("  "+L.t("One person can stand in for one duty at a time."))
		link(L.f("Away next shift: %s (change)",worker_name(away)),func():
			away=next_person(away,[],true)
			open())
	if back.is_valid(): link(L.t("Back to delegation"),back)
	finish(lines)

## The next person after `current` who still works here and is not skipped; `nobody` allows -1 after the last one.
func next_person(current: int, skip: Array, nobody: bool=false) -> int:
	var people: Array=range(model().s.workers.size()).filter(func(index): return index not in skip and not model().s.workers[index].has("departed"))
	if nobody: people.append(-1)
	return people[(people.find(current)+1)%people.size()] if not people.is_empty() else -1
