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

static func build(root: Node3D, shirt: Color) -> Array[Node3D]:
	var skin := Color("bd947c")
	var pants := Color("39414b")
	var shoe := Color("292b2d")
	ellipsoid(root,Vector3(0,1.25,0),Vector3(0.23,0.31,0.13),shirt)
	ellipsoid(root,Vector3(0,0.94,0),Vector3(0.19,0.16,0.13),pants)
	limb(root,Vector3(0,1.45,0),Vector3(0,1.55,0),0.065,skin)
	ellipsoid(root,Vector3(0,1.64,0),Vector3(0.105,0.14,0.10),skin)
	ellipsoid(root,Vector3(0,1.72,0.025),Vector3(0.109,0.08,0.10),Color("443a32"))
	ellipsoid(root,Vector3(0,1.63,-0.103),Vector3(0.025,0.035,0.03),skin)
	var joints: Array[Node3D] = []
	for side in [-1,1]:
		var leg := Node3D.new()
		leg.position = Vector3(side*0.105,0.92,0)
		root.add_child(leg)
		limb(leg,Vector3.ZERO,Vector3(0,-0.40,0),0.085,pants)
		limb(leg,Vector3(0,-0.42,0),Vector3(0,-0.82,0),0.063,pants)
		ellipsoid(leg,Vector3(0,-0.85,-0.045),Vector3(0.075,0.065,0.14),shoe)
		joints.append(leg)
		var arm := Node3D.new()
		arm.position = Vector3(side*0.235,1.44,0)
		root.add_child(arm)
		limb(arm,Vector3.ZERO,Vector3(side*0.025,-0.24,0),0.066,shirt)
		limb(arm,Vector3(side*0.025,-0.27,0),Vector3(side*0.035,-0.49,-0.025),0.048,skin)
		ellipsoid(arm,Vector3(side*0.035,-0.53,-0.025),Vector3(0.05,0.075,0.042),skin)
		joints.append(arm)
	return joints
