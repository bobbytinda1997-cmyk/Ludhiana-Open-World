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
	phase+=dt*clampf(speed*3.65,3.8,12.2)
	var swing=sin(phase)*weight
	var bob=absf(swing)*(.038+run*.048)
	var breath=sin(elapsed*2.42)
	bones.set_bone_pose_position(joint.Pelvis,Vector3(.018*swing,.932+bob+.004*breath,0.))
	pose("Pelvis",Vector3(0.,-.115*swing,.037*swing))
	pose("Spine",Vector3(-.021-.22*run+.013*breath,.263*swing,-.057*swing))
	pose("Head",Vector3(.036+.16*run,-.115*swing+.09*sin(elapsed*.94)*(1.-weight),.021*swing))
	for side in ["L","R"]:
		var s=1. if side=="R" else -1.
		var lift=maxf(0.,s*cos(phase-.22))*weight
		var knee=.05+lift*(.89+run*.78)+.13*weight
		var hip=s*swing*(.49+run*.31)+knee*.47
		pose(side+"Hip",Vector3(.47*s if air else hip,.02*s,-s*.014))
		pose(side+"Knee",Vector3(-.87 if air else -knee,0.,0.))
		pose(side+"Foot",Vector3(.54*knee-.42*hip,0.,0.))
		pose(side+"Arm",Vector3(-s*swing*(.43+.46*run)-.14-.26*run,0.,s*(.44 if air else .021+.042*run)))
		pose(side+"Elbow",Vector3(.32+.85*run+.11*weight,0.,0.))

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
