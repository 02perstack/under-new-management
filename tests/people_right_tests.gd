extends "res://tests/people_case_tests.gd"
## Epic #1503, told from the side of somebody who depends on others: a right that holds although the manager is wrong (#1626).
const MINE=["a-copy-please"]

func mine(id: String) -> bool:
	return id in MINE

func tales() -> void:
	refused()

## #1626 (ACC-6800): a worker asks for the injury log. A date, a representative or the authority carries the request; goodwill alone does not.
func refused() -> void:
	const CASE="a-copy-please"
	const ROW="ACC-6800"
	true_on_every_road(CASE,ROW,{
		"An hour later the copy":func(c): return c.right_reply==2 and c.right_ask!=3,
		"Monday, five minutes before":func(c): return c.right_reply==2 and c.right_ask==3,
		"had a letter from the authority":func(c): return c.right_reply==3,
		"all four at your clamp. Each time":func(c): return c.right_copy>0,
		"does not say at which machine":func(c): return c.right_reply==1,
		"The copy of the log is in your bag":func(c): return c.right_copy>0,
		"The sheet with the total is in your bag":func(c): return c.right_copy==0,
		"He reads out the four dates":func(c): return c.right_back==2 and c.right_copy>0,
		"He asks for the log in his own name":func(c): return c.right_back==2 and c.right_copy==0,
		"You have a photo of it":func(c): return c.right_back==1 and c.right_ask==1,
		"Ren has the day and the hour":func(c): return c.right_back==1 and c.right_ask==2,
		"You think of a coffee":func(c): return c.right_back==1 and c.right_ask==3,
		"I only remember a coffee":func(c): return c.right_reply==2 and c.right_ask==3,
		"the missed ones are paid":func(c): return c.right_back==1 and c.right_ask!=3,
		"The authority closes the file":func(c): return c.right_back==1 and c.right_ask==3,
		"You had sent the four dates along":func(c): return c.right_back==1 and c.right_copy>0,
		"still has no guard":func(c): return c.right_back==3 and c.right_copy>0,
		"catches Sam's hand":func(c): return c.right_copy==0 and c.right_back!=2,
		"Three weeks later your Saturdays are back":func(c): return c.right_back==2,
		"cost you $420":func(c): return c.right_back==2,
		"cost you $1,680":func(c): return c.right_back==3 or c.right_back==1 and c.right_ask==3,
		"was already over when you read it out":func(c): return c.right_copy==2,
		"29 CFR 1904.35 and 1904.36":func(_c): return true,
		"Where it holds: in the United States":func(_c): return true,
		"no legal advice. No worker representative and no lawyer has checked it":func(_c): return true})
	true_on_every_road(CASE,ROW,{
		"Una hora después la copia":func(c): return c.right_reply==2 and c.right_ask!=3,
		"No dice en qué máquina":func(c): return c.right_reply==1,
		"Pide el registro en su propio nombre":func(c): return c.right_back==2 and c.right_copy==0,
		"Piensas en un café":func(c): return c.right_back==1 and c.right_ask==3,
		"los perdidos se pagan":func(c): return c.right_back==1 and c.right_ask!=3,
		"sigue sin protección":func(c): return c.right_back==3 and c.right_copy>0,
		"le pilla la mano a Sam":func(c): return c.right_copy==0 and c.right_back!=2,
		"Dónde vale: en Estados Unidos":func(_c): return true,
		"no es asesoramiento legal":func(_c): return true},true)
	sums(CASE,ROW,[])
	for picks in all_roads(CASE):
		var end: Dictionary=played(CASE,picks)
		var hurt: bool=end.log.any(func(line): return line.contains("catches Sam's hand"))
		check(end.harm.size()==int(hurt) and ("Sam" in seen(CASE,picks,"crew_today"))!=hurt,"ACC-6800: whoever pays is named, and is not at work: "+str(picks))
		check(end.harm.is_empty() or not good[CASE].call(end.counts),"ACC-6800: no end is good when somebody was hurt: "+str(picks))
	var entry: Dictionary=RoleDay.dilemmas()[CASE]
	check(entry.sources.size()==5 and entry.sources.all(func(row): return row.url.begins_with("https://www.osha.gov/") and row.accessed=="2027-01-01" and not row.title.is_empty()),"ACC-6800: every rule has its source, its address and the day on which it was read")
