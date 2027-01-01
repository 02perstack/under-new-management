extends RefCounted
## #1698: a busy floor stays smooth. While a shift runs, the pictures of the last seconds are counted; before they fall
## under TARGET a second the floor loses one step of detail, and it gets the step back after half a minute that was fast enough.
## Only the picture changes: no step reads or writes the shop.

const TARGET=30.0       # pictures a second; the reasons are in docs/PERFORMANCE.md
const EARLY=1.2         # a step goes at 36 a second, before the target is missed
const COUNT_MS=3000
const CALM=10           # this many counts fast enough, one after the other, before a step comes back
const AWAY_MS=1000      # no picture for so long: a hidden browser tab or a file dialog, not a slow floor
## What each step leaves out, on top of the steps before it. The drawn and realistic floors have only the last two.
const STEPS=[
	{"edges":true,"shadows":true,"size":1.0,"gap":0},
	{"edges":false,"shadows":true,"size":1.0,"gap":0},   # the soft edges of the 3D floor
	{"edges":false,"shadows":false,"size":1.0,"gap":0},  # its shadows
	{"edges":false,"shadows":false,"size":0.7,"gap":0},  # its size: about half the points, stretched
	{"edges":false,"shadows":false,"size":0.7,"gap":50}, # at most 20 floor pictures a second
	{"edges":false,"shadows":false,"size":0.7,"gap":100}]
const FLAT_FROM=4

var main
var automatic: bool=true  # the player's setting
var level: int=0
var gave_back: bool=false # a step came back once; when it has to go again, it stays away
var final: bool=false
var calm: int=0
var began_ms: int=-1
var last_ms: int=0
var pictures: int=0
var longest: int=0       # the longest wait for a picture in this count
var reached: Dictionary={} # speed -> the most pictures a second with every step gone, where that was still slow
var site=null             # the model being watched
var site_size: int=0
var speed: int=0         # the speed being watched

func _init(host) -> void:
	main=host

func step() -> Dictionary: return STEPS[level]

func set_automatic(setting: bool) -> void:
	automatic=setting
	reset()

## Full detail again: another kind of floor was chosen, or a smaller site was opened.
func reset() -> void:
	level=0
	gave_back=false
	final=false
	reached={}
	began_ms=-1
	calm=0
	main.floor_3d.apply_detail(step())

## Called once for every picture.
func watch(now_ms: int) -> void:
	if not is_same(site,main.model):
		site=main.model
		began_ms=-1
		var before: int=site_size
		site_size=site.s.workers.size()+site.s.stations.size()
		if site_size<before: reset() # the next shift of the same busy site goes on as it was, without the slow first seconds
	if speed!=main.speed: # 60x is slow because of the rules, not the picture: what it took may come back at 1x
		speed=main.speed
		gave_back=false
		final=false
		began_ms=-1
		calm=0
	if not automatic or not main.paced or not main.running or main.shell.is_open() or not main.floor_3d.loading.is_empty():
		began_ms=-1
		return
	var wait: int=now_ms-last_ms
	last_ms=now_ms
	if began_ms<0 or wait>AWAY_MS:
		began_ms=now_ms
		pictures=0
		longest=0
		return
	pictures+=1
	longest=maxi(longest,wait)
	if now_ms-began_ms<COUNT_MS: return
	# Without the longest wait, because a save or one large order is no slow floor.
	var pace: float=(pictures-1)*1000.0/(now_ms-began_ms-longest)
	began_ms=-1
	judge(pace,most())

## The most pictures a second this computer is asked to show: the player's own limit or the screen's. A browser does not
## tell Godot the screen's (the answer there is always -1), so judge() finds a slow screen by what it reaches.
func most() -> float:
	var limits: Array=[60.0]
	if Engine.max_fps>0: limits.append(float(Engine.max_fps))
	if DisplayServer.screen_get_refresh_rate()>0.0: limits.append(DisplayServer.screen_get_refresh_rate())
	return limits.min()

## One limit for both ways. What stops the detail from going to and fro is `final`: a step that had to go twice stays away.
## Where even the last step is slow, a slower screen or the rules set the pace: what the computer reaches there becomes
## the limit, and every step that made no difference comes back.
func judge(pace: float, limit: float) -> void:
	if pace>=TARGET*EARLY: reached.erase(speed)
	elif level==STEPS.size()-1: reached[speed]=maxf(pace,reached.get(speed,0.0))
	if pace<minf(TARGET*EARLY,minf(limit,reached.get(speed,INF))*0.85):
		if gave_back: final=true
		if level<STEPS.size()-1: move(FLAT_FROM if level<FLAT_FROM and not main.floor_3d.on else level+1)
	elif level==0 or final: calm=0
	else:
		calm+=1
		if calm<CALM: return
		gave_back=true
		move(0 if level<=FLAT_FROM and not main.floor_3d.on else level-1)

func move(to: int) -> void:
	level=to
	calm=0
	main.floor_3d.apply_detail(step())

## Whether the running floor gets a new picture now. `fast_ms` is the gap that 12x and faster keep anyway.
func due(since_ms: int, fast_ms: int) -> bool:
	return not main.paced or since_ms>=maxi(int(step().gap),fast_ms)

## What Settings says about it.
func words() -> String:
	return "" if level==0 else "The floor shows less detail at the moment, because the game was getting slow."
