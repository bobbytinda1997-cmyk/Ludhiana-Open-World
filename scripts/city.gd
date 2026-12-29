extends Node3D
const V = preload("res://scripts/visual.gd")
const CELL: float = 250.0
const LIMIT: float = 3000.0
var tile_limit=12
var world_limit=3000.
var mapped=false
var LOAD_RADIUS: int = 1 if OS.has_feature("web") else 2
const ROAD = Color("373942")
const CURB = Color("918676")
const LINE = Color("d8d0b2")
const GRASS = Color("667b4a")
var asphalt:ShaderMaterial
var loaded: Dictionary = {}
var queue: Array[Vector2i] = []
var last_cell = Vector2i(999,999)
var batches: Dictionary = {}
var building_body: StaticBody3D
var tile: Node3D
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var facade = [Color("d5c3a4"),Color("bfa681"),Color("d3c4a8"),Color("9eafaa"),Color("c19477"),Color("a8a79b"),Color("ae9379"),Color("c5c7b4"),Color("ceb08e"),Color("d5d4c4")]
var roofs = [Color("8f8879"),Color("977756"),Color("777c75"),Color("b2a48e"),Color("ad8a72")]
var shop_colors = [Color("4d6460"),Color("a94e34"),Color("c4a34d"),Color("3a576a"),Color("823b3b"),Color("3b7358")]
var shop_names = ["PUNJAB SWEETS","CYCLE WORKS","DHABA","GENERAL STORE","TEA HOUSE","TEXTILES","FRUIT MARKET","MOBILE REPAIR","LASSI CORNER","BAKERY","MOTOR PARTS","TAILOR"]
var landmarks: Dictionary = {
	"Gill Motors":Vector2(12,26),
	"Clock Tower":Vector2(53,-53),
	"Railway Junction":Vector2(530,-490),
	"Model Town":Vector2(-380,775),
	"Sarabha Nagar":Vector2(-1110,520),
	"PAU Green Campus":Vector2(-1240,-270),
	"Industrial Area":Vector2(1040,395),
	"South City":Vector2(280,1370),
	"Sahnewal Airfield":Vector2(1880,1370),
	"Ferozepur Road":Vector2(-750,0),
	"Ferozepur Flyover":Vector2(-500,0),
	"Roadside Fuel Plaza":Vector2(250,-250),
	"Punjab Farmland":Vector2(-2300,-1750)
}

func start(at: Vector3) -> void:
	make_crown()
	init_lighting()
	asphalt=ShaderMaterial.new()
	asphalt.shader=Shader.new()
	asphalt.shader.code="""
shader_type spatial;
uniform sampler2D road_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 pos;
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float grain(vec2 p){vec3 v=fract(p.xyx*.1031); v+=dot(v,v.yzx+33.33);return fract((v.x+v.y)*v.z);}
void fragment(){
 vec2 p=pos.xz;
 float fade=1.-smoothstep(7.,45.,distance(CAMERA_POSITION_WORLD,pos));
 float grit=(grain(floor(p*26.))-.5)*.033*fade;
 float patch=(grain(floor(p*.27))-.5)*.006;
 vec2 edge=abs(mod(p+vec2(125.),250.)-125.);
 float track=abs(mod(min(edge.x,edge.y)+.9,3.6)-1.8);
 vec3 worn=texture(road_tex,p*.129).rgb;
 vec3 stone=texture(road_tex,p.yx*.32).rgb;
 ALBEDO=(worn*.69+stone*.31)*vec3(.60,.62,.69)*(1.-.2*(1.-smoothstep(.07,.46,track)))+grit*.17;
 ROUGHNESS=.94;
}
"""
	asphalt.set_shader_parameter("road_tex",load("res://assets/surfaces/asphalt_02.jpg"))
	var ground = StaticBody3D.new(); ground.name="Terrain"; add_child(ground)
	# Each tile supplies its own ground to avoid giant triangles covering the asphalt.
	V.collision_box(ground,Vector3(0,-.285,0),Vector3(world_limit*2.+250.,.64,world_limit*2.+250.))
	request_chunks(at)
	# All immediate tiles first; other districts stream as the player travels.
	for i in range(mini(9,queue.size())): _generate(queue.pop_front())

func get_cell(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x/CELL),roundi(p.z/CELL))

func district(cell: Vector2i) -> String:
	var x=cell.x; var z=cell.y
	if x>=7 and x<=9 and z>=4 and z<=6: return "Sahnewal Airfield"
	if abs(x)>8 or abs(z)>8: return "Punjab Farmland"
	if x>=3 and x<=7 and z>=-1 and z<=4: return "Industrial Area"
	if x>=-6 and x<=-3 and z>=-3 and z<=0: return "PAU Green Campus"
	if x>=-6 and x<=-3 and z>=1 and z<=4: return "Sarabha Nagar"
	if z>=5 and abs(x)<7: return "South City"
	if z>=2 and x>=-2 and x<=2: return "Model Town"
	if x>=1 and x<=3 and z<=-1 and z>=-3: return "Railway Junction"
	if z==0 and x<0: return "Ferozepur Road"
	if abs(x)<=2 and abs(z)<=2: return "Old Ludhiana"
	return "New Ludhiana"

