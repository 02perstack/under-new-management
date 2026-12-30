extends "res://game/ui/desk_page.gd"
## #1758: the scrap page of the safety and quality desk. Where scrap came from, and what each idea for offcuts, packaging
## and returned products brings and costs, the ones that do not pay as plainly as the others. Rules: scrap_trail.gd.
const Scrap=preload("res://game/sim/scrap_trail.gd")
const Crisis=preload("res://game/sim/public_crisis.gd")
const DRAFT="Draft, not reviewed. Prices, trips and minutes are example values; the amounts are your own."
const WAYS={"reuse":"Use again","sale":"Sell","repair":"Repair"}

func desk_title() -> String:
	return "SAFETY AND QUALITY DESK"

func open() -> void:
	begin("SCRAP AND ITS SECOND LIFE","scrap")
	var lines: Array=[L.t("SCRAP AND ITS SECOND LIFE · where it comes from, and what it is still worth"),L.t(DRAFT),"",L.t("WHERE THE SCRAP CAME FROM")]
	var causes: Array=Scrap.causes(model())
	if causes.is_empty(): lines.append("  "+L.t("Nothing has been written off yet."))
	for row in causes:
		lines.append("  "+L.f("%s · %s",[L.money_cents(int(row.cents)/100.0),L.f(row.text,row.values.map(func(value): return L.dynamic(value)))])+(" "+L.f("(%d times)",int(row.times)) if int(row.times)>1 else ""))
		lines.append("    "+L.f("What would stop it: %s",L.t(row.next)))
	if not causes.is_empty(): lines.append("  "+L.t("Scrap that is never made is worth more than every idea below."))
	var person: int=Crisis.clerk(model())
	for stream in Scrap.STREAMS:
		var rows: Array=Scrap.ideas(model(),stream)
		lines.append("")
		lines.append(L.f("%s · %s",[L.t(Scrap.STREAMS[stream]),L.f("none yet, so these are examples on %s",amount(stream,int(Scrap.EXAMPLE[stream]))) if rows[0].example else L.f("%s here now",amount(stream,int(Scrap.pile(model(),stream).amount)))]))
		for row in rows:
			lines.append("  "+L.f("%s: %s",[L.t(WAYS[row.way]),L.t(row.text)]))
			lines.append("    "+L.f("%s: brings %s, trip %s, %d minutes of work worth %s",[amount(stream,int(row.amount)),L.money_cents(row.value_cents/100.0),L.money_cents(row.trip_cents/100.0),int(row.minutes),L.money_cents(row.labour_cents/100.0)]))
			lines.append("    "+verdict(stream,row))
			if Scrap.issue(model(),row.id,person).is_empty():
				var id: String=row.id
				link(L.f("%s (%s)",[L.t(row.text),gain(int(row.net_cents))]),func(): act(carry_out(id,person),open))
	var done: Array=model().s.get(Scrap.KEY,{}).get("done",[])
	if not done.is_empty(): lines.append_array(["",L.t("WHAT YOU TRIED")])
	for index in range(done.size()-1,-1,-1):
		var row: Dictionary=done[index]
		lines.append("  "+L.f("Minute %d · %s · %s: %s",[int(row.minute),L.t(Scrap.IDEAS[row.idea].text),amount(Scrap.IDEAS[row.idea].stream,int(row.amount)),gain(int(row.net_cents))]))
	lines.append_array(["",L.t("At a real workplace: keep a week of offcuts in one crate before anybody throws them out, because each one looks small. Try an idea once, measure it, and only then make it a rule.")])
	link(L.t("Environment against cost"),main.operations_desk.show_environment).set_meta("way_back",true)
	link(L.t("Safety and quality desk"),main.operations_desk.open_desk).set_meta("way_back",true)
	finish(lines)

func amount(stream: String, count: int) -> String:
	return L.f("%s kg",L.number(count)) if stream!="returns" else (L.t("1 product") if count==1 else L.f("%d products",count))

func gain(cents: int) -> String:
	return L.f("gains %s",L.money_cents(cents/100.0)) if cents>0 else L.f("loses %s",L.money_cents(-cents/100.0))

## An idea that does not pay says so, and from how much it would.
func verdict(stream: String, row: Dictionary) -> String:
	if int(row.net_cents)>0: return L.f("Pays: %s.",gain(int(row.net_cents)))
	if int(row.from)<0: return L.f("Does not pay: %s, and more of it does not help within one round.",gain(int(row.net_cents)))
	return L.f("Does not pay yet: %s. It pays from %s.",[gain(int(row.net_cents)),amount(stream,int(row.from))])

func carry_out(id: String, person: int) -> String:
	var refused: String=Scrap.carry_out(model(),id,person)
	return refused if not refused.is_empty() else L.f("%s did it. Look under What you tried.",worker_name(person))
