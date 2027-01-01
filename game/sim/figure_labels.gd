extends RefCounted
## How far a figure or a rule in a lesson can be trusted (#1527). A lesson may hold
## "figures": [{"text": {"en","es"}, "kind": "real"|"simplified"|"invented", "source": <url of one of its sources>}]
## A real one names the source it was read in, with the day it was read; docs/REVIEW_POLICY.md says what each word promises.
## The sign and the word stand beside the figure wherever the lesson shows it, never a colour alone.
const L=preload("res://game/ui/localization.gd")
const Text=preload("res://game/sim/module_text.gd")
const KINDS={"real":"= real","simplified":"≈ simplified","invented":"* invented"}
const LEGEND="Figures and rules: “= real” has a source and a date, “≈ simplified” is close to real work, “* invented” is made up for the game. A count of people or things without a sign belongs to the story, and the results on the floor come from the game's own model."
const UNLABELLED="Nobody has labelled the figures in this lesson yet. Take none of them as real."

static func lang() -> String:
	return "es" if L.spanish() else "en"

## The text with a sign and a word after each labelled figure in it.
static func mark(text: String, figures: Array) -> String:
	for figure in figures:
		var said: String=Text.pick(figure.text,lang())
		text=text.replace(said,"%s [%s]" % [said,L.t(KINDS[figure.kind])])
	return text

## The lesson as a page shows it: every text with its labels. Keep the lesson itself for digests, records and the model.
static func marked(entry: Dictionary) -> Dictionary:
	return _marked(entry,entry.get("figures",[]))

static func _marked(value, figures: Array):
	if value is String: return mark(value,figures)
	if value is Array: return value.map(func(part): return _marked(part,figures))
	if not value is Dictionary: return value
	var out: Dictionary={}
	for key in value: out[key]=value[key] if key in ["figures","sources","basis","review"] else _marked(value[key],figures)
	return out

## What the words mean, for the foot of a page.
static func legend(entry: Dictionary) -> String:
	return "\n".join([L.t(LEGEND)]+sources(entry)) if entry.has("figures") else L.t(UNLABELLED)

## Each real figure with where and when it was read.
static func sources(entry: Dictionary) -> Array:
	var out: Array=[]
	for figure in entry.get("figures",[]):
		if figure.kind!="real": continue
		var source: Dictionary=source_of(entry,figure)
		out.append("%s [%s]: %s. %s" % [Text.pick(figure.text,lang()),L.t(KINDS.real),str(source.get("title",source.get("cite",""))),L.f("Read on %s.",[str(source.checked)])])
	return out

static func source_of(entry: Dictionary, figure: Dictionary) -> Dictionary:
	var found: Array=entry.get("sources",[]).filter(func(source): return str(source.get("url",""))==str(figure.get("source","")) and str(source.get("url",""))!="")
	return {} if found.is_empty() else found[0]

## Why the labels of a lesson cannot stand, "" when they can.
static func problem(entry: Dictionary) -> String:
	var figures=entry.get("figures",[])
	if not figures is Array: return "figures is not a list."
	for figure in figures:
		if not figure is Dictionary or not Text.has_both(figure.get("text")): return "A figure needs its words in English and Spanish."
		var name: String="The figure “%s”" % Text.pick(figure.text)
		if not KINDS.has(figure.get("kind")): return name+" is not labelled real, simplified or invented."
		if figure.kind=="real" and str(source_of(entry,figure).get("checked",""))=="": return name+" is called real without a dated source of this lesson."
		for other in figures:
			if other==figure or not other is Dictionary or not other.get("text") is Dictionary: continue
			for word in Text.LANGS: if str(other.text.get(word,"")).contains(str(figure.text[word])): return name+" is part of another labelled figure."
	return ""