func road_width(index: int) -> float:
	return 31.0 if index%4==0 else 19.5

func request_chunks(p: Vector3) -> void:
	var center=get_cell(p)
	if center==last_cell: return
	last_cell=center
	queue.clear()
	for old in loaded.keys():
		if maxi(abs(old.x-center.x),abs(old.y-center.y))>LOAD_RADIUS+1:
			loaded[old].queue_free(); loaded.erase(old)
	for radius in range(LOAD_RADIUS+1):
		for i in range(-radius,radius+1):
			for j in range(-radius,radius+1):
				if maxi(abs(i),abs(j))!=radius: continue
				var c=center+Vector2i(i,j)
				if abs(c.x)>tile_limit or abs(c.y)>tile_limit or loaded.has(c): continue
				queue.append(c)

func stream_update(p: Vector3) -> void:
	request_chunks(p)
	if not queue.is_empty(): _generate(queue.pop_front())

func b(pos: Vector3, size: Vector3, col: Color, angle: float=0.0, mesh_type: String="box") -> void:
	var key=mesh_type+str(col)
	if not batches.has(key): batches[key]={"color":col,"mesh":mesh_type,"transforms":[]}
	var basis=Basis(Vector3.UP,angle).scaled(size)
	# Scale in local coordinates so orientation does not distort long boxes.
	basis=Basis(Vector3.UP,angle)*Basis.from_scale(size)
	batches[key]["transforms"].append(Transform3D(basis,pos))

func solid(pos: Vector3, size: Vector3) -> void:
	V.collision_box(building_body,pos,size)

func flush() -> void:
	for item in batches.values():
		var mesh: Mesh = V.box_mesh
		if item.mesh=="sphere": mesh=crown if item.color in [Color("446944"),Color("567a44"),Color("375c36"),Color("507639")] else V.sphere_mesh
		elif item.mesh=="cylinder": mesh=V.cyl_mesh
		var mm=MultiMesh.new(); mm.transform_format=MultiMesh.TRANSFORM_3D; mm.mesh=mesh
		mm.instance_count=item.transforms.size()
		for i in range(mm.instance_count): mm.set_instance_transform(i,item.transforms[i])
		var inst=MultiMeshInstance3D.new(); inst.multimesh=mm; inst.material_override=finish(item.color)
		tile.add_child(inst)
	batches.clear()

func tree(pos: Vector3, size: float=1.0) -> void:
	b(pos+Vector3(0,1.6*size,0),Vector3(.34,1.72,.34)*size,Color("77634d"),0.,"cylinder")
	b(pos+Vector3(0,3.6*size,0),Vector3(4.2,3.9,4.2)*size,Color("446944"),0.,"sphere")
	b(pos+Vector3(.8*size,3.2*size,.25*size),Vector3(2.2,2.2,2.1)*size,Color("567a44"),0.,"sphere")

func lamp(pos: Vector3, side: float, axis: bool) -> void:
	b(pos+Vector3(0,3.2,0),Vector3(.16,6.4,.16),Color("6e7774"))
	if axis:
		b(pos+Vector3(side*.8,6.3,0),Vector3(1.6,.12,.15),Color("6e7774"))
		b(pos+Vector3(side*1.5,6.24,0),Vector3(.49,.16,.28),Color("eee6c9"))
	else:
		b(pos+Vector3(0,6.3,side*.8),Vector3(.15,.12,1.6),Color("6e7774"))
		b(pos+Vector3(0,6.24,side*1.5),Vector3(.28,.16,.49),Color("eee6c9"))

func build_roads(cell: Vector2i) -> void:
	var wx=road_width(cell.x); var wz=road_width(cell.y)
	b(Vector3(0,-.015,0),Vector3(wx,.10,CELL),ROAD)
	b(Vector3(0,-.014,0),Vector3(CELL,.102,wz),ROAD)
	for s in [-1,1]:
		for k in [-1,1]:
			var z=k*(CELL*.25+wz*.25)
			var x=k*(CELL*.25+wx*.25)
			b(Vector3(s*(wx/2.+2.15),.06,z),Vector3(4.3,.18,(CELL-wz)/2.),CURB)
			b(Vector3(x,.06,s*(wz/2.+2.15)),Vector3((CELL-wx)/2.,.18,4.3),CURB)
			b(Vector3(s*(wx/2.-.35),.052,z),Vector3(.14,.02,(CELL-wz)/2.),LINE)
			b(Vector3(x,.053,s*(wz/2.-.35)),Vector3((CELL-wx)/2.,.02,.14),LINE)
		for v in range(19,122,10):
			b(Vector3(0,.055,s*v),Vector3(.16,.025,4.3),Color("dbb961"))
			b(Vector3(s*v,.055,0),Vector3(4.3,.025,.16),Color("dbb961"))
		if wx>25.:
			for k in [-1,1]:
				for v in range(22,123,13): b(Vector3(wx*.25*k,.06,s*v),Vector3(.12,.026,5.0),LINE)
		if wz>25.:
			for k in [-1,1]:
				for v in range(22,123,13): b(Vector3(s*v,.06,wz*.25*k),Vector3(5.0,.026,.12),LINE)
		# Zebra crossings on all four approaches.
		for a in range(-4,5):
			b(Vector3(a*wx/10.,.062,s*(wz/2.+3.0)),Vector3(.55,.027,2.7),LINE)
			b(Vector3(s*(wx/2.+3.0),.063,a*wz/10.),Vector3(2.7,.027,.55),LINE)
		for v in [-102.,-56.,56.,102.]:
			lamp(Vector3(s*(wx/2.+3.6),.16,v),-s,true)
			lamp(Vector3(v,.16,s*(wz/2.+3.6)),-s,false)

