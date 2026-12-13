extends Node

## Orthographic renders share the same camera, palette and light.
## Render once and reuse each texture for every instance on the isometric floor.
var sprites: Array[ViewportTexture]=[]
var upgraded_sprites: Array[ViewportTexture]=[]
var workers: Array[ViewportTexture]=[]
var crew_poses: Dictionary={}
var crate: ViewportTexture
var pallet: ViewportTexture

func _ready():
	if DisplayServer.get_name()=="headless": return
	for kind in range(3):
		var scene=create_studio()
		build_station(scene,kind)
		sprites.append(scene.get_parent().get_texture())
	for kind in range(3):
		for level in [2,3]:
			var scene=create_studio()
			build_upgraded_station(scene,kind,level)
			upgraded_sprites.append(scene.get_parent().get_texture())

	for index in range(5):
		var scene=create_studio()
		build_worker(scene,index)
		workers.append(scene.get_parent().get_texture())
	for pose in ["step-left","step-right","carry","work"]:
		crew_poses[pose]=[]
		for index in range(4):
			var scene=create_studio()
			build_worker(scene,index,pose)
			crew_poses[pose].append(scene.get_parent().get_texture())
	var scene=create_studio()
	build_crate(scene,Vector3.ZERO)
	crate=scene.get_parent().get_texture()
	scene=create_studio()
	for z in [-0.38,0.38]:
		piece(scene,Vector3(0,0.04,z),Vector3(1.20,0.08,0.12),"88745a")
	for x in [-0.42,-0.14,0.14,0.42]:
		piece(scene,Vector3(x,0.105,0),Vector3(0.24,0.06,0.97),"af946b")
	build_crate(scene,Vector3(-0.21,0.14,-0.19))
	build_crate(scene,Vector3(0.22,0.14,0.16))
	pallet=scene.get_parent().get_texture()

func station_texture(kind: int, level: int) -> Texture2D:
	if kind<0 or kind>=sprites.size(): return null
	if level==1: return sprites[kind]
	return upgraded_sprites[kind*2+clampi(level,2,3)-2]

func create_studio() -> Node3D:
	var viewport=SubViewport.new()
	viewport.size=Vector2i(160,160)
	viewport.transparent_bg=true
	viewport.own_world_3d=true
	viewport.msaa_3d=Viewport.MSAA_4X
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(viewport)
	var scene=Node3D.new()
	viewport.add_child(scene)
	var camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=2.9
	scene.add_child(camera)
	camera.position=Vector3(4,3.39,4)
	camera.look_at(Vector3(0,0.47,0))
	camera.make_current()
	var ambient=WorldEnvironment.new()
	ambient.environment=Environment.new()
	ambient.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	ambient.environment.ambient_light_color=Color("d9e3e7")
	ambient.environment.ambient_light_energy=0.62
	scene.add_child(ambient)
	var light=DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-52,-34,0)
	light.light_color=Color("fff0d8")
	light.light_energy=0.95
	scene.add_child(light)
	return scene

func piece(scene: Node3D, at: Vector3, dimensions: Vector3, tint: String):
	var shape=BoxMesh.new()
	shape.size=dimensions
	add_mesh(scene,shape,at,Vector3.ONE,tint)

func rounded_piece(scene: Node3D, at: Vector3, dimensions: Vector3, tint: String):
	var shape=SphereMesh.new()
	shape.radial_segments=12
	shape.rings=6
	add_mesh(scene,shape,at,dimensions,tint)

func add_mesh(scene: Node3D, shape: PrimitiveMesh, at: Vector3, scale_factor: Vector3, tint: String):
	var part=MeshInstance3D.new()
	var material=StandardMaterial3D.new()
	material.albedo_color=Color(tint)
	material.roughness=0.84
	shape.material=material
	part.mesh=shape
	part.position=at
	part.scale=scale_factor
	scene.add_child(part)

func build_crate(scene: Node3D, at: Vector3):
	piece(scene,at+Vector3(0,0.19,0),Vector3(0.49,0.38,0.46),"b78956")
	piece(scene,at+Vector3(0,0.377,0),Vector3(0.5,0.033,0.47),"dbab70")
	piece(scene,at+Vector3(0,0.396,0),Vector3(0.11,0.009,0.47),"e8cc94")
	piece(scene,at+Vector3(0.105,0.22,0.235),Vector3(0.14,0.095,0.012),"e9dfc9")

