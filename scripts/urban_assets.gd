extends RefCounted

static var cache: Dictionary = {}
const Stance = preload("res://scripts/stance_modifier.gd")
const HeroMotion = preload("res://scripts/hero_motion_data.gd")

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
	model.rotation.y=PI if key=="hero_real" or key=="hero_makehuman" else 0.0
	ap.set_meta("echo_asset",key)
	print("ECHO_PERSON_ASSET ",key)
	if key=="hero_scan" or key=="hero_makehuman":
		fit_person(model,1.77)
	if key=="hero_makehuman":
		ap.set_meta("echo_model_scale",model.scale.x)
		refine_materials(model)
	if key=="hero_real":
		fit_person(model,1.77)
		var sk:=find_skeleton(model)
		if sk!=null:
			var stance:=Stance.new()
			stance.name="EchoStance"
			stance.forward_reference=parent
			sk.add_child(stance)
			ap.set_meta("echo_stance",stance)
	for name in ap.get_animation_list():
		var anim:=ap.get_animation(name)
		if anim!=null:
			anim.loop_mode=Animation.LOOP_LINEAR
	ap.play(clip(ap,"idle"))
	return ap

static func animate(ap:AnimationPlayer,speed:float,force_run:=false,dt:=0.016667) -> void:
	if ap==null:
		return
	var previous:=String(ap.get_meta("echo_motion","idle"))
	var wanted:="idle"
	if speed>0.14 or (previous!="idle" and speed>0.07):
		wanted="run" if (force_run and speed>1.85) or speed>2.35 or (previous=="run" and speed>1.65) else "walk"
	ap.set_meta("echo_motion",wanted)
	if ap.has_meta("echo_stance"):
		var stance=ap.get_meta("echo_stance")
		if is_instance_valid(stance):
			stance.running_weight=clampf((speed-1.30)/2.0,0.0,1.0)
	var name:=clip(ap,wanted)
	if name==&"":
		return
	if ap.current_animation!=name:
		var old_position:=ap.current_animation_position if ap.is_playing() else 0.0
		var old_length:=ap.current_animation_length if ap.is_playing() else 0.0
		var preserve_phase:=previous!="idle" and wanted!="idle" and old_length>0.0
		ap.play(name,0.34 if wanted=="run" else 0.32)
		if preserve_phase:
			ap.seek(fposmod(old_position/old_length,1.0)*ap.get_animation(name).length,false)
	var target_rate:=1.0
	if wanted!="idle":
		var anim:=ap.get_animation(name)
		var cycle_distance:=2.15 if wanted=="run" else 1.16
		target_rate=clampf(speed*anim.length/cycle_distance,0.55 if wanted=="run" else 0.10,1.65)
		if String(ap.get_meta("echo_asset",""))=="hero_makehuman":
			var nominal:float=HeroMotion.RUN_SPEED if wanted=="run" else HeroMotion.WALK_SPEED
			nominal*=float(ap.get_meta("echo_model_scale",1.0))
			target_rate=clampf(speed/maxf(nominal,0.1),0.08,2.0)
	ap.speed_scale=lerpf(ap.speed_scale,target_rate,1.0-exp(-10.0*dt))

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

static func find_skeleton(node:Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var result:=find_skeleton(child)
		if result!=null:
			return result
	return null

static func refine_materials(node:Node) -> void:
	if node is MeshInstance3D:
		var inst:=node as MeshInstance3D
		if inst.mesh!=null:
			for i in range(inst.mesh.get_surface_count()):
				var source:=inst.get_active_material(i) as StandardMaterial3D
				if source==null:
					continue
				var m:=source.duplicate() as StandardMaterial3D
				var label:=(String(source.resource_name)+" "+String(inst.name)).to_lower()
				m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				if "hoodie" in label or "jeans" in label:
					m.metallic=0.0
					m.roughness=0.9
					m.metallic_specular=0.22
					if m.normal_texture!=null:
						m.normal_enabled=true
						m.normal_scale=0.45 if "jeans" in label else 0.72
				elif "skin" in label or "body" in label:
					m.metallic=0.0
					m.roughness=0.72
					m.metallic_specular=0.24
				inst.set_surface_override_material(i,m)
	for child in node.get_children():
		refine_materials(child)
