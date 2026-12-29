extends CharacterBody3D
const V = preload("res://scripts/visual.gd")
var vehicle_type: String = "Hatchback"
var paint: Color = Color("c8b9a1")
var speed: float = 0.0
var driver: bool = false
var traffic: bool = false
var speed_goal=12.
var emergency=false
var rear_lights=[]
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
var beacons=[]
var impact=0.0
var activated: bool = false
var lateral=0.
var steering_angle=0.
var suspension=0.
var impact_cooldown=0.
var brake_on: bool = false

func create(kind: String, col: Color, is_traffic: bool = false) -> void:
	vehicle_type = kind; paint = col; traffic = is_traffic
	if kind=="458 Italia":
		width=2.04; length=4.53; max_speed=54.; acceleration=17.6; steer=1.61; wheel_radius=.36
	elif kind == "Scooter":
		width=.8; length=2.1; max_speed=23.; acceleration=10.; steer=2.1; wheel_radius=.28
	elif kind == "Auto Rickshaw":
		width=1.4; length=2.75; max_speed=21.; acceleration=8.; steer=1.9; wheel_radius=.31
	elif kind == "Tractor":
		width=2.1; length=3.55; max_speed=16.; acceleration=7.; steer=1.25; wheel_radius=.49
	elif kind == "City Bus":
		width=2.5; length=8.3; max_speed=23.; acceleration=7.; steer=.82; wheel_radius=.53
	elif kind == "Goods Truck":
		width=2.4; length=7.2; max_speed=25.; acceleration=8.; steer=.95; wheel_radius=.49
	elif kind in ["SUV","Patrol"]:
		width=2.1; length=4.65; max_speed=34.; acceleration=12.; steer=1.25; wheel_radius=.46
	elif kind == "Sedan":
		width=1.85; length=4.65; max_speed=39.; acceleration=15.; steer=1.4; wheel_radius=.38
	collision_layer=4; collision_mask=1|4
	floor_snap_length=.5
	var c=CollisionShape3D.new(); var s=BoxShape3D.new(); s.size=Vector3(width*.91,1.15 if kind != "City Bus" and kind != "Goods Truck" else 2.4,length*.95); c.shape=s; c.position.y=.575 if kind != "City Bus" and kind != "Goods Truck" else 1.2; add_child(c)
	model=Node3D.new(); model.name="Body"; add_child(model)
	_build_model()
	activated = true

func _wheel(at: Vector3, radius: float, thickness: float) -> void:
	var holder=Node3D.new(); holder.position=at; model.add_child(holder); wheel_nodes.append(holder)
	var tire=V.cylinder(holder,Vector3.ZERO,Vector3(radius*2.,thickness,radius*2.),Color("202427")); tire.rotation.z=PI/2
	var rim=V.cylinder(holder,Vector3(signf(at.x)*thickness*1.02,0,0),Vector3(radius*1.14,.034,radius*1.14),Color("a5aaa8")); rim.rotation.z=PI/2
	if at.x!=0:
		var outer=signf(at.x)*thickness*1.31
		for i in 5:
			var spoke=V.box(holder,Vector3(outer,0,0),Vector3(.022,.055,radius*1.06),Color("424b52"))
			spoke.rotation.x=i*PI/5.
		V.sphere(holder,Vector3(outer,0,0),Vector3(.051,.132,.132),Color("b5b9bb"))

