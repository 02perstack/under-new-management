extends "res://tests/dilemma_tests.gd"
## Epic #1499: people who push back. A veteran who is partly right (#1602). Two leaders of one rank (#1610). They pass every check of the dilemmas, and these on
## what each choice leads to. Each has more than one road that a fair leader could defend. The other people suites start from this one: every road is walked,
## and each sentence that states what the learner did, or what came of it, stands exactly on the roads where it is true.

const CASES=["ren-was-there-last-time","two-who-are-both-right"]

func mine(id: String) -> bool:
	return id in CASES

## The best end of each case: what a fair leader would be content with. A new case needs a line here.
var good: Dictionary={
	"ren-was-there-last-time":func(c): return c.with_new==3 and c.condition==1,
	"the-best-pair-of-hands":func(c): return c.line_said==1 and c.sam_left==0 and c.voice_2>=60 and c.voice_3>=60,
	"before-you-know-how-it-ends":func(c): return c.van_sent==1 and c.third_reply==1,
	"two-who-are-both-right":func(c): return c.agreement_held==1 and c.second_talk==1,
	"the-owner-has-an-idea":func(c): return c.warned_right==2 and c.warned_wrong==0,
	"a-date-for-a-friend":func(c): return c.jules_now<4 and c.date_set>1 and c.sam_told!=2 and c.team_word!=3,
	"all-clear":func(c): return c.gap_check==2 and c.speaks_up>=2,
	"a-copy-please":func(c): return c.right_copy>0 and c.right_clamp==1 and c.saturdays<12,
	"after-the-evening-shift":func(c): return c.care_nadia==1 and c.care_weeks<=4,
	"the-table-at-the-gate":func(c): return c.bag_rule==2 and c.bag_sam==0,
	"the-list-on-the-door":func(c): return c.mend_stays==1 and c.mend_years==1 and (c.mend_sign==2 or c.mend_future==1)}

func stories() -> void:
	check(PEOPLE.all(func(id): return RoleDay.dilemmas().has(id)) and good.keys()==PEOPLE,"#1499: every case is in the file, and has a best end to look for")
	for id in PEOPLE: if mine(id): no_pattern(id,good[id])
	tales()

func tales() -> void:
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

## The sentences of a case and when they are true; `counts` are the figures at the end of the road.
func true_on_every_road(id: String, row: String, sentences: Dictionary, spanish: bool=false) -> void:
	for picks in all_roads(id):
		var end: Dictionary=played(id,picks,spanish)
		var page: String="\n".join(end.log+range(picks.size()).map(func(at): return played(id,picks.slice(0,at),spanish).prompt)+[end.debrief])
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
func no_pattern(id: String, good: Callable) -> void:
	const row="#1499"
	var moments: Array=RoleDay.dilemmas()[id].moments
	for place in 3: check(not good.call(ends(id,moments.map(func(_moment): return place))),"%s: always the same place is not the best way: %s %d" % [row,id,place])
	for spanish in [false,true]:
		for longest in [false,true]:
			var picks: Array=moments.map(func(moment):
				var lengths: Array=moment.options.map(func(option): return RoleDay.text(option.text,spanish).length())
				return lengths.find(lengths.max() if longest else lengths.min()))
			check(not good.call(ends(id,picks)),"%s: the length of an answer says nothing: %s" % [row,[id,spanish,longest,picks]])
	var reached: Array=all_roads(id).filter(func(picks): return good.call(ends(id,picks)))
	check(reached.size()>=3,"%s: several roads lead to a good end: %s %d" % [row,id,reached.size()])
	check(range(moments.size()).any(func(at): return reached.any(func(a): return reached.any(func(b): return a[at]!=b[at]))),"%s: fair leaders may differ: %s" % [row,id])