func build_worker(scene: Node3D, index: int, pose: String="idle"):
	var uniform: String=["ed803e","309b90","517eaf","e9a436","397773"][index]
	var helmet: String=["f0bf68","e6b96e","eecb84","f1d599","eee1bd"][index]
	var skin: String=["af7457","e2ad81","94634d","d6a178","c78e69"][index]
	var step: float=1.0 if pose=="step-left" else (-1.0 if pose=="step-right" else 0.0)
	for side in [-1,1]:
		var stride: float=step*side
		var x: float=side*0.092
		piece(scene,Vector3(x,0.06+maxf(0.0,-stride)*0.03,0.035+stride*0.09),Vector3(0.145,0.12,0.21),"37434a")
		rounded_piece(scene,Vector3(x,0.21,stride*0.047),Vector3(0.15,0.34,0.15),"4c5b64")
	rounded_piece(scene,Vector3(0,0.44,0),Vector3(0.37,0.42,0.24),uniform)
	piece(scene,Vector3(0,0.34,0.11),Vector3(0.22,0.055,0.035),"37434a")
	for side in [-1,1]:
		var reach: float=-step*side*0.09
		if pose=="carry" or pose=="work":
			rounded_piece(scene,Vector3(side*0.18,0.445,0.08),Vector3(0.14,0.24,0.20),uniform)
			var front: float=0.247 if pose=="carry" else 0.226+side*0.031
			rounded_piece(scene,Vector3(side*0.15,0.395,front-0.065),Vector3(0.11,0.10,0.16),uniform)
			rounded_piece(scene,Vector3(side*0.15,0.395,front),Vector3(0.095,0.094,0.10),skin)
		else:
			rounded_piece(scene,Vector3(side*0.18,0.45,0.018+reach*0.5),Vector3(0.14,0.27,0.14),uniform)
			rounded_piece(scene,Vector3(side*0.19,0.333,0.057+reach),Vector3(0.095,0.13,0.10),skin)
	piece(scene,Vector3(0.08,0.5,0.11),Vector3(0.085,0.05,0.018),"eae0c2")
	for x in [-0.115,0.115]:
		piece(scene,Vector3(x,0.47,0.122),Vector3(0.027,0.23,0.013),"e7c68a")
	piece(scene,Vector3(0,0.42,0.126),Vector3(0.32,0.031,0.015),"e7c68a")
	rounded_piece(scene,Vector3(0,0.74,0.025),Vector3(0.405,0.395,0.38),skin)
	rounded_piece(scene,Vector3(0,0.88,0.025),Vector3(0.46,0.25,0.44),helmet)
	rounded_piece(scene,Vector3(0,0.854,0.052),Vector3(0.51,0.056,0.49),helmet)
	rounded_piece(scene,Vector3(0,0.96,0.025),Vector3(0.07,0.12,0.3),helmet)
	for side in [-1,1]:
		rounded_piece(scene,Vector3(side*0.19,0.725,0.035),Vector3(0.07,0.095,0.08),skin)
		rounded_piece(scene,Vector3(side*0.074,0.743,0.199),Vector3(0.047,0.066,0.036),"312521")
		rounded_piece(scene,Vector3(side*0.034,0.687,0.201),Vector3(0.035,0.022,0.021),"753f31")
	rounded_piece(scene,Vector3(0,0.675,0.202),Vector3(0.055,0.022,0.021),"753f31")

	match index:
		0:
			piece(scene,Vector3(0,0.745,0.218),Vector3(0.29,0.092,0.018),"324446")
			for side in [-1,1]:
				piece(scene,Vector3(side*0.074,0.745,0.231),Vector3(0.115,0.062,0.012),"a3dcd9")
		1:
			for side in [-1,1]:
				rounded_piece(scene,Vector3(side*0.212,0.727,0.034),Vector3(0.10,0.16,0.14),"2e5555")
		2:
			piece(scene,Vector3(0,0.46,0.145),Vector3(0.30,0.25,0.04),"3d5770")
			piece(scene,Vector3(0.07,0.51,0.17),Vector3(0.10,0.06,0.012),"d5dccb")
		3:
			piece(scene,Vector3(0,0.47,0.147),Vector3(0.30,0.055,0.03),"e5ba74")
			piece(scene,Vector3(0,0.87,0.16),Vector3(0.19,0.035,0.23),"f7d986")
		4:
			piece(scene,Vector3(0,0.46,0.145),Vector3(0.025,0.24,0.02),"bac4b4")
	if pose=="carry":
		piece(scene,Vector3(0,0.442,0.278),Vector3(0.36,0.205,0.24),"b58452")
		piece(scene,Vector3(0,0.547,0.278),Vector3(0.37,0.018,0.25),"d7ad73")
		piece(scene,Vector3(0,0.559,0.278),Vector3(0.07,0.009,0.25),"efce92")
		piece(scene,Vector3(0.098,0.468,0.40),Vector3(0.11,0.055,0.008),"eddfc2")
	elif pose=="work":
		piece(scene,Vector3(0.136,0.428,0.28),Vector3(0.057,0.12,0.058),"384e50")
		piece(scene,Vector3(0.136,0.489,0.30),Vector3(0.074,0.048,0.104),"c5904f")

