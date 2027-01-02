extends "res://tests/test_case.gd"
## #1618 (ACC-6207): on three role days the crew says what it intends to do, the supervisor only asks, and the proposals get better with the questions.
## That every result stays as it was is checked by the role_day suites against harness/role-day-sets.json.
const RoleDay=preload("res://game/sim/role_day.gd")
const DAYS=["team_leader","shift_supervisor","warehouse_manager"]

func run() -> void:
	for id in DAYS:
		var role: Dictionary=RoleDay.roles()[id]
		check(RoleDay.problems(id,role).is_empty(),"ACC-6207: %s is well formed: %s" % [id,RoleDay.problems(id,role)])
		for moment in role.moments:
			for option in moment.options: for spanish in [false,true]: check(RoleDay.text(option.text,spanish).contains("?"),"ACC-6207: every answer is a question: "+RoleDay.text(option.text,spanish))
			for option in moment.options: for spanish in [false,true]: check(not option.has("checks") or RegEx.create_from_string("(?i)¿(en )?(qué|quién|dónde|cuánto)" if spanish else "\"(What|Who|Which|Where|How)").search(RoleDay.text(option.text,spanish))!=null,"ACC-6207: a question for facts cannot be answered with yes: "+RoleDay.text(option.text,spanish))
			check(moment.options.any(func(option): return option.has("checks")) and moment.options.any(func(option): return not option.has("checks")),"ACC-6207: a question can ask for facts or for a yes: "+str(moment.at))
		var asked: Array=role.moments.map(func(moment): return range(moment.options.size()).filter(func(at): return moment.options[at].has("checks"))[0])
		var told: Array=role.moments.map(func(moment): return range(moment.options.size()).filter(func(at): return not moment.options[at].has("checks"))[0])
		for spanish in [false,true]:
			for at in role.moments.size():
				var better: String=RoleDay.play(id,asked.slice(0,at),spanish).prompt
				var same: String=RoleDay.play(id,told.slice(0,at),spanish).prompt
				for prompt in [better,same]: check(prompt.to_lower().contains("pienso" if spanish else "i intend to") and prompt.find("{")<0,"ACC-6207: the crew says what it intends: "+prompt)
				if at>0:
					var line: Array=role.moments[at].also.filter(func(entry): return entry.fact=="checked").map(func(entry): return RoleDay.text(entry,spanish))
					check(line.size()==2 and same.contains(line[0]) and better.contains(line[1]) and not better.contains(line[0]) and not same.contains(line[1]),"ACC-6207: good questions bring a better proposal: %s %d" % [id,at])
			var good: Dictionary=RoleDay.play(id,asked,spanish)
			var poor: Dictionary=RoleDay.play(id,told,spanish)
			check(good.counts.checked==5 and poor.counts.checked==0,"ACC-6207: the day counts the questions that asked for facts: %s %s" % [good.counts.checked,poor.counts.checked])
			check(good.debrief.contains("Fíjate en cómo cambiaron las propuestas" if spanish else "Listen to how the proposals changed") and poor.debrief.contains("La gente te trae aquello" if spanish else "People bring you what you ask them for") and not poor.debrief.contains("Las otras" if spanish else "The others asked"),"ACC-6207: the review shows how the proposals changed: "+id)
	# A question that leads nowhere, because nobody had shown Sam the job, was asked all the same.
	check(RoleDay.play("team_leader",[1,0,2,2,2]).counts.checked==2,"ACC-6207: a question without an answer was still asked")
	check(RoleDay.play("team_leader",[1,1,1,1,2],true).debrief.contains("1 de tus cinco preguntas quería saber"),"ACC-6207: one question takes the singular in Spanish")
	# What a proposal tells must be true on every road to it.
	for entry in RoleDay.roles().shift_supervisor.moments[3].also: for spanish in [false,true]: for word in ["metal","sheet","count","chapa","contado"]:
		check(not RoleDay.text(entry,spanish).contains(word),"ACC-6207: Ren does not plan for the metal that nobody told Ren about: "+RoleDay.text(entry,spanish))
	check(not RoleDay.play("warehouse_manager",[0]).prompt.contains("both ways") and not RoleDay.play("warehouse_manager",[0],true).prompt.contains("los dos caminos"),"ACC-6207: nobody has walked through a blocked opening")
	check(RoleDay.play("shift_supervisor",[0]).prompt.contains("says Ren. \"I intend to"),"ACC-6207: the better proposal comes from somebody who heard the question, and Sam was not there yet")
	# `checked` is wording only: a goal or a condition on it would change who wins without a new measurement.
	for place in ["goal","when"]:
		var ruled: Dictionary=RoleDay.roles().team_leader.duplicate(true)
		if place=="goal": ruled.play_goals[0].fact="checked"
		else: ruled.moments[1].options[0].when.fact="checked"
		check(RoleDay.problems("team_leader",ruled).any(func(line): return line.contains("unknown measure checked")),"ACC-6207: nothing in a day may depend on the count of questions: "+place)
	for failure in failures: printerr(failure)
	print(("PASS: intend %d checks: ACC-6207" % checks) if failures.is_empty() else ("FAIL: intend %d of %d checks failed" % [failures.size(),checks]))
	quit(int(not failures.is_empty()))
