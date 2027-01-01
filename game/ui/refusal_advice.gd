extends RefCounted
## #69: what to do about a refusal that only says what is wrong. One table, so the simulation's reasons stay unchanged.
const L=preload("res://game/ui/localization.gd")

const NEXT={
	"A machine or its service tile is there.":"Choose another tile.",
	"A belt runs over that tile.":"Choose another tile, or remove the belt first.",
	"Another placed item is there.":"Choose another tile, or move that item first.",
	"A warehouse rack face is there.":"Choose another tile.",
	"A belt crosses a machine footprint.":"Redraw the belt around the machine.",
	"Belt tiles must be unique and on the factory floor.":"Draw each floor tile once.",
	"Belt tiles must be edge-adjacent.":"Draw the belt one neighbouring tile at a time.",
	"Belt interiors cannot overlap other handoffs.":"Route this belt around the other one.",
	"This site already has %d placed items.":"Dismantle one you no longer use.",
	"Areas are 1 to %d tiles per side.":"Press [ to make it smaller.",
	"Walls cannot cross marked zones or structure.":"Choose another tile.",
	"The warehouse already has %d rack locations.":"Dismantle an empty rack first.",
	"The fleet already has %d units.":"Sell an idle unit by dismantling it first.",
	"Dock doors go on an outer wall.":"Pick a tile along the edge of the building.",
	"The site already has %d dock doors.":"Dismantle a door first.",
	"Another floor marking is there.":"Choose another tile.",
	"The site already has %d rooms.":"Demolish a room from its Room works panel first.",
	"Rooms may not overlap.":"Move it, or press [ to make it smaller.",
	"Rooms may not overlap: %s is in the way.":"Choose another tile.",
	"A room needs at least one floor tile.":"Move it inside the building.",
	"A crane runway bay is at least 2 × 2 tiles.":"Press ] to make it larger.",
	"Crane runway bays may not overlap.":"Choose another tile.",
	"Own vehicles load at an outbound or shared door.":"Choose such a door, or build one first.",
	"A vehicle is already parked at %s.":"Choose another door.",
	"That room does not fit the site plan.":"Move or resize it.",
	"That wall does not fit the site plan.":"Choose another tile.",
	"This site's fleet needs at least one unit.":"Buy another unit before removing this one.",
	"A truck is booked at %s.":"Wait for it to leave, then try again.",
	"A unit is on duty at %s.":"Wait for it to finish, then try again.",
	"%s is in use.":"Wait for it to be free, then try again.",
	"This exercise uses fixed machine IDs for incident records. Relocate machines instead.":"Use Relocate on the machine card.",
	"There is no layout edit to undo.":"Make a change in Build first.",
	"There is no layout edit to redo.":"Undo a change first.",
	"Undo requires an unchanged floor and no elapsed time.":"Change the item by hand instead.",
	"Redo requires an unchanged floor and no elapsed time.":"Make the change again by hand.",
	"A maintenance work order already covers this machine.":"Open Maintenance to follow it.",
	"Repair is already underway.":"Wait for it to finish.",
	"A spare part is already on order.":"Wait for it to arrive.",
	"This station already has a fit fixture.":"Pick another station.",
	"Equipment fully upgraded.":"Spend on another machine.",
	"This station has no pending service.":"Schedule service first.",
	"Service is already scheduled for minute %d.":"Run the shift until then.",
	"This machine has no interrupted assignment.":"Select the machine that shows a pause.",
	"Quick-change tooling is already installed.":"Pick another machine.",
	"Quick-change tooling costs $360.":"Wait for customer payments.",
	"Controls are being checked. Earliest sign-off is minute %d.":"Run the shift until then, then sign off.",
	"A qualified worker must be available to verify the controls.":"Wait for one to finish, or train another.",
	"Coaching needs an available Assembly worker.":"Wait for one to finish their order.",
	"Training requires an available worker.":"Wait until this person finishes their task.",
	"Training requires $300.":"Wait for customer payments.",
	"Already qualified for every process in this workplace.":"Train someone else.",
	"No available qualified backup can reach this work.":"Train a second person, or clear the path.",
	"That is over your budget or your cash.":"Press Budget to raise it, or choose a cheaper control.",
	"Say why in 1–160 characters.":"Type it in the box on this page, then press the button again.",
	"The crew changed. Reopen the roster.":"Close this page and open the roster again.",
	"A bid is already booked for next shift.":"Start that shift before booking another.",
	"One bid is already booked for next shift.":"Start that shift before booking another.",
	"Expansion is already underway.":"Meet its commissioning requirements first.",
	"Expansion needs trust 2/6 and %s.":"Deliver on time and collect payments.",
	"Bridge funding requires cash below %s.":"Use it only if cash drops that low.",
	"The one-time bridge has already been used.":"Open the recovery plan instead.",
	"Only %d of %d %s are free to reserve for %s.":"Reorder it, or reserve a smaller quantity.",
	"Staging is full (%d of %d). Load %s stays at packing.":"Ship a staged load, or add staging space.",
	"Load %s is still being packed until minute %d.":"Run the shift until then.",
	"Load %s is not in staging.":"Move it to staging first.",
	"Load %s is already on a shipment.":"Pick another load.",
	"No floor position left for load %s: it needs %d, %d free.":"Leave a load for the next shipment, or choose a larger vehicle.",
	"Payload %d kg of %d kg: load %s adds %d kg.":"Leave a load for the next shipment, or choose a larger vehicle.",
	"Choose at least one staged load.":"Move a packed load to staging first.",
	"This site has no outbound picks.":"Open the picking shift practice site to try them.",
	"This shift's picks are already made.":"Start the next shift for new picks.",
	"No picks have been made yet.":"Pick the shift's orders first.",
	"Time the paper counts in this zone first.":"Choose Compare scanning with paper, then run the shift.",
	"Not enough cash for a scanner.":"Wait for customer payments.",
	"Choose an available person during an open shift.":"Wait for one to finish their task.",
	"Purchasing is available in new business campaigns.":"Open Menu, choose Main menu, then Play to start a campaign.",
	"Customer bids are available in campaign businesses.":"Open Menu, choose Main menu, then Play to start a campaign.",
}

## The refusal with its advice, in the player's language. Unknown or already helpful reasons pass unchanged.
static func add(message: String) -> String:
	for reason in NEXT:
		var forms: Array=[reason,L.t(reason),L.dynamic(reason)]
		# The player reads the minute as a clock time: "until 08:40", "hasta las 08:40".
		if reason.contains("minute %d"): forms.append(L.dynamic(reason.replace("minute %d","minute 0")).replace("las 08:00","%s").replace("08:00","%s"))
		for form in forms:
			if fills(message,form): return "%s %s" % [message,L.t(NEXT[reason])]
	return message

## True when `message` is `form` with its %s and %d filled in, whatever follows it.
static func fills(message: String, form: String) -> bool:
	var parts: PackedStringArray=form.replace("%d","%s").split("%s")
	if parts.size()==1: return message==form
	if parts[0].is_empty():
		if not message.ends_with(parts[-1]): return false
	elif not message.begins_with(parts[0]): return false
	var at: int=0
	for part in parts:
		if part.is_empty(): continue
		at=message.find(part,at)
		if at<0: return false
		at+=part.length()
	return true
