extends "res://tests/people_case_tests.gd"
## Epic #1503, told from the side of somebody who depends on others: a right that holds although the manager is wrong (#1626).
const MINE=["a-copy-please","the-table-at-the-gate","the-list-on-the-door"]

func mine(id: String) -> bool:
	return id in MINE

func tales() -> void:
	refused()
	table()
	door()

## #1642 (ACC-6805): two memories of one event, both right in part, mended over four chapters, and the end says what stays open.
func door() -> void:
	const CASE="the-list-on-the-door"
	const ROW="ACC-6805"
	var moments: Array=RoleDay.dilemmas()[CASE].moments
	check(moments.size()==4 and range(1,4).all(func(at): return int(moments[at].at)>int(moments[at-1].at)),ROW+": four chapters, one after the other")
	var first: String=played(CASE,[]).prompt
	check(first.contains("Ren") and first.contains("a tenth of our pay") and first.contains("Oda") and first.contains("while we slept"),ROW+": both memories stand on the first page, in the words of those who have them")
	true_on_every_road(CASE,ROW,{
		"Still open: whether a decision taken while the night shift slept was fair":func(_c): return true,
		"Still open: the two who never came back":func(_c): return true,
		"Still open: the years of the night people":func(c): return c.mend_step!=3 and c.mend_rule!=2,
		"Still open: the tenth that the day people gave up":func(c): return c.mend_rule!=2,
		"the night people's years count again, and the day people":func(c): return c.mend_rule==2 and c.mend_step!=3,
		"as they have since December":func(c): return c.mend_rule==2 and c.mend_step==3,
		"Still open: how the next such decision is made":func(c): return c.mend_future==0,
		"Both groups sign two sentences":func(c): return c.mend_step==2 and c.mend_heard!=2,
		"Both groups sign one sentence":func(c): return c.mend_step==2 and c.mend_heard==2,
		"Neither group signs a sentence of the other":func(c): return c.mend_step!=2,
		"is still on the wall":func(c): return c.mend_end==2 or c.mend_end==1 and c.mend_step==2 and c.mend_heard!=2,
		"Oda gives notice":func(c): return c.mend_end==3 and c.mend_step!=3 and c.mend_rule!=2,
		"It is a draft by an AI tool, and nobody has reviewed it":func(_c): return true})
	true_on_every_road(CASE,ROW,{
		"Sigue abierto: si fue justo decidir mientras el turno de noche dormía":func(_c): return true,
		"Sigue abierto: los años de la gente de noche":func(c): return c.mend_step!=3 and c.mend_rule!=2,
		"como ya lo hacen desde diciembre":func(c): return c.mend_rule==2 and c.mend_step==3,
		"Ningún grupo firma una frase del otro":func(c): return c.mend_step!=2,
		"Sigue abierto: la décima parte que cedió la gente de día":func(c): return c.mend_rule!=2,
		"Oda presenta su renuncia":func(c): return c.mend_left==1,
		"nadie lo ha revisado":func(_c): return true},true)
	sums(CASE,ROW,[])
	check(RoleDay.dilemmas()[CASE].review.status=="draft, not reviewed by anyone",ROW+": marked as not reviewed")

## #1634 (ACC-6804): an organised, calm refusal of a rule. It costs those who refuse, the rule moves slowly, and no end is clean.
func table() -> void:
	const CASE="the-table-at-the-gate"
	const ROW="ACC-6804"
	var sentences: Dictionary={
		"cost you $270":func(c): return c.bag_paid==270,
		"cost you $660":func(c): return c.bag_paid==660,
		"There is no second contract":func(c): return c.bag_sam==1,
		"told that a load comes later":func(c): return c.bag_hold==3 and c.bag_stand!=3,
		"your pallet is the last by the bay":func(c): return c.bag_hold==3 and c.bag_stand==3,
		"The other five pack as before":func(c): return c.bag_hold==3 and c.bag_stand==3,
		"Some of those who wanted a plain no":func(c): return c.bag_hold==3 and c.bag_stand!=3,
		"Two weeks later one other person stops":func(c): return c.bag_hold==1 and c.bag_stand==3,
		"second week":func(_c): return false, # the answer is given in the third
		"I have not forgotten the pallets":func(c): return c.bag_hold==3 and (c.bag_offer==2 or c.bag_offer==3 and c.bag_stand==1),
		"Too few of you are left":func(c): return c.bag_offer==2 and c.bag_hold!=3 and not [int(c.bag_stand),int(c.bag_hold)] in [[1,1],[1,2],[2,2]],
		"you open your bag behind it":func(c): return c.bag_offer==1,
		"The table stays where it was":func(c): return c.bag_rule==0,
		"lies in her drawer":func(c): return c.bag_rule==0,
		"a ticket drawn at the gate":func(c): return c.bag_offer!=1 and [int(c.bag_stand),int(c.bag_hold)] in [[1,1],[1,2],[2,2]],
		"Nobody has said that the old way was wrong":func(c): return c.bag_rule==2,
		"paid nothing for it":func(c): return c.bag_rule==2,
		"It is a draft by an AI tool, and nobody has reviewed it":func(_c): return true}
	for at in range(1,6): sentences[["","One","Two","Three","Four","Five"][at]+" of the six packers still"]=func(c): return c.bag_refusers==at
	true_on_every_road(CASE,ROW,sentences)
	true_on_every_road(CASE,ROW,{
		"te han costado 270 $":func(c): return c.bag_paid==270,
		"Los otros cinco empaquetan como antes":func(c): return c.bag_hold==3 and c.bag_stand==3,
		"No me he olvidado de los palés":func(c): return c.bag_hold==3 and (c.bag_offer==2 or c.bag_offer==3 and c.bag_stand==1),
		"No hay segundo contrato":func(c): return c.bag_sam==1,
		"un papel sacado en la puerta":func(c): return c.bag_rule==2,
		"Nadie ha dicho que lo de antes estuviera mal":func(c): return c.bag_rule==2,
		"nadie lo ha revisado":func(_c): return true},true)
	sums(CASE,ROW,[20])
	for picks in all_roads(CASE):
		var c: Dictionary=ends(CASE,picks)
		check(c.bag_paid>=270,ROW+": refusing costs on every road: "+str(picks))
		check(played(CASE,picks.slice(0,2)).prompt.contains("the table still stands"),ROW+": months pass before anything moves: "+str(picks))
		check(c.bag_stand!=3 or c.bag_rule<2,ROW+": who asked nobody gets a screen at most: %s %s" % [picks,c])
		check(c.bag_hold!=3 or c.bag_rule<2,ROW+": slow work costs the full rule on every road: %s %s" % [picks,c])
		check(c.bag_offer!=1 or c.bag_rule==1,ROW+": whoever stops at the first step gets only the first step: %s %s" % [picks,c])
	check(RoleDay.dilemmas()[CASE].review.status=="draft, not reviewed by anyone",ROW+": marked as not reviewed")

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
