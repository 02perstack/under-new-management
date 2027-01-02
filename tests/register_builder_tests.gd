extends "res://tests/test_case.gd"
## REG (ACC-1701): the register data model checks a player's table against data-driven answers, accepts alternative answers,
## explains each error, ranks by the player's own scores, and the table UI is keyboard and controller usable, in Spanish too.
const Reg=preload("res://game/sim/register_builder.gd")
const RegisterTable=preload("res://game/ui/register_table.gd")
const Module=preload("res://game/sim/method_module.gd")
const L=preload("res://game/ui/localization.gd")
const LengthBox=preload("res://game/ui/length_box.gd")
const DialogFit=preload("res://game/ui/dialog_fit.gd")

func spec() -> Dictionary:
	return Module.load_file("res://Training/modules/framework-example.json").module.registers.risk

func fill(state: Dictionary, s: Dictionary, cells: Dictionary) -> void:
	for k in cells:
		var parts: PackedStringArray=k.split(".")
		check(Reg.set_cell(s,state,parts[0],parts[1],cells[k])=="","entry accepted: "+k)

func find_by_name(node: Node, wanted: String) -> Node:
	return node.find_child(wanted,true,false)

func run() -> void:
	var s: Dictionary=spec()
	check(Reg.spec_issue(s)=="","the example register spec is valid: "+Reg.spec_issue(s))
	# Data errors are named, not guessed.
	var bad: Dictionary=s.duplicate(true)
	bad.columns[2].of=["sev","nothing"]
	check(Reg.spec_issue(bad).contains("must come earlier"),"computed column naming a missing input is refused")
	bad=s.duplicate(true)
	bad.answer.cells["crane.sev"].accept=[]
	check(Reg.spec_issue(bad).contains("accept"),"an answer without accepted values is refused")
	bad=s.duplicate(true)
	bad.answer.rank.accept=[["crane","press"]]
	check(Reg.spec_issue(bad).contains("every row once"),"an accepted order must list every row")

	# Entry limits.
	var st: Dictionary=Reg.new_state(s)
	check(st.order==["crane","press","label"] and st.cells.is_empty(),"a new register starts empty in the spec's row order")
	check(Reg.set_cell(s,st,"crane","sev",9)!="" and Reg.set_cell(s,st,"crane","sev",2.5)!="" and Reg.set_cell(s,st,"nope","sev",3)!="" and Reg.set_cell(s,st,"crane","risk",3)!="","out-of-scale, fractional, unknown-row and computed-column entries are refused")
	check(st.cells.is_empty(),"refused entries change nothing")

	# A wrong but self-consistent register: severity 1 for the crane. The wrong cell is explained, the ranking still follows the player's scores.
	fill(st,s,{"crane.sev":1,"crane.lik":2,"press.sev":3,"press.lik":3,"label.sev":2,"label.lik":1})
	check(Reg.computed(s,st,"crane","risk")==2.0 and Reg.computed(s,st,"press","risk")==9.0,"computed column multiplies severity by likelihood")
	st.order=Reg.sorted_order(s,st)
	check(st.order==["press","crane","label"] or st.order==["press","label","crane"],"sort ranks by the computed column, highest first: "+str(st.order))
	check(st.order==["press","crane","label"],"equal scores keep the register's row order")
	var r: Dictionary=Reg.check(s,st,"en")
	check(r.total==2 and r.correct==1 and r.missing==0,"two answered cells are checked, one is right: label severity 2 is accepted as an alternative")
	var crane_cell: Dictionary=r.cells.filter(func(c): return c.row=="crane")[0]
	check(not crane_cell.ok and crane_cell.explain.begins_with("Severity 1 means"),"the error for severity 1 has its own explanation from the data")
	check(r.rank.consistent and not r.rank.matches and r.rank.explain.begins_with("The crane ranks first"),"the ranking follows the player's own scores but is not an accepted order")
	check(r.metrics["ok.crane.sev"]==false and r.metrics["ok.label.sev"]==true and r.metrics.rank_consistent==true and r.metrics.rank_ok==false and r.metrics.complete==true,"flat evidence for the rubric engine")
	var es: Dictionary=Reg.check(s,st,"es")
	check(es.cells.filter(func(c): return c.row=="crane")[0].explain.begins_with("Gravedad 1") and es.rank.explain.begins_with("La grúa"),"explanations come in Spanish")

	# An accepted alternative answer: crane severity 4 or 5; either order of the lower two rows.
	fill(st,s,{"crane.sev":5,"crane.lik":2,"label.sev":1})
	st.order=Reg.sorted_order(s,st)
	r=Reg.check(s,st,"en")
	check(r.correct==2 and r.pct==100.0 and r.rank.matches and r.rank.consistent and st.order[0]=="crane","accepted answers pass, top-ranked row is the crane")
	st.order=["press","crane","label"]
	r=Reg.check(s,st,"en")
	check(not r.rank.consistent and r.rank.explain.begins_with("Rank by the Risk column"),"an order that ignores the player's own numbers is flagged separately from a wrong score")
	check(Reg.move_row(st,"label",-1) and st.order==["press","label","crane"] and not Reg.move_row(st,"press",-1),"a row moves up or down one place and stops at the ends")

	# Missing entries are wrong, marked missing, and the register is not complete.
	var empty: Dictionary=Reg.new_state(s)
	r=Reg.check(s,empty,"en")
	check(r.correct==0 and r.missing==2 and not r.complete and r.rank.explain.begins_with("Score every row"),"an empty register: nothing correct, nothing invented, ranking asks for scores")
	check(Reg.spanish_gaps(s).is_empty(),"the example register has every text in both languages")

	typed_numbers()
	await number_boxes()
	await ui_checks(s)
	if failures.is_empty():
		print("PASS: register builder %d checks: ACC-1701" % checks)
		quit(0)
	else:
		print("FAIL: register builder %d of %d checks failed" % [failures.size(),checks])
		quit(1)