func build_station(scene: Node3D, kind: int):
	var paint: String=["dc8838","348c82","547b9c"][kind]
	piece(scene,Vector3(0,0.08,0),Vector3(1.22,0.16,1.08),"343f42")
	for x in [-0.47,0.47]:
		for z in [-0.4,0.4]:
			piece(scene,Vector3(x,0.30,z),Vector3(0.10,0.45,0.10),"49575a")
	piece(scene,Vector3(0,0.55,0),Vector3(1.24,0.12,1.08),"b8c0bb")
	piece(scene,Vector3(0.30,0.33,0.32),Vector3(0.48,0.34,0.30),paint)
	piece(scene,Vector3(0.30,0.38,0.48),Vector3(0.18,0.035,0.025),"e2d6bb")
	for x in [-0.46,-0.24]:
		piece(scene,Vector3(x,0.345,0.35),Vector3(0.21,0.31,0.28),"f1dfbd")
		piece(scene,Vector3(x,0.43,0.50),Vector3(0.11,0.025,0.025),"354b50")
	for x in [-0.42,-0.22,0.0,0.22,0.42]:
		piece(scene,Vector3(x,0.57,0.545),Vector3(0.12,0.037,0.018),"d8af64")
	for x in [-0.48,0.48]:
		piece(scene,Vector3(x,0.12,0.45),Vector3(0.08,0.06,0.03),"7d8984")
	match kind:
		0:
			piece(scene,Vector3(0,0.85,-0.18),Vector3(1.11,0.52,0.58),paint)
			piece(scene,Vector3(0,1.12,-0.18),Vector3(1.15,0.055,0.62),"f4e4c6")
			for vent in range(4):
				piece(scene,Vector3(0.56,0.78+vent*0.058,-0.19),Vector3(0.016,0.025,0.30),"433e36")
			piece(scene,Vector3(0.39,0.96,0.127),Vector3(0.21,0.16,0.04),"294647")
			piece(scene,Vector3(0.39,0.96,0.151),Vector3(0.16,0.107,0.012),"b2dbd4")
			piece(scene,Vector3(-0.10,0.88,0.12),Vector3(0.66,0.31,0.025),"3e575d")
			piece(scene,Vector3(-0.10,0.69,0.28),Vector3(0.55,0.06,0.28),"838d8c")
			piece(scene,Vector3(0.42,0.78,0.13),Vector3(0.13,0.11,0.06),"9f493f")
		1:
			piece(scene,Vector3(0,0.96,-0.41),Vector3(1.14,0.61,0.09),paint)
			piece(scene,Vector3(0,1.13,-0.31),Vector3(1.10,0.06,0.24),"c2a878")
			for x in [-0.35,0.0,0.35]:
				piece(scene,Vector3(x,0.69,-0.17),Vector3(0.22,0.15,0.24),"d8ae62")
			piece(scene,Vector3(0,0.63,0.21),Vector3(0.48,0.08,0.26),"465556")
			piece(scene,Vector3(0.19,0.73,0.21),Vector3(0.09,0.19,0.24),"d4b888")
		2:
			piece(scene,Vector3(-0.26,0.81,-0.21),Vector3(0.57,0.38,0.19),paint)
			piece(scene,Vector3(-0.26,0.85,-0.10),Vector3(0.45,0.23,0.025),"263a49")
			piece(scene,Vector3(-0.26,0.85,-0.085),Vector3(0.29,0.025,0.012),"9bd1aa")
			piece(scene,Vector3(0.38,0.91,-0.27),Vector3(0.06,0.65,0.06),"56646a")
			piece(scene,Vector3(0.30,1.23,-0.14),Vector3(0.34,0.09,0.35),"e6c785")
			piece(scene,Vector3(0.18,0.63,0.22),Vector3(0.40,0.055,0.34),"516c68")


