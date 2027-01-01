extends RefCounted
## #1560: the tests that the learner designed, with what each one measured. It has a file of its own on this device, because the words are
## the learner's; no save, learner record or export of the log exists. What a test ruled out is worked out again when it is shown.
## Data: {"version": 1, "tests": [{"day", "test", "minutes", "cases": [{"stress", "difference"}], "same"}]}, oldest first.
const Experiment=preload("res://game/sim/experiment.gd")
const LearnerRecord=preload("res://game/sim/learner_record.gd")
const Units=preload("res://game/sim/units.gd")
const PATH="user://test_log.json"
const VERSION=1
const MOST=100 # the oldest go first

static func valid(data) -> bool:
	return data is Dictionary and Units.whole(data.get("version"),VERSION,VERSION) and data.get("tests") is Array and data.tests.all(valid_row)

static func valid_row(row) -> bool:
	if not row is Dictionary or not row.get("day") is String or row.day.length()!=10 or not row.get("same") is bool or not Units.whole(row.get("minutes"),0,10000): return false
	if Experiment.own_test(row.get("test")).is_empty() or not row.get("cases") is Array or row.cases.size()>6: return false
	return row.cases.all(valid_case)

static func valid_case(case) -> bool:
	if not case is Dictionary or not Units.whole(case.get("difference"),-1000000000,1000000000) or not case.get("stress") is Dictionary: return false
	return case.stress.keys().all(func(key): return Experiment.STRESS_LIMITS.has(key) and Units.whole(case.stress[key],1,Experiment.STRESS_LIMITS[key]))

## A log that cannot be read is renamed, never overwritten, and an empty one starts.
static func read() -> Array:
	if not FileAccess.file_exists(PATH): return []
	var parsed=LearnerRecord.quiet_parse(FileAccess.get_file_as_string(PATH))
	if valid(parsed): return parsed.tests
	DirAccess.rename_absolute(PATH,"%s.corrupt-%d" % [PATH,int(Time.get_unix_time_from_system())])
	return []

## "" when saved, otherwise the reason.
static func add(outcome: Dictionary) -> String:
	return store((read()+[outcome.merged({"day":Time.get_date_string_from_system()})]).slice(-MOST))

static func delete(row: Dictionary) -> String:
	var tests: Array=read()
	tests.erase(row)
	return store(tests)

static func store(tests: Array) -> String:
	var file=LearnerRecord.new(PATH) # for its safe write only
	file.data={"version":VERSION,"tests":tests}
	return "" if file.save_record() else "Your test could not be saved in the log on this device."
