extends Node3D
const V=preload("res://scripts/visual.gd")
const City=preload("res://scripts/city.gd")
const Vehicle=preload("res://scripts/vehicle.gd")
const MapView=preload("res://scripts/map_view.gd")
const Roads=preload("res://scripts/ludhiana.gd")
var mapped=false
var on_ramp=false
var city: Node3D
var player: CharacterBody3D
var player_model: Node3D
var player_collision: CollisionShape3D
var camera: Camera3D
var camera_yaw: float=.425
var camera_pitch: float=.128
var camera_far: bool=false
var current_car: CharacterBody3D
var nearest_car: CharacterBody3D
var traffic_rng=RandomNumberGenerator.new()
var vehicles: Array[CharacterBody3D]=[]
var pedestrians: Array[Dictionary]=[]
var vehicle_colors=[Color("f0e7d5"),Color("a54836"),Color("3a5663"),Color("b7bfc1"),Color("656a4d"),Color("294d50"),Color("be8f55"),Color("5d4146"),Color("ded8cd")]
var vehicle_types=["Hatchback","Sedan","SUV","Auto Rickshaw","Scooter","City Bus","Goods Truck","Tractor"]
var light: DirectionalLight3D
var env: WorldEnvironment
var sky_mat: PanoramaSkyMaterial
var hour: float=8.1
var travel_distance: float=0.
var last_pos=Vector3.ZERO
var animation_phase: float=0.
var cash: int=150
var completed: int=0
var discovered: Dictionary={}
var jobs: Array[Dictionary]=[
	{"name":"Clock Tower Courier","pickup":Vector3(24,0,-52),"drop":Vector3(-250,0,748),"reward":850,"detail":"Collect a parcel in the old city, then deliver it to Model Town."},
	{"name":"Factory Supply Run","pickup":Vector3(500,0,20),"drop":Vector3(1019,0,500),"reward":1300,"detail":"Pick up supplies on the main road and deliver them to the industrial district."},
	{"name":"Airport Express","pickup":Vector3(-250,0,510),"drop":Vector3(1740,0,1250),"reward":1800,"detail":"Collect a passenger at Model Town and drive to Sahnewal airfield."}
]
var job_index: int=-1
var job_stage: int=0
var target=Vector3.ZERO
var mission_marker: Node3D
var notice: String=""
var notice_time: float=0.
var spawn_timer: float=0.
var hud_timer: float=0.
var environment_timer: float=0.
var paused: bool=false
var map_open: bool=false
var show_controls: bool=false
var ready_game: bool=false
var ui_layer: CanvasLayer
var district_label: Label
var money_label: Label
var time_label: Label
var job_card:PanelContainer
var job_title: Label
var job_text: Label
var speed_label: Label
var type_label: Label
var interaction_label: Label
var notice_label: Label
var control_panel: PanelContainer
var minimap: Control
var fullmap: Control
var map_panel: PanelContainer
var pause_panel: PanelContainer
var horn: AudioStreamPlayer
var motor:AudioStreamPlayer
var headlights_on: bool=true
var headlight: SpotLight3D

func _ready() -> void:
	traffic_rng.seed=128561
	if OS.has_feature("web"):
		show_controls=false
		V.sphere_mesh.radial_segments=10
		V.sphere_mesh.rings=5
		V.cyl_mesh.radial_segments=10
		V.cyl_mesh.rings=1
	_set_environment()
	on_ramp="--flyover" in OS.get_cmdline_user_args()
	mapped=on_ramp or "--roads" in OS.get_cmdline_user_args()
	if OS.has_feature("web"):
		on_ramp=JavaScriptBridge.eval("window.ldhMode==='flyover'")
		mapped=on_ramp or JavaScriptBridge.eval("window.ldhMode==='drive'")
		if JavaScriptBridge.eval("window.ldhMute===true"): AudioServer.set_bus_mute(0,true)
		if JavaScriptBridge.eval("window.ldhNight===true"):hour=20.;_update_environment()
	_load_progress()
	city=Roads.new() if mapped else City.new(); city.name="CityStreaming"; add_child(city)
	city.start(Roads.WEST if on_ramp else (Roads.START if mapped else Vector3(18,.15,45)))
	_create_player()
	_create_camera()
	if mapped:setup_drive()
	else:_create_vehicles()
	make_markets()
	_make_marker()
	_make_hud()
	control_panel.visible=show_controls
	if OS.has_feature("web"):
		light.shadow_enabled=not JavaScriptBridge.eval("window.ldhLow===true"); light.directional_shadow_max_distance=56.
		camera.far=335.0
		env.environment.fog_density=.0023
	_make_horn()
	_make_engine()
	begin_patrol()
	if mapped:
		patrol.position=Roads.START+Roads.EAST*61
		patrol.rotation.y=-1.162
		if "--test-drive" in OS.get_cmdline_user_args():road_test.call_deferred()
	if on_ramp:
		var heading=(Roads.EAST_END-Roads.WEST).normalized()
		var right=Vector3(-heading.z,0,heading.x)
		nearest_car=vehicles[0]
		nearest_car.position=Roads.WEST-heading*14.-right*4.+Vector3.UP*.09
		nearest_car.rotation.y=atan2(-heading.x,-heading.z)
		player.position=nearest_car.position
		camera.position=player.position-heading*6.5+Vector3.UP*2.6
		_interact()
	last_pos=player.position
	ready_game=true
	if not OS.has_feature("web"): Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	message("Elevated Road   /   Follow the left carriageway" if on_ramp else "E   Use / drive     1–3   Jobs     4   Race     F1   Help",5.)
	# Headless CI can exercise movement, streaming and missions without a display.
	if "--smoke-test" in OS.get_cmdline_user_args(): _smoke_test.call_deferred()

func _set_environment() -> void:
	env=WorldEnvironment.new(); add_child(env)
	var e=Environment.new(); env.environment=e
	e.background_mode=Environment.BG_SKY
	sky_mat=PanoramaSkyMaterial.new()
	sky_mat.panorama=load("res://assets/surfaces/sky.jpg")
	e.sky_rotation=Vector3(.0,1.34,0.)
	e.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure=.87
	var s=Sky.new(); s.sky_material=sky_mat; e.sky=s
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color("c5d6db"); e.ambient_light_energy=.75
	e.fog_sky_affect=.14; e.fog_enabled=true; e.fog_light_color=Color("cac5b0"); e.fog_density=.00110; e.fog_aerial_perspective=.12
	light=DirectionalLight3D.new(); light.light_color=Color("fff1d8"); light.light_energy=1.3; light.shadow_enabled=true; light.directional_shadow_max_distance=190.; light.rotation_degrees=Vector3(-48,-36,0); add_child(light)
	_update_environment()

func _update_environment() -> void:
	var sun=sin((hour-6.)/24.*TAU)
	var daylight=clampf(sun*1.65+.08,.07,1.)
	light.rotation_degrees=Vector3(-maxf(8.,sun*54.),hour*13.0-167.,0.)
	light.light_energy=.125+daylight*.39
	var sunset=1.-clampf(absf(hour-18.)/2.5,0.,1.) if hour>12. else 1.-clampf(absf(hour-6.)/2.5,0.,1.)
	light.light_color=Color("ffdbac").lerp(Color("ffbd79"),sunset*.65)
	env.environment.ambient_light_energy=.17+daylight*.52
	env.environment.ambient_light_color=Color("5a7baf").lerp(Color("bac9eb"),daylight)
	sky_mat.energy_multiplier=.085+daylight*1.03
	env.environment.fog_light_color=Color("283b52").lerp(Color("ebc8a9"),daylight)

func _create_player() -> void:
	player=CharacterBody3D.new(); player.name="Player"; player.position=Vector3(18,.2,44); player.collision_layer=2; player.collision_mask=1|4; player.floor_snap_length=.5; add_child(player)
	player_collision=CollisionShape3D.new(); var capsule=CapsuleShape3D.new(); capsule.height=1.85; capsule.radius=.35; player_collision.shape=capsule; player_collision.position.y=.93; player.add_child(player_collision)
	player_model=preload("res://scripts/actor.gd").new()
	player_model.name="Actor"
	player.add_child(player_model)

