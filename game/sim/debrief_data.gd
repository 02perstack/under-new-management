extends RefCounted

## #321: what a workshop case debriefs on one board: the learner's recorded prediction, the outcome and the unchanged
## Ghost, for delivery, cash, quality and travel, with the floor moment behind each difference. Everything reads the
## live model, the Ghost copy and the recorded prediction note; the shift report's figures come from the same fields.
const Report=preload("res://game/sim/experiment_report.gd")

## Metric ids in board order. `better` says which direction is better, so a difference can be called ahead or behind.
const METRICS=[
	{"id":"delivery","label":"Delivery on time","better":1,"kinds":["delivery"],"words":["late"]},
	{"id":"cash","label":"Cash","better":1,"kinds":["delivery","shortage"],"words":[]},
	{"id":"quality","label":"First-pass quality","better":1,"kinds":["other","outage"],"words":["rework","fail","hold","quality"]},
	{"id":"travel","label":"Tiles walked","better":-1,"kinds":["handoff"],"words":[]}]

static func value(model, id: String) -> int:
	match id:
		"delivery": return model.on_time()
		"cash": return int(model.s.cash)
		"quality": return int(model.quality_metrics().first_passes)
		_: return int(model.s.travel)

## Text for a metric's value as the shift report words it.
static func describe(model, id: String) -> String:
	match id:
		"delivery": return "%d of %d" % [model.on_time(),model.s.completed]
		"cash": return "$%d" % int(model.s.cash)
		"quality": return "%d of %d" % [model.quality_metrics().first_passes,model.quality_metrics().first_checks]
		_: return "%d" % int(model.s.travel)

## The first logged event of the plan branch that fits the metric, as event_timeline's row (floor cell included); {} if none.
static func moment(model, metric: Dictionary) -> Dictionary:
	var rows: Array=Report.event_timeline(model)
	for row in rows:
		var text: String=str(row.text).to_lower()
		if row.kind in metric.kinds and (metric.words.is_empty() or metric.words.any(func(word): return text.contains(word))): return row
	return {}

## The board for `model` against `ghost`, with the prediction note ("" if none was recorded).
static func gather(model, ghost, prediction: String) -> Dictionary:
	var rows: Array=[]
	for metric in METRICS:
		var mine: int=value(model,metric.id)
		var theirs: int=value(ghost,metric.id) if ghost!=null else mine
		var differs: bool=ghost!=null and mine!=theirs
		rows.append({"id":metric.id,"label":metric.label,"outcome":mine,"ghost":theirs,"outcome_text":describe(model,metric.id),
			"ghost_text":describe(ghost,metric.id) if ghost!=null else "—","differs":differs,
			"ahead":differs and (mine-theirs)*int(metric.better)>0,"moment":moment(model,metric) if differs else {}})
	return {"prediction":prediction,"rows":rows,"has_ghost":ghost!=null}
