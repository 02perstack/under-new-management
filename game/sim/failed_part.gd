extends RefCounted
## #1688: one failed part, the inner ring of a ball bearing, with three marks on its track. Each mark has one usual cause. The track is
## seen from the side, so only the half in front shows and the learner turns it. Nothing is saved.
## Source for the marks and causes, opened 1 January 2027: SKF Evolution, "Bearing damage analysis: ISO 15243 is here to help you"
## (evolution.skf.com). Draft: no fitter has checked it.
const STEPS=12 # one turn of the ring
const CAUSES=["fatigue","blow","heat","water"]
## `at` is the step of the turn at which the mark is in front.
const SIGNS=[
	{"id":"pit","at":3,"cause":"fatigue","sees":"A ragged pit with sharp edges: metal has broken out of the track.","why":"The balls load the same metal again and again. In time it cracks under the surface and pieces break out: fatigue."},
	{"id":"dents","at":7,"cause":"blow","sees":"A row of small round dents, spaced as far apart as the balls.","why":"All the balls were pressed into the track at once: a blow or a heavy load, for example from hammering the bearing on."},
	{"id":"band","at":11,"cause":"heat","sees":"A darkened band along the track, burnt where the balls run.","why":"Metal rubbed on metal and got hot enough to change the steel: too little grease or oil, or the wrong one."},
]
const NAMES={"fatigue":"Fatigue from long loading","blow":"A blow or overload, as in fitting","heat":"Running without enough lubricant","water":"Water that got in and rusted it"}

## Steps from the front to the mark, from -6 to 5; it shows while less than a quarter turn away.
static func away(sign: Dictionary, turn: int) -> int:
	return posmod(int(sign.at)-turn+STEPS/2,STEPS)-STEPS/2

## The mark in front, or close enough to it to be judged; empty when the track there is smooth.
static func facing(turn: int) -> Dictionary:
	for sign in SIGNS:
		if absi(away(sign,turn))<=1: return sign
	return {}
