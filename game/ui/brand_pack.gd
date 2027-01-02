extends RefCounted
## Brand pack (#150): a training provider's name and logo beside the game's title. Data only: a name and a PNG,
## both bounded. It changes no colour, rule or file outside user://brand.json, and removing it restores the default.

const Units=preload("res://game/sim/units.gd")
const Pack=preload("res://game/sim/content_pack.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")
const FORMAT="work-in-motion-brand"
const VERSION=1
const FileVersion=preload("res://game/sim/file_version.gd")
const PATH="user://brand.json"
const MAX_LOGO_BYTES=262144
const MAX_FILE_BYTES=360448
const MAX_SIDE=Vector2i(1024,512)
const GROUP="brand_strip"
## #152: the pack a provider built into the page (harness/provider_web.py). A pack installed by hand comes first.
static var served: String=str(JavaScriptBridge.eval("window.unmBrand || ''",true)) if OS.has_feature("web") else ""

static func parse(text: String) -> Dictionary:
	if text.to_utf8_buffer().size()>MAX_FILE_BYTES: return {"error":"Brand pack is too large."}
	var json=JSON.new()
	if json.parse(text.trim_prefix("﻿"))!=OK or not json.data is Dictionary: return {"error":"Brand pack is not valid JSON."}
	var data: Dictionary=json.data
	var wrong_version: String=FileVersion.refusal(data.get("version") if str(data.get("format"))==FORMAT else null)
	if not wrong_version.is_empty(): return {"error":wrong_version}
	if not Pack.only_keys(data,["format","version","name","logo"]) or str(data.get("format"))!=FORMAT or not Units.whole(data.get("version"),VERSION,VERSION):
		return {"error":"Expected a version 1 brand pack with a name and a logo."}
	if not Pack.valid_name(data.get("name")) or data.name.length()>60 or not Pack.data_only(data.name): return {"error":"The provider name is 1–60 characters without links."}
	if not data.get("logo") is String or data.logo.is_empty() or data.logo.length()%4!=0 or RegEx.create_from_string("^[A-Za-z0-9+/]+={0,2}$").search(data.logo)==null:
		return {"error":"The logo must be PNG image data."}
	var image: Dictionary=logo_image(Marshalls.base64_to_raw(data.logo))
	if image.has("error"): return image
	return {"name":data.name.strip_edges(),"texture":ImageTexture.create_from_image(image.image),"text":text}

## The size limits are read from the header before the image is decoded.
static func logo_image(bytes: PackedByteArray) -> Dictionary:
	if bytes.size()>MAX_LOGO_BYTES: return {"error":"The logo file is over 256 KiB."}
	if bytes.size()<33 or bytes.slice(0,8)!=PackedByteArray([137,80,78,71,13,10,26,10]) or bytes.slice(12,16).get_string_from_ascii()!="IHDR":
		return {"error":"The logo must be PNG image data."}
	var header: PackedByteArray=bytes.slice(16,24)
	var width: int=(header[0]<<24)|(header[1]<<16)|(header[2]<<8)|header[3]
	var height: int=(header[4]<<24)|(header[5]<<16)|(header[6]<<8)|header[7]
	if width<1 or height<1 or width>MAX_SIDE.x or height>MAX_SIDE.y: return {"error":"The logo can be at most 1024 × 512 pixels."}
	var image=Image.new()
	if image.load_png_from_buffer(bytes)!=OK or image.is_empty(): return {"error":"The logo must be PNG image data."}
	return {"image":image}

static func build(name: String, logo: PackedByteArray) -> String:
	return JSON.stringify({"format":FORMAT,"version":VERSION,"name":name.strip_edges(),"logo":Marshalls.raw_to_base64(logo)})

static func current() -> Dictionary:
	for text in [Exchange.read_text(PATH,MAX_FILE_BYTES).get("text","") if FileAccess.file_exists(PATH) else "",served]:
		if text.is_empty(): continue
		var parsed: Dictionary=parse(text)
		if not parsed.has("error"): return parsed
	return {}

static func install(text: String, tree: SceneTree) -> String:
	var parsed: Dictionary=parse(text)
	if parsed.has("error"): return parsed.error
	var written: Dictionary=Exchange.write_text(PATH,text)
	if written.has("error"): return written.error
	tree.call_group(GROUP,"show_brand")
	return ""

