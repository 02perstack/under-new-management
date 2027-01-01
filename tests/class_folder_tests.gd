extends "res://tests/test_case.gd"
## #1573: a folder of a thousand result files becomes one table, and every file that is damaged, repeated, older or from another
## version is named. The files are made in the throw-away profile and removed again.
const ClassFolder=preload("res://game/sim/class_folder.gd")
const Record=preload("res://game/sim/learner_record.gd")
const L=preload("res://game/ui/localization.gd")
const FOLDER="user://class_results"
const COHORT="user://class_cohort"
const LEARNERS=991 # with the nine special files below: a thousand
var game

func attempt(id: String, score, day: String="2026-12-01") -> Dictionary:
	return {"attempt_id":id,"scenario":"The Rush Order","scenario_version":1,"started":day+"T09:00:00","finished":day+"T09:30:00","status":"completed","outcome_score":40.0,
		"process_score":score,"rubric_version":null if score==null else 1,"hints_used":0,"reflection":"","achievements":[],"competency":{"verified":false,"verified_by":null}}

func learner(index: int, attempts: Array, saved: String="2026-12-02T10:00:00") -> Dictionary:
	return {"version":1,"learner_id":"learner-%04d" % index,"display_name":"Learner %04d" % index,"attempts":attempts,"saved":saved}

func put(name: String, content) -> void:
	var file=FileAccess.open(FOLDER.path_join(name),FileAccess.WRITE)
	file.store_string(content if content is String else JSON.stringify(content,"  "))
	file.close()

func clear(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder): return
	for name in DirAccess.get_directories_at(folder): DirAccess.remove_absolute(folder.path_join(name))
	for name in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)

func read_all(cohort: String=COHORT):
	var reading=ClassFolder.new(cohort)
	check(reading.open(FOLDER)=="","the folder opens")
	while not reading.done(): reading.read_next()
	return reading

func cohort_text() -> String:
	var all:=""
	for name in DirAccess.get_files_at(COHORT): all+=name+FileAccess.get_file_as_string(COHORT.path_join(name))
	return all

func thousand() -> void:
	clear(FOLDER)
	clear(COHORT)
	DirAccess.make_dir_recursive_absolute(FOLDER.path_join("group b"))
	for index in LEARNERS: put("r%04d.json" % index,learner(index,[attempt("a%d" % index,null if index%10==0 else float(index%101))]))
	put("a older.json",learner(1,[attempt("a1",99.0),attempt("first",5.0,"2026-11-01")],"2026-11-30T10:00:00")) # read before the newer file
	put("z older.json",learner(2,[attempt("a2",99.0)],"2026-11-30T10:00:00")) # read after it
	put("z again.json",learner(3,[attempt("a3",3.0)],"2026-12-09T10:00:00")) # the same results, exported once more
	put("z cut off.json",JSON.stringify(learner(4,[attempt("a4",100.0)],"2027-01-01T10:00:00")).left(120))
	put("z bad score.json",learner(5,[attempt("a5",900.0)],"2027-01-01T10:00:00"))
	put("z empty.json","")
	put("z newer.json",learner(6,[],"2027-01-01T10:00:00").merged({"version":2},true))
	put("z old version.json",learner(7,[]).merged({"version":0},true))
	put("notes.txt","bring the forms")
	var began: int=Time.get_ticks_msec()
	var reading=read_all()
	print("read %d files in %d ms" % [reading.at,Time.get_ticks_msec()-began])
	check(reading.at==1000,"a thousand files: %d" % reading.at)
	for names in reading.listed.values(): names.sort()
	check(reading.listed=={"folders":["group b"],"other":["notes.txt"],"older":["a older.json","z older.json"],"repeated":["z again.json"],
		"damaged":["z bad score.json","z cut off.json","z empty.json"],"newer_version":["z newer.json"],"older_version":["z old version.json"]},str(reading.listed))
	began=Time.get_ticks_msec()
	var table: Dictionary=reading.table()
	print("table in %d ms" % (Time.get_ticks_msec()-began))
	check(table.rows.size()==LEARNERS and table.without_case==0,str(table.rows.size()))
	var names: Array=table.rows.map(func(row): return row.name)
	var sorted: Array=names.duplicate()
	sorted.sort()
	check(names==sorted,"the order is by name, never by score")
	check([0,1,2,3,4,5,6,7].map(func(index): return table.rows[index].score)==[null,1.0,2.0,3.0,4.0,5.0,6.0,7.0],"the newer file decides, a damaged one changes nothing, and not assessed is not zero")
	check(table.rows[1].attempts==2,"an attempt that only the older file has is kept")
	check(table.cases.map(func(group): return [group.case,null if group.rubric_version==null else int(group.rubric_version),group.n,group.scores.size()])==[["The Rush Order",1,891,891],["The Rush Order",null,100,0]],str(table.cases.size()))
	check(table.cases[0].low==24.0 and table.cases[0].high==74.0 and table.cases[1].low==null,str([table.cases[0].low,table.cases[0].high]))
	var kept: String=cohort_text()
	var second=read_all()
	check(second.listed.repeated.size()+second.listed.older.size()==994 and second.newest.is_empty(),"the same folder again adds nothing and says so: "+str(second.listed.keys()))
	check(second.table().rows.size()==LEARNERS and cohort_text().length()==kept.length(),"and loses nothing")

