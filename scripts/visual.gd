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

# Rounded profiles with individually sculpted cross sections (height, half-width, nose, tail).
static func shell(parent, rows, color, gloss=.7, exponent=.54):
	var mesh=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts=[]
	for row in rows:
		for i in 20:
			var t=TAU*i/20.
			var a=cos(t); var b=sin(t)
			pts.append(Vector3(signf(a)*pow(absf(a),exponent)*row[1],row[0],lerpf(row[2],row[3],.5+.5*signf(b)*pow(absf(b),exponent))))
	for j in rows.size()-1:
		for i in 20:
			var a=j*20+i; var b=j*20+(i+1)%20
			for k in [a,b,a+20,b,b+20,a+20]: mesh.add_vertex(pts[k])
	for i in range(1,19):
		var e=pts.size()-20
		for k in [0,i+1,i,e,e+i,e+i+1]: mesh.add_vertex(pts[k])
	mesh.index()
	mesh.generate_normals()
	var n=MeshInstance3D.new()
	n.mesh=mesh.commit()
	n.material_override=mat(color,gloss)
	parent.add_child(n)
	return n

static func person(parent:Node3D, shirt:Color, trousers:Color, skin:Color, turban=false, detail=true):
	var root=Node3D.new();parent.add_child(root)
	var hair=Color("201a17")
	var trim=shirt.darkened(.32)
	var torso=shell(root,[[.87,.172,-.126,.121],[1.03,.162,-.107,.12],[1.29,.207,-.145,.117],[1.4,.223,-.124,.11],[1.475,.09,-.074,.073]],shirt,.86,.82)
	if detail:
		var cloth=ShaderMaterial.new()
		cloth.shader=Shader.new()
		cloth.shader.code="""
shader_type spatial;
varying vec3 loc;
void vertex(){loc=VERTEX;}
void fragment(){
 vec2 uv=vec2(loc.x+loc.z*.18,loc.y+sin(loc.x*33.)*.004);
 vec2 q=abs(fract(uv*10.)-.5);
 vec2 stripes=1.-smoothstep(vec2(.092),vec2(.131),q);
 vec2 stitch=1.-smoothstep(vec2(.009),vec2(.025),abs(q-.235));
 ALBEDO=mix(vec3(.018,.062,.095),vec3(.075,.2,.222),dot(stripes,vec2(.5)))+vec3(.21,.173,.1)*max(stitch.x,stitch.y);
 ROUGHNESS=.94;
}
"""
		torso.material_override=cloth
	sphere(root,Vector3(0,.9,0),Vector3(.366,.226,.267),trousers)
	sphere(root,Vector3(0,1.5,0),Vector3(.145,.2,.143),skin)
	sphere(root,Vector3(0,1.455,0),Vector3(.237,.073,.2),trim)
	shell(root,[[1.526,.054,-.105,.022],[1.6,.093,-.111,.082],[1.71,.099,-.11,.1],[1.78,.067,-.073,.075]],skin,.83,.86)
	sphere(root,Vector3(0,1.717,.035),Vector3(.211,.23,.193),hair)
	if turban:
		for i in 4:
			var wrap=sphere(root,Vector3(0,1.716+i*.024,.002),Vector3(.266-i*.01,.137,.278-i*.01),Color("df6025").darkened(.065*i))
			wrap.rotation.z=.19 if i%2==0 else -.19
		sphere(root,Vector3(0,1.559,-.071),Vector3(.174,.133,.137),hair)
	for s in [-1,1]:
		var leg=Node3D.new();leg.name="LeftLeg" if s<0 else "RightLeg";root.add_child(leg);leg.position=Vector3(s*.097,.9,0)
		shell(leg,[[-.426,.069,-.087,.065],[-.20,.087,-.107,.087],[.033,.092,-.114,.104]],trousers,.84,.85)
		var shin=Node3D.new();shin.name="Shin";leg.add_child(shin);shin.position.y=-.4
		shell(shin,[[-.405,.063,-.063,.069],[-.19,.074,-.06,.084],[.017,.07,-.083,.064]],trousers.darkened(.055),.85,.88)
		sphere(shin,Vector3(0,-.416,-.055),Vector3(.15,.126,.283),hair)
		sphere(shin,Vector3(0,-.457,-.055),Vector3(.151,.047,.284),Color("ded5bf"))
		var arm=Node3D.new();arm.name="LeftArm" if s<0 else "RightArm";root.add_child(arm);arm.position=Vector3(.224*s,1.386,0)
		var sleeve=sphere(arm,Vector3(s*.024,-.122,.005),Vector3(.144,.362,.165),shirt)
		if detail: sleeve.material_override=torso.material_override
		sphere(arm,Vector3(s*.043,-.305,0),Vector3(.127,.139,.133),trim)
		sphere(arm,Vector3(s*.05,-.428,-.04),Vector3(.099,.289,.106),skin).rotation.x=.31
		sphere(arm,Vector3(s*.05,-.587,-.095),Vector3(.083,.141,.111),skin)
		sphere(root,Vector3(s*.101,1.64,.001),Vector3(.035,.065,.04),skin)
		sphere(root,Vector3(s*.043,1.657,-.108),Vector3(.031,.013,.012),hair)
		if detail:
			box(root,Vector3(.09*s,.891,.128),Vector3(.12,.121,.015),trousers.lightened(.09))
			box(root,Vector3(s*.05,1.679,-.108),Vector3(.051,.009,.012),hair)
	sphere(root,Vector3(0,1.627,-.115),Vector3(.038,.056,.044),skin)
	if detail:
		for side in [-1,1]:
			box(root,Vector3(.107*side,.913,.134),Vector3(.091,.011,.012),Color("a49071"))
		var strap=box(root,Vector3(0,1.224,.124),Vector3(.052,.579,.025),Color("573926"));strap.rotation.z=-.6
		var pack=shell(root,[[.904,.125,-.046,.05],[.94,.147,-.057,.059],[1.09,.141,-.052,.05],[1.125,.12,-.045,.044]],Color("744523"))
		pack.position=Vector3(-.079,0,.16)
		box(root,Vector3(-.08,1.019,.219),Vector3(.247,.012,.013),Color("d8ab68"))
	return root

static func animate_person(body:Node3D, phase:float, moving:bool, amp:float=.75):
	var wave=sin(phase)*amp if moving else 0.
	body.position.y=.028*absf(wave)
	for s in [-1,1]:
		var leg=body.get_node("LeftLeg" if s<0 else "RightLeg")
		leg.rotation.x=s*wave*.69
		leg.get_node("Shin").rotation.x=-maxf(0.,s*cos(phase))*amp*.87 if moving else 0.
		body.get_node("LeftArm" if s<0 else "RightArm").rotation.x=-s*wave*.53