func _create_camera() -> void:
	camera=Camera3D.new(); camera.name="ThirdPersonCamera"; camera.fov=57.; camera.near=.13; camera.far=1150.; add_child(camera); camera.current=true
	camera.position=player.position+Vector3(0,4.1,7.5); camera.look_at(player.position+Vector3(0,1.25,0))
	headlight=SpotLight3D.new(); headlight.light_color=Color("fff0cc"); headlight.light_energy=2.4; headlight.spot_range=44.; headlight.spot_angle=34.; headlight.shadow_enabled=false; headlight.visible=false; add_child(headlight)

func _spawn_car(kind: String, pos: Vector3, angle: float, color: Color, is_npc: bool=false) -> CharacterBody3D:
	var car=Vehicle.new(); car.name=kind.replace(" ","")+str(vehicles.size()); car.position=pos; car.rotation.y=angle; add_child(car)
	car.create(kind,color,is_npc); car.city_limit=city.world_limit-.6; vehicles.append(car)
	return car

func _create_vehicles() -> void:
	_spawn_car("458 Italia",Vector3(14.12,.05,40.15),-.17,Color(COLORS[paint_index]))
	_spawn_car("SUV",Vector3(14.0,.05,13.8),0.,Color("ded8ce"))
	_spawn_car("Auto Rickshaw",Vector3(10.7,.05,70.),0.,Color("d4ac39"))
	_spawn_car("Scooter",Vector3(-10.6,.05,-41.),PI,Color("a94a39"))
	_spawn_car("Sedan",Vector3(-58.,.05,11.1),PI/2.,Color("486271"))
	_spawn_car("Goods Truck",Vector3(76.,.05,-10.7),-PI/2.,Color("a86b3d"))
	_spawn_car("Hatchback",Vector3(90.,.05,10.7),PI/2.,Color("c9aca0"))
	for i in range(12): _spawn_traffic(player.position)
	for i in range(12): _spawn_pedestrian(player.position)
	_spawn_car("Auto Rickshaw",Vector3(13.3,.07,19.5),.14,Color("e0ae29"))
	_spawn_car("Sedan",Vector3(-13.6,.07,26.),PI,Color("425265"))
	_spawn_car("Scooter",Vector3(14.4,.07,30.),.39,Color("cf4722"))
	for z in [23.,31.,52.,61.]:
		var root=Node3D.new(); add_child(root); root.position=Vector3(17.1,.15,z)
		var body=walker(root,int(z))
		pedestrians.append({"node":root,"body":body,"direction":Vector3.FORWARD,"origin":root.position,"phase":z,"speed":1.24})

func _spawn_traffic(pos: Vector3) -> void:
	var axis=traffic_rng.randi_range(0,1); var direction=1 if traffic_rng.randf()<.5 else -1
	var cell=city.get_cell(pos)
	var road_i=(cell.x if axis==0 else cell.y)+(traffic_rng.randi_range(-1,1) if traffic_rng.randf()<.35 else 0)
	var road=road_i*City.CELL
	var lateral=city.road_width(road_i)*.25
	var along=(pos.z if axis==0 else pos.x)+traffic_rng.randf_range(100.,280.)*(1 if traffic_rng.randf()<.5 else -1)
	if axis==1 and road_i==0: lateral=2.85
	var p=Vector3(road+direction*lateral,.07,along) if axis==0 else Vector3(along,.07,road-direction*lateral)
	if absf(p.x)>city.world_limit-100 or absf(p.z)>city.world_limit-100: return
	if p.distance_to(pos)<60.: return
	for car in vehicles:
		if car.position.distance_to(p)<13.: return
	var kinds=["Hatchback","Sedan","SUV","Auto Rickshaw","Scooter","City Bus","Goods Truck","Tractor"]
	var k: String=kinds[traffic_rng.randi_range(0,kinds.size()-1)]
	var angle=(0. if direction<0 else PI) if axis==0 else (-PI/2. if direction>0 else PI/2.)
	var car=_spawn_car(k,p,angle,vehicle_colors[traffic_rng.randi_range(0,vehicle_colors.size()-1)],true)
	car.npc_speed=traffic_rng.randf_range(8.,15.); car.path_axis=axis; car.npc_dir=direction; car.lane_pos=road; car.speed=car.npc_speed

func _spawn_pedestrian(pos: Vector3) -> void:
	var cell=city.get_cell(pos); var axis=traffic_rng.randi_range(0,1); var side=-1 if traffic_rng.randf()<.5 else 1
	var i=(cell.x if axis==0 else cell.y)+traffic_rng.randi_range(-1,1)
	var along=(cell.y if axis==0 else cell.x)*City.CELL+traffic_rng.randf_range(-108.,108.)
	if absf(fmod(along+125.,250.)-125.)<22: along+=40.
	var off=city.road_width(i)*.5+2.5
	var p=Vector3(i*City.CELL+off*side,.16,along) if axis==0 else Vector3(along,.16,i*City.CELL+off*side)
	if p.distance_to(pos)>480. or p.distance_to(pos)<10.: return
	var root=Node3D.new(); root.position=p; add_child(root)
	var body=walker(root,traffic_rng.randi_range(0,19))
	var direction=Vector3(0,0,side) if axis==0 else Vector3(side,0,0)
	pedestrians.append({"node":root,"body":body,"direction":direction,"origin":p,"phase":traffic_rng.randf_range(0.,6.),"speed":traffic_rng.randf_range(1.1,1.8)})

func _update_npcs(dt: float, focus: Vector3) -> void:
	for v in vehicles.duplicate():
		if not is_instance_valid(v): vehicles.erase(v); continue
		if v==patrol:
			v.tick(dt)
			continue
		if v.traffic and v.position.distance_to(focus)>420.:
			vehicles.erase(v); v.queue_free(); continue
		if v.traffic:
			v.speed_goal=traffic_goal(v)
			v.brake_on=v.speed_goal<v.speed-.5
			if absf(v.position.x)>2950. or absf(v.position.z)>2950.:
				vehicles.erase(v); v.queue_free(); continue
		v.tick(dt)
	for ped in pedestrians.duplicate():
		var p=ped.node
		if p.position.distance_to(focus)>340.:
			pedestrians.erase(ped); p.queue_free(); continue
		walker_tick(ped,dt,focus)
	spawn_timer-=dt
	if spawn_timer<=0.:
		spawn_timer=1.25
		var count=0
		for v in vehicles:
			if v.traffic: count+=1
		if count<21: _spawn_traffic(focus); _spawn_traffic(focus)
		if pedestrians.size()<20: _spawn_pedestrian(focus); _spawn_pedestrian(focus)
		# Generate a parked civilian vehicle when exploring a distant district.
		var parked=0
		for v in vehicles:
			if v.vehicle_type!="Patrol" and not v.traffic and v.position.distance_to(focus)<160.: parked+=1
		if parked<2:
			var cell=city.get_cell(focus)
			var pos=Vector3(cell.x*City.CELL+city.road_width(cell.x)*.5-2.6,.06,cell.y*City.CELL+traffic_rng.randf_range(33.,104.))
			var free=true
			for v in vehicles:
				if v.position.distance_to(pos)<10.: free=false; break
			if free and pos.distance_to(focus)>10.: _spawn_car(vehicle_types[traffic_rng.randi_range(0,vehicle_types.size()-1)],pos,0.,vehicle_colors[traffic_rng.randi_range(0,vehicle_colors.size()-1)])

