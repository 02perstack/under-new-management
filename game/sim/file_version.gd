extends RefCounted
## #2165: a file whose version number this game cannot read is refused with what to do next.
## The table for the release notes is in docs/RELEASE_NOTES.md; tests/file_version_tests.gd keeps it true.

const NEWER:="This file was made by a newer version of the game. Update the game and open the file again. The file was not changed."
const OLDER:="This file has an older version number that this game cannot read. Open it in the version of the game that made it and save it again."

## "" when the number is in range, or is no number at all: the reader's own refusal covers a damaged file.
static func refusal(found, oldest: int=1, newest: int=1) -> String:
	if not (found is int or found is float): return ""
	if found>newest: return NEWER
	return OLDER if found<oldest else ""