func building(pos: Vector3, w: float, d: float, h: float, market: bool, front: int, big: bool=false) -> void:
	var col: Color=facade[rng.randi_range(0,facade.size()-1)]
	var roof: Color=roofs[rng.randi_range(0,roofs.size()-1)]
	var dark=col.darkened(.19); var trim=col.lightened(.22); var base=Color("766b59")
	b(pos+Vector3(0,h/2.,0),Vector3(w,h,d),col); solid(pos+Vector3(0,h/2.,0),Vector3(w,h,d))
	b(pos+Vector3(0,h+.2,0),Vector3(w+.8,.43,d+.8),roof)
	b(pos+Vector3(0,.35,0),Vector3(w+.15,.6,d+.15),dark)
	# Rooftop parapet and water tank.
	for s in [-1,1]:
		b(pos+Vector3(s*(w/2.-.08),h+.62,0),Vector3(.28,.55,d),trim)
		b(pos+Vector3(0,h+.62,s*(d/2.-.08)),Vector3(w,.55,.28),trim)
	if rng.randf()<.46:
		b(pos+Vector3(-w*.28,h+1.1,d*.24),Vector3(2.2,1.35,2.2),Color("293a39"),0.,"cylinder")
	var floors=maxi(1,int(h/3.35))
	var win=Color("466167")
	for f in range(floors):
		var y=1.85+f*3.28
		if y+0.5>h: continue
		if f>0:
			b(pos+Vector3(0,y-1.2,-d*.502),Vector3(w+.1,.16,.24),trim)
			b(pos+Vector3(0,y-1.2,d*.502),Vector3(w+.1,.16,.24),trim)
		for side in [-1,1]:
			for wi in range(maxi(2,int(w/5.))):
				var off=lerpf(-w*.39,w*.39,float(wi)/maxf(1.,float(int(w/5.)-1)))
				if f==0 and market: continue
				b(pos+Vector3(off,y,side*(d/2.+.022)),Vector3(1.65,1.45,.045),trim)
				b(pos+Vector3(off,y,side*(d/2.+.055)),Vector3(1.38,1.18,.065),lit_pane if (wi*7+f*5+int(w))%5<2 else win)
				if f>0 and rng.randf()<.35: b(pos+Vector3(off,y-.85,side*(d/2.+.24)),Vector3(1.88,.15,.51),dark)
			# Side facade rows.
			for wi in range(maxi(2,int(d/7.))):
				var off=lerpf(-d*.37,d*.37,float(wi)/maxf(1.,float(maxi(2,int(d/7.))-1)))
				b(pos+Vector3(side*(w/2.+.045),y,off),Vector3(.065,1.25,1.42),lit_pane if (wi+f*2+int(d))%5<2 else win)
		if f>0 and f<5 and w>12.:
			for side in [-1,1]:
				var edge=side*w*.5
				var center=d*.18*(1 if f%2 else -1)
				b(pos+Vector3(edge+side*.7,y-1.14,center),Vector3(1.5,.21,5.8),trim)
				b(pos+Vector3(edge+side*1.39,y-.66,center),Vector3(.12,.86,5.8),dark)
				b(pos+Vector3(edge+side*1.39,y-.16,center),Vector3(.15,.1,5.82),roof)
				for k in [-1,1]:
					b(pos+Vector3(edge+side*.7,y-.67,center+k*2.83),Vector3(1.4,.9,.14),trim)
				b(pos+Vector3(edge+side*.22,y-.55,-center),Vector3(.47,.73,1.17),Color("dad7ce"))
				b(pos+Vector3(edge+side*.47,y-.55,-center),Vector3(.05,.56,.84),Color("525d61"))
	if market:
		for s in [-1,1]:
			if (s<0 and front!=0) or (s>0 and front!=1): continue
			var z=s*(d/2.+.06)
			var shop: Color=shop_colors[rng.randi_range(0,shop_colors.size()-1)]
			b(pos+Vector3(0,1.2,z),Vector3(w*.8,2.4,.08),Color("353f3d"))
			for i in [-1,0,1]: b(pos+Vector3(i*w*.23,1.05,z+s*.045),Vector3(w*.18,1.85,.055),Color("655e51"))
			b(pos+Vector3(0,2.95,z+s*.51),Vector3(w+.2,.64,1.15),shop)
			b(pos+Vector3(0,3.04,z+s*1.09),Vector3(w*.84,.43,.06),shop.darkened(.08))
			if big: V.sign(tile,shop_names[rng.randi_range(0,shop_names.size()-1)],pos+Vector3(0,3.04,z+s*1.13),0.0 if s==1 else PI,.42)
	else:
		b(pos+Vector3(0,1.,d/2.+.05),Vector3(1.85,2.,.09),base)

