extends Control
## Draws the world layout and dynamic tracking in two zoom levels.
var city: Node3D
var player_pos=Vector3.ZERO
var player_heading: float=0.
var target=Vector3.ZERO
var target_active: bool=false
var police=Vector2.ZERO
var full: bool=false
var discovered: Dictionary={}
var car_points: Array[Vector3]=[]
var palette={"Old Ludhiana":Color("8b8976"),"Model Town":Color("737b67"),"Sarabha Nagar":Color("687e68"),"PAU Green Campus":Color("4f6c56"),"Industrial Area":Color("7c6e61"),"South City":Color("697e84"),"Railway Junction":Color("7f786a"),"Sahnewal Airfield":Color("877e68"),"Punjab Farmland":Color("718150"),"Ferozepur Road":Color("787c6d"),"New Ludhiana":Color("828578")}
func setup(c: Node3D, is_full: bool) -> void:
	city=c; full=is_full; mouse_filter=Control.MOUSE_FILTER_IGNORE
func world_to_ui(p: Vector2, center: Vector2, meters: float, side: float, origin: Vector2) -> Vector2:
	return origin+Vector2(side/2.,side/2.)+(p-center)*(side/meters)
func _draw() -> void:
	if not is_instance_valid(city): return
	var side=minf(size.x,size.y)-10.
	var origin=(size-Vector2(side,side))*.5
	var area=Rect2(origin,Vector2(side,side))
	var center=Vector2.ZERO if full else Vector2(player_pos.x,player_pos.z)
	var meters=(20200. if city.mapped else 6250.) if full else 530.
	var scale_ui=side/meters
	draw_rect(Rect2(Vector2.ZERO,size),Color("121b1c"))
	draw_rect(area,Color("536749"))
	var half=meters/2.
	var minx=maxi(-12,int(floor((center.x-half)/250.))-1); var maxx=mini(12,int(ceil((center.x+half)/250.))+1)
	var minz=maxi(-12,int(floor((center.y-half)/250.))-1); var maxz=mini(12,int(ceil((center.y+half)/250.))+1)
	if city.mapped:
		clip_contents=true
		draw_rect(area,Color("27393c"))
		if full:
			draw_set_transform(area.get_center(),0.,Vector2.ONE*scale_ui)
			draw_multiline(city.overview,Color("cdb992"),-1.)
			draw_set_transform(Vector2.ZERO)
		else:
			for road in city.local_roads(player_pos):
				var a=world_to_ui(Vector2(road[0].x,road[0].z),center,meters,side,origin)
				var b=world_to_ui(Vector2(road[1].x,road[1].z),center,meters,side,origin)
				draw_line(a,b,Color("eac678") if road[2]>=11 else Color("8c9e9c"),maxf(1.,road[2]*scale_ui))
	else:
		for ix in range(minx,maxx+1):
			for iz in range(minz,maxz+1):
				var pt=world_to_ui(Vector2(ix*250.,iz*250.),center,meters,side,origin)
				var span=250.*scale_ui
				var block=Rect2(pt-Vector2(span,span)*.5,Vector2(span,span)).intersection(area)
				if block.size.x<=0 or block.size.y<=0: continue
				var d: String=city.district(Vector2i(ix,iz))
				draw_rect(block,palette.get(d,Color("737963")))
				var w=city.road_width(ix)*scale_ui; var h=city.road_width(iz)*scale_ui
				var vert=Rect2(Vector2(pt.x-w/2.,block.position.y),Vector2(w,block.size.y)).intersection(area)
				var horiz=Rect2(Vector2(block.position.x,pt.y-h/2.),Vector2(block.size.x,h)).intersection(area)
				draw_rect(vert,Color("c0bdb1")); draw_rect(horiz,Color("d0c5a8"))
				if not full and d not in ["Punjab Farmland","PAU Green Campus","Sahnewal Airfield"]:
					for xx in [-1,1]:
						for zz in [-1,1]:
							var rect=Rect2(pt+Vector2(xx*span*.27,zz*span*.27)-Vector2(span*.16,span*.16),Vector2(span*.32,span*.32)).intersection(area)
							draw_rect(rect,Color("676d62"))
	if city.mapped:
		var west=world_to_ui(Vector2(city.WEST.x,city.WEST.z),center,meters,side,origin)
		var east=world_to_ui(Vector2(city.EAST_END.x,city.EAST_END.z),center,meters,side,origin)
		draw_line(west,east,Color("42e3d2"),2.5)
		if not full:
			var chai=city.START+city.EAST*9.+city.SIDE*9.7
			var cafe=world_to_ui(Vector2(chai.x,chai.z),center,meters,side,origin)
			if area.grow(-7).has_point(cafe):
				draw_circle(cafe,5.,Color("e98234"))
	if full:
		var occupied: Array[Rect2]=[]
		for label in city.landmarks:
			var pt=world_to_ui(city.landmarks[label],center,meters,side,origin)
			draw_circle(pt,4.2,Color("f5d38b")); draw_circle(pt,2.2,Color("3a3c33"))
			var text_size=ThemeDB.fallback_font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,13)
			var dims=Vector2(text_size.x+8.,19.)
			var selected=Rect2(pt+Vector2(6.,-9.),dims)
			var placed=false
			for offset in [Vector2(8,-9),Vector2(-dims.x-8.,-9.),Vector2(8,-29),Vector2(8,11),Vector2(-dims.x-8.,-29),Vector2(-dims.x-8.,11),Vector2(-dims.x*.5,-42),Vector2(-dims.x*.5,23),Vector2(8,32),Vector2(-dims.x-8.,32)]:
				var candidate=Rect2((pt+offset).clamp(area.position+Vector2(3,3),area.end-dims-Vector2(3,3)),dims)
				var free=true
				for prev in occupied:
					if prev.grow(2.).intersects(candidate): free=false; break
				if free: selected=candidate; placed=true; break
			if placed:
				occupied.append(selected)
				draw_line(pt,selected.get_center(),Color("e9ce90"),.8)
				draw_rect(selected,Color("263831e9"))
				draw_string(ThemeDB.fallback_font,selected.position+Vector2(4.,14.),label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("fff4db"))
	else:
		for p in car_points:
			var pt=world_to_ui(Vector2(p.x,p.z),center,meters,side,origin)
			if area.grow(-3).has_point(pt): draw_circle(pt,2.3,Color("e9ede8"))
	if target_active:
		var pt=world_to_ui(Vector2(target.x,target.z),center,meters,side,origin)
		pt=pt.clamp(area.position+Vector2(9,9),area.end-Vector2(9,9))
		var p2=world_to_ui(Vector2(player_pos.x,player_pos.z),center,meters,side,origin)
		p2=p2.clamp(area.position+Vector2(6,6),area.end-Vector2(6,6))
		if area.has_point(p2): draw_dashed_line(p2,pt,Color("f1cc70"),2.0,6.0)
		draw_circle(pt,7.,Color("262b27")); draw_circle(pt,5.,Color("f2cb72")); draw_circle(pt,2.,Color("624a21"))
	var cop=world_to_ui(police,center,meters,side,origin)
	if area.grow(-5).has_point(cop):
		draw_circle(cop,5.,Color.WHITE)
		draw_circle(cop,4.,Color("167cff") if int(Time.get_ticks_msec()/350.)%2 else Color("e72435"))
	var here=world_to_ui(Vector2(player_pos.x,player_pos.z),center,meters,side,origin)
	if area.has_point(here):
		var direction=Vector2(-sin(player_heading),-cos(player_heading))
		var perpendicular=Vector2(direction.y,-direction.x)
		var points=PackedVector2Array([here+direction*10.,here-direction*6.+perpendicular*6.,here-direction*3.,here-direction*6.-perpendicular*6.])
		draw_colored_polygon(points,Color("f4f9eb"))
		draw_polyline(PackedVector2Array([points[0],points[1],points[2],points[3],points[0]]),Color("203332"),1.1,true)
	draw_rect(area,Color("c7b98c"),false,1.)
	draw_string(ThemeDB.fallback_font,origin+Vector2(9,19),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("fff7e4"))
