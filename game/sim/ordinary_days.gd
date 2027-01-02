extends RefCounted
## #1679: one invented line and its daily output, in per cent of the plan. The days are drawn once from a fixed seed: no day has a
## reason. A learner who reacts to a day changes the released work by that day's gap to the usual, and the change stays. Both ways are
## computed from the same days. Nothing is saved.
const USUAL=75
const SPREAD=5.0
const MOST=12 # no draw is further from the usual than this, so every output stays between 0 and 100
const SEED=1679
const SEEN=30    # days shown before the learner judges any day
const WATCHED=10 # days the learner decides
const LONG=200   # days of the long comparison
const ROW=8      # days in a row on one side that are a sign
## Three short lines to judge: where its days begin in the draws, the points by which it really changed, and from which day, from 0.
const LINES=[{"start":197,"change":0,"from":0},{"start":121,"change":7,"from":3},{"start":79,"change":-20,"from":6}]
const JUDGED=12  # days of each that the learner sees
const MEASURED=5 # days after the sign whose average gap is corrected
const AFTER=42   # days of the line that is corrected

## How far each day lies from the usual.
static func draws() -> Array:
	var rng:=RandomNumberGenerator.new()
	rng.seed=SEED
	return range(SEEN+LONG).map(func(_i): return clampi(roundi(rng.randfn(0.0,SPREAD)),-MOST,MOST))

static func seen() -> Array:
	return draws().slice(0,SEEN).map(func(draw): return USUAL+draw)

static func mean(values: Array) -> float:
	return values.reduce(func(sum,value): return sum+value,0.0)/values.size()

## What the learner has to go by: the average of the days seen, and how far a day may lie from it by chance (2.66 mean moving ranges).
static func aim() -> int:
	return roundi(mean(seen()))

static func limit() -> int:
	var days: Array=seen()
	return roundi(2.66*mean(range(1,days.size()).map(func(i): return absi(days[i]-days[i-1]))))

## The output of the watched days. `reacts` says for each day whether the learner reacted to it; days beyond it are waited out.
static func run(count: int, reacts: Array) -> Array:
	var all: Array=draws()
	var to_aim: int=aim()
	var setting: int=0
	var out: Array=[]
	for i in count:
		var value: int=USUAL+all[SEEN+i]+setting
		out.append(value)
		if i<reacts.size() and reacts[i]: setting-=value-to_aim
	return out

static func every_day(count: int) -> Array:
	return range(count).map(func(_i): return true)

## The mean distance from the usual, in points.
static func off(values: Array) -> float:
	var to_aim: int=aim()
	return mean(values.map(func(value): return absf(value-to_aim)))

## The first day, from 0, that chance does not explain: outside the limit, or the eighth in a row on one side. -1 when none does.
static func signal_day(values: Array) -> int:
	var to_aim: int=aim()
	var side: int=0
	var row: int=0
	for i in values.size():
		var now: int=signi(values[i]-to_aim)
		row=row+1 if now==side else 1
		side=now
		if absi(values[i]-to_aim)>limit() or (now!=0 and row>=ROW): return i
	return -1

## The first days of one of the LINES.
static func line(at: int, count: int=JUDGED) -> Array:
	var one: Dictionary=LINES[at]
	var all: Array=draws()
	return range(count).map(func(i): return USUAL+all[int(one.start)+i]+(int(one.change) if i>=int(one.from) else 0))

## How far the day of the sign alone lies from the usual, and how far the average of the MEASURED days after it does. The sign came because
## its day was far out, so the chance of that day is in the first figure.
static func gaps(days: Array, signal_at: int) -> Array:
	return [days[signal_at]-aim(),roundi(mean(days.slice(signal_at+1,signal_at+1+MEASURED)))-aim()]

## The same fall, begun on every day of the long comparison: by how much each of the two corrections misses it on average.
static func misses(change: int) -> Dictionary:
	var all: Array=draws()
	var found: Dictionary={"starts":LONG-2*MEASURED,"one":0.0,"several":0.0}
	for start in found.starts:
		var days: Array=all.slice(SEEN+start).map(func(draw): return USUAL+draw+change)
		var signal_at: int=0
		while absi(days[signal_at]-aim())<=limit(): signal_at+=1
		var both: Array=gaps(days,signal_at)
		found.one+=absf(both[0]-change)/found.starts
		found.several+=absf(both[1]-change)/found.starts
	return found
