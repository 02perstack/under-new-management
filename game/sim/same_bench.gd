extends RefCounted
## #1574: one bench that already works, improved ten times. Each visit shows one layer of waste, and each layer is smaller than the
## one before. A change counts only when timing shows a gain that is larger than its own doubt, so the last seconds need far more
## timing than the first minutes. The bench and its seconds are invented (game/data/same_bench.json).
## The learner's bench is kept in the practice journal: {"done": [{"units", "before", "after", "doubt"}], "pick": -1 or the change
## on trial, "units": how many pumps were timed for it, "tries": changes that were put back}.
const Journal=preload("res://game/sim/practice_journal.gd")
const StandardWork=preload("res://game/sim/standard_work.gd")
const FILE="res://game/data/same_bench.json"
## How many pumps can be timed before and after a change.
const SAMPLES=[10,50,250]
## No two pumps take the same time. Authored: most lie within 5 percent of the mean.
const STEADY=0.9
## The same timing always gives the same figures. With this seed no timing is sure of a gain or a loss that is not there (the suite checks each).
const SEED=1574

static func file() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FILE))

static func fresh() -> Dictionary:
	return {"done":[],"pick":-1,"units":0,"tries":0}

static func kept() -> Dictionary:
	return Journal.read().get("bench",fresh())

static func store(bench: Dictionary) -> String:
	var data: Dictionary=Journal.read()
	data.bench=bench
	return Journal.store(data)

## Seconds for one pump once `done` layers are gone.
static func seconds(data: Dictionary, done: int) -> float:
	return float(data.work)+data.layers.slice(done).reduce(func(sum,layer): return sum+float(layer.seconds),0.0)

## Times `units` pumps before and as many after a change: the two means, the gain and its doubt (twice the standard error of the gain).
static func timed(data: Dictionary, layer: int, pick: int, units: int) -> Dictionary:
	var usual: float=seconds(data,layer)
	var before: Dictionary=StandardWork.stats(StandardWork.cycles(usual,STEADY,units,SEED,"before %d" % layer),usual)
	var after: Dictionary=StandardWork.stats(StandardWork.cycles(usual-float(data.layers[layer].options[pick].saves),STEADY,units,SEED,"after %d %d" % [layer,pick]),usual)
	return {"units":units,"before":before.mean,"after":after.mean,"gain":before.mean-after.mean,"doubt":2.0*sqrt((pow(before.sd,2)+pow(after.sd,2))/units)}

## "gain", "loss", "slower", "unclear", or "none" when even the longest timing shows no difference. One timing in twenty is wrong by
## chance, so a change that looks slower is a loss only after the longest timing.
static func verdict(result: Dictionary) -> String:
	var longest: bool=result.units==SAMPLES[-1]
	if result.gain>result.doubt: return "gain"
	if -result.gain>result.doubt: return "loss" if longest else "slower"
	return "none" if longest else "unclear"

## Minutes of work that a timing watches, before and after together.
static func minutes(data: Dictionary, layer: int, units: int) -> int:
	return roundi(2.0*units*seconds(data,layer)/60.0)
