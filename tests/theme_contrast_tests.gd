extends "res://tests/test_case.gd"
## #61 (ACC-2242): one theme, readable in every state. UiTheme.build() is the single visual authority for
## the title, menus, panels and floor HUD, so every button variation it defines is checked here: text on
## each normal, hover, pressed and hover-pressed face keeps WCAG 4.5:1, and the focus ring keeps 3:1 on
## the cream page. Authored opaque colours only; a rendered screenshot and owner sign-off are separate.
## Disabled faces are left out: WCAG 1.4.3 exempts inactive controls.

const UiTheme=preload("res://game/ui/ui_theme.gd")
const STATES={"normal":"font_color","hover":"font_hover_color","pressed":"font_pressed_color","hover_pressed":"font_hover_pressed_color"}

func run() -> void:
	var theme: Theme=UiTheme.build()
	var types: Array=[]
	for type in theme.get_type_list():
		if type=="Button" or theme.get_type_variation_base(type)=="Button": types.append(type)
	check(types.size()>=8,"the theme defines the button family (%d types)" % types.size())
	for type in types:
		for state in STATES:
			var box=theme.get_stylebox(state,type) if theme.has_stylebox(state,type) else null
			var ink_name: String=STATES[state]
			if not box is StyleBoxFlat or not box.draw_center or box.bg_color.a<1.0 or not theme.has_color(ink_name,type): continue
			var ratio: float=contrast(theme.get_color(ink_name,type),box.bg_color)
			check(ratio>=4.5,"%s %s: text %s on %s is %.2f:1, needs 4.5:1" % [type,state,theme.get_color(ink_name,type).to_html(false),box.bg_color.to_html(false),ratio])
	check(contrast(UiTheme.FOCUS,UiTheme.CREAM)>=3.0,"the focus ring keeps 3:1 on the cream page")
	check(contrast(UiTheme.FOCUS,UiTheme.SAND)>=3.0,"the focus ring keeps 3:1 on sand panels")
	if failures.is_empty():
		print("PASS: every UiTheme button variation keeps 4.5:1 text in every active state and the focus ring keeps 3:1 (%d checks)." % checks)
	quit(0 if failures.is_empty() else 1)

func luminance(color: Color) -> float:
	var channel=func(value: float): return value/12.92 if value<=0.03928 else pow((value+0.055)/1.055,2.4)
	return 0.2126*channel.call(color.r)+0.7152*channel.call(color.g)+0.0722*channel.call(color.b)

func contrast(a: Color, b: Color) -> float:
	var high: float=maxf(luminance(a),luminance(b))
	var low: float=minf(luminance(a),luminance(b))
	return (high+0.05)/(low+0.05)