func build_upgraded_station(scene: Node3D, kind: int, level: int):
	var paint: String=["c68c4d","5c8c78","6685a0"][kind]
	piece(scene,Vector3(0,0.23,0),Vector3(1.20,0.46,1.03),"435055")
	piece(scene,Vector3(0,0.47,0),Vector3(1.25,0.10,1.08),"b4bcb6")
	for x in [-0.30,0.30]:
		piece(scene,Vector3(x,0.25,0.52),Vector3(0.49,0.27,0.04),paint)
		piece(scene,Vector3(x,0.31,0.55),Vector3(0.17,0.025,0.03),"d7c9a6")
	match kind:
		0:
			if level==2:
				piece(scene,Vector3(-0.22,0.78,-0.20),Vector3(0.58,0.53,0.40),paint)
				piece(scene,Vector3(-0.02,0.95,0.06),Vector3(0.78,0.18,0.30),"bfc6bd")
				rounded_piece(scene,Vector3(0.20,0.83,0.22),Vector3(0.30,0.31,0.08),"52676a")
			else:
				build_guard(scene,paint)
				piece(scene,Vector3(0.29,0.93,0.53),Vector3(0.22,0.21,0.05),"33474b")
		1:
			if level==2:
				for x in [-0.45,0.45]:
					piece(scene,Vector3(x,0.85,-0.21),Vector3(0.09,0.69,0.11),paint)
				piece(scene,Vector3(0,1.20,-0.21),Vector3(1.03,0.11,0.17),paint)
				for x in [-0.27,0.27]:
					piece(scene,Vector3(x,0.64,0.16),Vector3(0.13,0.23,0.31),"ad8251")
			else:
				piece(scene,Vector3(-0.34,0.66,-0.17),Vector3(0.32,0.28,0.31),paint)
				rounded_piece(scene,Vector3(-0.34,0.95,-0.17),Vector3(0.29,0.42,0.28),paint)
				piece(scene,Vector3(-0.05,1.15,-0.07),Vector3(0.61,0.15,0.17),"c0b393")
				piece(scene,Vector3(0.24,1.01,0.01),Vector3(0.12,0.34,0.16),"4d6264")
		2:
			if level==2:
				for x in [-0.44,0.44]:
					piece(scene,Vector3(x,0.84,-0.13),Vector3(0.10,0.68,0.14),paint)
				piece(scene,Vector3(0,1.19,-0.13),Vector3(0.98,0.12,0.18),paint)
				piece(scene,Vector3(0,1.04,-0.04),Vector3(0.23,0.18,0.27),"ded1a9")
			else:
				build_guard(scene,paint)
				piece(scene,Vector3(0.38,1.34,-0.29),Vector3(0.14,0.19,0.14),"b5dbbf")
				piece(scene,Vector3(0,0.89,0.53),Vector3(0.60,0.08,0.04),"b3dace")

func build_guard(scene: Node3D, paint: String):
	piece(scene,Vector3(0,1.24,0),Vector3(1.18,0.16,1.02),paint)
	piece(scene,Vector3(0,0.85,-0.44),Vector3(1.17,0.69,0.13),paint)
	for x in [-0.52,0.52]:
		piece(scene,Vector3(x,0.86,0),Vector3(0.13,0.70,1.02),paint)
	piece(scene,Vector3(0,0.91,0.49),Vector3(0.86,0.51,0.055),"486365")

