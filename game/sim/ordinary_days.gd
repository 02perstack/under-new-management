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
const FALL=20    # the real change: points the output loses
const FALL_AT=10 # and the watched day, from 0, on which it begins
const AFTER=40   # watched days of the real change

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
static func run(count: int, reacts: Array, fall: int=0) -> Array:
	var all: Array=draws()
	var to_aim: int=aim()
	var setting: int=0
	var out: Array=[]
	for i in count:
		var value: int=USUAL+all[SEEN+i]+setting-(fall if i>=FALL_AT else 0)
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
		if absi(values[i]-to_aim)>limit() or (now!=0 and row>=8): return i
	return -1