func _physics_process(dt: float) -> void:
	if not ready_game or paused or map_open: return
	var focus=player.position if current_car==null else current_car.position
	if is_instance_valid(tea):
		if mapped:drive_tick(dt,focus)
		else:_update_npcs(dt,focus)
		city.street_tick(dt,focus,hour)
		player_model.step(dt,0.)
		tea.vendor.step(dt,0.)
		if tea.play(dt):
			tea.queue_free()
			tea=null
			message("Refreshed   /   Hold Sprint for extra speed",2.)
			camera_yaw=player.rotation.y
			camera.position=player.position+Vector3(0,1.94,4.).rotated(Vector3.UP,camera_yaw)
			_update_hud()
		return
	boost=maxf(boost-dt,0.)
	for stall in stalls:stall.actor.step(dt,0.)
	city.stream_update(focus)
	city.street_tick(dt,focus,hour)
	honk_time=maxf(0.,honk_time-dt)
	if current_car==null:
		var move=Vector2.ZERO
		move.x=(1. if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT) else 0.)-(1. if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT) else 0.)
		move.y=(1. if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN) else 0.)-(1. if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP) else 0.)
		var direction=Vector3(move.x,0,move.y).rotated(Vector3.UP,camera_yaw).normalized()
		var running=Input.is_physical_key_pressed(KEY_SHIFT)
		var speed=(7.35 if boost>0 else 5.95) if running else 2.15
		player.velocity.x=move_toward(player.velocity.x,direction.x*speed,dt*24.)
		player.velocity.z=move_toward(player.velocity.z,direction.z*speed,dt*24.)
		if player.is_on_floor():
			player.velocity.y=-.8
			if Input.is_physical_key_pressed(KEY_SPACE): player.velocity.y=5.2
		else: player.velocity.y-=dt*19.5
		player.move_and_slide()
		var cell=city.get_cell(player.position)
		var dx=absf(player.position.x-250*cell.x)-city.road_width(cell.x)/2.
		var dz=absf(player.position.z-250*cell.y)-city.road_width(cell.y)/2.
		var sidewalk=not mapped and minf(dx,dz)>0 and minf(dx,dz)<4.3
		player_model.position.y=move_toward(player_model.position.y,.12 if sidewalk else .0,dt*2.)
		if move.length()>.1:
			player.rotation.y=lerp_angle(player.rotation.y,atan2(-direction.x,-direction.z),dt*12.)
		animation_phase+=dt*(13. if running else 9.)
		player_model.step(dt,Vector2(player.velocity.x,player.velocity.z).length(),not player.is_on_floor())
		player.position.x=clampf(player.position.x,-city.world_limit,city.world_limit)
		player.position.z=clampf(player.position.z,-city.world_limit,city.world_limit)
	else:
		player.position=current_car.position
	if mapped:drive_tick(dt,focus)
	else:_update_npcs(dt,focus)
	if current_car!=null: focus=current_car.position
	else: focus=player.position
	travel_distance+=minf(focus.distance_to(last_pos),20.); last_pos=focus
	var district=city.district(city.get_cell(focus))
	if not discovered.has(district):
		discovered[district]=true
		if discovered.size()>1: message("District discovered: "+district,3.8)
	_find_nearest_car(focus)
	_check_job(focus)
	race_tick(dt,focus)
	police_tick(dt,focus)
	hour=fposmod(hour+dt*.017,24.)
	environment_timer+=dt
	if environment_timer>1.0: environment_timer=0.; _update_environment()
	if notice_time>0: notice_time-=dt
	hud_timer+=dt
	if hud_timer>.10: hud_timer=0.; _update_hud()

func _process(dt: float) -> void:
	if not ready_game: return
	if is_instance_valid(tea):
		tea.frame(camera)
		return
	motor.stream_paused=paused or map_open or current_car==null
	if current_car and not paused and not map_open:
		var k=absf(current_car.speed)
		var gear=clampi(int(k/10.),0,4)
		var pitch=.75+k*.036+(k-gear*10.)*.064+maxf(0.,current_car.throttle)*.12
		motor.pitch_scale=lerpf(motor.pitch_scale,pitch,1.-exp(-dt*9.))
		motor.volume_db=-23.+minf(k*.23,6.)+absf(current_car.throttle)*4.
	if not paused and not map_open:
		var focus=player.position+Vector3(0,1.121,0) if current_car==null else current_car.position+Vector3(0,1.02,0)
		var drive_speed=absf(current_car.speed) if current_car else 0.
		camera.fov=lerpf(camera.fov,58.+minf(11.,drive_speed*.27),1.-exp(-dt*4.))
		if current_car!=null:
			camera_yaw=lerp_angle(camera_yaw,current_car.rotation.y,1.-exp(-dt*(4.8 if absf(current_car.speed)>2. else .09)))
		var dist=3.92 if current_car==null else (6.36+drive_speed*.023 if current_car.length<5. else 12.)
		if camera_far: dist*=1.65
		var desired=focus+Vector3(0,sin(camera_pitch)*dist,cos(camera_pitch)*dist).rotated(Vector3.UP,camera_yaw)
		var query=PhysicsRayQueryParameters3D.create(focus,desired,1)
		var result=get_world_3d().direct_space_state.intersect_ray(query)
		if not result.is_empty(): desired=result.position+(focus-result.position).normalized()*.34
		camera.position=camera.position.lerp(desired,1.-exp(-dt*10.))
		camera.look_at(focus,Vector3.UP)
		headlight.visible=headlights_on and current_car!=null and (hour<7. or hour>17.5)
		if current_car!=null:
			headlight.global_position=current_car.global_position-current_car.global_transform.basis.z*current_car.length*.5+Vector3(0,.82,0)
			headlight.rotation=Vector3(-.08,current_car.rotation.y,0)
		if is_instance_valid(mission_marker) and mission_marker.visible:
			mission_marker.rotation.y+=dt*.6

func _find_nearest_car(focus: Vector3) -> void:
	nearest_car=null
	if current_car!=null: return
	var best=9.0
	for car in vehicles:
		if car.vehicle_type=="Patrol" or car.driver or (car.traffic and absf(car.speed)>1.0): continue
		var d=focus.distance_to(car.position)
		if d<best: nearest_car=car; best=d

func _interact() -> void:
	if is_instance_valid(tea):return
	if current_car==null and market_near()!=null:
		buy(market_near())
		return
	if current_car!=null:
		if absf(current_car.speed)>3.:
			message("Stop the vehicle before getting out.",2.2); return
		race_end()
		var car=current_car
		var side=car.transform.basis.x.normalized()* (car.width*.5+1.1)
		player.position=car.position+side+Vector3(0,.2,0)
		player.rotation.y=car.rotation.y
		current_car.driver=false; current_car.traffic=false; current_car=null
		player_model.visible=true; player_collision.set_deferred("disabled",false)
		player.velocity=Vector3.ZERO; message("On foot",1.2)
	elif nearest_car!=null:
		if DisplayServer.get_name()!="headless" and not motor.playing: motor.play()
		current_car=nearest_car; current_car.driver=true; current_car.traffic=false
		player_model.visible=false; player_collision.set_deferred("disabled",true)
		camera_yaw=current_car.rotation.y; camera_pitch=.20
		message("Driving "+current_car.vehicle_type+" — keep left.",3.0)
	else: message("Move closer to a parked vehicle.",2.0)

func _input(event: InputEvent) -> void:
	if not ready_game or is_instance_valid(tea): return
	if event is InputEventScreenDrag and not paused and not map_open:
		camera_yaw-=event.relative.x*.005
		camera_pitch=clampf(camera_pitch-event.relative.y*.003,.06,.9)
	if event is InputEventMouseMotion and not paused and not map_open and (Input.mouse_mode==Input.MOUSE_MODE_CAPTURED or (OS.has_feature("web") and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))):
		camera_yaw-=event.relative.x*.003
		camera_pitch=clampf(camera_pitch-event.relative.y*.0027,.06,.9)
	if not event is InputEventKey or not event.pressed or event.echo: return
	match event.physical_keycode:
		KEY_ESCAPE:
			if map_open: _toggle_map()
			else:
				ui_layer.visible=true; paused=not paused
				pause_panel.visible=paused
				Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
		KEY_M: _toggle_map()
		KEY_V: ui_layer.visible=not ui_layer.visible
		KEY_F1:
			show_controls=not show_controls
			control_panel.visible=show_controls
		KEY_E:
			if not paused and not map_open: _interact()
		KEY_G:
			if not paused and not map_open: garage()
		KEY_C: camera_far=not camera_far
		KEY_H:
			if current_car!=null: horn.play(); honk_time=1.45
		KEY_L: headlights_on=not headlights_on
		KEY_T:
			hour=fposmod(hour+4.,24.); _update_environment(); _update_hud()
		KEY_R:
			if not paused and not map_open: _recover()
		KEY_1:
			if not paused and not map_open: _select_job(0)
		KEY_2:
			if not paused and not map_open: _select_job(1)
		KEY_3:
			if not paused and not map_open: _select_job(2)
		KEY_4:
			if not paused and not map_open: race_start()
		KEY_X:
			if gate_index>=0: race_end(); message("Circuit cancelled")
			if job_index>=0: job_index=-1; mission_marker.visible=false; message("Job cancelled. Explore freely.",3.0)

