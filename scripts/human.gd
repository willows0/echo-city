extends RefCounted

static func ellipsoid(root: Node3D, p: Vector3, radii: Vector3, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 12
	mesh.rings = 8
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.scale = radii
	obj.position = p
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.87
	obj.material_override = mat
	root.add_child(obj)
	return obj

static func limb(root: Node3D, a: Vector3, b: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = a.distance_to(b) + radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 4
	obj.mesh = mesh
	obj.position = (a+b)*0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.85
	obj.material_override = mat
	root.add_child(obj)
	obj.quaternion = Quaternion(Vector3.UP, (b-a).normalized())
	return obj

static func joint(parent: Node3D, p: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = p
	parent.add_child(node)
	return node

static func build(root: Node3D, shirt: Color) -> Array[Node3D]:
	var skin := Color("bd947c")
	var pants := Color("39414b")
	var shoe := Color("292b2d")
	var hips := joint(root,Vector3.ZERO)
	var torso := joint(hips,Vector3(0,0.94,0))
	ellipsoid(hips,Vector3(0,0.93,0),Vector3(0.17,0.14,0.12),pants)
	ellipsoid(torso,Vector3(0,0.29,0),Vector3(0.21,0.30,0.125),shirt)
	ellipsoid(torso,Vector3(0,0.46,0),Vector3(0.23,0.13,0.12),shirt)
	limb(torso,Vector3(0,0.52,0),Vector3(0,0.62,0),0.060,skin)
	ellipsoid(torso,Vector3(0,0.70,0),Vector3(0.098,0.132,0.101),skin)
	ellipsoid(torso,Vector3(0,0.76,0.023),Vector3(0.102,0.075,0.100),Color("443a32"))
	ellipsoid(torso,Vector3(0,0.69,-0.099),Vector3(0.022,0.027,0.025),skin)
	# Collar, seams, ears and backpack straps add silhouette detail.
	ellipsoid(torso,Vector3(0,0.54,0),Vector3(0.092,0.043,0.087),shirt.darkened(0.24))
	var joints: Array[Node3D] = [hips,torso]
	for side in [-1,1]:
		ellipsoid(torso,Vector3(side*0.095,0.69,0),Vector3(0.021,0.033,0.022),skin)
		var thigh := joint(hips,Vector3(side*0.098,0.90,0))
		limb(thigh,Vector3(0,-0.045,0),Vector3(0,-0.36,0),0.081,pants)
		var knee := joint(thigh,Vector3(0,-0.40,0))
		ellipsoid(knee,Vector3.ZERO,Vector3(0.068,0.073,0.069),pants)
		limb(knee,Vector3(0,-0.045,0),Vector3(0,-0.36,0),0.062,pants)
		var ankle := joint(knee,Vector3(0,-0.40,0))
		ellipsoid(ankle,Vector3(0,-0.035,-0.065),Vector3(0.073,0.064,0.145),shoe)
		ellipsoid(ankle,Vector3(0,-0.079,-0.065),Vector3(0.075,0.019,0.145),Color("85837a"))
		var shoulder := joint(torso,Vector3(side*0.222,0.49,0))
		shoulder.rotation.z=side*0.12
		limb(shoulder,Vector3(0,-0.025,0),Vector3(0,-0.23,0),0.065,shirt)
		var elbow := joint(shoulder,Vector3(0,-0.27,0))
		limb(elbow,Vector3(0,-0.015,0),Vector3(0,-0.23,0),0.046,skin)
		ellipsoid(elbow,Vector3(0,-0.265,-0.012),Vector3(0.047,0.071,0.035),skin)
		joints.append_array([thigh,knee,ankle,shoulder,elbow])
	return joints

# Distance-driven gait: planted stance, lifted swing, articulated knees.
static func gait(joints: Array[Node3D], phase: float, blend: float, run_mix: float) -> void:
	if joints.size()!=12:
		return
	var stride:=lerpf(0.68,1.10,run_mix)
	var lift:=lerpf(0.12,0.25,run_mix)
	var bob:=lerpf(0.018,0.045,run_mix)
	joints[0].position.y=-0.025*blend+bob*blend*(1.0-cos(phase*2.0))
	joints[0].rotation.z=sin(phase)*0.024*blend
	joints[1].rotation.y=sin(phase)*0.09*blend
	joints[1].rotation.x=-lerpf(0.025,0.15,run_mix)*blend
	for leg in range(2):
		var idx:=2+leg*5
		var cycle:=fposmod(phase/TAU+float(leg)*0.5,1.0)
		var stance:=lerpf(0.60,0.49,run_mix)
		var forward:float
		var up:float
		if cycle<stance:
			forward=lerpf(stride*0.5,-stride*0.5,cycle/stance)
			up=0.0
		else:
			var s:float=(cycle-stance)/(1.0-stance)
			forward=lerpf(-stride*0.5,stride*0.5,s*s*(3.0-2.0*s))
			up=sin(s*PI)*lift
		forward*=blend
		up*=blend
		var down:=clampf(0.79+joints[0].position.y-up,0.37,0.799)
		var reach:=clampf(Vector2(forward,down).length(),0.05,0.799)
		var bend:=2.0*acos(clampf(reach/0.8,0.0,1.0))
		var hip:=atan2(forward,down)+bend*0.5
		joints[idx].rotation.x=hip
		joints[idx+1].rotation.x=-bend
		joints[idx+2].rotation.x=-hip+bend
		var arm_swing:float=-cos(cycle*TAU)*lerpf(0.30,0.62,run_mix)*blend
		joints[idx+3].rotation.x=arm_swing
		joints[idx+4].rotation.x=lerpf(0.10,0.85,run_mix)*blend+maxf(0.0,arm_swing)*0.20
