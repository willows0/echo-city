extends CharacterBody3D
const Human = preload("res://scripts/human.gd")
const Assets = preload("res://scripts/urban_assets.gd")
var locomotion: AnimationPlayer
var move_input := Vector2.ZERO
var look_yaw := 0.0
var look_pitch := -0.06
var camera: Camera3D
var camera_target:=Vector3.ZERO
var camera_ready:=false
var last_manual_look:=0.0
var follow_camera:=true
var avatar: Node3D
var joints: Array[Node3D] = []
var active := false
var running := false
var phase := 0.0
var gait_blend := 0.0
var run_blend := 0.0
var blink_targets:Array[Dictionary]=[]
var blink_wait:=3.2
var blink_elapsed:=-1.0
var blink_rng:=RandomNumberGenerator.new()

func _ready() -> void:
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.30
	shape.height = 1.78
	collider.shape = shape
	collider.position.y = 0.89
	add_child(collider)
	avatar = Node3D.new()
	add_child(avatar)
	locomotion=Assets.person("hero_makehuman",avatar)
	if locomotion==null:
		locomotion=Assets.person("hero_scan",avatar)
	if locomotion==null:
		locomotion=Assets.person("hero",avatar)
	if locomotion==null:
		joints=Human.build(avatar,Color("526b72"))
	blink_rng.randomize()
	collect_blink_targets(avatar)
	print("ECHO_BLINK_TARGETS ",blink_targets.size())
	floor_snap_length=0.28
	camera = Camera3D.new()
	camera.fov=60
	camera.keep_aspect=Camera3D.KEEP_HEIGHT
	camera.near=0.12
	camera.far=260.0
	camera.cull_mask=1048575
	add_child(camera)
	camera.top_level=true
	camera.make_current()
	update_camera(false)

func turn(delta: Vector2) -> void:
	last_manual_look=1.6
	look_yaw -= delta.x*0.004
	look_pitch = clampf(look_pitch-delta.y*0.0025,-0.22,0.15)

func _physics_process(dt: float) -> void:
	last_manual_look=maxf(0.0,last_manual_look-dt)
	if not is_on_floor():
		velocity.y -= 16.0*dt
	else:
		velocity.y = -0.5
	var input := move_input
	if active:
		input += Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	else:
		input = Vector2.ZERO
	input = input.limit_length()
	if input.length()<0.12:
		input=Vector2.ZERO
	else:
		input=input.normalized()*clampf((input.length()-0.12)/0.88,0.0,1.0)
	var direction := Vector3(input.x,0,input.y).rotated(Vector3.UP,look_yaw)
	var sprint := running or Input.is_physical_key_pressed(KEY_SHIFT)
	var speed := 3.05 if sprint else 1.30
	var horizontal:=Vector2(velocity.x,velocity.z)
	var desired_velocity:=Vector2(direction.x,direction.z)*speed
	if horizontal.length()>0.3 and desired_velocity.length()>0.3:
		var turn_amount:=absf(horizontal.normalized().angle_to(desired_velocity.normalized()))
		desired_velocity*=lerpf(1.0,0.42,smoothstep(0.55,2.4,turn_amount))
	var acceleration:=(3.8 if sprint else 3.2) if direction.length()>0.05 else 4.8
	horizontal=horizontal.move_toward(desired_velocity,acceleration*dt)
	velocity.x=horizontal.x
	velocity.z=horizontal.y
	var before:=global_position
	move_and_slide()
	# Keep the player within the authored district, not the distant scenery.
	global_position.x=clampf(global_position.x,-58.0,58.0)
	global_position.z=clampf(global_position.z,-73.0,48.0)
	var travelled:=Vector2(global_position.x-before.x,global_position.z-before.z).length()
	var actual_speed:=travelled/maxf(dt,0.0001)
	if actual_speed>0.08 and direction.length()>0.05:
		avatar.rotation.y=lerp_angle(avatar.rotation.y,atan2(-velocity.x,-velocity.z),1.0-exp(-8.0*dt))
	if follow_camera and last_manual_look<=0.0 and actual_speed>0.15 and input.y<-0.35 and absf(input.x)<0.30:
		look_yaw=lerp_angle(look_yaw,avatar.rotation.y,1.0-exp(-2.2*dt))
	gait_blend=lerpf(gait_blend,clampf(actual_speed/0.85,0.0,1.0),1.0-exp(-10.0*dt))
	run_blend=lerpf(run_blend,clampf((actual_speed-1.42)/1.63,0.0,1.0),1.0-exp(-5.0*dt))
	var cycle_distance:=lerpf(1.13,2.24,run_blend)
	phase=fposmod(phase+travelled/cycle_distance*TAU,TAU)
	if locomotion!=null:
		Assets.animate(locomotion,actual_speed,sprint,dt)
	else:
		Human.gait(joints,phase,gait_blend,run_blend)
	if global_position.y < -2.0:
		global_position=Vector3(0,0.15,12)
		velocity=Vector3.ZERO
	update_blink(dt)
	update_camera()

func update_camera(use_collision:=true) -> void:
	var target:=global_position+Vector3(0,1.20,0)
	var orbit:=Basis.from_euler(Vector3(look_pitch,look_yaw,0))
	var desired:=target+orbit*Vector3(0.36,0.18,3.8)
	if use_collision:
		var ray:=PhysicsRayQueryParameters3D.create(target,desired,1,[get_rid()])
		var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			desired=hit["position"]+(target-desired).normalized()*0.22
	if not camera_ready or not use_collision:
		camera_target=desired
		camera_ready=true
	else:
		camera_target=camera_target.lerp(desired,1.0-exp(-14.0*get_physics_process_delta_time()))
		if camera_target.distance_to(target)>desired.distance_to(target)+0.25:
			camera_target=desired
	camera.global_position=camera_target
	camera.look_at(target+Vector3(0,0.08,0)+orbit*Vector3(0.22,0,0),Vector3.UP)

func recenter_camera() -> void:
	look_yaw=avatar.rotation.y
	look_pitch=-0.06
	last_manual_look=0.0
	camera_ready=false

func orient_to_view() -> void:
	avatar.rotation.y=look_yaw

func in_district(p:Vector3) -> bool:
	return absf(p.x)<=58.0 and p.z>=-73.0 and p.z<=48.0 and p.y>=-0.1 and p.y<4.0

func collect_blink_targets(node:Node) -> void:
	if node is MeshInstance3D:
		var inst:=node as MeshInstance3D
		if inst.mesh!=null:
			for label in [&"blink_left",&"blink_right"]:
				var index:=inst.find_blend_shape_by_name(label)
				if index>=0:
					blink_targets.append({"mesh":inst,"index":index})
	for child in node.get_children():
		collect_blink_targets(child)

func update_blink(dt:float) -> void:
	if blink_targets.is_empty():
		return
	var value:=0.0
	if blink_elapsed<0.0:
		blink_wait-=dt
		if blink_wait<=0.0:
			blink_elapsed=0.0
	else:
		blink_elapsed+=dt
		var u:=blink_elapsed/0.18
		if u>=1.0:
			blink_elapsed=-1.0
			blink_wait=blink_rng.randf_range(2.6,5.8)
		else:
			value=smoothstep(0.0,1.0,u/0.36 if u<0.36 else (1.0-u)/0.64)
	for item in blink_targets:
		var inst:=item["mesh"] as MeshInstance3D
		if is_instance_valid(inst):
			inst.set_blend_shape_value(int(item["index"]),value)
