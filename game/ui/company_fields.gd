extends RefCounted
## #1303: the optional company name and sign colour asked for on a new campaign.

const Company=preload("res://game/sim/company.gd")
const L=preload("res://game/ui/localization.gd")

static func attach(box: Control, game) -> void:
	var fields=VBoxContainer.new()
	fields.name="CompanyFields"
	var name_input=LineEdit.new()
	name_input.name="CompanyName"
	name_input.placeholder_text=L.t("Company name (optional)")
	name_input.accessibility_name=L.t("Company name (optional)")
	name_input.max_length=Company.MAX_NAME
	name_input.text=game.next_company
	name_input.text_changed.connect(func(text): game.next_company=text)
	fields.add_child(name_input)
	var colour=OptionButton.new()
	colour.name="SignColour"
	# The theme tints button icons with the ink colour, which would hide the swatch.
	for state in ["normal","hover","pressed","focus","hover_pressed","disabled"]: colour.add_theme_color_override("icon_%s_color" % state,Color.WHITE)
	for entry in Company.SIGNS:
		var swatch=Image.create(20,20,false,Image.FORMAT_RGBA8)
		swatch.fill(entry[1])
		colour.add_icon_item(ImageTexture.create_from_image(swatch),L.f("Sign colour · %s",L.t(entry[0])))
	colour.select(game.next_sign)
	colour.item_selected.connect(func(index): game.next_sign=index)
	fields.add_child(colour)
	box.add_child(fields)
