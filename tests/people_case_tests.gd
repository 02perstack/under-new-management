extends "res://tests/dilemma_tests.gd"
## Epic #1499: people who push back. A veteran who is partly right (#1602). A colleague whose work is the best and who drives others away (#1603). Helpers who leave an instruction (#1606). Two leaders of one rank (#1610). They pass every check of the dilemmas, and these on
## what each choice leads to. Each has more than one road that a fair leader could defend.

func mine(id: String) -> bool:
	return id in PEOPLE

func stories() -> void:
	check(PEOPLE.all(func(id): return RoleDay.dilemmas().has(id)),"#1499: every case is in the file")
	veteran()
	star()
	helper()
	equals()

var known: Dictionary={}
func ends(id: String, picks: Array) -> Dictionary: # each road is played once
	if not known.has([id,picks]): known[[id,picks]]=super(id,picks)
	return known[[id,picks]]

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

## #1603 (ACC-6202): the fastest at the machine drives others away. Limits, other work and a parting each cost something real, and the team is
## followed for eight weeks.
func star() -> void:
	const CASE="the-best-pair-of-hands"
	var fast: Dictionary=ends(CASE,[0,1,0,2])
	var parted: Dictionary=ends(CASE,[0,1,2,2])
	var moved: Dictionary=ends(CASE,[0,1,1,2])
	check(parted.sent<fast.sent and parted.bank<fast.bank,"ACC-6202: the others cannot do what Jules does, and a parting costs money: %s %s" % [parted,fast])
	check(moved.bank<fast.bank and moved.crew_here==3 and parted.crew_here==3 and fast.crew_here==4,"ACC-6202: another job takes him from the machine: %s %s" % [moved,fast])
	check(fast.voice_1<ends(CASE,[0,0,0,2]).voice_1 or fast.voice_1<ends(CASE,[1,0,0,2]).voice_1,"ACC-6202: a limit costs something as well: "+str(fast))
	check(ends(CASE,[2,1,0,2]).sam_left==1 and ends(CASE,[0,1,0,2]).sam_left==0 and ends(CASE,[0,2,0,2]).sam_left==1,"ACC-6202: who waits, or puts Jules in charge, loses Sam in the fourth week")
	check(seen(CASE,[2,2],"crew_today")=="Mara, Jules, Ren" and seen(CASE,[0,1],"crew_today")=="Mara, Jules, Ren, Sam","ACC-6202: the page shows who is still there")
	check(ends(CASE,[2,0,0,1]).crew_here<3,"ACC-6202: a bonus for the fastest costs Ren as well: "+str(ends(CASE,[2,0,0,1])))
	check(tells(CASE,[2,0,0,0],"You have watched this for weeks") and tells(CASE,[0,0,0,0],"He knew that this was the line"),"ACC-6202: sending somebody home is fair only after a limit was said")
	check(RoleDay.play(CASE,[2,0,0,0]).log.any(func(line): return line.begins_with("Sixth week. Jules works fast")) and RoleDay.play(CASE,[0,0,0,0]).log.any(func(line): return line.begins_with("Sixth week. Before Jules reaches")),"ACC-6202: the same day at home ends differently")
	check(ends(CASE,[1,1,2,0]).extra_minutes<ends(CASE,[1,1,2,2]).extra_minutes,"ACC-6202: what the others teach each other shows at the machine")
	for week in ["Fourth week","Sixth week"]: for picks in [[0,1,0,0],[0,1,1,0],[0,1,2,0]]: check(tells(CASE,picks,week),"ACC-6202: the team is followed: %s %s" % [week,picks])
	for third in 3: check(all_roads(CASE).any(func(picks): return picks[2]==third and ends(CASE,picks).voice_2>=60 and ends(CASE,picks).sam_left==0),"ACC-6202: every path can be walked decently: %d" % third)
	var words: String=JSON.stringify(RoleDay.dilemmas()[CASE]).to_lower()
	for label in ["narciss","psychopath","toxic","personality","personalidad"]: check(not words.contains(label),"ACC-6202: nobody is given a diagnosis: "+label)
	check(RoleDay.play(CASE,[0,0,0,0]).debrief.contains("No employment lawyer and no people adviser has checked this case"),"ACC-6202: it says that no expert has checked it")

