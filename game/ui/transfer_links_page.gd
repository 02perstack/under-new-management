extends "res://game/ui/desk_page.gd"
## #1298: the TRANSFER LINKS clipboard, opened from Clearance: buy a link against a stated result, then review it.

const Adoption=preload("res://game/sim/transfer_adoption.gd")

var back: Callable
var metric: String="output"
var target: int=2

func open() -> void:
	begin("TRANSFER LINKS","links")
	var lines: Array=[L.t("TRANSFER LINKS"),L.f("A link costs %s and carries batches between two machines. It is measured for %d minutes against the result you name first.",[L.money(Adoption.COST),Adoption.REVIEW_MINUTES])]
	var expected: String=expectation(metric,target)
	lines.append(L.f("Expected result: %s",expected))
	for choice in [["output",next("output")],["queue",next("queue")]]:
		var name: String=choice[0]
		var value: int=choice[1]
		link(L.f("Expect %s",expectation(name,value)),func():
			metric=name
			target=value
			open())
	for pair in Adoption.options(model()).slice(0,6):
		var from: int=pair[0]
		var to: int=pair[1]
		link(L.f("Buy a link from %s to %s",[station(from),station(to)]),func(): act(Adoption.buy(model(),from,to,metric,target),open))
	var links: Array=model().s.get("links",[])
	for index in links.size():
		if not links[index].has("adoption"): continue
		var record: Dictionary=links[index].adoption
		var number: int=index
		lines.append("")
		lines.append(L.f("LINK %d · expected %s",[index+1,expectation(record.metric,int(record.target))]))
		lines.append("  "+L.f("Measured %d min: %d batches out · peak queue %d (%d batch-min) · blocked %d min · outage %d min",[int(record.minutes),int(record.throughput),int(record.peak_queue),int(record.queue_minutes),int(record.blocked_minutes),int(record.outage_minutes)]))
		if int(record.left)>0: lines.append("  "+L.f("Review in %d min",int(record.left)))
		else: lines.append("  "+L.t("The expected result was met." if Adoption.met(record) else "The expected result was not met."))
		if record.decision=="keep": lines.append("  "+L.t("Kept."))
		if Adoption.due(record):
			link(L.f("Keep link %d",index+1),func(): act(Adoption.decide(model(),number,"keep"),open))
			if not record.trained: link(L.f("Retrain the crew on link %d (%s)",[index+1,L.money(Adoption.RETRAIN_COST)]),func(): act(Adoption.decide(model(),number,"retrain"),open))
		link(L.f("Remove link %d",index+1),func(): act(Adoption.decide(model(),number,"remove"),open))
	if back.is_valid(): link(L.t("Back to clearance"),back)
	finish(lines)

func expectation(name: String, value: int) -> String:
	return L.f("at least %d batches out",value) if name=="output" else L.f("no more than %d batches queuing",value)

## The value offered by that metric's button: the next one along when it is already chosen.
func next(name: String) -> int:
	var values: Array=Adoption.METRICS[name]
	return values[(values.find(target)+1)%values.size()] if name==metric else values[1]

func station(index: int) -> String:
	return L.dynamic(model().station_name(model().s.stations[index]))
