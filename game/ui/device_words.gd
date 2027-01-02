extends RefCounted
## #2181, #2182: a line that tells the player what to press names what the input in use has: keys and a mouse, a finger or a
## controller. The line for keys and mouse is the key here; a hand without a line of its own gets that one.
## A finger's first tap shows what it holds on a tile and the second places it (placement_tool.gd, shows_first).

const L=preload("res://game/ui/localization.gd")
const Placement=preload("res://game/sim/site_placement.gd")

## The input used last: keys, touch or pad. floor_3d.gd keeps it.
static var hand: String="keys"

const WORDS={
	# in the hand
	"Click to place":{"touch":"One tap shows it on a tile, a second tap there places it","pad":"Y opens the floor cursor, A places"},
	"Enter places":{"pad":"A places"},
	"%s · %s rotates":{"touch":"%s · Rotate turns it","pad":"%s · Rotate turns it"},
	"Choose a machine. Press %s for keyboard placement.":{"touch":"Choose a machine.","pad":"Choose a machine. Y opens the floor cursor."},
	"Placing %s (%d × %d tiles). Click a tile or press %s for the floor cursor; R rotates.":{
		"touch":"Placing %s (%d × %d tiles). One tap shows it on a tile, a second tap there places it. Rotate turns it.",
		"pad":"Placing %s (%d × %d tiles). Y opens the floor cursor and A places. Rotate turns it."},
	Placement.TEXT.placing:{
		"touch":"Placing %s (%d × %d tiles) for %s. One tap shows it on a tile, a second tap there places it. Rotate turns it.",
		"pad":"Placing %s (%d × %d tiles) for %s. Y opens the floor cursor and A places. Rotate turns it."},
	Placement.TEXT.ready:{"touch":"Fits. %s · One tap shows it on a tile, a second tap there places it · Rotate turns it","pad":"Fits. %s · A places · Rotate turns it"},
	Placement.TEXT.moving:{"touch":"Moving %s · one tap shows it on a tile, a second tap there places it · Rotate turns it","pad":"Moving %s · A places · Rotate turns it · B cancels"},
	"Placing %s: %s. Click or Enter places; R rotates; Escape cancels.":{"touch":"Placing %s: %s. One tap shows it on a tile, a second tap there places it. Rotate turns it.","pad":"Placing %s: %s. A places; Rotate turns it; B cancels."},
	"Moving %s: %s. Click or Enter places; R rotates; Escape cancels.":{"touch":"Moving %s: %s. One tap shows it on a tile, a second tap there places it. Rotate turns it.","pad":"Moving %s: %s. A places; Rotate turns it; B cancels."},
	"Placing %s for %s. Click a floor tile for its corner; Escape cancels.":{"touch":"Placing %s for %s. One tap on a tile shows its corner there, a second tap places it.","pad":"Placing %s for %s. Choose the tile for its corner and press A; B cancels."},
	# doors, windows, rooms and walls
	"Click a floor tile beside a wall. R or a right click chooses the next wall.":{"touch":"Tap a floor tile beside a wall. Rotate chooses the next wall, a second tap builds.","pad":"Choose a floor tile beside a wall and press A. Rotate chooses the next wall."},
	"R or a right click chooses the next wall.":{"touch":"Rotate chooses the next wall, a second tap builds.","pad":"Rotate chooses the next wall, A builds."},
	"Click to wall up this window for %s.":{"touch":"A second tap walls up this window for %s.","pad":"A walls up this window for %s."},
	"Click twice to wall it up for %s.":{"touch":"Tap it twice more to wall it up for %s.","pad":"Press A twice to wall it up for %s."},
	"Click again to wall it up for %s.":{"touch":"Tap again to wall it up for %s.","pad":"Press A again to wall it up for %s."},
	"%d tiles · %s. Click or drag to add, right-click or Ctrl to erase, then Build.":{"touch":"%d tiles · %s. Tap or drag to add, then Build.","pad":"%d tiles · %s. Then Build."},
	"Click or drag on the floor to paint the room.":{"touch":"Tap or drag on the floor to paint the room."},
	"Drag a wall, or choose one with R and move it with [ and ]. Build starts the work.":{"touch":"Drag a wall. Build starts the work.","pad":"Rotate chooses a wall. A controller cannot move it yet: that needs a mouse, a finger or a keyboard."},
	"Select the first corner. Click a tile or use the floor cursor and Enter; Escape cancels.":{"touch":"Select the first corner: tap a tile.","pad":"Select the first corner with the floor cursor (Y) and A; B cancels."},
	"Rectangle %d × %d tiles. Select the opposite corner; Escape cancels.":{"touch":"Select the opposite corner: tap a tile.","pad":"Rectangle %d × %d tiles. Select the opposite corner; B cancels."},
	# what was done, and what to choose
	"Copied %s. Ctrl+V pastes it at a floor tile.":{"touch":"Copied %s. To place a copy, press Pick up a copy and then tap the machine.","pad":"Copied %s. To place a copy, press Pick up a copy, then A on the machine."},
	"Choose things one by one. A second click takes one out again.":{"touch":"Choose things one by one. A second tap takes one out again.","pad":"Choose things one by one with A. A second press takes one out again."},
	"Machines removed: %d. Resale credit: %s. Ctrl+Z brings them back.":{"touch":"Machines removed: %d. Resale credit: %s. Undo brings them back.","pad":"Machines removed: %d. Resale credit: %s. Undo brings them back."},
	"Only machines can be selected together on the running floor. Click a room or another item alone.":{"touch":"Only machines can be selected together on the running floor. Tap a room or another item alone.","pad":"Only machines can be selected together on the running floor. Choose a room or another item alone."},
	"Moved %s. Ctrl+Z undoes the whole move.":{"touch":"Moved %s. Undo takes the whole move back.","pad":"Moved %s. Undo takes the whole move back."},
	"Placed %s. Ctrl+Z undoes the whole paste.":{"touch":"Placed %s. Undo takes the whole paste back.","pad":"Placed %s. Undo takes the whole paste back."},
	"Select: click a machine, order marker or person on the floor.":{"touch":"Select: tap a machine, order marker or person on the floor.","pad":"Select: press Y, go to a machine, order marker or person and press A."},
	"Click a machine or a person on the floor to inspect it.":{"touch":"Tap a machine or a person on the floor to inspect it.","pad":"Press Y, go to a machine or a person and press A to inspect it."},
	# selected on the floor
	Placement.TEXT.selected:{"touch":"%s selected · Remove dismantles it for a %s refund · Move picks it up (%s)","pad":"%s selected · Remove dismantles it for a %s refund · Move picks it up (%s)"},
	Placement.TEXT.room_selected:{"touch":"%s selected · tap it again for room works: resize, renovate, demolish · Move picks it up (%s)","pad":"%s selected · press A again for room works: resize, renovate, demolish · Move picks it up (%s)"},
	"%d of %d here: %s. Click again or press C for the next, Shift for the previous.":{"touch":"%d of %d here: %s. Tap again for the next.","pad":"%d of %d here: %s. Press A again for the next."},
	" Enter inspects the placed machine. Tab returns to tools.":{"pad":" A inspects the placed machine. The shoulder buttons return to the tools."},
	"Floor cursor: arrows move, Enter inspects, Tab returns to controls.":{"touch":"Floor cursor: tap a tile to look at it.","pad":"Floor cursor: the D-pad moves, A inspects, the shoulder buttons return to the controls."},
	"Floor cursor closed. Tab moves through controls.":{"touch":"Floor cursor closed.","pad":"Floor cursor closed. The shoulder buttons move through the controls."},
	"Photo mode: hide the interface and pause (Enter saves, Escape leaves)":{"touch":"Photo mode: hide the interface and pause (two buttons take the picture and leave)","pad":"Photo mode: hide the interface and pause (A saves, B leaves)"},
	# the 3D view
	"Live 3D picture of your floor · drag to turn · wheel to zoom · arrows or W A S D to move. Buildings and plants outside are scenery.":{"touch":"Live 3D picture of your floor · one finger turns it · two fingers move and zoom it. Buildings and plants outside are scenery.","pad":"Live 3D picture of your floor · Turn left, Turn right and Zoom in on the bar · the right stick moves. Buildings and plants outside are scenery."},
	"Pick a model · drag to turn · wheel to zoom. Drafts: nobody has reviewed their technical accuracy.":{"touch":"Pick a model · one finger turns it · two fingers zoom. Drafts: nobody has reviewed their technical accuracy.","pad":"Pick a model · Turn left, Turn right and Zoom in on the bar. Drafts: nobody has reviewed their technical accuracy."},
	"Example model: %s · drag to turn · wheel to zoom · arrows or W A S D to move. Drafts: nobody has reviewed their technical accuracy.":{"touch":"Example model: %s · one finger turns it · two fingers move and zoom it. Drafts: nobody has reviewed their technical accuracy.","pad":"Example model: %s · Turn left, Turn right and Zoom in on the bar · the right stick moves. Drafts: nobody has reviewed their technical accuracy."},
	"Where is the danger? Click on the model.":{"touch":"Where is the danger? Tap the model.","pad":"Where is the danger? Look for it, then press “Show the danger”."},
	# the guided first shift
	"1 / 4   Look at a machine\nClick a machine on the floor to see how it is doing.":{"touch":"1 / 4   Look at a machine\nTap a machine on the floor to see how it is doing.",
		"pad":"1 / 4   Look at a machine\nPress Y, go to a machine with the D-pad and press A to see how it is doing."},
	"2 / 4   Move a machine\nClick Assembly, press Move, then pick the taped tile closer to Cutting.":{"touch":"2 / 4   Move a machine\nTap Assembly and press Move. Then tap the taped tile closer to Cutting twice: to see it there, and to place it.",
		"pad":"2 / 4   Move a machine\nPress A on Assembly, then Move, then A on the taped tile closer to Cutting. Y opens the floor cursor."},
	"Click Assembly, press Move, then pick the taped tile closer to Cutting.":{"touch":"Tap Assembly and press Move. Then tap the taped tile closer to Cutting twice: to see it there, and to place it.",
		"pad":"Press A on Assembly, then Move, then A on the taped tile closer to Cutting. Y opens the floor cursor."},
	"Click a machine to see how it is doing. Start with Cutting.":{"touch":"Tap a machine to see how it is doing. Start with Cutting.","pad":"Press Y, go to a machine with the D-pad and press A to see how it is doing. Start with Cutting."},
	"Now click the taped tile, closer to Cutting.":{"touch":"Now tap the taped tile, closer to Cutting, twice: to see it there, and to place it.","pad":"Now press A on the taped tile, closer to Cutting."},
}

## The English line for the input in use.
static func of(text: String) -> String: return WORDS.get(text,{}).get(hand,text)

## The same in the player's language. A line that names no key may have fewer places to fill at its end.
static func say(text: String, args: Array=[]) -> String:
	var line: String=of(text)
	return L.t(line) if args.is_empty() or not line.contains("%") else L.f(line,args.slice(0,line.count("%")))