func warehouse(pos: Vector3,w: float,d: float) -> void:
	var h=rng.randf_range(6.5,10.5)
	b(pos+Vector3(0,h/2.,0),Vector3(w,h,d),Color("aaa89b")); solid(pos+Vector3(0,h/2.,0),Vector3(w,h,d))
	b(pos+Vector3(0,h+.25,0),Vector3(w+1.,.5,d+1.),Color("626e6c"))
	for s in [-1,1]:
		for i in range(5): b(pos+Vector3(s*(w/2.+.045),h*.68,-d*.38+i*d*.19),Vector3(.09,1.35,3.2),Color("506266"))
	for i in [-1,1]: b(pos+Vector3(i*w*.24,2.1,d/2.+.05),Vector3(w*.32,4.2,.1),Color("5c6662"))
	b(pos+Vector3(0,4.9,d/2.+.1),Vector3(w*.76,.7,.12),Color("586d64"))
	V.sign(tile,"PUNJAB INDUSTRIES",pos+Vector3(0,4.9,d/2.+.19),0.,.45)
	if rng.randf()<.65:
		b(pos+Vector3(w*.3,h+4.0,-d*.32),Vector3(1.6,8.,1.6),Color("767d76"),0.,"cylinder")
		b(pos+Vector3(w*.3,h+7.8,-d*.32),Vector3(1.85,.5,1.85),Color("bf8c71"),0.,"cylinder")

func field(pos: Vector3,w: float,d: float) -> void:
	var col=Color("728747") if rng.randf()<.5 else Color("a9a25d")
	b(pos+Vector3(0,.017,0),Vector3(w,.09,d),col)
	for i in range(12): b(pos+Vector3(-w*.44+i*w*.08,.08,0),Vector3(w*.045,.1,d*.92),col.darkened(.13))
	for s in [-1,1]:
		if rng.randf()<.7: tree(pos+Vector3(s*w*.44,0,d*.44),rng.randf_range(.8,1.25))

func clock_tower(pos: Vector3) -> void:
	b(pos+Vector3(0,.02,0),Vector3(65,.15,62),Color("a4a292"))
	for s in [-1,1]:
		for t in [-1,1]:
			tree(pos+Vector3(s*25.,0,t*22.),1.6)
			b(pos+Vector3(s*20,0.4,t*12),Vector3(5,.62,1.3),Color("8a7664"))
	var sandstone=Color("c9a171"); var pale=Color("e0c59a"); var bronze=Color("795b3e")
	b(pos+Vector3(0,.8,0),Vector3(16,1.6,16),bronze); solid(pos+Vector3(0,.8,0),Vector3(16,1.6,16))
	b(pos+Vector3(0,8.8,0),Vector3(9.9,15,9.9),sandstone); solid(pos+Vector3(0,8.8,0),Vector3(9.9,15,9.9))
	for s in [-1,1]:
		for t in [-1,1]: b(pos+Vector3(s*4.62,8.9,t*4.62),Vector3(.74,14.8,.74),pale)
	for s in [-1,1]:
		for k in [-1,0,1]:
			for y in [4.1,9.7,14.1]:
				b(pos+Vector3(k*2.53,y,s*4.99),Vector3(1.22,2.25,.14),bronze)
				b(pos+Vector3(k*2.53,y,s*5.08),Vector3(.94,1.98,.09),Color("21333b"))
				b(pos+Vector3(k*2.53,y,s*5.15),Vector3(.09,1.98,.09),pale)
				b(pos+Vector3(k*2.53,y-1.16,s*5.12),Vector3(1.63,.20,.59),pale)
				b(pos+Vector3(s*4.99,y,k*2.53),Vector3(.14,2.25,1.22),Color("273140"))
	for i in [7.,12.,16.3,20.]: b(pos+Vector3(0,i,0),Vector3(10.7,.5,10.7),pale)
	b(pos+Vector3(0,18.05,0),Vector3(10.1,3.6,10.1),sandstone)
	for a in range(4):
		var rot=a*PI/2; var dir=Vector3(sin(rot),0,cos(rot)); var cp=pos+Vector3(0,18.25,0)+dir*5.11
		var ring=V.cylinder(tile,cp,Vector3(3.42,.18,3.42),bronze); ring.rotation=Vector3(PI/2,rot,0)
		var disk=V.cylinder(tile,cp+dir*.13,Vector3(3.0,.12,3.0),Color("f3ead1")); disk.rotation=Vector3(PI/2,rot,0)
		V.sign(tile,"XII\n       \nVI",cp+dir*.24,rot,.38,Color("322d27"))
		var hands=Node3D.new(); tile.add_child(hands); hands.position=cp+dir*.25; hands.rotation.y=rot
		V.box(hands,Vector3(0,.42,0),Vector3(.10,.86,.08),Color("342d26")); V.box(hands,Vector3(.36,0,0),Vector3(.72,.10,.08),Color("342d26"))
	b(pos+Vector3(0,21.,0),Vector3(8.6,1.4,8.6),bronze)
	b(pos+Vector3(0,22.4,0),Vector3(6.4,1.4,6.4),sandstone)
	b(pos+Vector3(0,23.7,0),Vector3(4.5,1.2,4.5),pale)
	b(pos+Vector3(0,25.,0),Vector3(5.6,5.8,5.6),Color("a0452c"),0.,"sphere")
	b(pos+Vector3(0,28.6,0),Vector3(.15,1.7,.15),bronze)
	b(pos+Vector3(0,28.25,0),Vector3(.87,.87,.87),Color("d6a047"),0.,"sphere")
	V.sign(tile,"CLOCK TOWER",pos+Vector3(0,3,5.08),0.,.61)

