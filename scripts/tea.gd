extends Node3D
const V=preload("res://scripts/visual.gd")
const LENGTH=4.85
var cup=Node3D.new()
var kettle=Node3D.new()
var jet
var drink
var steam=[]
var lassi=false
var customer
var vendor
var counter
var seat
var clock=0.
var rim_error=0.
func serve(buyer,shop):
	customer=buyer
	vendor=shop.actor
	counter=vendor.get_parent()
	lassi=shop.item=="Sweet lassi"
	seat=counter.to_global(Vector3(0,0,1.09))
	seat.y=.037
	var steel=Color("858d92")
	V.mat(steel,.3).metallic=.72
	add_child(cup)
	add_child(kettle)
	for j in 6:
		var width=.074+j*.0045
		var shell=V.cylinder(cup,Vector3(0,-.053+j*.019,0),Vector3(width,.021,width),steel if lassi else Color("b8592d"))
		if j==4 or j==1:shell.material_override=V.mat(Color("f4cf8d"))
	var lip=V.cylinder(cup,Vector3(0,.055,0),Vector3(.106,.009,.106),Color("ebbb81"))
	drink=V.cylinder(cup,Vector3(0,.061,0),Vector3(.094,.005,.094),Color("fff7cc") if lassi else Color("8d481d"))
	V.sphere(kettle,Vector3.ZERO,Vector3(.245,.21,.235),steel).material_override=V.mat(steel,.3)
	V.cylinder(kettle,Vector3(0,.095,0),Vector3(.17,.026,.17),steel)
	V.sphere(kettle,Vector3(0,.121,0),Vector3(.055,.044,.055),Color("202129"))
	V.cylinder(kettle,Vector3(.16,.06,0),Vector3(.043,.18,.044),steel).rotation.z=-1.03
	for j in 13:
		var a=j*PI/12.
		V.sphere(kettle,Vector3(-.093-.077*sin(a),.072*cos(a),0),Vector3.ONE*.034,Color("332a23"))
	jet=V.cylinder(self,Vector3.ZERO,Vector3.ONE,Color("ffedc6") if lassi else Color("ac5428"))
	for j in 9:
		var wisp=V.sphere(cup,Vector3.ZERO,Vector3.ONE,Color.WHITE)
		var mist=StandardMaterial3D.new()
		mist.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mist.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		wisp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wisp.material_override=mist
		steam.append(wisp)
func progress_at(a,b):return smoothstep(a,b,clock)
func play(dt):
	clock+=dt
	var raise_pot=progress_at(.18,.76)-progress_at(1.46,1.92)
	var lift=progress_at(1.95,2.94)-progress_at(3.76,4.54)
	var sip=progress_at(2.91,3.36)-progress_at(3.56,3.95)
	var pickup=progress_at(1.43,1.98)-progress_at(4.56,4.84)
	var actor=customer.get_node("Actor")
	var stand=counter.to_global(Vector3(lerpf(-.06,.19,progress_at(1.51,1.95)),1.119,lerpf(-.018,.54,progress_at(1.51,1.95))))
	var start=Vector3(-.62,1.165,-.04)
	kettle.position=start.lerp(Vector3(-.29,1.51,-.018),raise_pot)
	kettle.rotation.z=-.81*(progress_at(.71,.94)-progress_at(1.32,1.53))
	var nozzle=kettle.position+kettle.basis*Vector3(.237,.105,0)
	var aim=counter.to_local(stand)+Vector3.UP*.06
	jet.visible=clock>.92 and clock<1.4
	jet.position=(nozzle+aim)*.5
	jet.scale=Vector3(.013,nozzle.distance_to(aim),.013)
	jet.quaternion=Quaternion(Vector3.UP,(nozzle-aim).normalized())
	drink.visible=clock>1.
	var pass_cup=progress_at(1.39,1.62)
	var handle=counter.to_global(kettle.position+Vector3(-.13,0,0))
	var slide=stand+counter.basis*Vector3(-.03,.0,-.06)
	vendor.reach(vendor.to_local(handle.lerp(slide,pass_cup)),progress_at(0.,.24)-progress_at(1.89,2.29))
	actor.pose("Head",Vector3(-.16*(1.-lift)+.12*sip,.09*(1.-lift),-.04*lift))
	var mouth=actor.bones.get_bone_global_pose(actor.joint.Head)*Vector3(0,.048,-.119)
	cup.rotation.x=.84*sip
	var goal=mouth-cup.basis*Vector3(0,.06,.047)+Vector3(.012,-.019,-.029)*(1.-sip)
	var here=actor.to_local(stand).lerp(goal,lift)+Vector3(.092,.012,-.034)*sin(PI*lift)
	var grip=Vector3(.063,-.021,0)
	var hand=actor.reach(here+grip,pickup)
	cup.global_position=actor.to_global(here.lerp(hand-grip,lift))
	if sip>.98:rim_error=mouth.distance_to(actor.to_local(cup.global_position)+cup.basis*Vector3(0,.06,.047))
	for i in steam.size():
		var t=fposmod(clock*.92+i*.111,1.)
		var node=steam[i]
		node.visible=not lassi and clock>1.1 and sip<.21
		node.position=Vector3(.022*sin(t*6.+i),.065+.18*t,.018*cos(t*5.+i))
		node.scale=Vector3(.025,.056,.025)*(.6+t)
		node.material_override.albedo_color=Color(1.,.98,.88,.18*sin(t*PI))
	return clock>=LENGTH
func frame(camera):
	var close=progress_at(1.45,2.83)-progress_at(3.84,4.81)
	camera.global_position=counter.to_global(Vector3(2.15-1.14*close,1.94-.21*close,.79-.46*close))
	camera.fov=49.-11.*close
	camera.look_at(counter.to_global(Vector3(.06,1.36+.2*close,.23+.72*close)),Vector3.UP)
