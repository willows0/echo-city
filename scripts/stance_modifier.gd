extends SkeletonModifier3D
# Conservative two-bone correction in skeleton space. Preserve ankle height,
# forward stride and both segment lengths; correct ankle yaw separately.
var chains:Array[Vector3i]=[]
var initialized:=false
var running_weight:=0.0
var forward_reference:Node3D
var toe_bones:Dictionary={}
var rest_forward:=Vector3.ZERO

func _process_modification() -> void:
	var sk:=get_skeleton()
	if sk==null:
		return
	if not initialized:
		initialized=true
		for i in range(sk.get_bone_count()):
			var name:=String(sk.get_bone_name(i)).to_lower().replace("_","").replace(".","").replace("-","")
			if not ("foot" in name or "ankle" in name) or "toe" in name or "end" in name or "ik" in name:
				continue
			var lower:=sk.get_bone_parent(i)
			if lower<0:
				continue
			var upper:=sk.get_bone_parent(lower)
			if upper<0:
				continue
			var low_name:=String(sk.get_bone_name(lower)).to_lower()
			var up_name:=String(sk.get_bone_name(upper)).to_lower()
			if not ("leg" in low_name or "shin" in low_name or "calf" in low_name or "knee" in low_name):
				continue
			if not ("leg" in up_name or "thigh" in up_name):
				continue
			chains.append(Vector3i(upper,lower,i))
		for chain in chains:
			var toe:=find_toe(sk,chain.z)
			if toe>=0:
				toe_bones[chain.z]=toe
				var d:=sk.get_bone_global_rest(toe).origin-sk.get_bone_global_rest(chain.z).origin
				if d.length_squared()>0.00000001:
					rest_forward+=d.normalized()
		print("ECHO_ANKLE_RIG chains=",chains.size()," toes=",toe_bones.size())
	if chains.size()!=2:
		return
	var c0:=chains[0]
	var c1:=chains[1]
	var a:=sk.get_bone_global_pose(c0.z).origin
	var b:=sk.get_bone_global_pose(c1.z).origin
	var right:Vector3=forward_reference.global_transform.basis.x.normalized() if is_instance_valid(forward_reference) else Vector3.RIGHT
	var world_a:=sk.to_global(a)
	var world_b:=sk.to_global(b)
	var width:=absf((world_a-world_b).dot(right))
	var limit:=lerpf(0.18,0.23,running_weight)
	var middle:=(world_a+world_b)*0.5
	for chain in chains:
		var old:=sk.get_bone_global_pose(chain.z).origin
		var goal_world:=sk.to_global(old)
		if width>limit:
			var lateral:=(goal_world-middle).dot(right)
			var target:=clampf(lateral,-limit*0.5,limit*0.5)
			goal_world+=right*clampf(target-lateral,-0.09,0.09)
		solve_leg(sk,chain,sk.to_local(goal_world))
	align_feet(sk)

func solve_leg(sk:Skeleton3D,chain:Vector3i,goal:Vector3) -> void:
	var thigh:=sk.get_bone_global_pose(chain.x)
	var knee:=sk.get_bone_global_pose(chain.y)
	var foot:=sk.get_bone_global_pose(chain.z)
	var u:=knee.origin-thigh.origin
	var l:=foot.origin-knee.origin
	var upper_len:=u.length()
	var lower_len:=l.length()
	if minf(upper_len,lower_len)<0.001:
		return
	var line:=goal-thigh.origin
	if line.length()<0.001:
		return
	var axis:=line.normalized()
	var dist:=clampf(line.length(),absf(upper_len-lower_len)+0.0001,upper_len+lower_len-0.0001)
	var along:=(upper_len*upper_len-lower_len*lower_len+dist*dist)/(2.0*dist)
	var bend_plane:=u-axis*u.dot(axis)
	if bend_plane.length_squared()<0.0000001:
		return
	# Use the character's forward direction as a knee pole, not the
	# original outward knee angle. Retain the original degree of flexion.
	if is_instance_valid(forward_reference):
		var forward:Vector3=-forward_reference.global_transform.basis.z
		var pole:Vector3=sk.global_transform.basis.inverse()*forward
		pole-=axis*pole.dot(axis)
		if pole.length_squared()>0.000001:
			var corrected:=bend_plane.normalized().lerp(pole.normalized(),0.72)
			if corrected.length_squared()>0.000001:
				bend_plane=corrected.normalized()
	var new_knee:=thigh.origin+axis*along+bend_plane.normalized()*sqrt(maxf(0.0,upper_len*upper_len-along*along))
	var new_foot:=thigh.origin+axis*dist
	var thigh_delta:=Basis(Quaternion(u.normalized(),(new_knee-thigh.origin).normalized()))
	var knee_delta:=Basis(Quaternion(l.normalized(),(new_foot-new_knee).normalized()))
	sk.set_bone_global_pose(chain.x,Transform3D(thigh_delta*thigh.basis,thigh.origin))
	sk.set_bone_global_pose(chain.y,Transform3D(knee_delta*knee.basis,new_knee))
	sk.set_bone_global_pose(chain.z,Transform3D(foot.basis,new_foot))

func find_toe(sk:Skeleton3D,foot:int) -> int:
	var best:=-1
	var closest:=INF
	var origin:=sk.get_bone_global_rest(foot).origin
	for i in range(sk.get_bone_count()):
		var bone_name:=String(sk.get_bone_name(i)).to_lower()
		if not ("toe" in bone_name or "ball" in bone_name) or "end" in bone_name or "ik" in bone_name:
			continue
		var parent:=sk.get_bone_parent(i)
		while parent>=0 and parent!=foot:
			parent=sk.get_bone_parent(parent)
		if parent!=foot:
			continue
		var distance:=origin.distance_to(sk.get_bone_global_rest(i).origin)
		if distance>0.0001 and distance<closest:
			closest=distance
			best=i
	return best

func align_feet(sk:Skeleton3D) -> void:
	if not is_instance_valid(forward_reference) or toe_bones.size()!=2:
		return
	var f:Vector3=-forward_reference.global_transform.basis.z
	f.y=0.0
	if f.length_squared()<0.0001:
		return
	f=f.normalized()
	var authored:=sk.global_transform.basis*rest_forward
	authored.y=0.0
	if authored.length_squared()>0.0001 and authored.dot(f)<0.0:
		f=-f
	var local_up:Vector3=(sk.global_transform.basis.inverse()*Vector3.UP).normalized()
	var limit_yaw:=deg_to_rad(4.0)
	for chain in chains:
		var foot:=chain.z
		var toe:int=toe_bones[foot]
		var pose:=sk.get_bone_global_pose(foot)
		var toe_pose:=sk.get_bone_global_pose(toe)
		var world_dir:=sk.global_transform.basis*(toe_pose.origin-pose.origin)
		world_dir.y=0.0
		if world_dir.length_squared()<0.000001:
			continue
		world_dir=world_dir.normalized()
		var angle:=f.signed_angle_to(world_dir,Vector3.UP)
		# Preserve pitch (heel lift) and foot position; limit excessive yaw.
		var desired:=clampf(angle,-limit_yaw,limit_yaw)
		var correction:=clampf(desired-angle,-deg_to_rad(35.0),deg_to_rad(35.0))
		pose.basis=Basis(local_up,correction)*pose.basis
		sk.set_bone_global_pose(foot,pose)