## #1606 (ACC-6203): helpers leave an instruction or follow it to the letter. The answer comes before the result, and shapes what they do next.
func helper() -> void:
	const CASE="before-you-know-how-it-ends"
	for picks in [[],[0],[0,0]]:
		var log: Array=RoleDay.play(CASE,picks).log
		check(not log.any(func(line): return line.contains([ "blue from heat","the customer confirms it","they fit."][picks.size()])),"ACC-6203: the result is not known when the answer is asked: %d" % picks.size())
	for first in 3: for words in ["blue from heat","the customer confirms it","they fit."]: check(tells(CASE,[first,0,0],words),"ACC-6203: and it is told afterwards: "+words)
	var next: Array=range(3).map(func(first): return RoleDay.play(CASE,[first]).prompt)
	check(next[0].contains("told you at once") and next[1].contains("You said that an instruction is an instruction") and next[2].contains("You found that out yourself"),"ACC-6203: each answer shapes what Ren does the next day")
	check(ends(CASE,[1,0,0]).bank<ends(CASE,[2,0,0]).bank and ends(CASE,[2,0,0]).bank<ends(CASE,[0,0,0]).bank,"ACC-6203: following to the letter does harm, and so does keeping quiet")
	var fourth: Callable=func(third): return RoleDay.play(CASE,[0,0,third]).log.filter(func(line): return line.begins_with("Fourth day"))[0]
	check(fourth.call(0).contains("Jules measures, finds thicker metal and changes") and fourth.call(1).contains("leaves the measuring out again") and fourth.call(2).contains("waits for you"),"ACC-6203: praise for a lucky guess brings the next one, and a ban brings waiting")
	check(ends(CASE,[1,2,0]).van_sent==0 and ends(CASE,[1,1,2]).van_sent==1 and ends(CASE,[0,0,0]).van_sent==1,"ACC-6203: Ren decides alone when he was heard, or when the line was drawn")
	for first in 3: check(ends(CASE,[first,1,0]).van_sent==1,"ACC-6203: a first answer can be mended: %d" % first)
	check(RoleDay.play(CASE,[0,0,0]).debrief.contains("a weak reason and a good result") and RoleDay.play(CASE,[1,0,0]).debrief.contains("followed you to the letter, and it did harm"),"ACC-6203: reason and result stand side by side")
	check(RoleDay.play(CASE,[0,0,0]).debrief.contains("stopping a machine because of a danger is always allowed"),"ACC-6203: nobody learns that safety rules may be left")

## #1610 (ACC-6204): two leaders of one rank in one room. A week later the page says whether the agreement held.
func equals() -> void:
	const CASE="two-who-are-both-right"
	var prompt: String=RoleDay.play(CASE,[]).prompt
	for words in ["Ren: ","Jules: ","Sam, who does the changes","You cannot give either of them an order","crooked","promised a day"]: check(prompt.contains(words),"ACC-6204: both aims are sound, and everybody is in the room: "+words)
	check(range(3).all(func(at): return int(RoleDay.dilemmas()[CASE].moments[at].at)<=60),"ACC-6204: the meeting is one scene of half an hour")
	check(tells(CASE,[0,1],"You pushed it in, and you ran it last") and tells(CASE,[2,1],"I don't remember") and ends(CASE,[2,1,0,0]).voice_3<ends(CASE,[0,1,0,0]).voice_3,"ACC-6204: Sam speaks when both have calmed down, and pays for it otherwise")
	var held: Array=[]
	for picks in all_roads(CASE):
		var end: Dictionary=ends(CASE,picks)
		if picks[3]==0: held.append([picks,end.agreement_held])
		var page: String=RoleDay.play(CASE,picks.slice(0,3)).prompt
		check(page.contains("has held" if end.agreement_held==1 else "has not held"),"ACC-6204: the week later is checked on the page: "+str(picks))
		check(end.agreement_now==int(picks[3]==0 or (picks[3]==2 and end.agreement_held==1)),"ACC-6204: and what is done then decides: %s %s" % [picks,end])
	for at in 3: for option in 3: check(held.any(func(row): return row[0][at]==option and row[1]==1),"ACC-6204: no single choice spoils the agreement: %d %d" % [at,option])
	check(held.any(func(row): return row[1]==0) and not held.any(func(row): return row[0][0]==2 and row[0][1]==2 and row[1]==1),"ACC-6204: proposals alone, with the old quarrel left out, do not hold")
	check(ends(CASE,[2,2,0,0]).kept<ends(CASE,[0,0,0,0]).kept,"ACC-6204: a broken week costs orders: %s %s" % [ends(CASE,[2,2,0,0]),ends(CASE,[0,0,0,0])])
	check(ends(CASE,[2,2,0,2]).bank<ends(CASE,[2,2,0,0]).bank and ends(CASE,[0,0,0,1]).voice_1<ends(CASE,[0,0,0,0]).voice_1,"ACC-6204: looking away costs money, and an order from above costs openness")