func make_station(pos: Vector3) -> void:
	b(pos+Vector3(0,.025,0),Vector3(93,.12,80),Color("8d8b7e"))
	b(pos+Vector3(0,5,0),Vector3(66,10,23),Color("d7bb95")); solid(pos+Vector3(0,5,0),Vector3(66,10,23))
	b(pos+Vector3(0,10.3,0),Vector3(68,.6,25),Color("8c6b51"))
	for i in range(9):
		b(pos+Vector3(-27+i*6.75,5,11.65),Vector3(2.75,5.2,.17),Color("526362"))
		b(pos+Vector3(-27+i*6.75,3.0,15.2),Vector3(.6,6.,.6),Color("b7a487"))
	b(pos+Vector3(0,6.1,15.2),Vector3(66,.5,7.4),Color("6d817d"))
	V.sign(tile,"LUDHIANA JUNCTION",pos+Vector3(0,8.3,11.76),0.,1.12)
	for z in [-28.,-35.]:
		for x in [-1.,1.]: b(pos+Vector3(0,.14,z+x*.8),Vector3(92,.12,.12),Color("4b4e4b"))
		for x in range(-44,45,4): b(pos+Vector3(x,.06,z),Vector3(.2,.08,2.2),Color("63594b"))

func airport(pos: Vector3) -> void:
	b(pos+Vector3(0,.025,0),Vector3(238,.1,238),Color("8d9673"))
	b(pos+Vector3(53,.08,0),Vector3(27,.1,245),Color("535b5b"))
	for z in range(-114,114,20): b(pos+Vector3(53,.143,z),Vector3(.36,.025,10.),LINE)
	b(pos+Vector3(-56,4.2,0),Vector3(61,8.4,35),Color("b6bfb8")); solid(pos+Vector3(-56,4.2,0),Vector3(61,8.4,35))
	b(pos+Vector3(-56,8.5,0),Vector3(64,.5,37),Color("6f8181"))
	b(pos+Vector3(-56,4.1,17.6),Vector3(56,3.2,.17),Color("3a6268"))
	V.sign(tile,"SAHNEWAL AIRFIELD",pos+Vector3(-56,6.6,17.73),0.,.85)


func _bridge_piece(pos: Vector3, dimensions: Vector3, angle: float, color: Color) -> void:
	var mesh=V.box(tile,pos,dimensions,color)
	mesh.rotation.z=angle
	var col=V.collision_box(building_body,pos,dimensions)
	col.rotation.z=angle

func flyover() -> void:
	# The deck and sloped approaches are solid driveable geometry, not decoration.
	var deck_height=5.4
	_bridge_piece(Vector3(0,deck_height,0),Vector3(74.,.48,11.4),0.,ROAD)
	for s in [-1,1]:
		var run=76.; var rise=deck_height+.30; var length2=sqrt(run*run+rise*rise)
		var tilt=-s*atan2(rise,run)
		var middle=Vector3(s*(37.+run*.5),(deck_height-.30)*.5,0)
		_bridge_piece(middle,Vector3(length2,.48,11.4),tilt,ROAD)
		for side in [-1,1]:
			_bridge_piece(middle+Vector3(0,.55,side*5.6),Vector3(length2,.6,.24),tilt,Color("a4a99c"))
		var road_mark=V.box(tile,middle+Vector3(0,.25,0),Vector3(length2,.025,.14),Color("d9bd75")); road_mark.rotation.z=tilt
		for q in [17.,49.]:
			b(Vector3(s*q,2.4,0),Vector3(1.9,4.8,2.8),Color("a6a89b"))
	for side in [-1,1]: _bridge_piece(Vector3(0,deck_height+.55,side*5.6),Vector3(74.,.6,.24),0.,Color("a4a99c"))
	b(Vector3(0,deck_height+.25,0),Vector3(74.,.025,.14),Color("d9bd75"))

func fuel_plaza(pos: Vector3) -> void:
	# An open gas station canopy and parking apron are walkable and drivable.
	b(pos+Vector3(0,.02,0),Vector3(95,.12,86),Color("a8a99d"))
	b(pos+Vector3(0,5.0,0),Vector3(43,.6,24),Color("e0c3a3"))
	b(pos+Vector3(0,5.4,0),Vector3(44,.27,25),Color("a55536"))
	for s in [-1,1]:
		for t in [-1,1]:
			var q=pos+Vector3(s*17.,2.5,t*8.8)
			b(q,Vector3(.65,5.,.65),Color("c3b9a5")); solid(q,Vector3(.65,5.,.65))
		for x in [-8.,8.]:
			var q=pos+Vector3(x,0.98,s*5.)
			b(q,Vector3(.85,1.9,.63),Color("35685f")); solid(q,Vector3(.85,1.9,.63)); b(q+Vector3(0,.30,.34),Vector3(.58,.47,.08),Color("ded9bc"))
	V.sign(tile,"PUNJAB FUEL",pos+Vector3(0,5.10,12.15),0.,.62,Color("492f28"))
	building(pos+Vector3(0,0,-25.),36,15,4.7,true,1,true)
	for x in range(-36,37,6): b(pos+Vector3(x,.095,32),Vector3(.12,.025,10),LINE)

