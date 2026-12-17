extends RefCounted
## Issue 1034: settled orders are history. A save keeps them in an append-only log beside the snapshot: one
## JSON line per order, written once, never rewritten or removed. The snapshot keeps the rest of the state and
## names how many orders each line-range covers and how many log bytes it reads. A settled order never changes
## (OrderStatus.is_settled), so each save writes only the orders that settled since the last one.

const OrderStatus=preload("res://game/sim/order_status.gd")

## The first index at or after `from` that is not settled: every order below it is history.
static func settled_through(jobs: Array, from: int) -> int:
	var count: int=from
	while count<jobs.size() and OrderStatus.is_settled(jobs[count]): count+=1
	return count

## Log lines for orders [from, to) of `state`, each tagged with its key ("current" or "ghost") and index.
static func lines(state: Dictionary, key: String, from: int, to: int) -> String:
	var text: String=""
	for index in range(from,to): text+=JSON.stringify({"k":key,"i":index,"job":state.jobs[index]})+"\n"
	return text

## The state as the snapshot stores it: its first `archived` orders live in the log.
static func snapshot(state: Dictionary, archived: int) -> Dictionary:
	if archived==0: return state
	var out: Dictionary=state.duplicate(false)
	out.jobs=state.jobs.slice(archived)
	return out

## The archived orders read back from the log bytes a snapshot names: {"current":[...],"ghost":[...]}, or {}
## when the lines are not exactly the orders the counts promise, in order, from index 0.
static func read(bytes: PackedByteArray, counts: Dictionary) -> Dictionary:
	var rows: Dictionary={"current":[],"ghost":[]}
	for line in bytes.get_string_from_utf8().split("\n",false):
		var row=JSON.parse_string(line)
		if not row is Dictionary or not row.get("k") is String or not rows.has(row.k): return {}
		var list: Array=rows[row.k]
		if int(row.get("i",-1))!=list.size() or not row.get("job") is Dictionary: return {}
		list.append(row.job)
	for key in rows:
		if rows[key].size()!=int(counts.get(key,0)): return {}
	return rows

static func valid_name(name) -> bool:
	return name is String and RegEx.create_from_string("^history-[0-9]+-[0-9]+\\.jsonl$").search(name)!=null

static func new_name() -> String:
	return "history-%d-%d.jsonl" % [int(Time.get_unix_time_from_system()),randi()]
