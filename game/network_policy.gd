extends RefCounted
## #1554: an administrator switches off every network feature with one file beside the installed game. The file counts by being
## there; what it says does not matter, so a typing mistake inside it cannot open anything. No setting of the player is asked,
## so a player who may not write to that folder cannot weaken it. docs/DEPLOY.md lists every port and link the game can open.

const FILE="no-network.txt"
const CLOSED="Network features are switched off on this computer: the administrator placed the file no-network.txt beside the game."

## Both are replaced by tests only.
static var folder: String=OS.get_executable_path().get_base_dir()
static var opener: Callable=OS.shell_open

static func closed() -> bool:
	return FileAccess.file_exists(folder.path_join(FILE))

## Follows a web link. Returns the reason when it was not followed.
static func open_link(address: String) -> String:
	if closed(): return CLOSED
	opener.call(address)
	return ""
