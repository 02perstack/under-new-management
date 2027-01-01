extends "res://tests/people_case_tests.gd"
## Epic #1499, in a suite of its own so that neither takes long: a colleague whose work is the best and who drives others away (#1603), and
## helpers who leave an instruction (#1606).
const HERE=["the-best-pair-of-hands","before-you-know-how-it-ends"]

func mine(id: String) -> bool:
	return id in HERE

func stories() -> void:
	star()
	helper()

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
	check(played(CASE,[2,0,0,0]).log.any(func(line): return line.begins_with("Sixth week. Jules works fast")) and played(CASE,[0,0,0,0]).log.any(func(line): return line.begins_with("Sixth week. Before Jules reaches")),"ACC-6202: the same day at home ends differently")
	check(ends(CASE,[1,1,2,0]).extra_minutes<ends(CASE,[1,1,2,2]).extra_minutes,"ACC-6202: what the others teach each other shows at the machine")
	for week in ["Fourth week","Sixth week"]: for picks in [[0,1,0,0],[0,1,1,0],[0,1,2,0]]: check(tells(CASE,picks,week),"ACC-6202: the team is followed: %s %s" % [week,picks])
	for third in 3: check(all_roads(CASE).any(func(picks): return picks[2]==third and ends(CASE,picks).voice_2>=60 and ends(CASE,picks).sam_left==0),"ACC-6202: every path can be walked decently: %d" % third)
	var words: String=JSON.stringify(RoleDay.dilemmas()[CASE]).to_lower()
	for label in ["narciss","psychopath","toxic","personality","personalidad"]: check(not words.contains(label),"ACC-6202: nobody is given a diagnosis: "+label)
	check(played(CASE,[0,0,0,0]).debrief.contains("No employment lawyer and no people adviser has checked this case"),"ACC-6202: it says that no expert has checked it")

## #1606 (ACC-6203): helpers leave an instruction or follow it to the letter. The answer comes before the result, and shapes what they do next.
func helper() -> void:
	const CASE="before-you-know-how-it-ends"
	for picks in [[],[0],[0,0]]:
		var log: Array=played(CASE,picks).log
		check(not log.any(func(line): return line.contains([ "blue from heat","the customer confirms it","they fit."][picks.size()])),"ACC-6203: the result is not known when the answer is asked: %d" % picks.size())
	for first in 3: for words in ["blue from heat","the customer confirms it","they fit."]: check(tells(CASE,[first,0,0],words),"ACC-6203: and it is told afterwards: "+words)
	var next: Array=range(3).map(func(first): return played(CASE,[first]).prompt)
	check(next[0].contains("told you at once") and next[1].contains("You said that an instruction is an instruction") and next[2].contains("You found that out yourself"),"ACC-6203: each answer shapes what Ren does the next day")
	check(ends(CASE,[1,0,0]).bank<ends(CASE,[2,0,0]).bank and ends(CASE,[2,0,0]).bank<ends(CASE,[0,0,0]).bank,"ACC-6203: following to the letter does harm, and so does keeping quiet")
	var fourth: Callable=func(third): return played(CASE,[0,0,third]).log.filter(func(line): return line.begins_with("Fourth day"))[0]
	check(fourth.call(0).contains("Jules measures, finds thicker metal and changes") and fourth.call(1).contains("leaves the measuring out again") and fourth.call(2).contains("waits for you"),"ACC-6203: praise for a lucky guess brings the next one, and a ban brings waiting")
	check(ends(CASE,[1,2,0]).van_sent==0 and ends(CASE,[1,1,2]).van_sent==1 and ends(CASE,[0,0,0]).van_sent==1,"ACC-6203: Ren decides alone when he was heard, or when the line was drawn")
	for first in 3: check(ends(CASE,[first,1,0]).van_sent==1,"ACC-6203: a first answer can be mended: %d" % first)
	check(played(CASE,[0,0,0]).debrief.contains("a weak reason and a good result") and played(CASE,[1,0,0]).debrief.contains("followed you to the letter, and it did harm"),"ACC-6203: reason and result stand side by side")
	check(played(CASE,[0,0,0]).debrief.contains("stopping a machine because of a danger is always allowed"),"ACC-6203: nobody learns that safety rules may be left")