func _recover() -> void:
	race_end()
	var body: Node3D=current_car if current_car!=null else player
	var p=body.position; var cell=city.get_cell(p)
	if mapped:
		var closest=city.nearest(p)
		p=closest[0]
		body.rotation.y=atan2(-closest[1].x,-closest[1].z)
	elif absf(p.x-cell.x*City.CELL)<absf(p.z-cell.y*City.CELL):
		p.x=cell.x*City.CELL+city.road_width(cell.x)*.25
	else: p.z=cell.y*City.CELL-city.road_width(cell.y)*.25
	p.y=.3; body.position=p
	if current_car!=null: current_car.speed=0.
	else: player.velocity=Vector3.ZERO
	message("Returned to nearest road.",2.0)

func _make_marker() -> void:
	mission_marker=Node3D.new(); mission_marker.name="JobMarker"; add_child(mission_marker)
	var disc=V.cylinder(mission_marker,Vector3(0,.09,0),Vector3(4.9,.07,4.9),Color("f5c75d")); disc.material_override=V.mat(Color("f9c962"),.9,1.0)
	var pole=V.cylinder(mission_marker,Vector3(0,4.,0),Vector3(.09,8.,.09),Color("deb34e")); pole.material_override=V.mat(Color("eac66a"),.5,.65)
	var top=V.sphere(mission_marker,Vector3(0,8.3,0),Vector3(.77,.77,.77),Color("ffeab1")); top.material_override=V.mat(Color("f9d575"),.6,1.3)
	mission_marker.visible=false

func _select_job(index: int) -> void:
	race_end()
	job_index=index; job_stage=0; target=jobs[index].pickup
	mission_marker.position=target; mission_marker.visible=true
	message("Job accepted: "+jobs[index].name,3.0)
	_update_hud()

func _check_job(focus: Vector3) -> void:
	if job_index<0: return
	if Vector2(focus.x-target.x,focus.z-target.z).length()>17.: return
	if job_stage==0:
		if current_car==null:
			if notice_time<=0: message("Bring a vehicle to pick up the job.",2.6)
			return
		job_stage=1; target=jobs[job_index].drop; mission_marker.position=target; message("Pickup complete. Follow the map to the destination.",4.)
	else:
		if current_car==null: return
		var earned: int=jobs[job_index].reward; cash+=earned; completed+=1
		message("Job complete! +Rs. %d  |  Total jobs: %d"%[earned,completed],6.0)
		job_index=-1; mission_marker.visible=false; _save_progress()

func message(s: String, duration: float=3.) -> void:
	notice=s; notice_time=duration

func _clock() -> String:
	var minutes=int(hour*60.)
	return "%02d:%02d"%[minutes/60,minutes%60]

func _make_horn() -> void:
	# Original, synthetic short vehicle horn; no soundtrack or third-party music.
	horn=AudioStreamPlayer.new(); add_child(horn)
	var wav=AudioStreamWAV.new(); wav.format=AudioStreamWAV.FORMAT_16_BITS; wav.mix_rate=22050; wav.stereo=false
	var samples=PackedByteArray(); samples.resize(22050/3*2)
	for i in range(samples.size()/2):
		var t=float(i)/22050.; var fade=minf(t*40.,1.)*minf((.333-t)*40.,1.)
		var wave_sample=(sin(TAU*315.*t)+.48*sin(TAU*425.*t))*.30*fade
		var v=int(clampf(wave_sample,-1.,1.)*32767.)
		samples.encode_s16(i*2,v)
	wav.data=samples; horn.stream=wav; horn.volume_db=-8.

func _save_progress() -> void:
	var cfg=ConfigFile.new(); cfg.set_value("player","cash",cash); cfg.set_value("player","completed",completed); cfg.set_value("player","drive_best" if mapped else "circuit",record); cfg.set_value("player","paint",paint_index); cfg.set_value("player","garage",garage_unlocked); cfg.save("user://progress.cfg")
func _load_progress() -> void:
	var cfg=ConfigFile.new()
	if cfg.load("user://progress.cfg")==OK:
		garage_unlocked=cfg.get_value("player","garage",false)
		paint_index=clampi(int(cfg.get_value("player","paint",0)),0,COLORS.size()-1)
		record=float(cfg.get_value("player","drive_best" if mapped else "circuit",0.)); cash=int(cfg.get_value("player","cash",0)); completed=int(cfg.get_value("player","completed",0))

func _style(bg: Color=Color("192725e8"),border: Color=Color("ffffff18")) -> StyleBoxFlat:
	var style=StyleBoxFlat.new(); style.bg_color=bg; style.border_color=border; style.set_border_width_all(1); style.set_corner_radius_all(8)
	style.content_margin_left=13; style.content_margin_right=13; style.content_margin_top=9; style.content_margin_bottom=9
	return style

func _panel(parent: Node, pos: Vector2, dims: Vector2, bg: Color=Color("101820b0")) -> PanelContainer:
	var p=PanelContainer.new(); p.position=pos; p.custom_minimum_size=dims; p.size=dims; p.add_theme_stylebox_override("panel",_style(bg)); p.mouse_filter=Control.MOUSE_FILTER_IGNORE; parent.add_child(p); return p

func _vbox(parent: Node, gap: int=3) -> VBoxContainer:
	var b=VBoxContainer.new(); b.add_theme_constant_override("separation",gap); b.mouse_filter=Control.MOUSE_FILTER_IGNORE; parent.add_child(b); return b

func _label(parent: Node, title: String, font_size: int, color: Color=Color("f2eee0"), centered: bool=false) -> Label:
	var lbl=Label.new(); lbl.text=title; lbl.add_theme_font_size_override("font_size",font_size); lbl.add_theme_color_override("font_color",color); lbl.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if centered: lbl.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(lbl); return lbl

func _make_hud() -> void:
	ui_layer=CanvasLayer.new(); add_child(ui_layer)
	var root=Control.new(); root.name="HUD"; root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); root.mouse_filter=Control.MOUSE_FILTER_IGNORE; ui_layer.add_child(root)
	var title_p=_panel(root,Vector2(16,16),Vector2(285,76)); var titlebox=_vbox(title_p,2)
	_label(titlebox,"LUDHIANA  /  CITY ROADS",21,Color("f4d697"))
	district_label=_label(titlebox,"Old Ludhiana",18)

	var wallet=_panel(root,Vector2(1053,16),Vector2(211,89)); var wb=_vbox(wallet,2)
	money_label=_label(wb,"Rs. 0",26,Color("b8d8a0")); time_label=_label(wb,"08:48  •  0 jobs",16,Color("f4e5c7"))
	var job_p=_panel(root,Vector2(363,16),Vector2(550,67)); var jb=_vbox(job_p,2)
	job_card=job_p
	job_title=_label(jb,"FREE ROAM",18,Color("eac98a"),true)
	job_text=_label(jb,"Press 1, 2 or 3 to take a driving job.",15,Color("eee5cb"),true)
	var mp=_panel(root,Vector2(16,505),Vector2(197,197),Color("101b1bfa")); minimap=MapView.new(); minimap.custom_minimum_size=Vector2(171,171); minimap.setup(city,false); mp.add_child(minimap)
	var sp=_panel(root,Vector2(1024,582),Vector2(240,90)); var sb=_vbox(sp,2)
	type_label=_label(sb,"ON FOOT",17,Color("f3d398")); speed_label=_label(sb,"0 km/h",34,Color("fff7e6"))

	var ip=_panel(root,Vector2(360,600),Vector2(562,52),Color("101820ab")); var ib=_vbox(ip,0)
	interaction_label=_label(ib,"Walk to a vehicle  •  E to enter",20,Color("fff1c7"),true)
	var np=_panel(root,Vector2(360,658),Vector2(562,45),Color("10182088")); notice_label=_label(np,"Welcome to Punjab.",15,Color("f0e0b7"),true); notice_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if OS.has_feature("web") and DisplayServer.is_touchscreen_available():
		mp.position.y=331
		sp.position.y=422
		ip.position.y=551
		np.position.y=607
		np.position.x=252
		ip.position.x=252
	control_panel=_panel(root,Vector2(16,118),Vector2(265,272)); var cb=_vbox(control_panel,5)
	_label(cb,"CONTROLS",15,Color("e9c88a"))
	_label(cb,"WASD / arrows   Move or drive",14)
	_label(cb,"Mouse              Look around",14)
	_label(cb,"Shift / Space     Sprint / jump",14)
	_label(cb,"Space               Vehicle brake",14)
	_label(cb,"E                      Enter / exit",14)
	_label(cb,"M / C                Map / camera",14)
	_label(cb,"G                     Gill Motors paint",14)
	_label(cb,"4 / X                 Circuit / cancel",14)
	_label(cb,"1 / 2 / 3            Driving jobs",14)
	_label(cb,"H/T/L/R   Horn / time / lights / recover",14)
	_label(cb,"F1                    Hide controls",14,Color("b9c8b9"))
	map_panel=_panel(root,Vector2(312,18),Vector2(656,684),Color("142826fa")); var mb=_vbox(map_panel,5)
	_label(mb,"LUDHIANA     /     CITY MAP",24,Color("f5d396"),true)
	fullmap=MapView.new(); fullmap.setup(city,true); fullmap.custom_minimum_size=Vector2(628,592); mb.add_child(fullmap)
	_label(mb,"M / ESC  ·  Return to game       Yellow  ·  Job location",13,Color("e2d4b4"),true)
	map_panel.visible=false
	pause_panel=_panel(root,Vector2(390,194),Vector2(500,332),Color("152725fa")); var pb=_vbox(pause_panel,10)
	_label(pb,"CITY ROADS",35,Color("f0cd8d"),true)
	_label(pb,"GAME PAUSED",18,Color("9fb9a7"),true)
	_label(pb,"ESC  Resume      M  World map",19,Color("f2eee0"),true)
	_label(pb,"1   "+jobs[0].name+"\n2   "+jobs[1].name+"\n3   "+jobs[2].name,17,Color("e5d6ac"),true)
	_label(pb,"4   Street race    •    X   Cancel\nProgress saves after completed jobs.",14,Color("a6b9ab"),true)
	pause_panel.visible=false
	_update_hud()

