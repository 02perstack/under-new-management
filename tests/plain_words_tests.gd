extends "res://tests/test_case.gd"
## ACC-6053 (#1686): a hard word is explained in the case that uses it, in the player's language, by mouse and by keyboard.
const Module=preload("res://game/sim/method_module.gd")
const Player=preload("res://game/ui/module_player.gd")
const L=preload("res://game/ui/localization.gd")

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var with_words: Array=Module.list().map(func(id): return Module.load_file(Module.DIR+id+".json").module).filter(func(m): return m.has("words"))
	check(with_words.size()>=10,"ten lessons explain their words")
	for m in with_words:
		check(Module.spanish_gaps(m.words).is_empty(),"%s: every word has both languages" % m.id)
		for lang in ["en","es"]:
			var used:={}
			for s in m.scenarios+[m.follow_up_case]:
				for one in Module.words(m,str(s.id),lang): used[one[0]]=true
			var unused: Array=m.words.map(func(w): return w.word[lang]).filter(func(word): return not used.has(word))
			check(unused.is_empty(),"%s (%s): a word is explained that no case uses: %s" % [m.id,lang,unused])
	# A short word is found only as itself: "Die" is not in "died", "Lock" is in "locks".
	var made:={"registers":{},"follow_up_case":{"id":"f"},"scenarios":[{"id":"a","brief":{"en":"The locks were isolated, and it died.","es":"x"},"task":{"type":"decision"}}],
		"words":["Lock","Die","Isolate","Lead time"].map(func(w): return {"word":{"en":w,"es":w},"means":{"en":"m","es":"m"}})}
	check(Module.words(made,"a").map(func(w): return w[0])==["Lock","Isolate"],"the words of a case")
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for lang in ["en","es"]:
		L.select_locale(lang)
		var dialog: AcceptDialog=Player.open(game,"sa1-hierarchy-of-controls")
		await process_frame
		dialog.find_child("scenario_s1",true,false).pressed.emit()
		await process_frame
		var rows: Array=dialog.find_children("HardWords","",true,false).filter(func(n): return not n.is_queued_for_deletion())
		check(rows.size()==1,"the case shows its hard words")
		if rows.is_empty(): continue
		var meaning: Label=rows[0].get_parent().get_node("WordMeaning")
		check(meaning.text=="","nothing is explained before a word is chosen")
		for button in rows[0].get_children():
			button.grab_focus()
			await process_frame
			check(button.has_focus() and meaning.text.begins_with(button.text+": ") and meaning.text.length()>button.text.length()+10,"the keyboard explains "+button.text)
			meaning.text=""
			button.pressed.emit()
			check(meaning.text.begins_with(button.text+": "),"a press explains "+button.text)
		check(rows[0].get_children().any(func(b): return b.text=={"en":"Interlock","es":"Enclavamiento"}[lang]),"the word of this case is there in "+lang)
		dialog.queue_free()
		await process_frame
	L.select_locale("en")
	if not failures.is_empty():
		printerr("Plain words tests: %d failure(s)" % failures.size())
		return quit(1)
	print("PASS: plain words %d checks: a hard word is explained in the case that uses it" % checks)
	quit()
