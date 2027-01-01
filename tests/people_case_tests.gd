extends "res://tests/dilemma_tests.gd"
## Epic #1499: people who push back. A veteran who is partly right (#1602). Two leaders of one rank (#1610). They pass every check of the dilemmas, and these on
## what each choice leads to. Each has more than one road that a fair leader could defend.

const CASES=["ren-was-there-last-time","two-who-are-both-right"]

func mine(id: String) -> bool:
	return id in CASES

func stories() -> void:
	check(PEOPLE.all(func(id): return RoleDay.dilemmas().has(id)),"#1499: every case is in the file")
	veteran()
	equals()

func tells(id: String, picks: Array, words: String) -> bool:
	return played(id,picks).log.any(func(line): return line.contains(words))

## Who stands where at a decision, as the page shows it.
func seen(id: String, picks: Array, fact: String) -> String:
	return played(id,picks).view.sees.filter(func(row): return row.id==fact)[0].value

func all_roads(id: String) -> Array:
	var roads: Array=[[]]
	for moment in RoleDay.dilemmas()[id].moments:
		var longer: Array=[]
		for picks in roads: for i in moment.options.size(): longer.append(picks+[i])
		roads=longer
	return roads

## #1602 (ACC-6201): the objection is partly right, allies and doubters move both ways, and the sixth month shows what has lasted.
func veteran() -> void:
	const CASE="ren-was-there-last-time"
	var prompt: String=played(CASE,[]).prompt
	check(prompt.contains("who gains") and prompt.contains("And who pays") and seen(CASE,[],"old_way")=="Ren","ACC-6201: who gains and who pays is said before the first talk")
	check(tells(CASE,[1,0,0,0],"one came back") and not tells(CASE,[0,0,0,0],"one came back") and ends(CASE,[1,0,0,0]).condition==2,"ACC-6201: the part that was true comes back when nobody used it")
	check(played(CASE,[0,0,0,0]).debrief.contains("He was not right about everything"),"ACC-6201: and only a part was true")
	check("Jules" in seen(CASE,[0,0],"new_way") and not "Jules" in seen(CASE,[0,2],"new_way") and tells(CASE,[0,2],"Jules sets up by his own notes again"),"ACC-6201: an ally won with a list of names goes back to his notes")
	check(seen(CASE,[1],"new_way")=="Jules, Sam" and seen(CASE,[1,1],"new_way").is_empty() and "Jules" in seen(CASE,[1,1,0],"new_way"),"ACC-6201: people leave the new way and return to it: "+str([seen(CASE,[1],"new_way"),seen(CASE,[1,1],"new_way"),seen(CASE,[1,1,0],"new_way")]))
	check("Ren" in seen(CASE,[0,1,0],"new_way") and seen(CASE,[0,1,0],"old_way").is_empty(),"ACC-6201: the doubter can become its keeper")
	var lasting: Dictionary={}
	for picks in all_roads(CASE):
		var end: Dictionary=ends(CASE,picks)
		check(end.extra_minutes==2*(3-end.with_new),"ACC-6201: what has lasted is measured at the machine: %s %s" % [picks,end])
		lasting[picks]=end.with_new
	check(lasting[[0,0,0,0]]==3 and lasting[[0,1,0,0]]==3 and lasting[[2,0,1,2]]==0,"ACC-6201: it lasts with allies and patience, and not without: "+str(lasting))
	for first in 3: check(lasting.keys().any(func(picks): return picks[0]==first and lasting[picks]>=2),"ACC-6201: every beginning can still be mended: %d" % first)
	check(lasting.keys().all(func(picks): return picks[2]!=1 or picks[3]==0 or lasting[picks]<3),"ACC-6201: whoever stops in the fourth month keeps everybody only if Ren takes it over")
	check(ends(CASE,[0,0,2,0]).trust_2<ends(CASE,[0,0,0,0]).trust_2-10,"ACC-6201: taking the notebooks away costs Ren's trust")

## #1610 (ACC-6204): two leaders of one rank in one room. A week later the page says whether the agreement held.
func equals() -> void:
	const CASE="two-who-are-both-right"
	var prompt: String=played(CASE,[]).prompt
	for words in ["Ren: ","Jules: ","Sam, who does the changes","You cannot give either of them an order","crooked","promised a day"]: check(prompt.contains(words),"ACC-6204: both aims are sound, and everybody is in the room: "+words)
	check(range(3).all(func(at): return int(RoleDay.dilemmas()[CASE].moments[at].at)<=60),"ACC-6204: the meeting is one scene of half an hour")
	check(tells(CASE,[0,1],"You pushed it in, and you ran it last") and tells(CASE,[2,1],"I don't remember") and ends(CASE,[2,1,0,0]).voice_3<ends(CASE,[0,1,0,0]).voice_3,"ACC-6204: Sam speaks when both have calmed down, and pays for it otherwise")
	var held: Array=[]
	for picks in all_roads(CASE):
		var end: Dictionary=ends(CASE,picks)
		if picks[3]==0: held.append([picks,end.agreement_held])
		var page: String=played(CASE,picks.slice(0,3)).prompt
		check(page.contains("has held" if end.agreement_held==1 else "has not held"),"ACC-6204: the week later is checked on the page: "+str(picks))
		check(end.agreement_now==int(picks[3]==0 or (picks[3]==2 and end.agreement_held==1)),"ACC-6204: and what is done then decides: %s %s" % [picks,end])
	for at in 3: for option in 3: check(held.any(func(row): return row[0][at]==option and row[1]==1),"ACC-6204: no single choice spoils the agreement: %d %d" % [at,option])
	check(held.any(func(row): return row[1]==0) and not held.any(func(row): return row[0][0]==2 and row[0][1]==2 and row[1]==1),"ACC-6204: proposals alone, with the old quarrel left out, do not hold")
	check(ends(CASE,[2,2,0,0]).kept<ends(CASE,[0,0,0,0]).kept,"ACC-6204: a broken week costs orders: %s %s" % [ends(CASE,[2,2,0,0]),ends(CASE,[0,0,0,0])])
	check(ends(CASE,[2,2,0,2]).bank<ends(CASE,[2,2,0,0]).bank and ends(CASE,[0,0,0,1]).voice_1<ends(CASE,[0,0,0,0]).voice_1,"ACC-6204: looking away costs money, and an order from above costs openness")