func _generate(cell: Vector2i) -> void:
	if loaded.has(cell): return
	rng.seed=abs(cell.x*73856093+cell.y*19349663+389184)
	tile=Node3D.new(); tile.name="District_%d_%d"%[cell.x,cell.y]; tile.position=Vector3(cell.x*CELL,0,cell.y*CELL); add_child(tile)
	loaded[cell]=tile; batches.clear()
	building_body=StaticBody3D.new(); building_body.name="BuildingsCollision"; tile.add_child(building_body)
	var district_name=district(cell)
	var wx=road_width(cell.x); var wz=road_width(cell.y)
	var far=district_name=="Punjab Farmland"
	if district_name=="Sahnewal Airfield":
		if cell==Vector2i(8,5):
			b(Vector3(0,-.12,0),Vector3(CELL,.15,CELL),GRASS)
			airport(Vector3.ZERO)
		else: field(Vector3.ZERO,236,236); build_roads(cell)
		flush(); return
	b(Vector3(0,-.116,0),Vector3(CELL,.13,CELL),Color("9c9a82") if not far else Color("87905d"))
	build_roads(cell)
	if controlled(cell): junction(wx,wz)
	if cell==Vector2i(-2,0): flyover()
	if cell==Vector2i.ZERO:
		for side in [-1,1]:
			b(Vector3(12+side*2.4,.067,26),Vector3(.16,.035,7.),Color("28efca"))
			b(Vector3(12,.067,26+side*3.5),Vector3(4.95,.035,.16),Color("28efca"))
		b(Vector3(16.5,1.5,26),Vector3(.14,3.,.14),Color("20242a"))
		b(Vector3(16.5,2.72,26),Vector3(2.5,.75,.18),Color("08685e"))
		V.sign(tile,"PAINT  /  G",Vector3(16.5,2.72,26.11),0.,.33)
	if abs(cell.x)<=1 and cell.y==0: street_life()
	for sx in [-1,1]:
		for sz in [-1,1]:
			var center=Vector3(sx*(CELL/4.+wx/4.+2.0),0,sz*(CELL/4.+wz/4.+2.0))
			var bw=(CELL-wx)/2.-9; var bd=(CELL-wz)/2.-9
			if cell==Vector2i(0,0) and sx==1 and sz==-1:
				clock_tower(Vector3(53,0,-53)); continue
			if cell==Vector2i(1,-1) and sx==1 and sz==1:
				fuel_plaza(center); continue
			if cell==Vector2i(2,-2) and sx==1 and sz==1:
				make_station(center); continue
			if far:
				field(center,bw-2.,bd-2.)
				if rng.randf()<.12: building(center+Vector3(-28,0,-22),17,14,4.2,false,0)
				continue
			if district_name=="Industrial Area":
				b(center+Vector3(0,.01,0),Vector3(bw,.06,bd),Color("a8a69a"))
				for dx in [-1,1]: warehouse(center+Vector3(dx*bw*.25,0,0),bw*.43,bd*.72)
				continue
			if district_name=="PAU Green Campus":
				b(center+Vector3(0,.016,0),Vector3(bw,.08,bd),GRASS)
				for i in range(12): tree(center+Vector3(rng.randf_range(-bw*.45,bw*.45),0,rng.randf_range(-bd*.45,bd*.45)),rng.randf_range(.8,1.7))
				if rng.randf()<.6: building(center,bw*.48,bd*.36,7.8,false,0)
				continue
			var residential=(district_name in ["Model Town","Sarabha Nagar","South City"])
			b(center+Vector3(0,-.02,0),Vector3(bw,.05,bd),Color("8d9874") if residential else Color("adab9b"))
			var count=2 if residential else 3
			for a in range(count):
				for k in range(count):
					var lot=Vector3(center.x-bw/2.+(a+.5)*bw/count,0,center.z-bd/2.+(k+.5)*bd/count)
					var w=bw/count*rng.randf_range(.64,.89); var d=bd/count*rng.randf_range(.56,.86)
					var h=rng.randf_range(5.,12.8) if residential else rng.randf_range(7.5,21.0)
					if not residential and rng.randf()<.12: h=rng.randf_range(23.,33.)
					var market=not residential and (k==0 if sz==1 else k==count-1)
					building(lot,w,d,h,market,0 if sz==1 else 1,market and a==1)
					if residential or rng.randf()<.2: tree(lot+Vector3(-w*.55,0,d*.5),rng.randf_range(.7,1.3))
			# Roadside foliage and a district wayfinding board.
			for i in range(3): tree(Vector3(center.x+(i-1)*bw*.34,0,sz*(wz/2.+5.8)),rng.randf_range(.75,1.10))
	if cell.x%3==0 and cell.y%3==0:
		var pos=Vector3(wx/2.+3.25,0,-wz/2.-15.)
		b(pos+Vector3(0,1.65,0),Vector3(.12,3.3,.12),Color("68716f"))
		b(pos+Vector3(0,3.1,0),Vector3(6.2,1.0,.18),Color("325e55"))
		V.sign(tile,district_name.to_upper(),pos+Vector3(0,3.1,.12),0.,.37)
	flush()