func small() -> void:
	clear(FOLDER)
	clear(COHORT)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	for index in 9: put("%d.json" % index,learner(index,[attempt("a",50.0+index)]))
	put("lesson only.json",learner(20,[]))
	put("unread.json",learner(21,[]))
	var reading=ClassFolder.new(COHORT)
	reading.open(FOLDER)
	while reading.at<10: reading.read_next()
	reading.stop()
	check(reading.done() and reading.listed=={"unread":["unread.json"]},"what was not read is named: "+str(reading.listed))
	var table: Dictionary=reading.table()
	check(table.cases[0].scores.size()==9 and table.cases[0].low==null and table.without_case==1,"nine scores have no spread, and a learner without a case is counted")
	check(ClassFolder.new(COHORT).open("user://no such folder")=="Could not open that folder.","a missing folder")
	# A copy the cohort cannot keep is named too.
	put("blocked","x")
	var blocked=ClassFolder.new(FOLDER.path_join("blocked"))
	blocked.open(FOLDER)
	blocked.read_next()
	check(blocked.listed=={"unsaved":["0.json"]} and blocked.learners.is_empty(),str(blocked.listed))

func text() -> String: return game.report_text.text

func button(label: String) -> Button:
	for link in game.report_links.get_children():
		if link is Button and link.text==label and not link.is_queued_for_deletion(): return link
	check(false,"no button "+label+" in "+str(game.report_links.get_children().map(func(link): return link.get("text"))))
	return null

func speak(locale: String) -> void:
	game.shell.settings.set_value("accessibility","locale",locale)
	game.shell.apply_settings()

