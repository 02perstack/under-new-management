extends RefCounted
## Epic #1522, the part of the debrief board that starts the talk: three moments worth talking about (#1750, debrief_moments.gd)
## and one line from everybody without names (#1753). The lines live in the board's memory only; nothing writes them to a file.

const L=preload("res://game/ui/localization.gd")
const Moments=preload("res://game/sim/debrief_moments.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const LINE_MAX=140
const LINES_MAX=40
const WAIT_SECONDS=10
const PROMPTS=["What surprised you most?","What is the strongest reason against what we just said?","I can support this if…","What would somebody say who disagrees with you?","What should change in this session?"]
## A follow-up question fits a word in the line, in English or Spanish; the last ones fit any line.
const FOLLOW_UPS=[
	["\\d","Where does that figure come from, and who could check it?"],
	["\\b(always|never|everybody|nobody|siempre|nunca|jamás|todos|nadie)\\b","When was it different? Give one example."],
	["\\b(because|since|porque|ya que)\\b","What would we see if that were not the reason?"],
	["\\b(should|must|needs?|have to|debería|deben?|hay que|tiene que|tenemos que)\\b","Who decides that, and what is the first step?"],
	["\\?","Who can answer this from what happened today?"]]
const ANY_LINE=["What did you see today that fits this line?","What would somebody say who disagrees?","If this is right, what would you do differently tomorrow?"]

## The question for a line; each further press gives the next one that fits.
static func follow_up(line: String, turn: int) -> String:
	var fitting: Array=FOLLOW_UPS.filter(func(row): return RegEx.create_from_string("(?i)"+row[0]).search(line)!=null).map(func(row): return row[1])
	fitting.append_array(ANY_LINE)
	return fitting[turn%fitting.size()]

## This shift beside its unchanged Ghost, when there are no results of several teams.
static func own(model, ghost) -> Array:
	return [] if ghost==null else [{"team":L.t("Your shift"),"on_time":model.on_time(),"choices":Moments.choices(model,ghost)},{"team":L.t("Ghost (unchanged)"),"on_time":ghost.on_time(),"choices":Moments.choices(ghost,ghost)}]

static func fill(board) -> void:
	var talk: VBoxContainer=board.talk
	for child in talk.get_children():
		talk.remove_child(child)
		child.queue_free()
	match board.mode:
		"moment": show_moment(board)
		"lines": show_lines(board)
		_: show_start(board)

static func heading(board, text: String) -> void:
	var label: Label=board.cell(text)
	label.add_theme_font_override("font",UiTheme.heading_font())
	board.talk.add_child(label)

static func button(board, node_name: String, text: String, action: Callable) -> Button:
	var made=Button.new()
	made.name=node_name
	made.text=text
	made.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	made.alignment=HORIZONTAL_ALIGNMENT_LEFT
	made.custom_minimum_size.y=44
	made.add_theme_font_size_override("font_size",board.words())
	made.pressed.connect(action)
	board.talk.add_child(made)
	return made

static func when(minute: int) -> String:
	return "" if minute<0 else " · "+L.clock(minute)

static func show_start(board) -> void:
	if not board.moments.is_empty(): heading(board,L.t("Three moments to talk about"))
	for index in board.moments.size():
		var moment: Dictionary=board.moments[index]
		var picked: int=index
		button(board,"Talk_%d" % index,moment.label+when(moment.minute)+"\n"+moment.reason,func():
			board.picked=picked
			board.turn_to("moment"))
	button(board,"Lines",L.t("One line from everybody, before anybody speaks"),func(): board.turn_to("lines","LineField"))

static func show_moment(board) -> void:
	var moment: Dictionary=board.moments[board.picked]
	heading(board,moment.label+when(moment.minute))
	heading(board,moment.ask)
	for row in moment.rows: board.talk.add_child(board.cell(L.f("%s (%d on time): %s",[row.team,row.on_time,row.text])+when(row.minute)))
	board.talk.add_child(board.cell(moment.reason,true))
	var event: Dictionary=moment.rows[0].event
	if board.own_shift and event.get("cell",[]).size()==2: button(board,"MomentFloor",L.t("Show on the floor"),func():
		board.hide()
		board.jump.call(event))
	button(board,"TalkBack",L.t("Back to the board"),func(): board.turn_to(""))

static func show_lines(board) -> void:
	heading(board,L.t("One line from everybody"))
	var prompt=OptionButton.new()
	prompt.name="Prompt"
	prompt.accessibility_name=L.t("The question everybody answers")
	prompt.fit_to_longest_item=false
	prompt.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	prompt.add_theme_font_size_override("font_size",board.words())
	for text in PROMPTS: prompt.add_item(L.t(text))
	prompt.select(board.prompt)
	prompt.item_selected.connect(func(index): board.prompt=index)
	board.talk.add_child(prompt)
	if board.lines_shown:
		board.talk.add_child(board.cell(L.f("Press a line to get a question for the whole room, and then wait %d seconds. Nobody has to say who wrote it.",[WAIT_SECONDS]),true))
		for index in board.lines.size():
			var line: Dictionary=board.lines[index]
			button(board,"Line_%d" % index,"“%s”" % line.text+("" if line.turn<0 else "\n→ "+L.t(follow_up(line.text,line.turn))),func():
				line.turn+=1
				board.turn_to("lines","Line_%d" % index))
		button(board,"MoreLines",L.t("Collect more lines"),func():
			board.lines_shown=false
			board.turn_to("lines"))
	else:
		board.talk.add_child(board.cell(L.t("Pass the keyboard round, or read the cards aloud to one person who types. Each line disappears when it is added. No names are asked for, nothing is saved, and the lines are shown in alphabetical order, so nobody can see who wrote which."),true))
		var field=LineEdit.new()
		field.name="LineField"
		field.max_length=LINE_MAX
		field.placeholder_text=L.t("One line")
		field.accessibility_name=L.t("One line")
		field.custom_minimum_size.y=44
		field.add_theme_font_size_override("font_size",board.words())
		var add=func():
			var text: String=field.text.strip_edges()
			if text.is_empty() or board.lines.size()>=LINES_MAX: return
			board.lines.append({"text":text,"turn":-1})
			board.lines.sort_custom(func(a,b): return a.text.naturalnocasecmp_to(b.text)<0)
			board.turn_to("lines","LineField")
		field.text_submitted.connect(func(_text): add.call())
		board.talk.add_child(field)
		button(board,"AddLine",L.t("Add my line"),add)
		board.talk.add_child(board.cell(L.f("Lines collected: %d",[board.lines.size()])))
		if not board.lines.is_empty(): button(board,"ShowLines",L.t("Everybody has written: show the lines"),func():
			board.lines_shown=true
			board.turn_to("lines"))
	if not board.lines.is_empty(): button(board,"ClearLines",L.t("Delete the lines"),func():
		board.lines.clear()
		board.lines_shown=false
		board.turn_to("lines"))
	button(board,"TalkBack",L.t("Back to the board"),func(): board.turn_to(""))
