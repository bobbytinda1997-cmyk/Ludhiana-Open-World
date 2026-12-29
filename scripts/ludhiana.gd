extends "res://scripts/city.gd"
# Coordinates in metres relative to the centre of the OpenFreeMap extract.
const START=Vector3(-7668,.15,3756)
const EAST=Vector3(.918,0,-.397)
const SIDE=Vector3(.397,0,.918)
var data:PackedByteArray
var index={}
var overview=PackedVector2Array()
var lanes=[]
var nearby=[]
var lamp_sites={}
var road_names={"Ferozepur Road":Vector2(-7668,3756),"Mall Road":Vector2(-2984,1884),"Brown Road":Vector2(-1950,1216),"Gill Road":Vector2(-1231,4022),"Chandigarh Road":Vector2(3052,2099),"NH 44":Vector2(-5518,-5101),"GT Road":Vector2(1088,3786),"Hambran Road":Vector2(-4866,537)}
func start(at:Vector3)->void:
	mapped=true
	world_limit=10000.
	tile_limit=40
	LOAD_RADIUS=1
	landmarks=road_names.duplicate()
	landmarks["Gill Motors"]=Vector2(START.x,START.z)
	data=FileAccess.get_file_as_bytes("res://assets/streets.bin").decompress_dynamic(8000000,FileAccess.COMPRESSION_GZIP)
	var off=0
	while off<data.size():
		var cell=Vector2i(data.decode_s8(off),data.decode_s8(off+1))
		var n=data.decode_u16(off+2)
		var k=data.decode_u16(off+4)
		off+=6
		index[cell]=Vector3i(off,n,k)
		for i in n:
			if data[off+8]>=11:
				overview.append(Vector2(data.decode_s16(off),data.decode_s16(off+2)))
				overview.append(Vector2(data.decode_s16(off+4),data.decode_s16(off+6)))
			off+=9
		off+=k*6
	super.start(at)
func district(cell:Vector2i)->String:
	var best=2000.
	var result="Ludhiana"
	for key in road_names:
		var d=road_names[key].distance_to(Vector2(cell)*250.)
		if d<best:best=d;result=key
	return result
func controlled(_cell):return false
func read_road(o):
	return [Vector3(data.decode_s16(o),0,data.decode_s16(o+2)),Vector3(data.decode_s16(o+4),0,data.decode_s16(o+6)),int(data[o+8])]
func local_roads(pos):
	var out=[]
	var cell=get_cell(pos)
	for x in range(cell.x-1,cell.x+2):
		for z in range(cell.y-1,cell.y+2):
			var record=index.get(Vector2i(x,z),Vector3i.ZERO)
			for i in record.y:out.append(read_road(record.x+i*9))
	return out
func nearest(pos):
	var best=INF
	var point=START
	var axis=EAST
	for road in local_roads(pos):
		var p=Geometry3D.get_closest_point_to_segment(pos,road[0],road[1])
		if p.distance_squared_to(pos)<best:
			point=p;axis=(road[1]-road[0]).normalized();best=p.distance_squared_to(pos)
	return [point,axis]
func _generate(cell:Vector2i)->void:
	tile=Node3D.new()
	add_child(tile)
	loaded[cell]=tile
	building_body=StaticBody3D.new()
	tile.add_child(building_body)
	var center=Vector3(cell.x*250,0,cell.y*250)
	var record=index.get(cell,Vector3i.ZERO)
	rng.seed=abs(cell.x*18741+cell.y*721)+31
	b(center-Vector3.UP*.095,Vector3(250,.16,250),Color("938674") if record.y>15 else GRASS)
	var o=record.x
	var sites=[]
	for i in record.y:
		var r=read_road(o)
		o+=9
		var v=r[1]-r[0]
		var l=v.length()
		var axis=v/l
		var right=Vector3(axis.z,0,-axis.x)
		var mid=(r[0]+r[1])*.5
		var angle=atan2(v.x,v.z)
		var w=r[2]
		b(mid+Vector3.UP*.003,Vector3(w+2.,.04,l+1.),CURB,angle)
		b(mid+Vector3.UP*.012,Vector3(w,.05,l+minf(2.6,w*.26)),ROAD,angle)
		if w>=9:
			for side in [-1,1]:
				b(mid+right*side*(w*.5-.32)+Vector3.UP*.048,Vector3(.105,.016,l),LINE,angle)
			for j in range(2,int(l)-1,8):
				b(r[0]+axis*j+Vector3.UP*.052,Vector3(.145,.016,3.),Color("e9cc8e"),angle)
			if l>38:
				var post=mid+right*(w*.5+.55)
				if post.distance_to(START)>45:
					b(post+Vector3.UP*3.8,Vector3(.14,7.6,.14),Color("515159"))
					b(post-right+Vector3.UP*7.51,Vector3(2.1,.11,.14),Color("515159"),angle)
					b(post-right*2.+Vector3.UP*7.41,Vector3(.72,.18,.36),Color("eee6c9"),angle)
					sites.append(post-right*2.+Vector3.UP*7.)
	lamp_sites[cell]=sites
	for i in record.z:
		var p=Vector3(data.decode_s16(o),0,data.decode_s16(o+2))
		var yaw=data.decode_s16(o+4)*.001+PI/2
		o+=6
		if p.distance_to(START)<64.:continue
		if i%5==2:tree(p,1.65)
		else:frontage(p,yaw,rng.randi_range(2,5),i%9==0)
	if cell==get_cell(START):
		b(START+SIDE*9.5-Vector3.UP*.151,Vector3(124,.055,7.7),CURB,.408)
		for i in range(-30,31):
			b(START+SIDE*5.58+EAST*i*2.-Vector3.UP*.104,Vector3(2.,.08,.26),Color("ebac36") if i%2==0 else Color("242833"),.408)
		for j in range(-3,6):
			var at=START+EAST*j*15.-SIDE*10.
			tree(at,1.24+.1*(j%3))
			b(at+Vector3.UP*.1,Vector3(12.,.26,1.5),Color("435032"),.408)
			for shrub in range(-2,3):
				b(at+EAST*shrub*2.3+Vector3.UP*.55,Vector3(2.5,1.3,1.5),Color("567a44"),.408,"sphere")
		var board=START+EAST*54.+Vector3.UP*6.9
		for side in [-1,1]:
			b(board+SIDE*side*6.3-Vector3.UP*3.4,Vector3(.21,7.1,.22),Color("546365"))
		b(board,Vector3(13.15,2.15,.24),Color("f7eed7"),-1.162)
		b(board-EAST*.13,Vector3(12.98,2.,.1),Color("11583b"),-1.162)
		V.sign(tile,"FEROZEPUR ROAD     /     CITY CENTRE",board-EAST*.21,-1.162,.51)
		for i in range(-3,4):
			frontage(START+EAST*i*17.-SIDE*54.,.408,4+abs(i)%4,true)
		for j in range(-3,4):
			frontage(START+EAST*j*16+SIDE*19.,-1.162-PI/2,3+abs(j)%3,true)
			if j%2==0:tree(START+EAST*(j*16+6)+SIDE*10,1.43)
		for j in range(-3,4):
			var post=START+EAST*j*19-SIDE*7
			b(post+Vector3.UP*4,Vector3(.18,8,.18),Color("4e5356"))
			b(post+Vector3.UP*7.8+SIDE,Vector3(.18,.12,2.1),Color("4e5356"),.408)
			sites.append(post+SIDE*2+Vector3.UP*7)
			for h in [6.6,6.95,7.3]:
				b(post+Vector3.UP*h+EAST*9.5,Vector3(.035,.035,19.1),Color("242731"),-1.162)
	flush()
