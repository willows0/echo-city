extends SkeletonModifier3D
# Conservative two-bone correction in skeleton space. Preserve ankle height,
# forward stride, foot orientation and both segment lengths.
var chains:Array[Vector3i]=[]
var initialized:=false
var running_weight:=0.0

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
		print("ECHO_STANCE_CHAINS ",chains.size())
	if chains.size()!=2:
		return
	var c0:=chains[0]
	var c1:=chains[1]
	var a:=sk.get_bone_global_pose(c0.z).origin
	var b:=sk.get_bone_global_pose(c1.z).origin
	var scale_x:=maxf(sk.global_basis.x.length(),0.001)
	var width:=absf(a.x-b.x)*scale_x
	var limit:=lerpf(0.19,0.24,running_weight)
	if width<=limit:
		return
	var middle:=(a.x+b.x)*0.5
	var half_target:=limit/(2.0*scale_x)
	var max_adjust:=0.08/scale_x
	for chain in chains:
		var old:=sk.get_bone_global_pose(chain.z).origin
		var goal:=old
		goal.x=move_toward(old.x,middle+signf(old.x-middle)*half_target,max_adjust)
		solve_leg(sk,chain,goal)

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
	var new_knee:=thigh.origin+axis*along+bend_plane.normalized()*sqrt(maxf(0.0,upper_len*upper_len-along*along))
	var new_foot:=thigh.origin+axis*dist
	var thigh_delta:=Basis(Quaternion(u.normalized(),(new_knee-thigh.origin).normalized()))
	var knee_delta:=Basis(Quaternion(l.normalized(),(new_foot-new_knee).normalized()))
	sk.set_bone_global_pose(chain.x,Transform3D(thigh_delta*thigh.basis,thigh.origin))
	sk.set_bone_global_pose(chain.y,Transform3D(knee_delta*knee.basis,new_knee))
	sk.set_bone_global_pose(chain.z,Transform3D(foot.basis,new_foot))
