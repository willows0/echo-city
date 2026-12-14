extends RefCounted

static var cache: Dictionary = {}

static func instance_model(key:String, parent:Node3D) -> Node3D:
	var path:="res://assets/urban/"+key+".glb"
	if not ResourceLoader.exists(path):
		return null
	if not cache.has(key):
		cache[key]=load(path)
	var scene:=cache[key] as PackedScene
	if scene==null:
		return null
	var model:=scene.instantiate() as Node3D
	if model==null:
		return null
	parent.add_child(model)
	return model

static func find_anim(node:Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var result:=find_anim(child)
		if result!=null:
			return result
	return null

static func clip(ap:AnimationPlayer, wanted:String) -> StringName:
	if ap==null:
		return &""
	for name in ap.get_animation_list():
		if String(name).get_slice("/",String(name).get_slice_count("/")-1).to_lower().trim_suffix("_loop")==wanted:
			return StringName(name)
	return &""

static func person(key:String,parent:Node3D) -> AnimationPlayer:
	var model:=instance_model(key,parent)
	if model==null:
		return null
	var ap:=find_anim(model)
	if clip(ap,"idle")==&"" or clip(ap,"walk")==&"" or clip(ap,"run")==&"":
		model.queue_free()
		return null
	# Correct orientation observed in Android screenshot: no extra half turn.
	model.rotation.y=PI if key=="hero_real" else 0.0
	if key=="hero_real":
		fit_person(model,1.77)
	for name in ap.get_animation_list():
		var anim:=ap.get_animation(name)
		if anim!=null:
			anim.loop_mode=Animation.LOOP_LINEAR
	ap.play(clip(ap,"idle"))
	return ap

static func animate(ap:AnimationPlayer,speed:float) -> void:
	if ap==null:
		return
	var wanted:="idle" if speed<0.10 else ("run" if speed>2.25 else "walk")
	var name:=clip(ap,wanted)
	if name==&"":
		return
	if ap.current_animation!=name:
		ap.play(name,0.28)
	ap.speed_scale=1.0 if wanted=="idle" else clampf(speed/(3.5 if wanted=="run" else 1.3),0.35,1.50)

static func collect_mesh_bounds(root:Node3D,node:Node,boxes:Array[AABB]) -> void:
	if node is MeshInstance3D:
		var mesh_node:=node as MeshInstance3D
		if mesh_node.mesh!=null:
			boxes.append((root.global_transform.affine_inverse()*mesh_node.global_transform)*mesh_node.get_aabb())
	for child in node.get_children():
		collect_mesh_bounds(root,child,boxes)

static func fit_person(model:Node3D,height:float) -> void:
	var boxes:Array[AABB]=[]
	collect_mesh_bounds(model,model,boxes)
	if boxes.is_empty():
		return
	var bounds:=boxes[0]
	for i in range(1,boxes.size()):
		bounds=bounds.merge(boxes[i])
	if bounds.size.y<0.2 or bounds.size.y>10.0:
		return
	var ratio:=height/bounds.size.y
	model.scale=Vector3.ONE*ratio
	model.position.y=-bounds.position.y*ratio