func frontage(p,yaw,floors,signage):
	var h=3.4*floors
	var col=facade[rng.randi_range(0,9)]
	var trim=Color("e2d8c0")
	var dark=Color("273439")
	var accent=shop_colors[rng.randi_range(0,5)]
	b(p+Vector3.UP*h*.5,Vector3(14,h,11),col,yaw)
	V.collision_box(building_body,p+Vector3.UP*h*.5,Vector3(14,h,11)).rotation.y=yaw
	var face=Vector3.BACK.rotated(Vector3.UP,yaw)
	var side=Vector3.RIGHT.rotated(Vector3.UP,yaw)
	for s in [-1,1]:
		var front=p+face*s*5.6
		for f in floors:
			var level=front+Vector3.UP*(f*3.4+1.55)
			b(level+Vector3.UP*1.61,Vector3(14.35,.22,1.33),trim,yaw)
			for x in [-4.5,0.,4.5]:
				b(level+side*x,Vector3(3.94,1.96 if f else 2.91,.18),lit_pane if (f+int(x))%3==1 else Color("466167"),yaw)
				b(level+side*x+face*s*.14,Vector3(.11,2.35,.14),dark,yaw)
			if f>0:
				b(level+face*s*.68-Vector3.UP*.75,Vector3(13.9,.48,.13),dark,yaw)
				b(p+side*s*7.09+Vector3.UP*(f*3.4+1.6),Vector3(.19,1.66,7.7),Color("466167"),yaw)
		b(front+Vector3.UP*2.91+face*s*.42,Vector3(14,.92,1.1),accent,yaw)
		if signage and s==1:V.sign(tile,shop_names[rng.randi_range(0,shop_names.size()-1)],front+Vector3.UP*2.93+face*1.02,yaw,.62)
	if signage:
		for j in [-1,1]:
			b(p+side*j*6.7+face*5.9+Vector3.UP*h*.5,Vector3(.46,h,.83),accent,yaw)
			for f in range(1,floors):
				var balcony=p+side*j*4.5+face*6.38+Vector3.UP*(f*3.4+.44)
				b(balcony,Vector3(4.42,.22,1.38),trim,yaw)
				b(balcony+face*.61+Vector3.UP*.81,Vector3(4.45,.07,.07),dark,yaw)
				for k in range(-3,4):b(balcony+face*.61+Vector3.UP*.41+side*k*.7,Vector3(.055,.82,.06),dark,yaw)
				b(balcony+Vector3.UP*.4,Vector3(.95,.61,.42),Color("a4b5b3"),yaw)
	b(p+Vector3.UP*(h+.86)+side*3,Vector3(2.,1.8,2.),dark,0.,"cylinder")
func street_tick(dt,focus,hour):
	var is_dark=hour>=18 or hour<6.5
	if night==is_dark and (not night or last_lamps.distance_to(focus)<12):return
	last_lamps=focus
	night=is_dark
	window_material.emission_enabled=night
	bulb_material.emission_enabled=night
	var sites=[]
	for cell in loaded:sites.append_array(lamp_sites.get(cell,[]))
	sites.sort_custom(func(a,b):return a.distance_squared_to(focus)<b.distance_squared_to(focus))
	for i in lamp_pool.size():
		lamp_pool[i].visible=night and i<sites.size()
		if lamp_pool[i].visible:lamp_pool[i].position=sites[i]