## The class page over the thousand files, with a sign of life while it reads.
func page() -> void:
	game.report_dialogs.show_cohort_view()
	button("Read a folder of learner records").pressed.emit()
	var picker=game.find_child("FolderPicker",true,false)
	check(picker!=null and picker.file_mode==FileDialog.FILE_MODE_OPEN_DIR,"a folder is asked for")
	picker.hide()
	picker.dir_selected.emit(ProjectSettings.globalize_path(FOLDER))
	var seen:={}
	var longest:=0
	var last: int=Time.get_ticks_msec()
	var started: int=last
	while text().contains("Reading file"):
		seen[text()]=true
		check(button("Stop reading")!=null,"reading can be stopped")
		await process_frame
		if text().contains("Reading file"): longest=maxi(longest,Time.get_ticks_msec()-last)
		else: print("the finished page took %d ms" % (Time.get_ticks_msec()-last))
		last=Time.get_ticks_msec()
	print("signs of life: %d, longest gap %d ms" % [seen.size(),longest])
	# Ten signs, or one in 200 ms where the computer reads a thousand files in less than two seconds.
	var wanted: int=clampi((last-started)/200,2,10)
	check(seen.size()>=wanted,"the page counts while it reads: %d of %d in %d ms" % [seen.size(),wanted,last-started])
	for said in ["Files read: 1000. Learners: 991.","z bad score.json, z cut off.json, z empty.json","a older.json","z older.json","z again.json","z newer.json","z old version.json","notes.txt","group b",
		"891 learners assessed, with version 1 of the rubric. The middle half of the class scored from 24 to 74.","100 learners not assessed","this page shows no ranking","Learner 0005 (learne) · The Rush Order: 5/100","Learner 0010 (learne) · The Rush Order: not assessed"]:
		check(text().contains(said),"missing on the page: "+said+"\n"+text().left(1500))
	last=Time.get_ticks_msec()
	button("Back").pressed.emit()
	print("the cohort view of the class took %d ms" % (Time.get_ticks_msec()-last))
	check(text().contains("Instructor view.") and text().contains("Learner 0005"),"Back leads to the cohort view, which has the class")
	# ACC-6419: fifty learners at a time, by name, with their lines and buttons; every learner is reached. The learner of this computer is one more.
	var names:={}
	var pages:=0
	while true:
		pages+=1
		var labels: Array=game.report_links.get_children().filter(func(link): return link is Button and not link.is_queued_for_deletion()).map(func(link): return link.text)
		check(labels.size()<75,"page %d of the class has %d buttons" % [pages,labels.size()])
		check(text().count(" · The Rush Order: ") in range(40,51) and text().contains("mean 49.2, coverage 891 of 991 learners"),"a part of the class, and the mean of all of it: "+text().left(600))
		for label in labels: if label.begins_with("Completion record for "): names[label]=true
		var next: String="Learners %d to %d of %d" % [pages*50+1,mini(pages*50+50,LEARNERS+1),LEARNERS+1]
		if not labels.has(next): break
		button(next).pressed.emit()
	check(pages==20 and names.size()==LEARNERS,"%d pages reach %d learners" % [pages,names.size()])
	button("Completion record for Learner 0990").pressed.emit()
	button("Back").pressed.emit()
	check(button("Completion record for Learner 0990")!=null,"Back leads to the same part of the class")

## Stopped after a few files, and left for another page: both say what was not read.
func stopped() -> void:
	game.report_dialogs.ClassFolderUi.read(game,FOLDER,"latest",game.report_dialogs.show_report)
	await process_frame
	button("Stop reading").pressed.emit()
	while text().contains("Reading file"): await process_frame
	check(text().contains("Not read, because you stopped:") and text().contains("z newer.json"),"what was not read is named: "+text().left(300))
	game.report_dialogs.ClassFolderUi.read(game,FOLDER,"latest",game.report_dialogs.show_report)
	await process_frame
	game.report_dialogs.show_team_results()
	var other: String=text()
	for frame in 3: await process_frame
	check(text()==other and game.status.text.contains("Reading the folder stopped after"),"another page is not written over: "+game.status.text)
	game.report_dialogs.ClassFolderUi.read(game,"user://no such folder","latest",game.report_dialogs.show_report)
	check(text()==other and game.status.text.contains("Could not open that folder."),game.status.text)

func spanish() -> void:
	speak("es")
	game.report_dialogs.ClassFolderUi.read(game,FOLDER,"latest",game.report_dialogs.show_report)
	check(text().contains("Leyendo el archivo 0 de 11."),text())
	while text().contains("Leyendo el archivo"): await process_frame
	for said in ["Archivos leídos: 11. Alumnos: 11.","9 alumnos evaluados, con la versión 1 de la rúbrica. Menos de 10","Alumnos cuyo registro no tiene ningún caso: 2.","no muestra ninguna clasificación","contando el intento evaluado último"]:
		check(text().contains(said),"missing in Spanish: "+said+"\n"+text())
	speak("en")

func run() -> void:
	root.gui_embed_subwindows=true
	thousand()
	clear("user://cohort")
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.shell.enter_session()
	await page()
	await stopped()
	clear("user://cohort")
	small()
	DirAccess.remove_absolute(FOLDER.path_join("blocked"))
	await spanish()
	for folder in [FOLDER,COHORT,"user://cohort"]:
		clear(folder)
		check(not DirAccess.dir_exists_absolute(folder),"the made files are removed: "+folder)
	game.queue_free()
	await process_frame
	if failures.is_empty(): print("PASS: class folder %d checks" % checks)
	quit(0 if failures.is_empty() else 1)