func _toggle_map() -> void:
	ui_layer.visible=true; map_open=not map_open; map_panel.visible=map_open
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if map_open or paused else Input.MOUSE_MODE_CAPTURED
	_update_hud()

func _update_hud() -> void:
	var focus=player.position if current_car==null else current_car.position
	var heading=player.rotation.y if current_car==null else current_car.rotation.y
	district_label.text=city.district(city.get_cell(focus))
	job_card.visible=gate_index>=0 or job_index>=0 or show_controls
	money_label.text="Rs. %d"%cash; time_label.text="%s  •  %d jobs"%[_clock(),completed]
	if gate_index>=0:
		job_title.text="PB 10    /    %s    /    %.2f s"%["START" if gate_index==0 else "GATE %d / 8"%gate_index,race_time]
		job_text.text="%s    •    %d m    •    Best %s"%[NOTES[gate_index],focus.distance_to(target),"%.2f s"%record if record else "—"]
	elif job_index>=0:
		job_title.text=jobs[job_index].name.to_upper()
		var d=Vector2(target.x-focus.x,target.z-focus.z).length()
		job_text.text=("Pickup" if job_stage==0 else "Deliver")+"  •  %s  •  Rs. %d reward"%["%.1f km"%(d/1000.) if d>=1000. else "%d m"%int(d),jobs[job_index].reward]
	else:
		job_title.text="FREE ROAM"; job_text.text="1–3    Driving jobs   /   4    Race   /   E    Use"
	speed_label.get_parent().get_parent().visible=current_car!=null
	interaction_label.get_parent().get_parent().visible=show_controls or (current_car==null and nearest_car!=null)
	if current_car!=null:
		type_label.text=current_car.vehicle_type.to_upper(); speed_label.text="%d km/h"%int(absf(current_car.speed)*3.6)
		interaction_label.text="E Exit   •   Space Brake   •   H Horn"
	else:
		type_label.text="ON FOOT"; speed_label.text="%d km/h"%int(Vector2(player.velocity.x,player.velocity.z).length()*3.6)
		interaction_label.text=("Get in   /   " if DisplayServer.is_touchscreen_available() else "E  Enter ")+nearest_car.vehicle_type if nearest_car!=null else "Walk to a parked vehicle  ·  E to enter"
	if at_garage() and gate_index<0:
		interaction_label.get_parent().get_parent().visible=true
		interaction_label.text=("Paint" if DisplayServer.is_touchscreen_available() else "G   Gill Motors")+("   /   Next colour" if garage_unlocked else "   /   Unlock paint for Rs. 500")
	if current_car==null and market_near()!=null:
		var shop=market_near()
		interaction_label.get_parent().get_parent().visible=true
		interaction_label.text="E  /  Use    •    %s    •    Rs. %d    •    Sprint %ds"%[shop.item,shop.price,shop.duration]
	if boost>0:time_label.text="%s   •   Sprint %ds"%[_clock(),ceil(boost)]
	notice_label.get_parent().visible=notice_time>0. or show_controls
	notice_label.text=notice if notice_time>0. else "%.1f km travelled  ·  %d districts discovered"%[travel_distance/1000.,discovered.size()]
	var points: Array[Vector3]=[]
	for v in vehicles:
		if v.position.distance_to(focus)<400.: points.append(v.position)
	for m in [minimap,fullmap]:
		if patrol: m.police=Vector2(patrol.position.x,patrol.position.z)
		m.player_pos=focus; m.player_heading=heading; m.target=target; m.target_active=job_index>=0 or gate_index>=0; m.car_points=points; m.queue_redraw()

func _smoke_test() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	city.cycle=0.
	assert(city.phase(0)==2 and city.phase(1)==0)
	city.cycle=11.
	assert(city.phase(0)==1)
	city.street_tick(2.,player.position,22.)
	assert(city.phase(0)==0 and city.phase(1)==0 and city.lamp_pool[0].visible)
	city.street_tick(1.,player.position,10.)
	assert(city.phase(1)==2 and not city.lamp_pool[0].visible)
	assert(stop_signal(patrol,0,-1))
	city.cycle=0.
	assert(not stop_signal(patrol,0,-1))
	assert(city.loaded.size()>=9,"City failed to generate")
	assert(vehicles.size()>=6,"Starter vehicles missing")
	_find_nearest_car(player.position)
	assert(nearest_car!=null,"Could not find starter car")
	_interact()
	assert(current_car!=null,"Vehicle entry failed")
	assert(current_car.vehicle_type=="458 Italia" and current_car.wheel_nodes.size()==4 and current_car.coupe_body!=null,"Coupe not loaded")
	assert(player_model.bones.get_bone_count()>=13,"Player skeleton missing")
	assert(not player_model.visible,"Player should be hidden while driving")
	var before=current_car.position
	current_car.speed=7.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert(current_car.position.distance_to(before)>.02,"Vehicle movement failed")
	_select_job(0)
	current_car.speed=26.
	police_tick(1.4,current_car.position)
	assert(heat==1,"Patrol failed to respond")
	police_tick(8.,current_car.position+Vector3(0,0,140))
	assert(heat==0,"Pursuit did not expire")
	current_car.speed=0.
	current_car.position=jobs[0].pickup
	_check_job(current_car.position)
	assert(job_stage==1,"Pickup trigger failed")
	current_car.position=jobs[0].drop
	# Verify drop state without persisting a test reward.
	var previous_cash=cash; var previous_completed=completed
	_check_job(current_car.position)
	assert(job_index==-1 and cash>previous_cash,"Delivery trigger failed")
	var old_record=record
	race_start()
	race_tick(.1,COURSE[1])
	assert(gate_index==0)
	for point in COURSE: race_tick(9.,point)
	assert(gate_index==-1 and record>0 and cash==previous_cash+4350)
	var old_color=paint_index
	var owned=garage_unlocked
	garage_unlocked=false
	current_car.position=garage_pos
	cash=499
	garage()
	assert(cash==499 and not garage_unlocked)
	cash=500
	garage()
	garage()
	assert(cash==0 and garage_unlocked and current_car.paint_panel!=null and paint_index==(old_color+2)%6)
	paint_index=old_color
	garage_unlocked=owned
	record=old_record
	cash=previous_cash; completed=previous_completed; _save_progress()
	current_car.speed=0.; _interact()
	assert(current_car==null and player_model.visible,"Vehicle exit failed")
	city.request_chunks(Vector3(1740,0,1250))
	while not city.queue.is_empty(): city.stream_update(Vector3(1740,0,1250))
	assert(city.loaded.has(Vector2i(7,5)),"Map streaming failed")
	# Exercise all vehicle models, then clean test additions.
	for type in vehicle_types:
		var car=_spawn_car(type,Vector3(1740,.05,1250),0.,Color("af8058"))
		assert(car.model.get_child_count()>0,"Missing vehicle geometry")
		vehicles.erase(car); car.queue_free()
	_toggle_map(); assert(map_open,"Map toggle failed"); _toggle_map()
	print("SMOKE TEST PASS: garage, signals, night lamps, circuit gates and reward, player skeleton, coupe, pursuit and escape, city chunks, vehicle entry/exit, 8 vehicle types, pickup/drop, map streaming and world map")
	get_tree().quit(0)

