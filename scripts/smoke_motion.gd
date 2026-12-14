extends SceneTree

func _initialize() -> void:
	call_deferred("verify_motion")

func verify_motion() -> void:
	var scene:=load("res://scenes/main.tscn") as PackedScene
	var city:=scene.instantiate()
	root.add_child(city)
	await physics_frame
	var player=city.player
	if not is_instance_valid(player) or not is_instance_valid(player.locomotion):
		print("ECHO_MOTION_FAIL missing original rig")
		quit(1)
		return
	var selected:=String(player.locomotion.get_meta("echo_asset","unknown"))
	if selected!="hero_makehuman":
		print("ECHO_MOTION_FAIL MakeHuman candidate failed to load")
		quit(1)
		return
	print("ECHO_TEST_HERO ",selected)
	if player.blink_targets.is_empty():
		print("ECHO_MOTION_FAIL missing blink morphs")
		quit(1)
		return
	city.begin()
	player.look_yaw=0.0
	player.position=Vector3(0,0.12,12)
	player.move_input=Vector2(0,-1)
	for i in range(65):
		await physics_frame
	var walk:=String(player.locomotion.current_animation).to_lower()
	var walk_speed:float=Vector2(player.velocity.x,player.velocity.z).length()
	player.running=true
	for i in range(65):
		await physics_frame
	var run:=String(player.locomotion.current_animation).to_lower()
	var run_speed:float=Vector2(player.velocity.x,player.velocity.z).length()
	player.move_input=Vector2.ZERO
	player.running=false
	for i in range(50):
		await physics_frame
	var idle:=String(player.locomotion.current_animation).to_lower()
	if not "idle" in idle:
		print("ECHO_MOTION_FAIL did not return to idle: ",idle)
		quit(1)
		return
	print("ECHO_IDLE_OK ",idle)
	var sk:=find_skeleton(player.avatar)
	if sk==null:
		print("ECHO_MOTION_FAIL missing skeleton")
		quit(1)
		return
	var l:=sk.find_bone("ball_l")
	var r:=sk.find_bone("ball_r")
	var fl:=sk.find_bone("foot_l")
	var fr:=sk.find_bone("foot_r")
	if min(min(l,r),min(fl,fr))<0:
		print("ECHO_MOTION_FAIL missing foot bones")
		quit(1)
		return
	var left:Vector3=player.avatar.to_local(sk.to_global(sk.get_bone_global_pose(l).origin))
	var right:Vector3=player.avatar.to_local(sk.to_global(sk.get_bone_global_pose(r).origin))
	var ankle_left:Vector3=player.avatar.to_local(sk.to_global(sk.get_bone_global_pose(fl).origin))
	var ankle_right:Vector3=player.avatar.to_local(sk.to_global(sk.get_bone_global_pose(fr).origin))
	var width:=absf(left.x-right.x)
	var ld:=left-ankle_left
	var rd:=right-ankle_right
	var ly:=rad_to_deg(atan2(absf(ld.x),absf(ld.z)))
	var ry:=rad_to_deg(atan2(absf(rd.x),absf(rd.z)))
	print("ECHO_IDLE_STANCE width_m=",width," toe_yaw_l=",ly," toe_yaw_r=",ry)
	if width<0.12 or width>0.29 or ly>15.0 or ry>15.0:
		print("ECHO_MOTION_FAIL idle stance outside target")
		quit(1)
		return
	print("ECHO_MOTION_RESULT walk=",walk," speed=",walk_speed," run=",run," speed=",run_speed)
	if not "walk" in walk or not "run" in run or run_speed<walk_speed+0.8 or run_speed>3.2:
		print("ECHO_MOTION_FAIL locomotion transition")
		quit(1)
		return
	if player.in_district(Vector3(90,0,0)) or not player.in_district(Vector3(0,0.12,12)):
		print("ECHO_MOTION_FAIL district bounds")
		quit(1)
		return
	print("ECHO_MOTION_OK")
	quit()

func find_skeleton(node:Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found:=find_skeleton(child)
		if found!=null:
			return found
	return null
