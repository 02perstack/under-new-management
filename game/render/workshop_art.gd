extends Node
const Machine01Asset=preload("res://Art/Sprites/machine-0-1.png")
const Machine11Asset=preload("res://Art/Sprites/machine-1-1.png")
const Machine21Asset=preload("res://Art/Sprites/machine-2-1.png")
const Machine02Asset=preload("res://Art/Sprites/machine-0-2.png")
const Machine03Asset=preload("res://Art/Sprites/machine-0-3.png")
const Machine12Asset=preload("res://Art/Sprites/machine-1-2.png")
const Machine13Asset=preload("res://Art/Sprites/machine-1-3.png")
const Machine22Asset=preload("res://Art/Sprites/machine-2-2.png")
const Machine23Asset=preload("res://Art/Sprites/machine-2-3.png")
const Crew0Asset=preload("res://Art/Sprites/crew-0.png")
const Crew1Asset=preload("res://Art/Sprites/crew-1.png")
const Crew2Asset=preload("res://Art/Sprites/crew-2.png")
const Crew3Asset=preload("res://Art/Sprites/crew-3.png")
const Crew4Asset=preload("res://Art/Sprites/crew-4.png")
const Crew0StepLeftAsset=preload("res://Art/Sprites/crew-0-step-left.png")
const Crew1StepLeftAsset=preload("res://Art/Sprites/crew-1-step-left.png")
const Crew2StepLeftAsset=preload("res://Art/Sprites/crew-2-step-left.png")
const Crew3StepLeftAsset=preload("res://Art/Sprites/crew-3-step-left.png")
const Crew0StepRightAsset=preload("res://Art/Sprites/crew-0-step-right.png")
const Crew1StepRightAsset=preload("res://Art/Sprites/crew-1-step-right.png")
const Crew2StepRightAsset=preload("res://Art/Sprites/crew-2-step-right.png")
const Crew3StepRightAsset=preload("res://Art/Sprites/crew-3-step-right.png")
const Crew0CarryAsset=preload("res://Art/Sprites/crew-0-carry.png")
const Crew1CarryAsset=preload("res://Art/Sprites/crew-1-carry.png")
const Crew2CarryAsset=preload("res://Art/Sprites/crew-2-carry.png")
const Crew3CarryAsset=preload("res://Art/Sprites/crew-3-carry.png")
const Crew0WorkAsset=preload("res://Art/Sprites/crew-0-work.png")
const Crew1WorkAsset=preload("res://Art/Sprites/crew-1-work.png")
const Crew2WorkAsset=preload("res://Art/Sprites/crew-2-work.png")
const Crew3WorkAsset=preload("res://Art/Sprites/crew-3-work.png")
const CrateAsset=preload("res://Art/Sprites/crate.png")
const PalletAsset=preload("res://Art/Sprites/pallet.png")

# Sprites are baked from the source models in Art.
var sprites: Array[Texture2D]=[
	Machine01Asset,
	Machine11Asset,
	Machine21Asset,
]
var upgraded_sprites: Array[Texture2D]=[
	Machine02Asset,
	Machine03Asset,
	Machine12Asset,
	Machine13Asset,
	Machine22Asset,
	Machine23Asset,
]
var workers: Array[Texture2D]=[
	Crew0Asset,
	Crew1Asset,
	Crew2Asset,
	Crew3Asset,
	Crew4Asset,
]
var crew_poses: Dictionary={
	"step-left":[
		Crew0StepLeftAsset,Crew1StepLeftAsset,
		Crew2StepLeftAsset,Crew3StepLeftAsset,
	],
	"step-right":[
		Crew0StepRightAsset,Crew1StepRightAsset,
		Crew2StepRightAsset,Crew3StepRightAsset,
	],
	"carry":[
		Crew0CarryAsset,Crew1CarryAsset,
		Crew2CarryAsset,Crew3CarryAsset,
	],
	"work":[
		Crew0WorkAsset,Crew1WorkAsset,
		Crew2WorkAsset,Crew3WorkAsset,
	],
}
var crate: Texture2D=CrateAsset
var pallet: Texture2D=PalletAsset

func station_texture(kind: int, level: int) -> Texture2D:
	if kind<0 or kind>=sprites.size(): return null
	if level==1: return sprites[kind]
	return upgraded_sprites[kind*2+clampi(level,2,3)-2]

func crew_texture(index: int, task: String, moving: bool, step: int) -> Texture2D:
	var uniform: int=index%(workers.size()-1)
	if task=="Carrying": return crew_poses.carry[uniform]
	if task=="Processing" or task=="Coaching": return crew_poses.work[uniform]
	if moving:
		var pose: String="step-left" if step%2==0 else "step-right"
		return crew_poses[pose][uniform]
	return workers[uniform]
