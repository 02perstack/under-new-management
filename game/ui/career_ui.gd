extends RefCounted
## #540: the career page. It shows the jobs so far, what each left behind, and the jobs that are open now. The days
## themselves are played on the shared screen (role_day_ui.gd); the career is kept with the player's settings.

const L=preload("res://game/ui/localization.gd")
const Career=preload("res://game/sim/career.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const Days=preload("res://game/ui/role_day_ui.gd")
const Liked=preload("res://game/ui/liked_work_ui.gd")
const EmployerPage=preload("res://game/ui/employer_page_ui.gd")

static func read(game) -> Dictionary:
	var stored=game.shell.settings.get_value("career","state",{})
	return stored.duplicate(true) if Career.valid(stored) else {}

static func store(game, career: Dictionary) -> void:
	game.shell.settings.set_value("career","state",career)
	game.shell.save_settings()

static func title(id: String) -> String:
	return RoleDay.text(RoleDay.roles()[id].title,L.spanish())

static func page(game, header: String) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("ROLE DAYS")
	game.session_panels.directory=true
	game.session_panels.other_floor=true
	game.session_panels.report_header.text=header.to_upper()
	game.report_text.set_meta("story",true)
	game.report_scroll.set_deferred("scroll_vertical",0)

static func show_career(game) -> void:
	var career: Dictionary=read(game)
	var lines: Array=[]
	page(game,L.t("Your career"))
	if career.is_empty():
		lines=[L.t("You begin with an entry job. Each job is one working day. A day that shows good judgement opens the next job: a step up, or a step into another function."),
			L.t("It is one company. What you did in an earlier job, and how you prepared the person after you, changes how the later days begin.")]
		game.report_link(L.f("Start as %s",[title(Career.begin().now).to_lower()]),func():
			store(game,Career.begin())
			open_job(game))
	else:
		for index in career.jobs.size(): lines.append(chapter(career,index))
		add_steps(game,career,lines)
	add_liked(game,lines)
	game.report_link(L.t("Show an employer how you decided"),func(): EmployerPage.open(game)).name="EmployerPageLink"
	lines.append(L.t("The titles are jobs in this game. They say nothing about what you may do at work. No person who does these jobs has checked the days."))
	game.report_text.text="\n\n".join(lines)
	game.open_detail_report()

## One finished job: what the day showed, how the successor was prepared, and what of it came back later.
static func chapter(career: Dictionary, index: int) -> String:
	var spanish: bool=L.spanish()
	var job: Dictionary=career.jobs[index]
	var goals: Array=RoleDay.roles()[job.id].play_goals
	var rows: Array=["%d. %s" % [index+1,title(job.id)]]
	for number in goals.size(): rows.append("   "+L.f("Met: %s" if job.met[number] else "Not met: %s",[RoleDay.text(goals[number].text,spanish)]))
	if career.help.has(job.id): rows.append("   "+RoleDay.text(Career.data().jobs[job.id].help.options[career.help[job.id]].after,spanish))
	for later in career.jobs.slice(index+1).map(func(row): return row.id)+([career.now] if Career.finished(career).is_empty() else []):
		for line in Career.carried(career,later): if line.from==job.id: rows.append("   → "+title(later)+": "+RoleDay.text(line.text,spanish))
	return "\n".join(rows)

static func add_steps(game, career: Dictionary, lines: Array) -> void:
	var spanish: bool=L.spanish()
	var last: Dictionary=Career.finished(career)
	var rules: Dictionary=Career.data().jobs[career.now]
	if last.is_empty(): game.report_link(L.f("Next: %s",[title(career.now)]),func(): open_job(game))
	elif not Career.ready(last): lines.append(L.f("Another job opens when a day meets at least %d of its %d goals.",[int(rules.needs),last.met.size()]))
	elif rules.up.is_empty(): lines.append(L.t("You have reached the end of this career. Read back what each job left behind for the next."))
	elif Career.owes_help(career):
		lines.append(RoleDay.text(rules.help.prompt,spanish))
		for index in rules.help.options.size():
			var choice: int=index
			game.report_link(RoleDay.text(rules.help.options[index].text,spanish),func():
				career.help[career.now]=choice
				store(game,career)
				show_career(game))
	else:
		for way in [["up","A step up"],["aside","A step into another function"]]:
			for id in rules[way[0]]: game.report_link(title(id).to_upper()+"\n"+L.t(way[1]),func():
				Career.move(career,id)
				store(game,career)
				open_job(game))
	if not last.is_empty(): game.report_link(L.t("Play the day again"),func(): open_job(game))
	if not career.jobs.is_empty(): game.report_link(L.t("Start a new career"),func():
		game.shell.confirm_discard(L.t("Start a new career?"),func():
			store(game,Career.begin())
			show_career(game),L.t("The jobs of this career are forgotten.")))

## #1689: where the player stopped in the day of the job they have now.
static func place(game, id: String) -> Dictionary:
	var career: Dictionary=read(game)
	return Days.place("career/"+id,id,Career.setup(career,id)) if career.get("now","")==id else {}

static func open_job(game) -> void:
	game.inspector_history.step(game,"CAREER",func(): show_career(game),func(): show_job(game))

## The first page of a day in a career: the question, the goals, and what follows the player from earlier jobs.
static func show_job(game) -> void:
	var spanish: bool=L.spanish()
	var career: Dictionary=read(game)
	var id: String=career.now
	var role: Dictionary=RoleDay.roles()[id]
	var before: Array=Career.carried(career,id).map(func(line): return RoleDay.text(line.text,spanish))
	Days.way_out(game,L.t("Your career"),func(): show_career(game))
	page(game,title(id))
	var lines: Array=[RoleDay.text(role.get("play_question",role.question),spanish)]
	if not before.is_empty(): lines.append(L.t("From your earlier jobs")+"\n"+Days.bullets(before))
	lines.append(L.t("Your goals for the day")+"\n"+Days.bullets(role.play_goals.map(func(goal): return RoleDay.text(goal.text,spanish))))
	lines.append(Days.checked(id))
	game.report_text.text="\n\n".join(lines)
	var stopped: Dictionary=place(game,id)
	var job: Dictionary={
		"setup":Career.setup(career,id),"back":func(): show_career(game),
		"done":func(picks: Array, day: Dictionary):
			var now: Dictionary=read(game)
			if now.get("now","")!=id: return
			Career.finish(now,picks,day)
			store(game,now)}
	var start: Button=game.report_link(L.t("Start the day"),func(): Days.show_day(game,id,[],Callable(),"",job))
	if not stopped.is_empty(): start=Days.go_on_link(game,stopped,role,func(): Days.show_day(game,id,stopped.picks,Callable(),"",job))
	game.open_detail_report()
	game.session_panels.pin_report_action(start)
	Days.show_people(game,role.cast,role.cast.keys())

## #1751: after a few role days, the question which moments were liked.
static func add_liked(game, lines: Array) -> void:
	var played: Array=Liked.played(game)
	if played.size()<Career.AFTER: lines.append(L.f("After %d role days the game asks which moments you liked and suggests jobs to look at. Played so far: %d.",[Career.AFTER,played.size()]))
	else: game.report_link(L.t("Jobs like the moments you enjoyed"),func(): Liked.open(game)).name="LikedWork"