var heat=0
var patrol
var evidence=[]
var speeding=0.
var cool=0.
var caught=0.
var grace=0.
var siren:AudioStreamPlayer
var patrol_label:Label
var response=0.
var emergency_light:OmniLight3D

func begin_patrol():
	patrol=_spawn_car("Patrol",Vector3(6,.12,24),0.,Color("f1f3ed"))
	patrol.collision_mask=1|4
	patrol.collision_layer=4
	patrol.speed=6.
	emergency_light=OmniLight3D.new()
	patrol.add_child(emergency_light)
	emergency_light.position.y=2.2
	emergency_light.omni_range=11.
	emergency_light.light_energy=4.8
	emergency_light.visible=false
	siren=AudioStreamPlayer.new()
	add_child(siren)
	var sound=AudioStreamWAV.new()
	sound.format=AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate=22050
	sound.loop_mode=AudioStreamWAV.LOOP_FORWARD
	sound.loop_end=22050
	var data=PackedByteArray()
	data.resize(44100)
	for i in 22050:
		var t=i/22050.
		var wave=TAU*790.*t-215.*cos(TAU*t)
		data.encode_s16(i*2,int(18000.*sin(wave)+3100.*sin(3.*wave)))
	sound.data=data
	siren.stream=sound
	siren.volume_db=-21.
	patrol_label=_label(district_label.get_parent(),"PATROL   /   80 km/h limit",14,Color("aacddc"))

func police_tick(dt,focus):
	grace=maxf(grace-dt,0.)
	var v=absf(current_car.speed)*3.6 if current_car else 0.
	if evidence.is_empty() or evidence.back().distance_to(focus)>3.:
		evidence.append(focus)
		if evidence.size()>100: evidence.pop_front()
	speeding=speeding+dt if v>80. else maxf(speeding-dt*2.,0.)
	var crash=current_car!=null and current_car.impact>9.
	if current_car and grace<=0. and (speeding>1.25 or crash):
		if heat==0:
			patrol.position=evidence[maxi(0,evidence.size()-15)]+Vector3.UP*.15
			if patrol.position.distance_to(focus)<12.:
				patrol.position=focus+current_car.transform.basis.z*19.+Vector3.UP*.18
			patrol.speed=12.
			response=0.
			if DisplayServer.get_name()!="headless": siren.play()
		heat=mini(3,heat+1)
		message("Police pursuit  /  "+("Collision" if crash else "Speeding")+"  /  Stop to pay or lose the patrol",4.)
		speeding=0.; grace=5.; cool=0.
	var gap=patrol.position.distance_to(focus)
	patrol.emergency=heat>0
	emergency_light.visible=patrol.emergency
	if patrol.emergency:emergency_light.light_color=Color("ff1914") if int(Time.get_ticks_msec()/185.)%2==0 else Color("1761ff")
	if heat==0:
		if mapped:
			patrol_label.text="PATROL   /   80 km/h limit"
			if gap>230.:
				patrol.position=city.nearest(focus+Vector3(74,0,34))[0]+Vector3.UP*.1
			follow_road(patrol,dt)
			patrol.speed=8.
			return
		if gap>205.:
			var cell=city.get_cell(focus)
			patrol.position=Vector3(cell.x*250.-4.,.2,focus.z+75.)
			patrol.rotation.y=0.
		patrol.speed=7. if not stop_signal(patrol,0,-1 if cos(patrol.rotation.y)>0 else 1) else 0.
		if absf(patrol.position.z)>2970.: patrol.rotation.y=PI if patrol.position.z<0. else 0.
		patrol_label.text="PATROL   /   80 km/h limit"
		return
	siren.volume_db=clampf(-15.-gap*.27,-42.,-15.)
	response+=dt
	var dest=focus
	for j in range(evidence.size()-1,-1,-1):
		if evidence[j].distance_to(patrol.position)<9.:
			dest=evidence[mini(j+2,evidence.size()-1)]
			break
	var delta=dest-patrol.position
	if delta.length()>.2: patrol.rotation.y=lerp_angle(patrol.rotation.y,atan2(-delta.x,-delta.z),minf(dt*6.,1.))
	patrol.speed=move_toward(patrol.speed,clampf((gap-4.)*2.3,0.,20.+heat*3.),dt*25.)
	caught=caught+dt if gap<11. and v<6. else 0.
	cool=cool+dt if gap>68. else maxf(0.,cool-dt)
	patrol_label.text="WANTED %d/3   %d m   Rs. %d"%[heat,int(gap),heat*150]
	patrol_label.add_theme_color_override("font_color",Color("ff916c"))
	if caught>=2.5 or cool>7. or response>100.:
		if caught>=2.5:
			var fine=mini(cash,heat*150)
			cash-=fine
			_save_progress()
			message("Stopped by police  /  Rs. %d paid"%fine if fine else "Stopped by police  /  Warning issued",5.)
		else: message("Pursuit ended",4.)
		siren.stop()
		heat=0;cool=0.;caught=0.;grace=8.;speeding=0.
		patrol_label.add_theme_color_override("font_color",Color("aacddc"))

func _make_engine():
	motor=AudioStreamPlayer.new()
	add_child(motor)
	var sound=AudioStreamWAV.new()
	sound.format=AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate=22050
	sound.loop_mode=AudioStreamWAV.LOOP_FORWARD
	sound.loop_end=22050
	var pcm=PackedByteArray()
	pcm.resize(44100)
	var noise=RandomNumberGenerator.new()
	noise.seed=37
	var rumble=0.
	for i in 22050:
		var t=i/22050.
		var a=TAU*54.*t+.13*sin(TAU*9*t)
		rumble=.84*rumble+.16*noise.randf_range(-1.,1.)
		var y=sin(a)+.56*sin(a*2.01-.54*TAU*t)+.33*sin(4*a)+.175*sin(7*a)+rumble*(.62+.39*cos(2*a))
		pcm.encode_s16(2*i,int(24000.*tanh(y)))
	sound.data=pcm
	motor.stream=sound
	motor.volume_db=-25.

# Start gate, bridge crossing, southern return and finish straight.
var COURSE=[Vector3(3,0,1),Vector3(-250,0,0),Vector3(-500,5.64,0),Vector3(-750,0,0),Vector3(-750,0,250),Vector3(-500,0,250),Vector3(-250,0,250),Vector3(0,0,250),Vector3(0,0,43)]
var NOTES=["Turn west","Straight onto bridge","Cross the deck","Left at junction","Left to east road","Straight","Straight","Left for finish","Finish"]
var gate_index=-1
var race_time=0.
var record=0.
var gantry:Node3D

func race_end():
	gate_index=-1
	if gantry: gantry.hide()

func gate_show():
	target=COURSE[gate_index]
	gantry.position=target
	gantry.rotation.y=-1.162 if mapped else (0 if gate_index in [0,4,8] else PI/2)
	gantry.show()

