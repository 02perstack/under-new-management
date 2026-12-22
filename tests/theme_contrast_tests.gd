extends "res://tests/test_case.gd"
## #61 (ACC-2242): one theme, readable in every state. UiTheme.build() is the single visual authority for
## the title, menus, panels and floor HUD, so every button variation it defines is checked here: text on
## each normal, hover, pressed and hover-pressed face keeps WCAG 4.5:1, and the focus ring keeps 3:1 on
## the cream page. Authored opaque colours only; a rendered screenshot and owner sign-off are separate.
## Disabled faces are left out: WCAG 1.4.3 exempts inactive controls.

const UiTheme=preload("res://game/ui/ui_theme.gd")
const DialogFit=preload("res://game/ui/dialog_fit.gd")
const Hud=preload("res://game/ui/floor_hud.gd")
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
	control_checks(theme)
	await window_checks(theme)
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

## ACC-3720 to ACC-3724: the parts that used to be grey engine defaults.
func control_checks(theme: Theme) -> void:
	for type in ["TextEdit","LineEdit"]:
		var ink: String="font_readonly_color" if type=="TextEdit" else "font_uneditable_color"
		check(contrast(theme.get_color(ink,type),theme.get_stylebox("read_only",type).bg_color)>=4.5,"read-only %s text keeps 4.5:1" % type)
	for pair in [["CheckBox","checked","unchecked"],["CheckBox","radio_checked","radio_unchecked"],["CheckButton","checked","unchecked"],["PopupMenu","checked","unchecked"]]:
		check(absf(grey(theme,pair[1],pair[0])-grey(theme,pair[2],pair[0]))>0.08,"%s %s differs from off in a grey picture" % [pair[0],pair[1]])
	for type in ["TabBar","TabContainer"]:
		var open: Color=theme.get_stylebox("tab_selected",type).bg_color
		check(contrast(open,theme.get_stylebox("tab_unselected",type).bg_color)>=3.0,"the open %s tab stands out in grey" % type)
		check(contrast(theme.get_color("font_selected_color",type),open)>=4.5,"the open %s tab is readable" % type)
	check(theme.has_icon("arrow","OptionButton") and theme.has_icon("grabber","HSlider") and theme.has_icon("up","SpinBox"),"arrows and slider knobs are drawn in the ink style")
	check(darkest(theme.get_icon("close","Window").get_image())<0.2,"a dialog's close cross is ink on the cream title bar")
	for type in ["Button","AccentButton","TealButton","IconButton","RailButton","CardButton"]:
		var up: StyleBoxFlat=theme.get_stylebox("normal",type)
		var down: StyleBoxFlat=theme.get_stylebox("pressed",type)
		check(down.expand_margin_bottom>=3.0 and down.shadow_size==0 and down.content_margin_top>up.content_margin_top,"a pressed %s drops onto its shadow" % type)
		check(is_equal_approx(down.get_minimum_size().y,up.get_minimum_size().y),"a pressed %s keeps its size" % type)
	# A big icon keeps its fill: a coin at 32 px is not a dark blob.
	for icon in ["Cash","Lenses","Machines","OnTime"]:
		var image: Image=Hud.hud_icon(icon,32).get_image()
		var gold: int=0
		var ink: int=0
		for y in 32:
			for x in 32:
				var pixel: Color=image.get_pixel(x,y)
				if pixel.a<0.9: continue
				if pixel.get_luminance()>0.5: gold+=1
				elif pixel.get_luminance()<0.2: ink+=1
		check(gold>ink*0.6,"%s at 32 px shows its fill: %d gold, %d ink" % [icon,gold,ink])

func darkest(image: Image) -> float:
	var low: float=1.0
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x,y).a>0.9: low=minf(low,image.get_pixel(x,y).get_luminance())
	return low

func grey(theme: Theme, icon: String, type: String) -> float:
	var image: Image=theme.get_icon(icon,type).get_image()
	var total: float=0.0
	for y in image.get_height():
		for x in image.get_width(): total+=UiTheme.CREAM.blend(image.get_pixel(x,y)).get_luminance()
	return total/(image.get_width()*image.get_height())

## ACC-3725 and ACC-3729: a form's action is orange, a question recommends nothing, and small windows get larger text.
func window_checks(theme: Theme) -> void:
	DialogFit.watch(self)
	var host=Control.new()
	host.theme=theme
	root.add_child(host)
	for window in [Vector2i(1440,900),Vector2i(960,600)]:
		root.size=window
		for kind in ["form","question","discards"]:
			var dialog=ConfirmationDialog.new()
			if kind=="question": dialog.dialog_text="Replace the selected save?"
			if kind=="discards": dialog.set_meta("discards",true)
			host.add_child(dialog)
			dialog.popup_centered()
			await process_frame
			check((dialog.get_ok_button().theme_type_variation=="AccentButton")==(kind=="form"),"%s dialog: only a form's own action is orange" % kind)
			var on_screen: float=dialog.get_ok_button().get_theme_font_size("font_size")*UiTheme.window_scale(window)
			check(on_screen>=15.0,"%s dialog text is %.1f px on a %s screen" % [kind,on_screen,window])
			dialog.queue_free()
			await process_frame
	host.queue_free()