static func remove(tree: SceneTree) -> void:
	if FileAccess.file_exists(PATH): DirAccess.remove_absolute(PATH)
	tree.call_group(GROUP,"show_brand")

## Adds the provider strip under a title label; it shows only while that title shows and a pack is installed.
static func attach(title: Control) -> void:
	var strip=Strip.new()
	strip.title=title
	strip.read=current
	title.get_parent().add_child(strip)
	title.get_parent().move_child(strip,title.get_index()+1)

class Strip extends PanelContainer:
	var title: Control
	var read: Callable
	var logo=TextureRect.new()
	var caption=Label.new()
	var installed: bool=false

	func _ready() -> void:
		add_to_group(GROUP)
		theme=UiTheme.build()
		size_flags_horizontal=Control.SIZE_SHRINK_CENTER
		var row=HBoxContainer.new()
		add_child(row)
		logo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.custom_minimum_size=Vector2(112,48)
		row.add_child(logo)
		row.add_child(caption)
		title.visibility_changed.connect(func(): visible=installed and title.visible)
		show_brand()

	func show_brand() -> void:
		var brand: Dictionary=read.call()
		installed=not brand.is_empty()
		logo.texture=brand.get("texture")
		logo.accessibility_name=L.f("Logo of %s",brand.get("name",""))
		caption.text=str(brand.get("name",""))
		caption.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
		visible=installed and title.visible

## The provider's page: name a logo file, or install and share a ready pack.
static func open(host) -> void:
	var dialog=AcceptDialog.new()
	dialog.title="Brand pack"
	dialog.ok_button_text="Close"
	dialog.theme=UiTheme.build()
	host.add_child(dialog)
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var name_input=LineEdit.new()
	name_input.name="BrandName"
	name_input.placeholder_text="Provider name"
	name_input.accessibility_name="Provider name"
	name_input.max_length=60
	name_input.text=str(current().get("name",""))
	body.add_child(name_input)
	var note=Label.new()
	note.name="BrandNote"
	note.custom_minimum_size=Vector2(460,60)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.text="Type the name, then choose a PNG logo up to 1024 × 512 pixels and 256 KiB."
	var apply=func(text: String):
		var error: String=install(text,host.get_tree())
		note.text=error if not error.is_empty() else L.t("Brand installed.")
		if error.is_empty(): name_input.text=str(current().get("name",""))
	var button=func(key: String, caption: String, action: Callable):
		var control=Button.new()
		control.name=key
		control.text=caption
		control.pressed.connect(action)
		body.add_child(control)
		return control
	var pick: Button=button.call("ChooseLogo","Choose logo PNG…",func():
		var files=FileDialog.new()
		files.file_mode=FileDialog.FILE_MODE_OPEN_FILE
		files.access=FileDialog.ACCESS_FILESYSTEM
		files.filters=PackedStringArray(["*.png ; PNG"])
		files.use_native_dialog=DisplayServer.get_name()!="headless"
		dialog.add_child(files)
		files.file_selected.connect(func(path: String):
			var file=FileAccess.open(path,FileAccess.READ)
			if file==null or file.get_length()>MAX_LOGO_BYTES:
				note.text=L.t("The logo file is over 256 KiB.")
			else: apply.call(build(name_input.text,file.get_buffer(file.get_length())))
			files.queue_free())
		files.canceled.connect(files.queue_free)
		files.popup_centered(Vector2i(760,480)))
	pick.disabled=OS.has_feature("web")
	button.call("OpenBrand","Open brand pack…",func(): Exchange.open_json(dialog,MAX_FILE_BYTES,func(outcome: Dictionary):
		if outcome.has("error"): note.text=outcome.error
		else: apply.call(outcome.text)))
	button.call("SaveBrand","Save brand pack…",func():
		var brand: Dictionary=current()
		if brand.is_empty(): note.text=L.t("No brand is installed.")
		else: Exchange.save_json(dialog,"brand.json",brand.text,func(outcome: Dictionary): note.text=outcome.get("error",L.t("Brand pack saved."))))
	button.call("RemoveBrand","Remove brand",func():
		remove(host.get_tree())
		name_input.text=""
		note.text=L.t("Default title restored."))
	body.add_child(note)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()
