extends CharacterBody3D
const V = preload("res://scripts/visual.gd")
var vehicle_type: String = "Hatchback"
var paint: Color = Color("c8b9a1")
var speed: float = 0.0
var driver: bool = false
var traffic: bool = false
var npc_speed: float = 11.0
var heading: float = 0.0
var max_speed: float = 31.0
var acceleration: float = 13.5
var steer: float = 1.45
var wheel_nodes: Array[Node3D] = []
var model: Node3D
var wheel_radius: float = .40
var width: float = 1.9
var length: float = 4.0
var turn_timer: float = 0.0
var path_axis: int = 0
var npc_dir: int = 1
var lane_pos: float = 0.0
var city_limit: float = 2640.0
var activated: bool = false
var brake_on: bool = false

func create(kind: String, col: Color, is_traffic: bool = false) -> void:
	vehicle_type = kind; paint = col; traffic = is_traffic
	if kind == "Scooter":
		width=.8; length=2.1; max_speed=23.; acceleration=10.; steer=2.1; wheel_radius=.28
	elif kind == "Auto Rickshaw":
		width=1.4; length=2.75; max_speed=21.; acceleration=8.; steer=1.9; wheel_radius=.31
	elif kind == "Tractor":
		width=2.1; length=3.55; max_speed=16.; acceleration=7.; steer=1.25; wheel_radius=.49
	elif kind == "City Bus":
		width=2.5; length=8.3; max_speed=23.; acceleration=7.; steer=.82; wheel_radius=.53
	elif kind == "Goods Truck":
		width=2.4; length=7.2; max_speed=25.; acceleration=8.; steer=.95; wheel_radius=.49
	elif kind == "SUV":
		width=2.1; length=4.65; max_speed=34.; acceleration=12.; steer=1.25; wheel_radius=.46
	elif kind == "Sedan":
		width=1.85; length=4.65; max_speed=39.; acceleration=15.; steer=1.4; wheel_radius=.38
	collision_layer=4; collision_mask=1|4
	floor_snap_length=.5
	var c=CollisionShape3D.new(); var s=BoxShape3D.new(); s.size=Vector3(width*.91,1.15 if kind != "City Bus" and kind != "Goods Truck" else 2.4,length*.95); c.shape=s; c.position.y=.77 if kind != "City Bus" and kind != "Goods Truck" else 1.35; add_child(c)
	model=Node3D.new(); model.name="Body"; add_child(model)
	_build_model()
	activated = true

func _wheel(at: Vector3, radius: float, thickness: float) -> void:
	var holder=Node3D.new(); holder.position=at; model.add_child(holder); wheel_nodes.append(holder)
	var tire=V.cylinder(holder,Vector3.ZERO,Vector3(radius*2.,thickness,radius*2.),Color("202427")); tire.rotation.z=PI/2
	var rim=V.cylinder(holder,Vector3(signf(at.x)*thickness*.53,0,0),Vector3(radius*1.14,.034,radius*1.14),Color("a5aaa8")); rim.rotation.z=PI/2

