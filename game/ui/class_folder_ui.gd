extends RefCounted
## #1573: the instructor chooses a folder, sees how far the reading is, and gets one table of the class. The rules are in class_folder.gd.

const L=preload("res://game/ui/localization.gd")
const ClassFolder=preload("res://game/sim/class_folder.gd")
const CohortView=preload("res://game/sim/cohort_view.gd")
const TrialUi=preload("res://game/ui/trial_ui.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const SLICE_MS=50 # the page is drawn again at least this often while it reads
## Kinds of ClassFolder.listed, the most important first.
const KINDS=[["damaged","Damaged, too large, or not a learner record. Nothing was taken from them, so ask for these files again:"],
	["unsaved","Could not be saved in the cohort on this computer. Check the free disk space and read the folder again:"],
	["unread","Not read, because you stopped:"],
	["newer_version","Made by a newer version of the game. Update the game and read the folder again:"],
	["older_version","An older version number that this game cannot read:"],
	["older","Older than another result of the same learner. The newer one decides; attempts that only the older file has were added:"],
	["repeated","Repeated: they add nothing to what was read before:"],
	["other","Another kind of file, not opened:"],
	["folders","Folders inside this folder, not opened:"]]

static func choose(game, policy: String, back: Callable) -> void:
	if OS.has_feature("web"): game.refuse("Reading a whole folder needs the desktop version of the game. Here you can import one record at a time.")
	else: Exchange.open_folder(game,func(folder: String): read(game,folder,policy,back))

static func read(game, folder: String, policy: String, back: Callable) -> void:
	var reading=ClassFolder.new()
	var problem: String=reading.open(folder)
	if not problem.is_empty():
		game.refuse(problem)
		return
	TrialUi.begin(game,L.t("Results of a folder"))
	var stop: Button=game.report_link(L.t("Stop reading"),reading.stop)
	var progress=func() -> String: return L.f("Folder: %s",[folder])+"\n\n"+L.f("Reading file %d of %d.",[reading.at,reading.files.size()])
	game.report_text.text=progress.call()
	game.open_detail_report()
	while not reading.done():
		await game.get_tree().process_frame
		if not is_instance_valid(game): return
		if not is_instance_valid(stop) or not stop.is_visible_in_tree(): # another page is open, or none
			game.set_status(L.f("Reading the folder stopped after %d of %d files. What was read is in the cohort.",[reading.at,reading.files.size()]))
			return
		var until: int=Time.get_ticks_msec()+SLICE_MS
		while not reading.done() and Time.get_ticks_msec()<until: reading.read_next()
		game.report_text.text=progress.call()
	show(game,reading,policy,back)

static func show(game, reading, policy: String, back: Callable) -> void:
	TrialUi.begin(game,L.t("Results of a folder"))
	var table: Dictionary=reading.table(policy)
	var lines: Array=[L.f("Files read: %d. Learners: %d.",[reading.at,reading.learners.size()])+" "+L.t("Every file that was not used in full is named here." if not reading.listed.is_empty() else "Every file was used in full.")]
	for kind in KINDS:
		var names: Array=reading.listed.get(kind[0],[])
		if not names.is_empty(): lines.append(L.t(kind[1])+" "+L.f("%d in total.",[names.size()])+"\n"+", ".join(names))
	if not table.cases.is_empty(): lines.append(L.t("The class as a whole. Differences between learners can be chance, so this page shows no ranking."))
	for group in table.cases:
		if group.scores.is_empty(): lines.append(L.f("%s: %d learners not assessed. They are not counted as zero.",[L.t(group.case),group.n]))
		elif group.low==null: lines.append(L.f("%s: %d learners assessed, with version %d of the rubric. Fewer than %d are too few to show a spread.",[L.t(group.case),group.scores.size(),int(group.rubric_version),CohortView.MIN_GROUP]))
		else: lines.append(L.f("%s: %d learners assessed, with version %d of the rubric. The middle half of the class scored from %s to %s.",[L.t(group.case),group.scores.size(),int(group.rubric_version),TrialUi.points(group.low),TrialUi.points(group.high)]))
	if table.without_case>0: lines.append(L.f("Learners whose record holds no case: %d.",[table.without_case]))
	if not table.rows.is_empty(): lines.append(L.f("Each learner and case, by name, counting the %s assessed attempt:",[L.t(policy)])+"\n"+"\n".join(table.rows.map(func(row): return "%s (%s) · %s: %s" % [
		row.name if not row.name.is_empty() else L.t("No name"),row.learner_id.left(6),L.t(row.case),L.t("not assessed") if row.score==null else "%d/100" % int(row.score)])))
	game.report_link(L.t("Read another folder"),func(): choose(game,policy,back))
	game.report_link(L.t("Back"),back)
	game.report_text.text="\n\n".join(lines)
	game.open_detail_report()
