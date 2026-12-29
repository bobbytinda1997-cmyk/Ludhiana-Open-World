extends Node3D
const Avatar=preload("res://assets/models/arjan.glb")
var style=0
const PEOPLE=[Avatar,preload("res://assets/models/simran.glb"),preload("res://assets/models/veer.glb")]
var bones:Skeleton3D
var phase=0.
var weight=0.
var run=0.
var elapsed=0.
var joint={}
func _ready():
	var mesh=PEOPLE[style].instantiate()
	add_child(mesh)
	bones=mesh.find_children("*","Skeleton3D",true,false)[0]
	for i in bones.get_bone_count():
		joint[bones.get_bone_name(i)]=i
	assert(joint.has("Pelvis") and joint.has("Head") and joint.has("LArm"))
func pose(bone,angle):
	bones.set_bone_pose_rotation(joint[bone],Quaternion.from_euler(angle))
func step(dt,speed,air=false):
	elapsed+=dt
	weight=move_toward(weight,clampf(speed/.92,0.,1.),dt*6.)
	run=move_toward(run,clampf((speed-2.)/3.4,0.,1.),dt*4.)
	# Alternate planted stance and toe-off. Match planted-foot speed to ground speed.
	var cadence=clampf(speed/.66,1.1,3.3)+run*.68
	phase=fposmod(phase+dt*cadence*.5,1.)
	var sway=sin(phase*TAU)*weight
	var breath=sin(elapsed*2.42)
	var height=.939-.021*weight-.052*weight*pow(cos(phase*TAU),2.)+.025*run+.003*breath
	bones.set_bone_pose_position(joint.Pelvis,Vector3(.023*sway,height,0.))
	pose("Pelvis",Vector3(0.,-.063*cos(TAU*phase)*weight,.024*sway))
	pose("Spine",Vector3(-.022-.18*run+.014*breath,.16*cos(TAU*phase)*weight,-.044*sway))
	pose("Head",Vector3(.032+.15*run,-.11*cos(TAU*phase)*weight+.1*sin(elapsed*.94)*(1.-weight),.02*sway))
	for side in ["L","R"]:
		var s=1. if side=="R" else -1.
		var u=fposmod(phase+(.5 if s<0 else 0.),1.)
		var contact=.5-run*.19
		var amplitude=minf(.415,speed*contact/cadence)
		var t=clampf((u-contact)/(1.-contact),0.,1.)
		var stride=amplitude*(1.-2.*u/contact if u<contact else -cos(t*PI))
		var lift=weight*sin(t*PI)*(.103+.23*run)*(1.3-.62*t)
		var drop=height-.02-.118-lift
		var span=clampf(Vector2(stride,drop).length(),.24,.8019)
		var knee=acos(clampf((span*span-.414*.414-.388*.388)/(2.*.414*.388),-1.,1.))
		var hip=atan2(stride,drop)+atan2(.388*sin(knee),.414+.388*cos(knee))
		pose(side+"Hip",Vector3(.47*s if air else hip,.016*s,-s*.012))
		pose(side+"Knee",Vector3(-.87 if air else -knee,0.,0.))
		pose(side+"Foot",Vector3(knee-hip-.31*sin(t*TAU)*weight,0.,0.))
		var swing=weight*cos(TAU*u-.27)
		pose(side+"Arm",Vector3(-swing*(.34+.47*run)-.14-.28*run,0.,s*(.44 if air else .042+.052*run)))
		pose(side+"Elbow",Vector3(.32+.92*run+.14*weight-.11*swing,0.,0.))
# Reuse the rig while changing fabric colors independently of skin.
func outfit(index):
	var body=find_children("*","MeshInstance3D",true,false)[0]
	var fabric=ShaderMaterial.new()
	fabric.shader=cloth_shader
	fabric.set_shader_parameter("coat",[Color("c28c3a"),Color("2e7f99"),Color("8a3748"),Color("7e5645"),Color("506237")][index%5])
	fabric.set_shader_parameter("wrap",[Color("263047"),Color("ed9a2e"),Color("304993"),Color("9a3128")][index%4])
	body.material_override=fabric
	scale=Vector3(.95+.04*(index%4),.92+.03*(index%5),1.)

static var cloth_shader=make_shader()
static func make_shader():
	var shader=Shader.new()
	shader.code="""
shader_type spatial;
render_mode cull_disabled;
uniform vec3 coat : source_color;
uniform vec3 wrap : source_color;
void vertex(){
 if(VERTEX.y>1.68 && COLOR.r>COLOR.g*3. && COLOR.r>.14) COLOR.rgb=wrap*(.54+COLOR.r);
 else if(VERTEX.y>.89 && VERTEX.y<1.57 && COLOR.b>COLOR.r*1.4) COLOR.rgb=coat*clamp(COLOR.g*12.,.28,1.);
}
void fragment(){ALBEDO=COLOR.rgb;ROUGHNESS=.83;}
"""
	return shader

# Two-bone shoulder/elbow solve, target in the actor's local space.
func reach(target:Vector3,blend:float):
	var shoulder=joint.RArm
	var elbow=joint.RElbow
	var base=bones.get_bone_global_pose(joint.Spine).basis
	var origin=bones.get_bone_global_pose(shoulder).origin
	var upper=bones.get_bone_pose_position(elbow)
	var lower=Vector3(.012,-.34,-.076)
	var diff=target-origin
	var axis=diff.normalized()
	var distance=clampf(diff.length(),.09,upper.length()+lower.length()-.001)
	var along=(upper.length_squared()-lower.length_squared()+distance*distance)/(2.*distance)
	var outward=Vector3(.76,-1.,.25).slide(axis).normalized()
	var link=axis*along+outward*sqrt(maxf(0.,upper.length_squared()-along*along))
	var arm_q=Quaternion(upper.normalized(),(base.inverse()*link).normalized())
	var bend_q=Quaternion(lower.normalized(),(arm_q.inverse()*(base.inverse()*(axis*distance-link))).normalized())
	bones.set_bone_pose_rotation(shoulder,bones.get_bone_pose_rotation(shoulder).slerp(arm_q,blend))
	bones.set_bone_pose_rotation(elbow,bones.get_bone_pose_rotation(elbow).slerp(bend_q,blend))
	return bones.get_bone_global_pose(elbow)*lower