func _build_model() -> void:
	if vehicle_type=="458 Italia":
		sports()
		return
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
	var suv=vehicle_type in ["SUV","Patrol"]
	var w=width*.5; var l=length*.5
	var h=1.77 if suv else 1.48
	var belt=1.04 if suv else .925
	var end=.91 if suv or vehicle_type=="Hatchback" else .62
	var chrome=Color("b3bfc5")
	V.mat(paint,.23).metallic=.29
	V.mat(paint,.21).metallic=.29
	V.mat(chrome).metallic=.59
	var tint=Color("0c202f")
	V.mat(tint,.13).metallic=.57
	V.shell(model,[[.24,w*.86,-l*.95,l*.96],[.36,w*.99,-l,l],[.52,w,-l,l],[belt-.14,w,-l*.985,l*.997],[belt,w*.96,-l*.91,l*.96],[belt+.026,w*.89,-l*.62,l*.8]],paint,.23,.22)
	V.shell(model,[[belt,w*.943,-l*.59,l*end],[h-.12,w*.818,-l*.27,l*(end-.117)],[h-.054,w*.777,-l*.218,l*(end-.16)]],tint,.13,.25)
	V.shell(model,[[h-.101,w*.838,-l*.275,l*(end-.11)],[h-.034,w*.805,-l*.245,l*(end-.13)],[h,w*.706,-l*.16,l*(end-.19)]],paint,.21,.28)
	for s in [-1,1]:
		var x=s*w
		for z in [-.66*l,.66*l]: _wheel(Vector3(x*.965,wheel_radius,z),wheel_radius,.14)
		V.box(model,Vector3(x*.89,(belt+h)*.5,.25),Vector3(.069,h-belt,.129),black).rotation.z=s*.19
		V.box(model,Vector3(x*.968,belt-.01,0),Vector3(.025,.029,l*1.55),chrome)
		V.box(model,Vector3(x,.337,0),Vector3(.042,.083,l*1.95),black)
		for z in [.025,l*.519]:
			V.box(model,Vector3(x,belt-.135,z),Vector3(.041,.043,.204),chrome)
		V.sphere(model,Vector3(x*1.045,belt+.066,-l*.42),Vector3(.294,.151,.201),paint)
		V.box(model,Vector3(x*.63,belt-.19,-l*.996),Vector3(w*.42,.117,.065),Color("f6f3d9"))
		rear_lights.append(V.box(model,Vector3(x*.642,belt-.134,l*.993),Vector3(w*.52,.156,.07),Color("c31713")))
		V.box(model,Vector3(x*.642,belt-.12,l*1.01),Vector3(w*.41,.03,.022),Color("ff8754"))
		V.box(model,Vector3(x*.67,.413,l*1.002),Vector3(.215,.049,.039),Color("ad261d"))
		if suv: V.box(model,Vector3(.66*x,h+.03,.56),Vector3(.05,.06,1.96),black)
	for s in [-1,1]:
		V.box(model,Vector3(0,.38,s*l),Vector3(w*1.63,.115,.058),black)
		V.box(model,Vector3(0,.6,s*(l+.043)),Vector3(.526,.143,.037),Color("faf5dd"))
		V.sign(model,"PB 10 CR 2317",Vector3(0,.6,s*(l+.067)),0. if s==1 else PI,.058,black)
	for i in 5: V.box(model,Vector3(0,.691+i*.044,-l*.999),Vector3(w*.808,.033,.04),dark)
	V.box(model,Vector3(0,.82,l*.997),Vector3(.45,.039,.038),chrome)
	V.sphere(model,Vector3(0,.885,l),Vector3(.13,.066,.04),chrome)
	if vehicle_type=="Patrol":
		for s in [-1,1]:
			V.box(model,Vector3(w*s,.79,0),Vector3(.041,.202,l*1.94),Color("20345f"))
			V.sign(model,"POLICE",Vector3(s*(w+.034),.79,-.27),s*PI/2,.169)
			var beacon=V.box(model,Vector3(.302*s,h+.096,0),Vector3(.581,.126,.255),Color.RED if s<0 else Color.BLUE)
			beacons.append(beacon)
		V.sign(model,"POLICE",Vector3(0,1.035,l*.978),0.,.142,Color("162444"))
func tick(dt: float) -> void:
	if not activated: return
	impact=0.
	if vehicle_type=="Patrol":
		for i in beacons.size():
			var color=Color("ff1515") if i==0 else Color("145bff")
			beacons[i].material_override=V.mat(color,.33,3. if emergency and int(Time.get_ticks_msec()/185.)%2==i else .04)
	if driver:
		var gas=(1.0 if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN) else 0.0)
		var turn=(1.0 if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT) else 0.0) - (1.0 if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT) else 0.0)
		drive_input(dt,gas,turn,Input.is_physical_key_pressed(KEY_SPACE))
	elif traffic:
		speed=move_toward(speed,speed_goal,dt*(10. if brake_on else 4.))
	else:
		speed=move_toward(speed,0.,dt*8.)
	for lamp_node in rear_lights:
		lamp_node.material_override=V.mat(Color("db1511"),.28,2.5 if brake_on or (driver and throttle<0.) else .09)
	var forward=-global_transform.basis.z.normalized()
	var falling=velocity.y
	velocity=forward*speed
	if driver:velocity+=transform.basis.x*lateral
	velocity.y=-1.2 if is_on_floor() else maxf(-36.,falling-dt*20.)
	impact_cooldown=maxf(0.,impact_cooldown-dt)
	move_and_slide()
	if get_slide_collision_count()>0:
		for i in range(get_slide_collision_count()):
			var cl=get_slide_collision(i)
			if absf(cl.get_normal().y)<.5:
				var normal=cl.get_normal()
				var incoming=forward*speed+transform.basis.x*lateral
				var strike=maxf(0.,-incoming.dot(normal))
				var rebound=incoming+normal*strike*1.12
				if impact_cooldown<=0. and strike>2.:
					impact=strike
					impact_cooldown=.4
					suspension=clampf(strike*.004,0.,.075)
				speed=rebound.dot(forward)*.93
				lateral=clampf(rebound.dot(transform.basis.x),-6.,6.)
				if traffic: speed=-.7
				break
	wheel_spin=fmod(wheel_spin-speed*dt/maxf(wheel_radius,.1),TAU)
	if coupe_body:
		coupe_body.rotation.z=lerpf(coupe_body.rotation.z,steer_input*minf(absf(speed)/29.,1.)*.048,dt*6.)
		coupe_body.position.y=.676+.004*sin(wheel_spin)*minf(1.,absf(speed)*.08)
		if tail_mesh:tail_mesh.material_override=V.mat(Color("e00c09"),.19,2.4 if driver and (brake_on or throttle<0) else .27)
	for i in wheel_nodes.size():
		var wheel=wheel_nodes[i]
		wheel.basis=Basis(Vector3.UP,steering_angle if driver and wheel.position.z<0. else 0.)*Basis(Vector3.RIGHT,wheel_spin-(PI*.5 if coupe_body else 0.))
	if absf(global_position.x)>city_limit or absf(global_position.z)>city_limit:
		global_position.x=clampf(global_position.x,-city_limit,city_limit)
		global_position.z=clampf(global_position.z,-city_limit,city_limit)
		if traffic: rotation.y+=PI
		speed=0.