func ui_checks(s: Dictionary) -> void:
	L.install()
	L.select_locale("en")
	var table: Control=RegisterTable.new()
	root.add_child(table)
	table.setup(s)
	await process_frame
	var picker: OptionButton=find_by_name(table,"cell_crane_sev")
	check(picker!=null and picker.focus_mode==Control.FOCUS_ALL and picker.custom_minimum_size.y>=44,"a score cell is a focusable control at least 44 pixels high")
	var check_button: Button=find_by_name(table,"CheckButton")
	var sort_button: Button=find_by_name(table,"SortButton")
	check(check_button.focus_mode==Control.FOCUS_ALL and check_button.custom_minimum_size.y>=44 and sort_button.text=="Sort by Risk","check and sort buttons are focusable; the sort button names the rank column")
	check(picker.accessibility_name!="" and find_by_name(table,"rank_up_press").accessibility_name!="","cells and rank buttons have accessible names")
	var values: Dictionary={"crane":[5,2],"press":[3,3],"label":[1,1]}
	for row in values:
		for pair in [["sev",0],["lik",1]]:
			var p: OptionButton=find_by_name(table,"cell_%s_%s" % [row,pair[0]])
			var index: int=-1
			for i in p.item_count:
				if p.get_item_metadata(i)==values[row][pair[1]]: index=i
			p.select(index)
			p.item_selected.emit(index)
	check(table.state.cells["press.sev"]==3 and (find_by_name(table,"cell_press_risk") as Label).text=="9","choosing scores fills the table state and the computed column")
	sort_button.pressed.emit()
	await process_frame
	check(table.state.order==["crane","press","label"],"the sort button orders rows by risk")
	var got: Array=[]
	table.checked.connect(func(res): got.append(res))
	find_by_name(table,"CheckButton").pressed.emit()
	await process_frame
	check(got.size()==1 and got[0].correct==2 and got[0].rank.matches,"the check button reports a result with correct entries and an accepted order")
	var read:=func(node: Node) -> String: return " ".join(node.find_children("*","Label",true,false).map(func(l): return l.text))
	check(table.names.crane[0].text.contains("✓ Correct"),"ACC-5721: each row says in the table whether it is right")
	var text: String=read.call(find_by_name(table,"Feedback"))
	check(text.contains("2 of 2 entries correct") and text.contains("Correct") and text.contains("Ranking"),"feedback uses words, not colour alone: "+text)
	find_by_name(table,"rank_down_crane").pressed.emit()
	await process_frame
	check(table.state.order==["press","crane","label"] and find_by_name(table,"rank_up_press").disabled,"a rank button moves a row and the first row cannot move up")
	check(find_by_name(table,"rank_down_label").disabled,"the last row cannot move down")
	# Spanish chrome and data text.
	L.select_locale("es")
	var wordy: Dictionary=s.duplicate(true)
	wordy.rows[0].label={"en":"A press with a very long story ".repeat(8)}
	var wide: Control=RegisterTable.new()
	root.add_child(wide)
	wide.setup(wordy)
	await process_frame
	await process_frame
	var told: Label=wide.grid.get_children().filter(func(n): return n is Label and n.text.begins_with("A press with"))[0]
	check(told.size.x<=RegisterTable.ROW_TEXT+1.0 and told.get_line_count()>1 and wide.grid.size.x<=table.grid.size.x+RegisterTable.ROW_TEXT,"a long row text wraps, so the answer boxes stay in the window")
	wide.queue_free()
	var spanish_table: Control=RegisterTable.new()
	root.add_child(spanish_table)
	spanish_table.setup(s)
	await process_frame
	check(find_by_name(spanish_table,"CheckButton").text=="Comprobar mi registro" and find_by_name(spanish_table,"SortButton").text=="Ordenar por Riesgo","Spanish buttons and column names")
	check((find_by_name(spanish_table,"Title") as Label).text=="Registro de riesgo de máquinas","Spanish title from the data")
	find_by_name(spanish_table,"CheckButton").pressed.emit()
	await process_frame
	var spanish_text: String=read.call(find_by_name(spanish_table,"Feedback"))
	check(spanish_table.names.crane[0].text.contains("× "),"ACC-5721: a wrong row is marked with a sign and words")
	check(spanish_text.contains("0 de 2 entradas correctas") and spanish_text.contains("Sin rellenar"),"Spanish feedback: "+spanish_text)
	L.select_locale("en")
	await shapes(s)