func street_life():
	for s in [-1,1]:
		for z in range(-120,121,3):
			if abs(z)<19: continue
			b(Vector3(s*15.65,.163,z),Vector3(.32,.27,3.),Color("ecb733") if z%2==0 else Color("292b2b"))
		for z in [-109,-68,-27,24,65,106]:
			var x=19.25*s
			b(Vector3(x,4,z),Vector3(.23,8,.23),Color("645746"))
			b(Vector3(x,7.54,z),Vector3(2.5,.15,.15),Color("483d35"))
			for dx in [-.93,.0,.93]:
				b(Vector3(x+dx,7.72,z),Vector3(.16,.36,.16),Color("292a2a"))
				if z==106 or z==-27: continue
				for i in 6:
					var wire=V.box(tile,Vector3(x+dx,7.86-.95*sin(PI*(i+.5)/6.),z+41.*(i+.5)/6.),Vector3(.041,.041,6.89),Color("282325"))
					wire.rotation.x=.073*cos(PI*(i+.5)/6.)
		for z in [29,53,-36,-76,89]:
			var p=Vector3(s*21.8,0,z)
			tree(p,1.53)
			for i in 7:
				b(p+Vector3(2.*cos(i*2.4),5.3+sin(i*1.67),2.*sin(i*2.4)),Vector3(3.35,3.,3.5),Color("507639") if i%2 else Color("375c36"),0.,"sphere")
		for z in [26,46,67,-29,-51,-73]:
			var p=Vector3(23.*s,0,z)
			var c=shop_colors[(abs(z)+s+1)%6]
			b(p+Vector3(0,1.64,0),Vector3(3.2,3.28,7.7),Color("c8a17e"))
			solid(p+Vector3(0,1.64,0),Vector3(3.2,3.28,7.7))
			b(p+Vector3(-s*1.62,1.26,0),Vector3(.11,2.52,6.94),Color("252c2b"))
			for j in [-1,0,1]:
				b(p+Vector3(-s*1.96,1.96,j*2.14),Vector3(.17,1.05,1.85),Color("483a2c"))
				b(p+Vector3(-s*2.07,1.99,j*2.14),Vector3(.12,.045,1.85),Color("c2a16b"))
				for k in 6:
					b(p+Vector3(-s*2.09,2.14,j*2.14-.73+k*.29),Vector3(.12,.277,.185),shop_colors[k])
			b(p+Vector3(-s*1.72,.64,0),Vector3(.71,1.15,6.67),Color("865032"))
			b(p+Vector3(-s*1.75,3.12,0),Vector3(.37,.92,7.94),c)
			V.sign(tile,["GILL MOTORS","AMRIT CHAI","PUNJAB DA DHABA","LASSI HOUSE","SINGH CYCLES","JAGRAON SWEETS"][[26,46,67,-29,-51,-73].find(z)],p+Vector3(-s*1.96,3.12,0),-s*PI/2,.57)
			for i in 16:
				b(p+Vector3(-s*2.17,2.49,-3.75+i*.5),Vector3(1.64,.112,.5),c if i%2 else Color("f7e3bd"))
				b(p+Vector3(-s*2.93,2.37,-3.75+i*.5),Vector3(.12,.24,.5),c if i%2 else Color("fff0d0"))
				b(p+Vector3(-s*1.95,1.37,-3.+i*.4),Vector3(.18,.18,.18),Color("e4a935") if i%3 else Color("c74322"),0.,"cylinder")

var finishes={}
func finish(col:Color):
	if col==ROAD:return asphalt
	if col==lit_pane:return window_material
	if col==Color("eee6c9"):return bulb_material
	if col in lens_colors:return lenses[lens_colors.find(col)]
	if finishes.has(col):return finishes[col]
	var tex=""
	var scale_uv=.23
	var tint=col
	if col==CURB or col==Color("a4a292"):
		tex="pavement_02"
		scale_uv=.37
		tint=Color("a4a3a6")
	elif col in [facade[4],facade[6],Color("c9a171"),Color("aaa89b")]:
		tex="red_brick"
		tint=Color("d29c78") if col==Color("c9a171") else Color("ad968c")
		scale_uv=.29
	elif col in facade or col in [Color("c8a17e"),Color("e0c59a"),Color("a8a69a"),Color("adab9b")]:
		tex="plastered_wall_02"
		scale_uv=.18
	elif col==Color("466167"):
		var glass=V.mat(Color("253848"),.21)
		glass.metallic=.42
		return glass
	elif col in [Color("446944"),Color("567a44"),Color("375c36"),Color("507639")]:
		return leaves
	else: return V.mat(col)
	var m=StandardMaterial3D.new()
	m.albedo_texture=load("res://assets/surfaces/"+tex+".jpg")
	m.albedo_color=tint
	m.uv1_triplanar=true
	m.uv1_world_triplanar=true
	m.uv1_scale=Vector3.ONE*scale_uv
	m.roughness=.91
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	finishes[col]=m
	return m

