extends Node3D
const Avatar=preload("res://assets/models/arjan.glb")
var bones:Skeleton3D
var phase=0.
var weight=0.
var run=0.
var elapsed=0.
var joint={}
func _ready():
	var mesh=Avatar.instantiate()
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
	phase+=dt*clampf(speed*4.72,4.,12.6)
	var swing=sin(phase)*weight
	var bob=absf(swing)*(.038+run*.048)
	var breath=sin(elapsed*2.42)
	bones.set_bone_pose_position(joint.Pelvis,Vector3(.018*swing,.932+bob+.004*breath,0.))
	pose("Pelvis",Vector3(0.,-.115*swing,.037*swing))
	pose("Spine",Vector3(-.021-.22*run+.013*breath,.263*swing,-.057*swing))
	pose("Head",Vector3(.036+.16*run,-.115*swing+.09*sin(elapsed*.94)*(1.-weight),.021*swing))
	for side in ["L","R"]:
		var s=1. if side=="R" else -1.
		var lift=maxf(0.,s*cos(phase))*weight
		var knee=.05+lift*(.89+run*.78)+.13*weight
		var hip=s*swing*(.5+run*.32)+knee*.47
		pose(side+"Hip",Vector3(.47*s if air else hip,.02*s,-s*.014))
		pose(side+"Knee",Vector3(-.87 if air else -knee,0.,0.))
		pose(side+"Foot",Vector3(.54*knee-.42*hip,0.,0.))
		pose(side+"Arm",Vector3(-s*swing*(.43+.46*run)-.08-.19*run,0.,s*(.44 if air else .021+.042*run)))
		pose(side+"Elbow",Vector3(.18+.79*run+.11*weight,0.,0.))