func race_start():
	if gate_index>=0:
		race_end()
		message("Circuit cancelled")
		return
	if current_car==null:
		message("Get in a car first, then select Race")
		return
	if not gantry:
		gantry=Node3D.new()
		add_child(gantry)
		for side in [-1,1]:
			for i in 8:
				var p=V.box(gantry,Vector3(9*side,.45+i*.9,0),Vector3(.34,.9,.34),Color.BLACK)
				if i%2==0: p.material_override=V.mat(Color("ffc32a"),.5,1.5)
		V.box(gantry,Vector3(0,7,0),Vector3(18.4,1.15,.35),Color("13212f"))
		for side in [-1,1]:
			V.sign(gantry,"PB 10     /     CITY SPRINT",Vector3(0,7,side*.2),0 if side==1 else PI,.61,Color("ffd767"))
		for i in 24:
			for j in 2:
				V.box(gantry,Vector3(i*.75-8.625,.088,j*.75),Vector3(.75,.024,.75),Color.WHITE if (i+j)%2 else Color.BLACK)
	job_index=-1
	mission_marker.hide()
	gate_index=0
	race_time=0.
	gate_show()
	message("Pass through the first gate to start the clock",4.)

func race_tick(dt,focus):
	if gate_index<0: return
	if gate_index>0: race_time+=dt
	var delta_pos=gantry.to_local(focus)
	if absf(delta_pos.x)>9. or absf(delta_pos.z)>3. or absf(delta_pos.y)>2.2: return
	gate_index+=1
	if gate_index<COURSE.size():
		gate_show()
		notice_time=0.
		return
	var best=record==0. or race_time<record
	if best: record=race_time
	var prize=3500 if race_time<=80. else (2200 if race_time<=110. else 1200)
	cash+=prize
	message("%s   %.2f s    /    +Rs. %d"%["PERSONAL BEST" if best else "FINISH",race_time,prize],8.)
	race_end()
	_save_progress()

var honk_time=0.
func walker(root,index):
	var actor=preload("res://scripts/actor.gd").new()
	actor.style=index%3
	actor.phase=traffic_rng.randf()
	root.add_child(actor)
	actor.outfit(index)
	return actor

func walker_tick(ped,dt,focus):
	var node=ped.node
	var near=node.position.distance_to(focus)
	var hurry=ped.get("hurry",0.)-dt
	if current_car and ((honk_time>0 and near<17.) or (near<10. and absf(current_car.speed)>4.)):
		hurry=1.6
		if (node.position-focus).dot(ped.direction)<0:ped.direction=-ped.direction
	ped.hurry=hurry
	var speed=ped.speed if hurry<=0. else 4.5
	if near<2. and current_car==null and (focus-node.position).dot(ped.direction)>.12:
		speed*=smoothstep(.78,1.83,near)
		if near<.91:ped.direction=-ped.direction
	if mapped and near<45.:
		for cart in stalls:
			if cart.pos.distance_to(node.position)<2. and (cart.pos-node.position).dot(ped.direction)>.12:
				ped.direction=-ped.direction
				break
	var proposed=node.position+ped.direction*speed*dt
	var cell=city.get_cell(proposed)
	var along_z=absf(ped.direction.z)>.5
	var distance=absf(proposed.z-cell.y*250.) if along_z else absf(proposed.x-cell.x*250.)
	var edge=city.road_width(cell.y if along_z else cell.x)*.5+4.2
	if mapped:edge=-1.
	if (distance<edge and distance<(absf(node.position.z-cell.y*250.) if along_z else absf(node.position.x-cell.x*250.))) or (proposed.distance_to(ped.origin)>(13. if mapped else 50.) and (proposed-ped.origin).dot(ped.direction)>0):
		ped.direction=-ped.direction
	else:node.position=proposed
	node.rotation.y=lerp_angle(node.rotation.y,atan2(-ped.direction.x,-ped.direction.z),minf(1.,dt*9.))
	node.visible=near<145.
	if node.visible:ped.body.step(dt,speed)

func line_distance(v,axis,direction):
	var cell=city.get_cell(v.position)
	if not city.controlled(cell):return INF
	var i=cell.y if axis==0 else cell.x
	var along=v.position.z if axis==0 else v.position.x
	return (i*250.-along)*direction-city.road_width(i)*.5-5.-v.length*.5

func stop_signal(v,axis,direction):
	var distance=line_distance(v,axis,direction)
	return distance>=-.7 and distance<maxf(5.,v.speed*v.speed/18.+2.) and (city.phase(axis)==0 or (city.phase(axis)==1 and distance>v.speed*v.speed/22.))

func traffic_goal(v):
	var goal=v.npc_speed
	var distance=line_distance(v,v.path_axis,v.npc_dir)
	if distance>=-.7 and city.phase(v.path_axis)!=2:
		if city.phase(v.path_axis)==0 or distance>v.speed*v.speed/22.:
			goal=minf(goal,sqrt(14.*maxf(0.,distance-.55)))
	var forward=-v.transform.basis.z
	for other in vehicles:
		if other==v:continue
		var gap=other.position-v.position
		var along=gap.dot(forward)
		if along<=0 or along>36. or absf(gap.dot(v.transform.basis.x))>(v.width+other.width)*.5+.24:continue
		var free=along-(v.length+other.length)*.5-2.1
		goal=minf(goal,sqrt(13.*maxf(0.,free)))
	if current_car==null:
		var gap=player.position-v.position
		if gap.dot(forward)>0 and absf(gap.dot(v.transform.basis.x))<v.width*.5+1.:
			goal=minf(goal,sqrt(14.*maxf(0.,gap.dot(forward)-v.length*.5-2.)))
	return goal

const COLORS=["cb2412","155bc4","f6b613","eeefe8","12171c","19795b"]
const PAINT_NAMES=["Rosso","Cobalt","Saffron","Pearl","Graphite","Emerald"]
var paint_index=0
var garage_unlocked=false
var garage_pos=Vector3(12.,0.,26.)
func at_garage():
	return current_car!=null and current_car.vehicle_type=="458 Italia" and current_car.position.distance_to(garage_pos)<5.5
func garage():
	if not at_garage():
		message("Gill Motors   /   Park the 458 in the turquoise bay near spawn",4.)
		return
	if absf(current_car.speed)>.6 or heat>0 or gate_index>=0:
		message("Stop and finish any race or pursuit first")
		return
	if not garage_unlocked:
		if cash<500:
			message("Paint shop   /   Earn Rs. 500 to unlock all finishes")
			return
		cash-=500
		garage_unlocked=true
	paint_index=(paint_index+1)%COLORS.size()
	current_car.respray(Color(COLORS[paint_index]))
	_save_progress()
	message("Gill Motors   /   "+PAINT_NAMES[paint_index]+"   /   Saved")

var tea
var stalls=[]
var boost=0.
func make_markets():
	for i in 3:
		var stall=StaticBody3D.new()
		add_child(stall)
		stall.position=Roads.START+Roads.EAST*(9+i*16)+Roads.SIDE*9.7 if mapped else Vector3(19,.14,[39,60,-39][i])
		stall.rotation.y=-2.733 if mapped else -PI/2
		var shade=[Color("bf391e"),Color("138570"),Color("e4a334")][i]
		var title=["CHAI  /  20","LASSI  /  35","FRUIT  /  50"][i]
		var metal=Color("a0a19b")
		V.collision_box(stall,Vector3(0,.6,0),Vector3(3,1.2,1.1))
		V.box(stall,Vector3(0,.63,0),Vector3(3,.76,1.1),shade)
		V.box(stall,Vector3(0,1,0),Vector3(3.1,.1,1.25),metal)
		for side in [-1,1]:
			V.cylinder(stall,Vector3(side*1.43,1.67,0),Vector3(.07,1.88,.07),metal)
			var wheel=V.cylinder(stall,Vector3(side*1.07,.32,.53),Vector3(.64,.12,.64),Color("25232a"))
			wheel.rotation.x=PI/2
			V.sphere(stall,Vector3(side*1.07,.32,.61),Vector3(.27,.27,.06),metal)
		for k in 12:
			V.box(stall,Vector3(-1.54+k*.28,2.65,0),Vector3(.28,.12,2.3),shade if k%2 else Color("fff0db"))
			V.box(stall,Vector3(-1.54+k*.28,2.54,1.1),Vector3(.28,.26,.08),shade if k%2 else Color("fff0db"))
		V.sign(stall,title,Vector3(0,.74,.57),0.,.29)
		if i==2:
			for j in 36:
				V.sphere(stall,Vector3(-1.25+(j%12)*.22,1.16,.33-floor(j/12.)*.24),Vector3.ONE*.22,[Color("ca3019"),Color("edad23"),Color("79a730")][int(j/12.)])
		else:
			for j in 7:V.cylinder(stall,Vector3(.32+j*.111,1.117,-.2),Vector3(.091,.14,.091),Color("eaddc9"))
			V.cylinder(stall,Vector3(-1.09,1.27,0),Vector3(.45,.43,.45),metal)
			V.cylinder(stall,Vector3(-1.09,1.495,0),Vector3(.5,.04,.5),Color("454342"))
		var actor=walker(stall,i+1)
		actor.position=Vector3(0,0,-.57)
		actor.rotation.y=PI
		if i==0:
			V.sign(stall,"MASALA CHAI    /    Rs. 20",Vector3(0,2.57,1.164),0.,.173)
		stalls.append({"actor":actor,"pos":stall.position,"price":[20,35,50][i],"duration":[30,60,100][i],"item":["Masala chai","Sweet lassi","Fruit plate"][i]})