## ACC-5725: the row names stay while a wide table scrolls, one row is a list of questions, and a reason has the whole width.
func shapes(s: Dictionary) -> void:
	var wide: Dictionary=s.duplicate(true)
	for i in 12: wide.columns.append({"id":"m%d" % i,"kind":"number","label":{"en":"Month %d" % i}})
	wide.columns.append({"id":"why","kind":"text","label":{"en":"Why"}})
	var table: Control=RegisterTable.new()
	table.size=Vector2(600,600)
	root.add_child(table)
	table.setup(wide)
	for frame in 3: await process_frame
	table.scroll.scroll_horizontal=300
	for frame in 2: await process_frame
	check(table.scroll.scroll_horizontal>0 and is_equal_approx(table.names.crane[0].global_position.x,table.scroll.global_position.x),"the row names stay in view when a wide table scrolls")
	var reason: Control=find_by_name(table,"cell_crane_why")
	check(reason.size.x>=300.0 and reason.global_position.x+reason.size.x<=table.scroll.global_position.x+table.scroll.size.x+1.0,"a reason has a wide box inside the window: %s" % reason.size.x)
	table.queue_free()
	var single: Dictionary=s.duplicate(true)
	single.rows=[single.rows[0]]
	single.erase("rank")
	var one: Control=RegisterTable.new()
	root.add_child(one)
	one.setup(single)
	for frame in 2: await process_frame
	check(one.stacked and find_by_name(one,"cell_crane_lik").global_position.y>find_by_name(one,"cell_crane_sev").global_position.y,"the questions of a table with one row stand one under the other")
	one.queue_free()

## Godot's number box reads "1,200" as 1. In the game it takes the thousands mark, by Enter and by leaving the box.
func number_boxes() -> void:
	DialogFit.watch(self)
	var box:=SpinBox.new()
	box.max_value=100000
	box.min_value=-100000
	box.suffix="ft"
	root.add_child(box)
	var edit: LineEdit=box.get_line_edit()
	var seen: Dictionary={"1,200":1200.0,"12.000":12000.0,"-1,500":-1500.0,"8000 ft":8000.0,"40":40.0,"eight":7.0}
	for by_enter in [true,false]:
		for text in seen:
			box.value=7
			edit.text=text
			edit.text_changed.emit(text)
			if by_enter: edit.text_submitted.emit(text)
			else: edit.editing_toggled.emit(false)
			await process_frame
			await process_frame
			check(box.value==seen[text],"a number box reads '%s' as %s, got %s (Enter: %s)" % [text,seen[text],box.value,by_enter])
	# A page that redraws itself on an entry frees the box before the entry is read; a script error here fails the run.
	var gone:=SpinBox.new()
	root.add_child(gone)
	gone.get_line_edit().text_changed.emit("5")
	gone.get_line_edit().text_submitted.emit("5")
	gone.free()
	await process_frame
	check(not is_instance_valid(gone),"a box can go in the middle of an entry")
	box.step=0.01
	L.select_locale("es")
	for entry in [["1,5",1.5],["1.200",1200.0],["1.200,5",1200.5]]:
		box.value=7
		edit.text=entry[0]
		edit.text_changed.emit(entry[0])
		edit.editing_toggled.emit(false)
		await process_frame
		await process_frame
		check(is_equal_approx(box.value,entry[1]),"es: a number box with decimals reads '%s' as %s, got %s" % [entry[0],entry[1],box.value])
	L.select_locale("en")
	box.queue_free()

