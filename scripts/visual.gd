extends RefCounted
## Shared original low-poly geometry and material factory.
static var mats: Dictionary = {}
static var box_mesh: BoxMesh = BoxMesh.new()
static var sphere_mesh: SphereMesh = SphereMesh.new()
static var cyl_mesh: CylinderMesh = CylinderMesh.new()

static func mat(color: Color, roughness: float = 0.85, emission: float = 0.0) -> StandardMaterial3D:
	var key = str(color) + str(roughness) + str(emission)
	if mats.has(key):
		return mats[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	mats[key] = m
	return m

static func box(parent: Node3D, position: Vector3, size: Vector3, color: Color, rotation_y: float = 0.0) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = box_mesh
	node.position = position
	node.scale = size
	node.rotation.y = rotation_y
	node.material_override = mat(color)
	parent.add_child(node)
	return node

static func sphere(parent: Node3D, position: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = sphere_mesh
	node.position = position
	node.scale = size
	node.material_override = mat(color)
	parent.add_child(node)
	return node

static func cylinder(parent: Node3D, position: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = cyl_mesh
	node.position = position
	node.scale = size
	node.material_override = mat(color)
	parent.add_child(node)
	return node

static func sign(parent: Node3D, content: String, position: Vector3, rotation_y: float, size: float, color: Color = Color("fff0ce")) -> Label3D:
	var lbl = Label3D.new()
	lbl.text = content
	lbl.position = position
	lbl.rotation.y = rotation_y
	lbl.font_size = 56
	lbl.pixel_size = size / 56.0
	lbl.modulate = color
	lbl.outline_size = 0
	lbl.no_depth_test = false
	lbl.double_sided = true
	parent.add_child(lbl)
	return lbl

static func collision_box(parent: Node3D, point: Vector3, extent: Vector3) -> CollisionShape3D:
	var shape = CollisionShape3D.new()
	var cube = BoxShape3D.new()
	cube.size = extent
	shape.shape = cube
	shape.position = point
	parent.add_child(shape)
	return shape

static func person(parent: Node3D, shirt: Color, trousers: Color, skin: Color, turban: bool = false, detail: bool = true) -> Node3D:
	var body = Node3D.new()
	parent.add_child(body)
	box(body, Vector3(0,1.24,0), Vector3(.49,.54,.27),shirt)
	box(body, Vector3(0,.94,0), Vector3(.39,.14,.27), trousers)
	var left = Node3D.new(); left.name = "LeftLeg"; left.position = Vector3(-.135,.91,0); body.add_child(left)
	var right = Node3D.new(); right.name = "RightLeg"; right.position = Vector3(.135,.91,0); body.add_child(right)
	for limb in [left,right]:
		box(limb, Vector3(0,-.36,0), Vector3(.19,.72,.22), trousers)
		box(limb,Vector3(0,-.77,-.055),Vector3(.22,.15,.34),Color("272c2f"))
	var la = Node3D.new(); la.name="LeftArm"; la.position = Vector3(-.31,1.43,0); body.add_child(la)
	var ra = Node3D.new(); ra.name="RightArm"; ra.position = Vector3(.31,1.43,0); body.add_child(ra)
	for limb in [la,ra]:
		box(limb, Vector3(0,-.15,0), Vector3(.17,.30,.19), shirt)
		box(limb,Vector3(0,-.42,0),Vector3(.145,.27,.155), skin)
	sphere(body,Vector3(0,1.73,0),Vector3(.32,.39,.30),skin)
	if turban:
		sphere(body,Vector3(0,1.84,.025),Vector3(.38,.25,.34),Color("a94c28"))
	else:
		sphere(body,Vector3(0,1.86,.025),Vector3(.325,.16,.30),Color("262626"))
	if detail:
		box(body,Vector3(0,1.73,-.148),Vector3(.13,.025,.016),Color("24211e"))
		box(body,Vector3(-.085,1.06,.15),Vector3(.19,.24,.09),Color("3b4d4d"))
	return body

static func animate_person(body: Node3D, phase: float, moving: bool, amp: float = .75) -> void:
	var wave = sin(phase) * amp if moving else 0.0
	body.get_node("LeftLeg").rotation.x = wave
	body.get_node("RightLeg").rotation.x = -wave
	body.get_node("LeftArm").rotation.x = -wave * .64
	body.get_node("RightArm").rotation.x = wave * .64
