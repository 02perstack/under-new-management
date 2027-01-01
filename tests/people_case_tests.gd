extends "res://tests/dilemma_tests.gd"
## Epic #1499: people who push back. A veteran who is partly right (#1602). They pass every check of the dilemmas, and these on
## what each choice leads to. Each has more than one road that a fair leader could defend.

func mine(id: String) -> bool:
	return id in PEOPLE

func stories() -> void:
	check(PEOPLE.all(func(id): return RoleDay.dilemmas().has(id)),"#1499: every case is in the file")
	veteran()

func tells(id: String, picks: Array, words: String) -> bool:
	return RoleDay.play(id,picks).log.any(func(line): return line.contains(words))

## Who stands where at a decision, as the page shows it.
func seen(id: String, picks: Array, fact: String) -> String:
	return RoleDay.play(id,picks).view.sees.filter(func(row): return row.id==fact)[0].value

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
	var prompt: String=RoleDay.play(CASE,[]).prompt
	check(prompt.contains("who gains") and prompt.contains("And who pays") and seen(CASE,[],"old_way")=="Ren","ACC-6201: who gains and who pays is said before the first talk")
	check(tells(CASE,[1,0,0,0],"one came back") and not tells(CASE,[0,0,0,0],"one came back") and ends(CASE,[1,0,0,0]).condition==2,"ACC-6201: the part that was true comes back when nobody used it")
	check(RoleDay.play(CASE,[0,0,0,0]).debrief.contains("He was not right about everything"),"ACC-6201: and only a part was true")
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
