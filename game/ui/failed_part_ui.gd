extends RefCounted
## #1688: the page of failed_part.gd. Turn the ring, and say of each mark what caused it. The turn and the answers live only in the
## buttons of the page.
const L=preload("res://game/ui/localization.gd")
const Part=preload("res://game/sim/failed_part.gd")
const Text=preload("res://game/sim/module_text.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const Lessons=preload("res://game/ui/lesson_list.gd")

## The track seen from the side. Each mark has its own shape, so that none needs colour: a ragged outline, a row of rings, cross lines.
class Ring extends Control:
	const Part=preload("res://game/sim/failed_part.gd")
	const UiTheme=preload("res://game/ui/ui_theme.gd")
	var turn: int=0

	func _init(at: int, words: String) -> void:
		turn=at
		name="Ring"
		custom_minimum_size=Vector2(0,120)
		size_flags_horizontal=Control.SIZE_EXPAND_FILL
		UiTheme.set_accessible(self,words)

	func _draw() -> void:
		var half: float=minf(size.x,420.0)/2.0
		var middle:=Vector2(size.x/2.0,size.y/2.0)
		draw_rect(Rect2(middle.x-half,middle.y-52,half*2,104),UiTheme.CREAM)
		for y in [-52,-30,30,52]: draw_line(middle+Vector2(-half,y),middle+Vector2(half,y),UiTheme.INK,2.0)
		for x in [-half,half]: draw_line(middle+Vector2(x,-52),middle+Vector2(x,52),UiTheme.INK,2.0)
		for sign in Part.SIGNS:
			var away: int=Part.away(sign,turn)
			if absi(away)>=Part.STEPS/4: continue
			var angle: float=away*TAU/Part.STEPS
			var at: Vector2=middle+Vector2(sin(angle)*(half-34),0)
			var wide: float=cos(angle) # a mark near the edge looks narrower
			if sign.id=="pit":
				var points: Array=[[-24,-6],[-12,-22],[-4,-11],[10,-24],[14,-7],[26,2],[11,9],[16,24],[-3,14],[-17,21],[-13,6]]
				var outline:=PackedVector2Array(points.map(func(p): return at+Vector2(p[0]*wide,p[1])))
				draw_colored_polygon(outline,UiTheme.INK)
			elif sign.id=="dents":
				for i in range(-2,3): draw_arc(at+Vector2(i*15*wide,0),5.0,0,TAU,16,UiTheme.INK,2.0)
			else:
				for i in range(-4,5):
					var x: float=i*7*wide
					draw_line(at+Vector2(x-7*wide,-28),at+Vector2(x+7*wide,28),UiTheme.INK,1.5)
					draw_line(at+Vector2(x+7*wide,-28),at+Vector2(x-7*wide,28),UiTheme.INK,1.5)

static func in_front(turn: int) -> String:
	var sign: Dictionary=Part.facing(turn)
	return L.t("In front: the smooth track, no mark.") if sign.is_empty() else L.f("In front: %s",[L.t(sign.sees)])

## `links` maps a mark to the cause the learner last gave it; `focus` names the button that keeps the keyboard.
static func show(game, turn: int=0, links: Dictionary={}, focus: String="") -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILES")
	game.session_panels.report_header.text=L.t("A part that failed").to_upper()
	game.report_text.set_meta("story",true)
	var found: int=Part.SIGNS.filter(func(sign): return links.get(sign.id,"")==sign.cause).size()
	var lines: Array=[L.t("A conveyor stopped: a bearing failed. This is its inner ring, seen from the side, where the balls run. Turn it, look at each mark and say what caused it."),in_front(turn)]
	var buttons: Dictionary={}
	buttons["Left"]=game.report_link(L.t("Turn the ring left"),func(): show(game,posmod(turn+1,Part.STEPS),links,"Left"))
	buttons["Right"]=game.report_link(L.t("Turn the ring right"),func(): show(game,posmod(turn-1,Part.STEPS),links,"Right"))
	var sign: Dictionary=Part.facing(turn)
	if not sign.is_empty():
		var given: String=links.get(sign.id,"")
		if given==sign.cause: lines.append("%s %s" % [L.t("That is the usual cause."),L.t(sign.why)])
		else:
			if given!="": lines.append(L.f("“%s” would not leave this mark. Look at its shape again.",[L.t(Part.NAMES[given])]))
			for i in Text.mixed(Part.CAUSES.size(),["part",sign.id]):
				var cause: String=Part.CAUSES[i]
				var now: Dictionary=links.duplicate()
				now[sign.id]=cause
				buttons[cause]=game.report_link(L.t(Part.NAMES[cause]),func(): show(game,turn,now,"Right"))
				buttons[cause].name="Cause_"+cause
	lines.append(L.f("Causes found: %d of %d.",[found,Part.SIGNS.size()]))
	if found==Part.SIGNS.size():
		lines.append(L.t("One ring, three causes, and three different repairs: a new bearing alone fixes none of them. Find out which cause it was before you fit the next one."))
		buttons["Again"]=game.report_link(L.t("Start again with the ring"),func(): show(game))
	for key in ["Left","Right","Again"]: if buttons.has(key): buttons[key].name=key
	lines.append(Lessons.page_badge()+" "+L.t("Source for the marks: SKF, on ISO 15243 bearing damage. A draft: no fitter has checked it."))
	game.report_text.text="\n\n".join(lines)
	game.session_panels.briefing.add_child(Ring.new(turn,in_front(turn)))
	game.session_panels.briefing.visible=true
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()
	if buttons.has(focus): buttons[focus].grab_focus.call_deferred()
