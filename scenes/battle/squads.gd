class_name Squads
## Builds the look of a roster unit (a dressed-up axolotl, plus its mount or
## vehicle) for the battle, the lobby and the dock-card portraits.

const AXO_MODEL := preload("res://scenes/characters/axolotl_model.tscn")


## Builds unit `id` under `parent`. The parent must already be in the scene tree
## (the axolotl rig needs to be ready before it can be dressed).
## Returns {root, axo, mount, vehicle, muzzles}.
static func build(id: String, parent: Node3D) -> Dictionary:
	var info: Dictionary = GameData.UNITS[id]
	var root := Node3D.new()
	root.name = "Look"
	parent.add_child(root)
	var axo: AxolotlRig = AXO_MODEL.instantiate()
	var mount: CritterRig = null
	var vehicle: CritterRig = null
	match info.get("mount", ""):
		"snapper":
			mount = Models.turtle(Color("5f7a4a"), Color("8fae6a"), true)
		"dino":
			mount = Models.dino()
		"tank":
			mount = Models.mini_tank()
		"mech":
			mount = Models.mech()
	if mount:
		mount.scale = Vector3.ONE * float(info.get("mount_scale", 1.0))
		root.add_child(mount)
		(mount.find_child("Saddle", true, false) as Node3D).add_child(axo)
		axo.position = Vector3(0, -0.13, 0.02)
	else:
		root.add_child(axo)
	axo.scale = Vector3.ONE * float(info.get("scale", 1.0))
	if info.get("vehicle", "") == "clam_cart":
		vehicle = Models.clam_cart()
		vehicle.scale = Vector3.ONE * float(info.get("vehicle_scale", 1.15))
		vehicle.position = Vector3(0, 0, 0.72)
		root.add_child(vehicle)
	_dress(axo, info, mount != null, vehicle != null)
	var muzzles: Array[Node3D] = []
	_find_muzzles(root, muzzles)
	return {"root": root, "axo": axo, "mount": mount, "vehicle": vehicle, "muzzles": muzzles}


## Morph colours, gear and pose for each kind of axolotl.
static func _dress(axo: AxolotlRig, info: Dictionary, mounted: bool, pushing: bool) -> void:
	var morph: String = info.get("morph", "leucistic")
	if morph != "leucistic":
		axo.set_morph(morph)
	axo.seated = mounted
	axo.pushing = pushing
	for gear: String in info.get("gear", []):
		match gear:
			# Held (right hand)
			"club":
				axo.hold(Models.club())
			"bone_club":
				axo.hold(Models.bone_club())
			"wood_sword":
				axo.hold(Models.wood_sword())
			"coral_bow":
				axo.hold(Models.coral_bow())
			"lance":
				axo.hold(Models.lance())
			"rifle":
				axo.hold(Models.rifle())
			"bazooka":
				axo.hold(Models.bazooka())
			"energy_cannon":
				axo.hold(Models.cannon())
			"plasma_blade":
				axo.hold(Models.plasma_blade(false, Color("6ff8ff")))
			# Left hand
			"shell_shield":
				axo.hold_left(Models.shield())
				axo.guarding = true
			"plasma_blade_left":
				axo.hold_left(Models.plasma_blade(true, Color("ff6fd0")))
			# Head
			"bone_hair":
				axo.wear(Models.bone_hair())
			"leaf_band":
				axo.wear(Models.leaf_band())
			"archer_hood":
				axo.wear(Models.archer_hood())
			"knight_helmet":
				_wear(axo, Models.helmet(), 1.08, Vector3(0, -0.02, 0))
			"combat_helmet":
				axo.wear(Models.combat_helmet())
			"cap":
				axo.wear(Models.cap(Color("7a9a5a")))
			"visor":
				axo.wear(Models.visor())
			"antenna":
				axo.wear(Models.antenna(Color("7fe0f0")))
			"goggles":
				axo.wear(Models.goggles())
			"commander_hat":
				_wear(axo, Models.commander_hat(), 1.45, Vector3(0, -0.01, -0.02))
			# Body
			"shell_armor":
				axo.wear_back(Models.shell_armor())
			"air_tank":
				axo.wear_back(Models.air_tank(Color("ffd25c")))
	if info.get("attack", "") == "shoot":
		axo.aiming = true


static func _wear(axo: AxolotlRig, item: Node3D, size: float, offset: Vector3) -> void:
	item.scale = Vector3.ONE * size
	item.position = offset
	axo.wear(item)


static func _find_muzzles(node: Node, out: Array[Node3D]) -> void:
	for child in node.get_children():
		if child is Marker3D and String(child.name).begins_with("Muzzle"):
			out.append(child)
		_find_muzzles(child, out)


## Points the gun arm straight ahead (for menus and portraits, with no target).
static func aim_ahead(parts: Dictionary) -> void:
	var axo: AxolotlRig = parts.axo
	if axo.aiming:
		axo.aim_target = (parts.root as Node3D).global_transform * Vector3(0, 0.55, 4.0)
