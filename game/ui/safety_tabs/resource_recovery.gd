extends RefCounted
## #449: what to do with the material the business has written off as scrap. Shows every option's
## trade-offs side by side and records the strategy the player chooses; no money moves.

const Recovery=preload("res://game/sim/safety_recovery.gd")
const L=preload("res://game/ui/localization.gd")

const TITLE="Resource recovery"

## With no scrap recorded yet the options are compared on this much, labelled as an example.
const EXAMPLE_KG=100

var choice: int=0

func build(ui, lines: Array) -> void:
	var model=ui.model()
	lines.append(L.t("Draft, not reviewed by a qualified person; sources not yet recorded"))
	lines.append(L.t("What is real here: the amount comes from the scrap this business has recorded. What is not: every price, labour time and carbon figure is a teaching value, the results are a projection, and choosing a strategy records it without moving money or using anyone's time."))
	lines.append(L.t("At a real workplace: weigh one week's waste by material, ask your collector what each stream costs or pays, and time the sorting before you promise a saving. Waste that could be hazardous is not a recovery choice: keep it separate and follow your local rules."))
	var kg: int=Recovery.stream_kg(model)
	lines.append("")
	if kg==0:
		lines.append(L.f("NO SCRAP RECORDED YET · there is nothing to choose for. The figures below are an example on %d kg, so you can see the trade-offs first.",EXAMPLE_KG))
	else:
		lines.append(L.f("THE TRADE-OFFS · %d kg written off as scrap so far, all sites",kg))
	var rows: Array=Recovery.trade_offs(model,-1,"",EXAMPLE_KG if kg==0 else kg)
	for row in rows:
		lines.append("  "+L.t(row.title))
		lines.append("    "+describe(model,row))
	lines.append(L.f("Current strategy: %s",L.t("none") if Recovery.chosen(model).is_empty() else L.t(Recovery.OPTIONS[Recovery.chosen(model)].title)))
	choice=choice%rows.size()
	var row: Dictionary=rows[choice]
	ui.link(L.f("Option: %s (change)",L.t(row.title)),func():
		choice+=1
		ui.open())
	ui.link(L.f("Choose: %s",L.t(row.title)),func(): pick(ui,row,rows,kg))

func describe(model, row: Dictionary) -> String:
	return L.f("cost %s · value back %s · net %s · labour %d min · to landfill %d kg · carbon avoided %d kg CO2e",[money(model,row.cost_cents),money(model,row.value_cents),money(model,row.net_cents),row.minutes,row.landfill_kg,row.co2e_avoided_kg])

func money(model, cents: int) -> String:
	return ("-" if cents<0 else "")+model.dollars(absi(cents)/100)

## Records the choice and says what it gains and gives up against the other options.
func pick(ui, row: Dictionary, rows: Array, kg: int) -> void:
	var model=ui.model()
	var message: String=Recovery.choose(model,row.option)
	if kg==0:
		ui.say(message,true,[L.t("What to do next: come back when some material has been scrapped. A strategy chosen before you know what you throw away is a guess.")])
		return
	var extra: Array=[L.f("Projected: %s",describe(model,row))]
	var richest: Dictionary=rows[0]
	var lightest: Dictionary=rows[0]
	for other in rows:
		if other.net_cents>richest.net_cents: richest=other
		if other.minutes<lightest.minutes: lightest=other
	if row.net_cents<richest.net_cents:
		extra.append(L.f("You gave up %s: %s would net that much more, for %d more minutes of labour.",[money(model,richest.net_cents-row.net_cents),L.t(richest.title),maxi(0,richest.minutes-row.minutes)]))
	if row.minutes>lightest.minutes:
		extra.append(L.f("It asks for %d minutes of somebody's time. If nobody is given that time, the sorting will not happen.",row.minutes))
	if row.landfill_kg>0:
		extra.append(L.f("%d kg still goes to landfill, and no carbon is avoided on it.",row.landfill_kg))
	ui.say(message,false,extra)