## A number is read the way the language writes it, and a box that shows a value again reads the same value back.
func typed_numbers() -> void:
	L.install()
	var cases: Dictionary={"en":{"8,000":8000.0,"1,234,567.5":1234567.5,"0.625":0.625,"0,625":0.625,"12.5":12.5,"-1,500":-1500.0,"8000":8000.0},
		"es":{"8.000":8000.0,"1.234.567,5":1234567.5,"0,625":0.625,"0.625":0.625,"67,5":67.5,"-1.500":-1500.0,"8000":8000.0}}
	for lang in cases:
		L.select_locale(lang)
		for text in cases[lang]: check(L.typed_number(" "+text+" ")==cases[lang][text],"%s: %s is read as %s, got %s" % [lang,text,cases[lang][text],L.typed_number(text)])
		check(L.typed_number("−"+("0,5" if lang=="es" else "0.5"))==-0.5,lang+": a printed minus sign counts as one")
		# The decimal mark before three digits that end in 0: nobody writes 8 like that, so the player is asked.
		for text in ["8,000","12,500","-1,250"] if lang=="es" else ["8.000","12.500","-1.250"]: check(L.typed_number(text)==null,"%s: %s is asked about, not read as %s" % [lang,text,L.typed_number(text)])
		var help: String=L.number_help("1,250" if lang=="es" else "1.250")
		check(help==("1,250 puede ser dos números. Escribe 1,25 o bien 1250." if lang=="es" else "1.250 can mean two numbers. Write 1.25 or 1,250."),lang+": "+help)
		check(L.number_help("eight").contains("12.345,5" if lang=="es" else "12,345.5"),lang+": the message shows the right form: "+L.number_help("eight"))
		var wholes: Dictionary={"1,200":1200,"1.200":1200,"-12.000":-12000,"12 000":12000,"1,234,567":1234567,"1200":1200,"1,5":null,"1.234,567":null,"0,625":null,"":null}
		for text in wholes: check(L.typed_whole(text)==wholes[text],"%s: '%s' as a whole number is %s, got %s" % [lang,text,wholes[text],L.typed_whole(text)])
		check(LengthBox.typed("1,5 m" if lang=="es" else "1.5 m").get("tenths")==15000,lang+": a length with a decimal")
		check(LengthBox.typed("12.000 mm" if lang=="es" else "12,000 mm").get("tenths")==120000,lang+": a length with a thousands mark")
		check(LengthBox.typed("10 ft 6 1/2 in").get("tenths")==32131 and LengthBox.typed("8,000 m" if lang=="es" else "8.000 m").has("error"),lang+": feet and fractions as before, two meanings asked about")
		check(LengthBox.typed(LengthBox.shown(32004)).get("tenths")==32004,"%s: a shown length is read back: %s" % [lang,LengthBox.shown(32004)])
		for text in ["","-","eight","1.2.3","8,00,0"]: check(L.typed_number(text)==null,"%s: '%s' is no number" % [lang,text])
		var number_spec: Dictionary={"id":"typed","title":{"en":"x","es":"x"},"columns":[{"id":"n","label":{"en":"n","es":"n"},"kind":"number","min":-9999,"max":9999999}],"rows":[{"id":"r","label":{"en":"r","es":"r"}}],"answer":{"cells":{}}}
		var table: Control=RegisterTable.new()
		root.add_child(table)
		table.setup(number_spec)
		var box: LineEdit=find_by_name(table,"cell_r_n")
		box.text_submitted.emit("1,125" if lang=="es" else "1.125")
		check(table.state.cells.get(Reg.key("r","n"))==1.125,"%s: the box takes a decimal: %s" % [lang,table.state.cells])
		table.rebuild("")
		box=find_by_name(table,"cell_r_n")
		box.focus_exited.emit()
		check(table.state.cells.get(Reg.key("r","n"))==1.125,"%s: shown again as '%s', the value stays" % [lang,box.text])
		box.text="8.000" if lang=="es" else "8,000"
		box.focus_exited.emit()
		check(box.text=="8000","%s: the box shows what was read: %s" % [lang,box.text])
		box.text="8,000" if lang=="es" else "8.000"
		box.focus_exited.emit()
		var told: Array=[]
		table.checked.connect(func(result): told.append(result))
		table.check_now()
		check(told.is_empty() and table.feedback.get_child(0).text.contains("8000" if lang=="es" else "8,000"),lang+": the first check says why the entry was not taken")
		table.check_now()
		check(told.size()==1,lang+": and the next one checks")
		table.queue_free()
	L.select_locale("en")