func market_near():
	for stall in stalls:
		if stall.pos.distance_to(player.position)<3.25:return stall
	return null
func buy(stall):
	if cash<stall.price:
		message("Earn cash with a driving job first")
		return
	cash-=stall.price
	boost+=stall.duration
	_save_progress()
	if stall.item=="Fruit plate":
		message("Fruit plate   /   Hold Sprint for extra speed")
		return
	tea=preload("res://scripts/tea.gd").new()
	stall.actor.get_parent().add_child(tea)
	tea.serve(player,stall)
	player.position=tea.seat
	player.rotation.y=tea.counter.rotation.y
	player.velocity=Vector3.ZERO
	player_model.position.y=0.
	interaction_label.get_parent().get_parent().visible=false
	notice_label.get_parent().visible=false
	money_label.text="Rs. %d"%cash
	tea.play(0.)

func setup_drive():
	var home=Roads.START
	player.position=home+Roads.SIDE*6.-Roads.EAST*3.
	camera_yaw=-.79
	player.rotation.y=-1.162
	camera.position=player.position+Vector3(0,1.83,4.).rotated(Vector3.UP,camera_yaw)
	garage_pos=home+Roads.EAST*26.+Roads.SIDE*4.
	V.sign(self,"GILL MOTORS   /   G",garage_pos+Roads.SIDE*2.4+Vector3.UP*2.,-2.733,.42)
	_spawn_car("458 Italia",home+Roads.SIDE*2.3,-1.162,Color(COLORS[paint_index]))
	for j in 5:
		_spawn_car(vehicle_types[j],home-Roads.EAST*(14.+j*13.)+Roads.SIDE*3.6,-1.162,vehicle_colors[j])
	for j in 4:
		var traffic_car=_spawn_car(["SUV","Sedan","Auto Rickshaw","Hatchback"][j],home+Roads.EAST*(20+j*18)-Roads.SIDE*2,-1.162,vehicle_colors[j],true)
		traffic_car.speed=7.
	for j in 9:
		var root=Node3D.new()
		add_child(root)
		root.position=home+Roads.SIDE*(6.25+j%2)+Roads.EAST*(j*9-30)
		pedestrians.append({"node":root,"body":walker(root,j+1),"direction":Roads.EAST*(1 if j%2 else -1),"origin":root.position,"speed":1.3+j*.047})
	COURSE=[]
	for p in [Vector2(-7627,3738),Vector2(-7319,3594),Vector2(-7036,3480),Vector2(-6755,3364),Vector2(-6469,3214),Vector2(-6161,3124),Vector2(-5880,2976),Vector2(-5612,2866),Vector2(-5295,2744)]:
		COURSE.append(Vector3(p.x,0,p.y))
	NOTES=["Roll through start","Eastbound","Eastbound","Eastbound","Eastbound","Eastbound","Eastbound","Final stretch","Finish"]
	for i in 3:
		jobs[i].pickup=home+Roads.EAST*15
		jobs[i].name=["Mall Road Courier","Gill Road Freight","Chandigarh Road Express"][i]
		var p=city.road_names[["Mall Road","Gill Road","Chandigarh Road"][i]]
		jobs[i].drop=Vector3(p.x,0,p.y)
func follow_road(car,dt):
	var timer=car.get_meta("turn",0.)-dt
	if timer<=0.:
		var f=-car.transform.basis.z
		var hit=city.nearest(car.position+f*12.)
		var axis=hit[1]
		if axis.dot(f)<0:axis=-axis
		var desired=(hit[0]+axis*6.+Vector3(axis.z,0,-axis.x)*1.4-car.position).normalized()
		car.set_meta("aim",atan2(-desired.x,-desired.z))
		timer=.45
	car.set_meta("turn",timer)
	car.rotation.y=lerp_angle(car.rotation.y,car.get_meta("aim",car.rotation.y),dt*3.)
func drive_tick(dt,focus):
	for car in vehicles.duplicate():
		if car.traffic:
			if car.position.distance_to(focus)>325.:
				vehicles.erase(car)
				car.queue_free()
				continue
			follow_road(car,dt)
			car.speed_goal=traffic_goal(car)
			car.brake_on=car.speed_goal<car.speed-.5
		car.tick(dt)
	for ped in pedestrians:
		walker_tick(ped,dt,focus)
		if is_instance_valid(tea) and ped.node.position.distance_to(player.position)<2.65:ped.node.visible=false
	spawn_timer-=dt
	if spawn_timer>0:return
	spawn_timer=.85
	var streets=city.local_roads(focus)
	if streets.is_empty():return
	var count=0
	for car in vehicles:
		if car.traffic:count+=1
	for j in 12:
		var road=streets.pick_random()
		var pos=(road[0]+road[1])*.5
		if pos.distance_to(focus)<46 or pos.distance_to(focus)>200 or road[0].distance_to(road[1])<32:continue
		var axis=(road[1]-road[0]).normalized()
		var side=Vector3(axis.z,0,-axis.x)
		if road[2]>=9 and count<14:
			var npc=_spawn_car(vehicle_types.pick_random(),pos+side*1.4+Vector3.UP*.09,atan2(-axis.x,-axis.z),vehicle_colors.pick_random(),true)
			npc.speed=9.
			count+=1
		for ped in pedestrians:
			if ped.node.position.distance_to(focus)>255.:
				ped.origin=pos+side*(road[2]*.5+.7)+Vector3.UP*.04
				ped.node.position=ped.origin
				ped.direction=axis
				break
		if count>=14:break

func road_test():
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert(city.index.size()>3000)
	_find_nearest_car(player.position)
	_interact()
	assert(current_car and current_car.vehicle_type=="458 Italia")
	for i in 180:current_car.drive_input(1./60.,1.,0.,false)
	assert(current_car.speed>20. and current_car.speed<30.)
	var metres=0.
	for i in 180:
		metres+=current_car.speed/60.
		current_car.drive_input(1./60.,0.,0.,true)
	assert(current_car.speed==0. and metres>15. and metres<40.)
	print("Braking distance ",metres)
	_toggle_map()
	await get_tree().process_frame
	_toggle_map()
	_interact()
	var saved=cash
	cash=100
	player.position=stalls[0].pos-Roads.SIDE*2.
	_interact()
	assert(cash==80 and boost>0 and tea!=null)
	_interact()
	assert(cash==80)
	for i in 210:
		player_model.step(1./60.,0.)
		tea.vendor.step(1./60.,0.)
		tea.play(1./60.)
	print("Sip error ",tea.rim_error)
	assert(tea.rim_error<.025 and tea.cup.global_position.y>1.45 and tea.cup.rotation.x>.72)
	for i in 100:
		await get_tree().physics_frame
	assert(tea==null)
	cash=saved
	_save_progress()
	for key in city.road_names:
		var xy=city.road_names[key]
		var pos=Vector3(xy.x,0,xy.y)
		city.request_chunks(pos)
		while not city.queue.is_empty():city.stream_update(pos)
		assert(city.nearest(pos)[0].distance_to(pos)<5.)
	print("DRIVE PASS ",city.index.size()," tiles, car, map, chai")
	get_tree().quit()