var wheel_spin=0.
var steer_input=0.
var tail_mesh
var throttle=0.
var coupe_body
func sports():
	var car=preload("res://assets/models/italia.glb").instantiate()
	model.add_child(car)
	coupe_body=car.find_child("main",true,false)
	for corner in ["fl","fr","rl","rr"]:
		wheel_nodes.append(car.find_child("wheel_"+corner,true,false))
	for part in car.find_children("*","MeshInstance3D",true,false):
		var tag=String(part.name).to_lower()
		var material=V.mat(Color("161820"),.51)
		if tag=="body":
			paint_panel=part
			material=V.mat(paint,.19)
			material.metallic=.32
			material.clearcoat_enabled=true
			material.clearcoat=.85
			material.clearcoat_roughness=.125
		elif tag.begins_with("glass"):
			material=V.mat(Color("101824"),.12)
			material.metallic=.68
		elif tag.begins_with("rim") or tag in ["metal","chrome","lights"]:
			material=V.mat(Color("afb4bd"),.24)
			material.metallic=.78
		elif tag.begins_with("tire"):material=V.mat(Color("19191b"),.85)
		elif tag=="lights_red":
			tail_mesh=part
			material=V.mat(Color("c5140a"),.19,.52)
		elif tag=="leds":material=V.mat(Color("ffefcc"),.15,2.)
		elif tag.begins_with("brake"):material=V.mat(Color("ab2311"),.37)
		part.material_override=material
	V.box(model,Vector3(0,.517,2.267),Vector3(.49,.125,.032),Color("eceae2"))
	V.sign(model,"PB 10 AJ 4580",Vector3(0,.517,2.287),0.,.051,Color("15161b"))

var paint_panel:MeshInstance3D
func respray(color):
	if paint_panel==null:return
	paint=color
	var finish=V.mat(color,.19).duplicate()
	finish.metallic=.4
	finish.clearcoat_enabled=true
	finish.clearcoat=.87
	finish.clearcoat_roughness=.105
	paint_panel.material_override=finish


func drive_input(dt,gas,turn,brake):
	var k=absf(speed)
	var traction=10.8 if coupe_body else (7.5 if length>5. else 9.2)
	var wheelbase=clampf(length*.59,1.3,5.4)
	var braking=brake or (gas*speed<0. and k>.5)
	brake_on=braking
	throttle=move_toward(throttle,gas,dt*5.2)
	steer_input=move_toward(steer_input,turn,dt*(3.1 if turn else 4.4))
	var previous=speed
	if braking:
		speed=move_toward(speed,0.,dt*traction*(1.22 if brake else .91))
	elif gas!=0.:
		var power=minf(acceleration,9.3 if coupe_body else 6.3)
		var top=max_speed if gas>0. else minf(10.,max_speed*.31)
		speed=move_toward(speed,gas*top,dt*power*absf(throttle)*maxf(.13,1.-.86*pow(k/top,2.)))
	else:
		speed=move_toward(speed,0.,dt*(1.08+.00142*k*k))
	var limit=atan(wheelbase*traction/maxf(1.,k*k))
	steering_angle=steer_input*minf(.59,limit*1.42+.01)
	var yaw=clampf(speed*tan(steering_angle)/wheelbase,-minf(1.4,traction/maxf(k,1.)),minf(1.4,traction/maxf(k,1.)))
	if braking:yaw*=.77
	rotation.y+=yaw*dt
	lateral=lerpf(lateral+speed*yaw*dt,0.,1.-exp(-dt*(4.1 if braking else 9.5)))
	suspension=lerpf(suspension,clampf((previous-speed)/dt*.002,-.03,.04),1.-exp(-dt*6.))
	model.rotation.x=-suspension
	model.rotation.z=lerpf(model.rotation.z,-yaw*speed*.004,1.-exp(-dt*7.))
