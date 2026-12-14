extends CharacterBody3D
const Human = preload("res://scripts/human.gd")
var move_input := Vector2.ZERO
var look_yaw := 0.0
var look_pitch := -0.18
var pivot: Node3D
var avatar: Node3D
var joints: Array[Node3D] = []
var active := false
var running := false
var phase := 0.0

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
	joints = Human.build(avatar,Color("526b72"))
	pivot = Node3D.new()
	pivot.position.y = 1.50
	add_child(pivot)
	var arm := SpringArm3D.new()
	arm.spring_length = 4.0
	arm.margin = 0.16
	arm.add_excluded_object(get_rid())
	pivot.add_child(arm)
	var camera := Camera3D.new()
	camera.fov = 68
	camera.current = true
	arm.add_child(camera)

func turn(delta: Vector2) -> void:
	look_yaw -= delta.x*0.004
	look_pitch = clampf(look_pitch-delta.y*0.003,-0.70,0.10)

func _physics_process(dt: float) -> void:
	if not is_on_floor():
		velocity.y -= 16.0*dt
	else:
		velocity.y = -0.5
	pivot.rotation = Vector3(look_pitch,look_yaw,0)
	var input := move_input
	if active:
		input += Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	else:
		input = Vector2.ZERO
	input = input.limit_length()
	var direction := Vector3(input.x,0,input.y).rotated(Vector3.UP,look_yaw)
	var sprint := running or Input.is_physical_key_pressed(KEY_SHIFT)
	var speed := 4.7 if sprint else 1.8
	velocity.x = move_toward(velocity.x,direction.x*speed,12.0*dt)
	velocity.z = move_toward(velocity.z,direction.z*speed,12.0*dt)
	if direction.length()>0.05:
		avatar.rotation.y = lerp_angle(avatar.rotation.y,atan2(-direction.x,-direction.z),12.0*dt)
		phase += dt*(10.0 if sprint else 6.0)
	var strength := minf(Vector2(velocity.x,velocity.z).length()/speed,1.0)
	var swing := sin(phase)*strength*0.55
	for i in range(joints.size()):
		joints[i].rotation.x = lerpf(joints[i].rotation.x,swing*(1.0 if i==0 or i==3 else -1.0),minf(dt*14.0,1.0))
	move_and_slide()