var crown:ArrayMesh
var leaves:StandardMaterial3D
func make_crown():
	var g=RandomNumberGenerator.new()
	g.seed=812
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 164:
		var az=g.randf()*TAU
		var y=g.randf_range(-1.,1.)
		var normal=Vector3(cos(az)*sqrt(1.-y*y),y,sin(az)*sqrt(1.-y*y))
		var center=normal*g.randf_range(.24,.52)
		var axis=normal.cross(Vector3.UP).normalized()
		var down=normal.cross(axis)
		var size=g.randf_range(.052,.12)
		var shade=Color("1c3822").lerp(Color("86a13f"),clampf(.4+.41*y+g.randf_range(-.28,.3),0.,1.))
		for j in 3:
			var p=center+axis*size*(j-1.)*.42
			var v=axis.rotated(normal,j*1.8)*size*.36
			var u=down.rotated(normal,j*1.8)*size
			for point in [p-v,p+u,p+v,p-v,p+v,p-u+normal*size*.34]:
				st.set_normal((normal+Vector3.UP*.65).normalized())
				st.set_color(shade)
				st.add_vertex(point)
	crown=st.commit()
	leaves=StandardMaterial3D.new()
	leaves.vertex_color_use_as_albedo=true
	leaves.cull_mode=BaseMaterial3D.CULL_DISABLED
	leaves.roughness=1.

# Two coordinated approaches, with an all-red interval for cross traffic.
const lit_pane=Color("465969")
var window_material=StandardMaterial3D.new()
var bulb_material=StandardMaterial3D.new()
var lens_colors=[Color("ed1819"),Color("ffaf13"),Color("1ded76"),Color("ec1819"),Color("feaf13"),Color("1ced76")]
var lenses=[]
var lamp_pool=[]
var cycle=0.
var night=false
var last_lamps=Vector3(0,500,0)
func controlled(cell):
	return cell!=Vector2i(-2,0) and district(cell) not in ["Sahnewal Airfield","Punjab Farmland"]

func init_lighting():
	window_material.albedo_color=Color("253848")
	window_material.roughness=.23
	window_material.metallic=.29
	window_material.emission=Color("ffd291")
	bulb_material.albedo_color=Color("eee6c9")
	bulb_material.emission=Color("ffe7ad")
	for tint in lens_colors:
		var lens=StandardMaterial3D.new()
		lens.emission=tint
		lens.albedo_color=tint.darkened(.79)
		lens.emission_energy_multiplier=2.4
		lenses.append(lens)
	for i in 5:
		var pool=OmniLight3D.new()
		add_child(pool)
		pool.light_color=Color("ffcc88")
		pool.omni_range=16.
		pool.light_energy=3.8
		pool.visible=false
		lamp_pool.append(pool)

func junction(wx,wz):
	for axis in 2:
		for side in [-1,1]:
			var p=Vector3(-side*(wx*.5+1.1),0,-side*(wz*.5+4.8)) if axis==0 else Vector3(-side*(wx*.5+4.8),0,side*(wz*.5+1.1))
			var outward=Vector3(0,0,-side) if axis==0 else Vector3(-side,0,0)
			b(p+Vector3.UP*2.4,Vector3(.16,4.8,.16),Color("28292a"))
			b(p+Vector3.UP*4.35,Vector3(.66,1.85,.66),Color("20242a"))
			for j in 3:
				b(p+Vector3.UP*(4.94-.56*j)+outward*.34,Vector3.ONE*.42,lens_colors[axis*3+j],0.,"sphere")

func phase(axis):
	var clock=fposmod(cycle+axis*14.,28.)
	return 2 if clock<10. else (1 if clock<12. else 0)

func street_tick(dt,focus,hour):
	cycle=fposmod(cycle+dt,28.)
	for i in 6:
		var on=i%3==phase(int(i/3.))
		if lenses[i].emission_enabled!=on:lenses[i].emission_enabled=on
	var dark=hour>=18. or hour<6.5
	if dark==night and (not dark or last_lamps.distance_to(focus)<8.):return
	last_lamps=focus
	night=dark
	window_material.emission_enabled=night
	bulb_material.emission_enabled=night
	for lamp_node in lamp_pool:lamp_node.visible=night
	if not night:return
	var c=get_cell(focus)
	var sites=[]
	for offset in [-1,0,1]:
		for s in [-1,1]:
			for v in [-102.,-56.,56.,102.]:
				sites.append(Vector3(c.x*250+s*(road_width(c.x)*.5+2.1),6.,(c.y+offset)*250+v))
				sites.append(Vector3((c.x+offset)*250+v,6.,c.y*250+s*(road_width(c.y)*.5+2.1)))
	sites.sort_custom(func(a,b):return a.distance_squared_to(focus)<b.distance_squared_to(focus))
	for i in lamp_pool.size():lamp_pool[i].position=sites[i]