## #1602 (ACC-6201): the objection is partly right, allies and doubters move both ways, and the sixth month shows what has lasted.
func veteran() -> void:
	const CASE="ren-was-there-last-time"
	var prompt: String=played(CASE,[]).prompt
	check(prompt.contains("who gains") and prompt.contains("And who pays") and seen(CASE,[],"old_way")=="Ren","ACC-6201: who gains and who pays is said before the first talk")
	check(tells(CASE,[0,2,2,1],"one came back") and not tells(CASE,[1,2,2,1],"one came back") and ends(CASE,[0,2,2,1]).condition==2,"ACC-6201: the part that was true comes back when nobody used it")
	check(played(CASE,[1,2,2,1]).debrief.contains("He was not right about everything"),"ACC-6201: and only a part was true")
	check("Jules" in seen(CASE,[1,2],"new_way") and not "Jules" in seen(CASE,[1,0],"new_way") and tells(CASE,[1,0],"Jules sets up by his own notes again"),"ACC-6201: an ally won with a list of names goes back to his notes")
	check(seen(CASE,[0],"new_way")=="Jules, Sam" and seen(CASE,[0,1],"new_way").is_empty() and "Jules" in seen(CASE,[0,1,2],"new_way"),"ACC-6201: people leave the new way and return to it: "+str([seen(CASE,[0],"new_way"),seen(CASE,[0,1],"new_way"),seen(CASE,[0,1,2],"new_way")]))
	check("Ren" in seen(CASE,[1,1,2],"new_way") and seen(CASE,[1,1,2],"old_way").is_empty(),"ACC-6201: the doubter can become its keeper")
	var lasting: Dictionary={}
	for picks in all_roads(CASE):
		var end: Dictionary=ends(CASE,picks)
		check(end.extra_minutes==2*(3-end.with_new),"ACC-6201: what has lasted is measured at the machine: %s %s" % [picks,end])
		lasting[picks]=end.with_new
	check(lasting[[1,2,2,1]]==3 and lasting[[1,1,2,1]]==3 and lasting[[2,2,0,2]]==0,"ACC-6201: it lasts with allies and patience, and not without: "+str(lasting))
	for first in 3: check(lasting.keys().any(func(picks): return picks[0]==first and lasting[picks]>=2),"ACC-6201: every beginning can still be mended: %d" % first)
	check(lasting.keys().all(func(picks): return picks[2]!=0 or picks[3]==1 or lasting[picks]<3),"ACC-6201: whoever stops in the fourth month keeps everybody only if Ren takes it over")
	check(ends(CASE,[1,2,1,1]).trust_2<ends(CASE,[1,2,2,1]).trust_2-10,"ACC-6201: taking the notebooks away costs Ren's trust")
	true_on_every_road(CASE,"ACC-6201",{
		"everybody sets up from the sheet":func(_c): return false, # Ren never does after that
		"no notebook lies at the machine":func(c): return c.follow_up==3,
		"answered that better than any argument":func(c): return c.with_new>=2 and c.follow_up==1, # only who kept asking at the machine
		"he can still say":func(c): return c.with_new<2})
	for picks in all_roads(CASE): if picks[3]==1: check(tells(CASE,picks,"I am still against it")==("Ren" in seen(CASE,picks.slice(0,3),"old_way")),"ACC-6201: Ren says that he is against it when the page says so: "+str(picks))

## #1610 (ACC-6204): two leaders of one rank in one room. A week later the page says whether the agreement held.
func equals() -> void:
	const CASE="two-who-are-both-right"
	var prompt: String=played(CASE,[]).prompt
	for words in ["Ren: ","Jules: ","Sam, who does the changes","You cannot give either of them an order","crooked","promised a day"]: check(prompt.contains(words),"ACC-6204: both aims are sound, and everybody is in the room: "+words)
	check(range(3).all(func(at): return int(RoleDay.dilemmas()[CASE].moments[at].at)<=60),"ACC-6204: the meeting is one scene of half an hour")
	check(tells(CASE,[0,2],"You pushed it in, and you ran it last") and tells(CASE,[1,2],"I don't remember") and ends(CASE,[1,2,2,1]).voice_3<ends(CASE,[0,2,2,1]).voice_3,"ACC-6204: Sam speaks when both have calmed down, and pays for it otherwise")
	var held: Array=[]
	for picks in all_roads(CASE):
		var end: Dictionary=ends(CASE,picks)
		if picks[3]==1: held.append([picks,end.agreement_held])
		var page: String=played(CASE,picks.slice(0,3)).prompt
		check(page.contains("has held" if end.agreement_held==1 else "has not held"),"ACC-6204: the week later is checked on the page: "+str(picks))
		check(end.agreement_now==int(picks[3]==1 or (picks[3]==0 and end.agreement_held==1)),"ACC-6204: and what is done then decides: %s %s" % [picks,end])
	for at in 3: for option in 3: check(held.any(func(row): return row[0][at]==option and row[1]==1),"ACC-6204: no single choice spoils the agreement: %d %d" % [at,option])
	check(held.any(func(row): return row[1]==0) and not held.any(func(row): return row[0][0]==1 and row[0][1]==0 and row[1]==1),"ACC-6204: proposals alone, with the old quarrel left out, do not hold")
	check(ends(CASE,[1,0,2,1]).kept<ends(CASE,[0,1,2,1]).kept,"ACC-6204: a broken week costs orders: %s %s" % [ends(CASE,[1,0,2,1]),ends(CASE,[0,1,2,1])])
	check(ends(CASE,[1,0,2,0]).bank<ends(CASE,[1,0,2,1]).bank and ends(CASE,[0,1,2,2]).voice_1<ends(CASE,[0,1,2,1]).voice_1,"ACC-6204: looking away costs money, and an order from above costs openness")
	true_on_every_road(CASE,"ACC-6204",{
		"Jules rang Ren":func(c): return c.agreement_held==1 and c.deal==1,
		"went over to Ren and asked":func(c): return c.agreement_held==1 and c.deal>1,
		"The change times have moved":func(c): return c.agreement_now==1 and c.deal==1,
		"a third way":func(c): return c.agreement_now==1 and c.deal==2,
		"moved one customer":func(c): return c.agreement_now==1 and c.deal==3,
		"three changes a day instead of six":func(c): return c.deal==1})
	sums(CASE,"ACC-6204",[])
	check(prompt.contains("Six times a day") and prompt.contains("four hours a week"),"ACC-6204: the complaint is larger than the first proposal")
	check(tells(CASE,[0,1,2],"two hours a week, no longer four") and ends(CASE,[0,1,2,1]).extra_minutes==2 and ends(CASE,[0,1,0,1]).extra_minutes==3,"ACC-6204: half the changes cost half the minutes")
