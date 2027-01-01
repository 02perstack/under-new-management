extends "res://tests/people_case_tests.gd"
## Epic #1499, in a suite of its own so that none takes long: a friend who does not reach the standard (#1617).
const MINE=["a-date-for-a-friend"]

func mine(id: String) -> bool:
	return id in MINE

func tales() -> void:
	friend()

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
		"Two weeks ago you wanted to decide":func(c): return c.jules_now==4,
		"Of the four lists since then, two were short":func(c): return c.jules_now==4,
		"Two weeks ago it was decided":func(c): return c.date_set==2 and c.job_end==1,
		"You have no date to give":func(c): return c.date_set==1,
		"would have needed a date":func(c): return c.date_set==1,
		"would have needed the truth":func(c): return c.sam_told==2,
		"found it out alone":func(c): return c.sam_told==3,
		"both would have needed":func(_c): return false,
		"two lists since then":func(_c): return false,
		"nobody has been told anything":func(_c): return false,
		"Jules makes the list, and it is right":func(c): return c.date_set==3 and c.job_end==1,
		"Jules cuts metal, and does it well":func(c): return c.job_end==2 or c.job_end==1 and c.date_set==2,
		"Jules has gone":func(c): return c.job_end==3,
		"it is still open":func(c): return c.jules_now==4,
		"And I am still waiting":func(c): return c.jules_now==4 and c.team_word==1,
		"Ren has rebuilt six more cabinets":func(c): return c.sam_told==2,
		"heard it in the canteen":func(c): return c.sam_told==2,
		"two were crooked. Sam rebuilt both":func(c): return c.sam_told==3})
	true_on_every_road(CASE,"ACC-6206",{
		"Hace dos semanas querías decidir":func(c): return c.jules_now==4,
		"De las cuatro listas desde entonces, en dos faltaba":func(c): return c.jules_now==4,
		"Hace dos semanas se decidió":func(c): return c.date_set==2 and c.job_end==1,
		"No tienes ninguna fecha que darles":func(c): return c.date_set==1,
		"le habría hecho falta una fecha":func(c): return c.date_set==1,
		"le habría hecho falta la verdad":func(c): return c.sam_told==2,
		"lo descubrió por su cuenta":func(c): return c.sam_told==3,
		"a las dos les habría hecho falta":func(_c): return false,
		"dos listas desde entonces":func(_c): return false,
		"a nadie se le ha dicho nada":func(_c): return false},true)
	sums(CASE,"ACC-6206",[])
	for picks in all_roads(CASE): if picks[0]==0: for dated in [1,2]: # whichever way it ends: more help, another job or a parting
		var late: Dictionary=ends(CASE,picks)
		var early: Dictionary=ends(CASE,[dated]+picks.slice(1))
		check(late.voice_2<early.voice_2 and late.voice_3<early.voice_3,"ACC-6206: without a date Ren and Sam carry it longer, and it shows: %s %s %s" % [picks,[late.voice_2,late.voice_3],[early.voice_2,early.voice_3]])
	for option in RoleDay.dilemmas()[CASE].moments[1].options: check(not option.text.en.contains("then Sam") and not option.text.es.contains("luego lo de Sam"),"ACC-6206: no answer promises a talk with Sam that never comes")
	for event in RoleDay.dilemmas()[CASE].play.events: if event["do"]=="pause_machine" and event.has("after"): check(event.after.en.contains("%d minutes" % event.minutes) and event.after.es.contains("%d minutos" % event.minutes),"ACC-6206: the minutes in the text are the minutes at the machine: "+event.after.en)
	for picks in all_roads(CASE): check(("Jules" in seen(CASE,picks,"crew_today"))==(ends(CASE,picks).jules_now!=3),"ACC-6206: the page shows who is there: "+str(picks))
	check(ends(CASE,[0,0,0,1]).voice_2<ends(CASE,[1,0,0,1]).voice_2-10 and ends(CASE,[0,0,0,1]).voice_2<ends(CASE,[2,0,0,1]).voice_2-10,"ACC-6206: whoever waited pays with Ren's openness")
	check(ends(CASE,[0,0,2,1]).bank<ends(CASE,[1,0,2,1]).bank-1000 and ends(CASE,[0,0,2,1]).voice_3<ends(CASE,[1,0,2,1]).voice_3,"ACC-6206: an ending without a warning costs money, and the trust of those who stay")
	check(ends(CASE,[2,1,0,1]).voice_3<ends(CASE,[2,0,0,1]).voice_3 and ends(CASE,[2,1,0,1]).extra_minutes>ends(CASE,[2,0,0,1]).extra_minutes,"ACC-6206: sparing Sam the truth hurts Sam, and the work")
	var words: String=JSON.stringify(RoleDay.dilemmas()[CASE]).to_lower()
	for label in ["burnout","depress","alcohol","narciss","personality","personalidad"," old "," age "]: check(not words.contains(label),"ACC-6206: no diagnosis and no protected trait is the problem: "+label)
	check(played(CASE,[0,0,0,0]).debrief.contains("No employment lawyer and no people adviser has checked this case"),"ACC-6206: it says that no expert has checked it")
	for third in 3: check(all_roads(CASE).any(func(picks): return picks[2]==third and ends(CASE,picks).voice_2>50 and ends(CASE,picks).voice_3>50),"ACC-6206: help, another job and a parting can each be done decently: %d" % third)
