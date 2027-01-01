extends "res://tests/people_case_tests.gd"
## Epic #1499: what is hard to say. An owner who does not like to hear no (#1613). A friend who does not reach the standard (#1617). People who nod although
## one step is not clear (#1622). They pass every check of the dilemmas, and these: every
## road is walked, and each sentence that states what the learner did, or what came of it, stands exactly on the roads where it is true.
const SAID=["the-owner-has-an-idea","a-date-for-a-friend","all-clear"]

func mine(id: String) -> bool:
	return id in SAID

func stories() -> void:
	owner()
	friend()
	nodding()

## The sentences of a case and when they are true; `counts` are the figures at the end of the road.
func true_on_every_road(id: String, row: String, sentences: Dictionary) -> void:
	for picks in all_roads(id):
		var end: Dictionary=played(id,picks)
		var page: String="\n".join(end.log+range(picks.size()).map(func(at): return played(id,picks.slice(0,at)).prompt)+[end.debrief])
		for words in sentences: check(page.contains(words)==sentences[words].call(end.counts),"%s: true on its roads only: %s %s" % [row,words,picks])

## Every sum in a text is a sum that the same decision, or the events of the same morning, really move; `others` are sums inside the story.
func sums(id: String, row: String, others: Array) -> void:
	var entry: Dictionary=RoleDay.dilemmas()[id]
	var dollars:=RegEx.create_from_string("\\$([\\d,]+)")
	var groups: Array=[]
	for moment in entry.moments: for option in moment.options: groups.append([option.after.en+" ".join(option.get("also",[]).map(func(line): return line.en)),option.do])
	for event in entry.play.events: if event.has("after"): groups.append([event.after.en,[event]])
	for group in groups:
		var moved: Array=group[1].filter(func(d): return d["do"]=="pay").map(func(d): return absi(int(d.amount)))
		for found in dollars.search_all(group[0]):
			var sum: int=int(found.get_string(1).replace(",",""))
			check(sum in moved or sum in others,"%s: the sum in the text is the sum in the books: %s" % [row,group[0]])

## Always the first, second or third place, the longest or the shortest answer must not lead to the best end, which several roads reach.
func no_pattern(id: String, row: String, good: Callable) -> void:
	var moments: Array=RoleDay.dilemmas()[id].moments
	for place in 3: check(not good.call(ends(id,moments.map(func(_moment): return place))),"%s: always the same place is not the best way: %d" % [row,place])
	for spanish in [false,true]:
		for longest in [false,true]:
			var picks: Array=moments.map(func(moment):
				var lengths: Array=moment.options.map(func(option): return RoleDay.text(option.text,spanish).length())
				return lengths.find(lengths.max() if longest else lengths.min()))
			check(not good.call(ends(id,picks)),"%s: the length of an answer says nothing: %s" % [row,[spanish,longest,picks]])
	var reached: Array=all_roads(id).filter(func(picks): return good.call(ends(id,picks)))
	check(reached.size()>=3,"%s: several roads lead to a good end" % row)
	check(range(moments.size()).any(func(at): return reached.any(func(a): return reached.any(func(b): return a[at]!=b[at]))),"%s: fair leaders may differ" % row)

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
	no_pattern(CASE,"ACC-6205",func(c): return c.warned_right==2 and c.warned_wrong==0)

## #1617 (ACC-6206): a friend gets a date and a standard, or only another talk; a colleague hears the truth, or is spared it. The others pay for waiting.
func friend() -> void:
	const CASE="a-date-for-a-friend"
	check(played(CASE,[]).prompt.contains("differs from country to country") and played(CASE,[]).prompt.contains("talk to the people adviser now"),"ACC-6206: what the law asks comes before the first word, not at the end")
	true_on_every_road(CASE,"ACC-6206",{
		"Neither of you has named a date":func(c): return c.date_set==1,
		"another job here, or a parting":func(c): return c.date_set>1,
		"The date is today":func(c): return c.date_set>1,
		"stands still for 45 minutes":func(c): return c.date_set==1,
		"stands still for 30 minutes":func(c): return c.date_set==2,
		"stands still for 15 minutes":func(c): return c.date_set==3,
		"It is the first date that he has heard":func(c): return c.date_set==1 and c.job_end==1,
		"You cannot name a day":func(c): return c.date_set==1 and c.job_end==3,
		"You said it in the first week":func(c): return c.date_set>1 and c.job_end==3,
		"On Friday you wanted to decide":func(c): return c.date_set==1 and c.job_end==1,
		"Jules makes the list, and it is right":func(c): return c.date_set==3 and c.job_end==1,
		"Jules cuts metal, and does it well":func(c): return c.job_end==2 or c.job_end==1 and c.date_set==2,
		"Jules has gone":func(c): return c.job_end==3,
		"it is still open":func(c): return c.jules_now==4,
		"And I am still waiting":func(c): return c.jules_now==4 and c.team_word==1,
		"Ren has rebuilt six more cabinets":func(c): return c.sam_told==2,
		"heard it in the canteen":func(c): return c.sam_told==2,
		"two were crooked. Sam rebuilt both":func(c): return c.sam_told==3})
	sums(CASE,"ACC-6206",[])
	for event in RoleDay.dilemmas()[CASE].play.events: if event["do"]=="pause_machine" and event.has("after"): check(event.after.en.contains("%d minutes" % event.minutes) and event.after.es.contains("%d minutos" % event.minutes),"ACC-6206: the minutes in the text are the minutes at the machine: "+event.after.en)
	for picks in all_roads(CASE): check(("Jules" in seen(CASE,picks,"crew_today"))==(ends(CASE,picks).jules_now!=3),"ACC-6206: the page shows who is there: "+str(picks))
	check(ends(CASE,[0,0,0,1]).voice_2<ends(CASE,[1,0,0,1]).voice_2-10 and ends(CASE,[0,0,0,1]).voice_2<ends(CASE,[2,0,0,1]).voice_2-10,"ACC-6206: whoever waited pays with Ren's openness")
	check(ends(CASE,[0,0,2,1]).bank<ends(CASE,[1,0,2,1]).bank-1000 and ends(CASE,[0,0,2,1]).voice_3<ends(CASE,[1,0,2,1]).voice_3,"ACC-6206: an ending without a warning costs money, and the trust of those who stay")
	check(ends(CASE,[2,1,0,1]).voice_3<ends(CASE,[2,0,0,1]).voice_3 and ends(CASE,[2,1,0,1]).extra_minutes>ends(CASE,[2,0,0,1]).extra_minutes,"ACC-6206: sparing Sam the truth hurts Sam, and the work")
	var words: String=JSON.stringify(RoleDay.dilemmas()[CASE]).to_lower()
	for label in ["burnout","depress","alcohol","narciss","personality","personalidad"," old "," age "]: check(not words.contains(label),"ACC-6206: no diagnosis and no protected trait is the problem: "+label)
	check(played(CASE,[0,0,0,0]).debrief.contains("No employment lawyer and no people adviser has checked this case"),"ACC-6206: it says that no expert has checked it")
	no_pattern(CASE,"ACC-6206",func(c): return c.jules_now<4 and c.date_set>1 and c.sam_told!=2 and c.team_word!=3)
	for third in 3: check(all_roads(CASE).any(func(picks): return picks[2]==third and ends(CASE,picks).voice_2>50 and ends(CASE,picks).voice_3>50),"ACC-6206: help, another job and a parting can each be done decently: %d" % third)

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
	no_pattern(CASE,"ACC-6208",func(c): return c.gap_check==2 and c.speaks_up>=2)