func _build_model() -> void:
	var dark=Color("213238"); var glass=Color("416a71"); var black=Color("25292b")
	if vehicle_type == "Scooter":
		V.box(model,Vector3(0,.48,.02),Vector3(.50,.22,1.65),paint)
		V.box(model,Vector3(0,.73,.40),Vector3(.43,.23,.75),black)
		V.box(model,Vector3(0,.89,-.65),Vector3(.42,.70,.31),paint)
		V.box(model,Vector3(0,1.28,-.65),Vector3(.89,.08,.1),black)
		V.box(model,Vector3(0,1.13,-.82),Vector3(.2,.15,.055),Color("fce6b1"))
		_wheel(Vector3(0,.28,-.69),.28,.13); _wheel(Vector3(0,.28,.69),.28,.13)
		return
	if vehicle_type == "Auto Rickshaw":
		V.box(model,Vector3(0,.60,0),Vector3(1.34,.50,2.52),Color("316a35"))
		V.box(model,Vector3(0,1.54,.37),Vector3(1.38,.18,1.69),Color("d9b13e"))
		V.box(model,Vector3(0,1.28,.98),Vector3(1.33,.52,.16),Color("d9b13e"))
		for x in [-.62,.62]:
			V.box(model,Vector3(x,1.14,-.24),Vector3(.10,.76,.12),Color("d9b13e"))
			V.box(model,Vector3(x,1.18,.94),Vector3(.10,.69,.12),Color("d9b13e"))
			_wheel(Vector3(x,.31,.79),.31,.17)
		V.box(model,Vector3(0,1.04,-.84),Vector3(.96,.52,.11),glass)
		_wheel(Vector3(0,.31,-.94),.31,.16)
		V.box(model,Vector3(0,.55,-1.30),Vector3(.44,.19,.04),Color("f5eaca"))
		return
	if vehicle_type == "Tractor":
		V.box(model,Vector3(0,.62,0),Vector3(1.2,.35,3.22),black)
		V.box(model,Vector3(0,.98,-.78),Vector3(.96,.74,1.51),paint)
		V.box(model,Vector3(0,1.22,.63),Vector3(.53,.26,.52),black)
		V.cylinder(model,Vector3(.33,1.5,-.63),Vector3(.11,.93,.11),black)
		for x in [-.85,.85]:
			_wheel(Vector3(x,.76,.89),.76,.46); _wheel(Vector3(x*.8,.42,-1.20),.42,.24)
		return
	if vehicle_type in ["City Bus","Goods Truck"]:
		V.box(model,Vector3(0,.64,0),Vector3(width,.35,length),black)
		V.box(model,Vector3(0,1.54,-length*.31),Vector3(width,2.1,length*.34),paint)
		V.box(model,Vector3(0,2.05,-length*.486),Vector3(width*.88,.75,.07),glass)
		V.box(model,Vector3(0,.90,-length*.51),Vector3(width*.94,.24,.1),Color("a6aaa6"))
		if vehicle_type=="City Bus":
			V.box(model,Vector3(0,1.66,length*.13),Vector3(width,2.18,length*.68),paint)
			for side in [-1,1]:
				for i in range(6): V.box(model,Vector3(width*.505*side,2.12,-2.77+i*1.1),Vector3(.038,.65,.87),glass)
				V.box(model,Vector3(width*.506*side,1.29,.15),Vector3(.045,.20,length*.88),Color("e9ce84"))
			V.sign(model,"CITY BUS",Vector3(0,2.75,-length*.505),PI,.20)
		else:
			V.box(model,Vector3(0,1.59,length*.17),Vector3(width,1.91,length*.60),Color("ac713d"))
			for i in range(8):
				for side in [-1,1]: V.box(model,Vector3(width*.502*side,1.59,-.86+i*.64),Vector3(.06,1.87,.09),Color("614b37"))
		for side in [-1,1]:
			_wheel(Vector3(side*width*.48,wheel_radius,-length*.32),wheel_radius,.32)
			_wheel(Vector3(side*width*.48,wheel_radius,length*.31),wheel_radius,.32)
			if vehicle_type=="Goods Truck": _wheel(Vector3(side*width*.48,wheel_radius,length*.43),wheel_radius,.32)
		return
	var high = vehicle_type == "SUV"
	V.box(model,Vector3(0,.58,0),Vector3(width,.55,length),paint)
	V.box(model,Vector3(0,1.02,-.10 if high else .22),Vector3(width*.86,.57 if high else .47,length*.61 if high else length*.51),glass)
	V.box(model,Vector3(0,1.34 if high else 1.28,-.10 if high else .22),Vector3(width*.89,.12,length*.62 if high else length*.52),paint)
	for side in [-1,1]:
		for z in [-length*.18,length*.17]: V.box(model,Vector3(width*.436*side,1.015,z),Vector3(.05,.55,.075),paint)
		V.box(model,Vector3(width*.519*side,.98,-length*.23),Vector3(.23,.13,.22),paint)
		for z in [-length*.33,length*.33]: _wheel(Vector3(side*width*.47,wheel_radius,z),wheel_radius,.24)
		V.box(model,Vector3(side*width*.33,.69,-length*.503),Vector3(width*.23,.16,.05),Color("f7e8c9"))
		V.box(model,Vector3(side*width*.33,.68,length*.503),Vector3(width*.23,.13,.055),Color("ba3026"))
	V.box(model,Vector3(0,.47,-length*.508),Vector3(width*.55,.17,.075),dark)
	V.box(model,Vector3(0,.51,length*.508),Vector3(.46,.17,.055),Color("ede2bd"))
	V.box(model,Vector3(0,.51,-length*.538),Vector3(.41,.135,.045),Color("eee4cb"))

func tick(dt: float) -> void:
	if not activated: return
	if driver:
		var gas=(1.0 if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN) else 0.0)
		var turn=(1.0 if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT) else 0.0)
		brake_on=Input.is_physical_key_pressed(KEY_SPACE)
		if absf(gas)>.1: speed=move_toward(speed,gas*max_speed if gas>0. else -max_speed*.33,dt*acceleration*(1.5 if speed*gas<0. else 1.0))
		else: speed=move_toward(speed,0.,dt*3.8)
		if brake_on: speed=move_toward(speed,0.,dt*34.)
		if absf(speed)>.4:
			rotation.y += turn*dt*steer*signf(speed)*clampf(absf(speed)/4.,.28,1.)*(1.0 if absf(speed)<17. else .65)
	elif traffic:
		speed=move_toward(speed,npc_speed,dt*6.)
	else:
		speed=move_toward(speed,0.,dt*8.)
	var forward=-global_transform.basis.z.normalized()
	velocity=forward*speed
	velocity.y=-2.3
	move_and_slide()
	if get_slide_collision_count()>0:
		for i in range(get_slide_collision_count()):
			var cl=get_slide_collision(i)
			if absf(cl.get_normal().y)<.5:
				speed *= .28
				if traffic: speed=-.7
				break
	for wheel in wheel_nodes: wheel.rotate_x(-speed*dt/maxf(wheel_radius,.1))
	if absf(global_position.x)>city_limit or absf(global_position.z)>city_limit:
		global_position.x=clampf(global_position.x,-city_limit,city_limit)
		global_position.z=clampf(global_position.z,-city_limit,city_limit)
		if traffic: rotation.y+=PI
		speed=0.
