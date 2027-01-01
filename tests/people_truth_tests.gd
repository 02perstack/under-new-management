extends "res://tests/people_case_tests.gd"
## Epic #1499: what is hard to say. An owner who does not like to hear no (#1613). People who nod although
## one step is not clear (#1622).
const SAID=["the-owner-has-an-idea","all-clear"]

func mine(id: String) -> bool:
	return id in SAID

func tales() -> void:
	owner()
	nodding()

## #1613 (ACC-6205): three ideas of a charming owner in half a year, two of them bad. A no costs something, and so does a wrong yes.
func owner() -> void:
	const CASE="the-owner-has-an-idea"
	true_on_every_road(CASE,"ACC-6205",{
		"Every size is on sale, and each batch":func(c): return c.idea_1==1,
		"Three orders with special sizes were late":func(c): return c.idea_1==3,
		"every size in a week, you said yes, and it did not work":func(c): return c.idea_1==1,
		"every size in a week, you warned him, and you were right":func(c): return c.idea_1>1,
		"The cards: you had doubts, and you were wrong":func(c): return c.idea_2<3,
		"The cards: you said yes, and they brought customers back":func(c): return c.idea_2==3,
		"The mill: you warned him, and you were right":func(c): return c.idea_3<3,
		"gave no warning":func(c): return c.idea_3==3,
		"The other $1,600 is gone":func(c): return c.idea_3==3,
		"The clamp that you wanted is on the machine":func(c): return c.owner_clamp==1 and c.extra_minutes==1,
		"Your objections cost you the clamp":func(c): return c.owner_clamp==0 and c.extra_minutes==4 and c.warned_right+c.warned_wrong>0,
		"Victor rings you, before he rings anybody else":func(c): return c.idea_4==2 and c.warned_right>c.warned_wrong,
		"on a sign in the window":func(c): return c.idea_4==2 and c.warned_right<=c.warned_wrong})
	sums(CASE,"ACC-6205",[300,600,2400,1600]) # the 300 of half a load, and what was signed in March
	for picks in all_roads(CASE):
		var end: Dictionary=ends(CASE,picks)
		check(played(CASE,picks).debrief.contains("proved right: %d. That proved wrong: %d." % [int(picks[0]>0)+int(picks[2]<2),int(picks[1]<2)]),"ACC-6205: the end counts which warnings proved right: %s %s" % [picks,end])
	check(ends(CASE,[1,2,1,1]).owner_clamp==0 and ends(CASE,[0,2,1,1]).owner_clamp==1 and ends(CASE,[2,2,1,1]).owner_clamp==1,"ACC-6205: a right no costs a chance, and a doubt with a proposal costs less")
	check(ends(CASE,[1,2,2,1]).bank<ends(CASE,[1,2,1,1]).bank-1000 and ends(CASE,[1,1,1,1]).bank<ends(CASE,[1,2,1,1]).bank,"ACC-6205: a wrong yes costs money, and so does a wrong no")
	check(ends(CASE,[1,2,2,1]).bank<ends(CASE,[1,2,0,1]).bank,"ACC-6205: waiting for everybody does the greater harm while the clock runs")

## #1622 (ACC-6208): three people say that all is clear, and two of them have a gap. A piece of work shows it, and the answer decides who speaks next.
func nodding() -> void:
	const CASE="all-clear"
	true_on_every_road(CASE,"ACC-6208",{
		"Two frames are bent: $180":func(c): return c.gap_check==1,
		"I don't know where a quarter ends":func(c): return c.gap_check==2,
		"Ren finds four bent frames: $360":func(c): return c.gap_check==3,
		"I nodded as well":func(c): return c.gap_reply==1,
		"both have just said again":func(c): return c.gap_reply==2,
		"Just in case.\" He does not say why":func(c): return c.gap_reply==3,
		"Jules's is bent: $90":func(c): return c.gap_reply==2 and c.gap_next==1,
		"Five frames are bent: $450":func(c): return c.gap_reply==2 and c.gap_next==3,
		"no frame is bent":func(c): return c.gap_next==2,
		"You go through step two with Jules":func(c): return c.gap_reply!=2 and c.gap_next==3,
		"Three people nod at once":func(c): return c.speaks_up==0,
		"Two people say: \"Not yet.\"":func(c): return c.speaks_up>=2})
	sums(CASE,"ACC-6208",[])
	for picks in all_roads(CASE):
		var paid: int=0
		for line in played(CASE,picks).log: for sum in [["Two frames are bent",2],["four bent frames",4],["Jules's is bent",1],["Five frames are bent",5]]: if line.contains(sum[0]): paid+=sum[1]
		check(paid==ends(CASE,picks).bent_frames,"ACC-6208: the end counts the frames that were bent on the way: "+str(picks))
	check(not played(CASE,[]).prompt.contains("gap") and played(CASE,[]).view.hidden.size()==1,"ACC-6208: the page does not say that somebody has a gap to hide")
	for after in 3: check(ends(CASE,[after,0,0]).speaks_up>ends(CASE,[after,1,0]).speaks_up and ends(CASE,[after,0,0]).voice_1>ends(CASE,[after,1,0]).voice_1,"ACC-6208: the answer to one person changes what the next one admits: %d" % after)
	check(ends(CASE,[1,1,1]).speaks_up>ends(CASE,[1,1,2]).speaks_up,"ACC-6208: a check for everybody mends a part of it")
