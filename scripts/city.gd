extends Node3D
const Player = preload("res://scripts/player.gd")
const Human = preload("res://scripts/human.gd")
const Assets = preload("res://scripts/urban_assets.gd")
const SAVE_PATH = "user://echo_city_v1.json"
const QUESTS = [
	{"title":"Il messaggio misterioso","place":"Piazza Aurora","pos":Vector3(4.4,0,-12),"speaker":"Nora","dialog":"Il messaggio era mio. Ho trovato una fotografia di una stazione che non compare più sulle mappe. Elia, il fotografo, sa qualcosa. Cercalo alla Galleria Nord."},
	{"title":"La fotografia","place":"Galleria Nord","pos":Vector3(34.4,0,-24),"speaker":"Elia","dialog":"Questa fotografia risale al 1998. Sul retro c'è scritto AURORA. La biblioteca conserva i vecchi progetti della metropolitana. Chiedi a Sofia."},
	{"title":"Una città dimenticata","place":"Biblioteca Civica","pos":Vector3(-34.4,0,-24),"speaker":"Sofia","dialog":"Aurora era un progetto per conservare i ricordi della città. Ho trovato il simbolo della sua chiave: un sole, una luna e tre stelle."},
	{"title":"Il codice Aurora","place":"Ingresso della stazione","pos":Vector3(4.4,0,-54),"speaker":"Terminale Aurora","dialog":"Archivio civico Echo: seleziona il simbolo indicato nel documento della biblioteca."}
]
var player: Player
var quest := 0
var marker: Label3D
var hud: Control
var quest_label: Label
var distance_label: Label
var clock_label: Label
var interact_button: Button
var panel: PanelContainer
var panel_title: Label
var panel_text: Label
var panel_actions: VBoxContainer
var knob: Panel
var move_finger := -1
var look_finger := -1
var move_origin := Vector2.ZERO
var modal := false
var elapsed := 0.0
var rng := RandomNumberGenerator.new()
var mats := {}
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var day_time := 13.0
var started := false
var run_toggle:Button
var traffic:Array[Dictionary]=[]
var contact_shadows: Array[Dictionary] = []
var shadow_material: ShaderMaterial
var shadow_mesh: PlaneMesh
var pedestrians: Array[Dictionary] = []
var facade_material: ShaderMaterial
var road_material: ShaderMaterial
var pavement_material: ShaderMaterial
var physical_road: StandardMaterial3D
var physical_paving: StandardMaterial3D
var physical_stone: StandardMaterial3D
var skyline_glass:Array[Transform3D]=[]
var skyline_frames:Array[Transform3D]=[]
var windows: MultiMeshInstance3D
var window_transforms: Array[Transform3D] = []

func _ready() -> void:
	rng.seed=4192
	create_world()
	player=Player.new()
	add_child(player)
	player.position=Vector3(0,0.1,12)
	load_game()
	player.orient_to_view()
	player.update_camera(false)
	add_contact_shadow(player,0.80,0.60,0.36)
	marker=sign3d("",Vector3.ZERO,42)
	marker.modulate=Color("f4d396")
	create_hud()
	update_quest()
	show_panel("ECHO CITY","I segreti della metropoli\n\nUna fotografia. Un messaggio sconosciuto. Una città che ha dimenticato il suo passato.\n\nSegui l'indicatore. Joystick a sinistra, visuale a destra.",[["Continua" if started else "Inizia l'avventura",begin]])

func begin() -> void:
	started=true
	close_panel()
	save_game()

func material(color: Color) -> StandardMaterial3D:
	var key:=color.to_html()
	if not mats.has(key):
		var m:=StandardMaterial3D.new()
		m.albedo_color=color
		m.roughness=0.85
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		mats[key]=m
	return mats[key]

func block(pos: Vector3,size: Vector3,color: Color,solid:=false) -> MeshInstance3D:
	var obj:=MeshInstance3D.new()
	var mesh:=BoxMesh.new()
	mesh.size=size
	obj.mesh=mesh
	obj.material_override=material(color)
	obj.position=pos
	add_child(obj)
	if solid:
		var body:=StaticBody3D.new()
		obj.add_child(body)
		var shape:=CollisionShape3D.new()
		var box:=BoxShape3D.new()
		box.size=size
		shape.shape=box
		body.add_child(shape)
	return obj

func cylinder(pos: Vector3,r:float,h:float,color:Color) -> void:
	var obj:=MeshInstance3D.new()
	var mesh:=CylinderMesh.new()
	mesh.top_radius=r
	mesh.bottom_radius=r
	mesh.height=h
	mesh.radial_segments=10
	obj.mesh=mesh
	obj.material_override=material(color)
	obj.position=pos
	add_child(obj)

func sign3d(words:String,pos:Vector3,size:=38) -> Label3D:
	var lab:=Label3D.new()
	lab.text=words
	lab.font_size=size
	lab.pixel_size=0.009
	lab.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	lab.outline_size=5
	lab.position=pos
	add_child(lab)
	return lab

func create_world() -> void:
	env=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.background_color=Color("9fb9cd")
	var sky:=Sky.new()
	sky_mat=ProceduralSkyMaterial.new()
	sky_mat.sky_top_color=Color("527a9c")
	sky_mat.sky_horizon_color=Color("d4d8d8")
	sky_mat.ground_bottom_color=Color("575b60")
	sky_mat.ground_horizon_color=Color("c4c6c6")
	var cloud_sky:=ShaderMaterial.new()
	cloud_sky.shader=preload("res://shaders/urban_sky.gdshader")
	sky.sky_material=cloud_sky
	env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("d4dfe8")
	env.ambient_light_energy=0.76
	env.adjustment_enabled=true
	env.adjustment_brightness=1.0
	env.adjustment_contrast=1.02
	env.adjustment_saturation=0.96
	var world:=WorldEnvironment.new()
	world.environment=env
	add_child(world)
	sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-42,-40,0)
	sun.light_energy=1.1
	sun.shadow_enabled=true
	sun.shadow_bias=0.12
	sun.shadow_normal_bias=1.1
	sun.directional_shadow_max_distance=45.0
	add_child(sun)
	shadow_mesh=PlaneMesh.new()
	shadow_mesh.size=Vector2.ONE
	shadow_material=ShaderMaterial.new()
	shadow_material.shader=preload("res://shaders/contact_shadow.gdshader")
	var surface_shader:=preload("res://shaders/urban_surface.gdshader")
	facade_material=ShaderMaterial.new()
	facade_material.shader=surface_shader
	facade_material.set_shader_parameter("tint",Color("a59e90"))
	facade_material.set_shader_parameter("surface_type",2)
	road_material=ShaderMaterial.new()
	road_material.shader=surface_shader
	road_material.set_shader_parameter("tint",Color("55595e"))
	road_material.set_shader_parameter("surface_type",0)
	pavement_material=ShaderMaterial.new()
	pavement_material.shader=surface_shader
	pavement_material.set_shader_parameter("tint",Color("a5a29b"))
	pavement_material.set_shader_parameter("surface_type",1)
	physical_road=photo_material("asphalt",0.65,Color("aaa8a4"))
	physical_paving=photo_material("paving",0.36,Color("c4c0b9"))
	physical_stone=photo_material("stone",0.35,Color.WHITE)
	var outskirts:=block(Vector3(0,-0.36,-15),Vector3(460,0.60,460),Color("62686a"))
	outskirts.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ground:=block(Vector3(0,-0.25,-15),Vector3(156,0.5,160),Color("4b4d50"),true)
	# Original procedural asphalt, small grain, no external assets.
	var noise:=FastNoiseLite.new()
	noise.seed=4192
	noise.frequency=0.19
	var tex:=NoiseTexture2D.new()
	tex.width=256
	tex.height=256
	tex.noise=noise
	tex.seamless=true
	var asphalt:=StandardMaterial3D.new()
	asphalt.albedo_color=Color("626468")
	asphalt.albedo_texture=tex
	asphalt.uv1_scale=Vector3(75,75,1)
	asphalt.roughness=0.97
	if physical_road!=null:
		ground.material_override=physical_road
	else:
		ground.material_override=road_material
	for x in [-60,-30,0,30,60]:
		for z in range(-85,63,5):
			block(Vector3(x,0.012,z),Vector3(0.12,0.02,2.1),Color("c4c3b9"))
	for z in [-60,-30,0,30]:
		for x in range(-72,73,5):
			block(Vector3(x,0.014,z),Vector3(2.1,0.02,0.12),Color("c4c3b9"))
	for x in [-45,-15,15,45]:
		for z in [-75,-45,-15,15,45]:
			var pavement:=block(Vector3(x,0.055,z),Vector3(23,0.11,23),Color("aaa8a1"),true)
			if physical_paving!=null:
				pavement.material_override=physical_paving
			else:
				pavement.material_override=pavement_material
			for dx in [-5.7,5.7]:
				for dz in [-5.7,5.7]:
					if x==15 and z==-15:
						plaza_garden(Vector3(x+dx,0.11,z+dz))
					elif abs(x)==15 and z==-15 and dx*x<0 and dz<0:
						tree(Vector3(x+dx,0.11,z+dz))
					else:
						building(Vector3(x+dx,0.11,z+dz))
	for x in [-30,0,30]:
		for z in [-30,0,30]:
			for i in range(-3,4):
				block(Vector3(x+i*0.9,0.017,z+4.0),Vector3(0.46,0.02,2.8),Color("deddd4"))
	for z in [-50,-20,10,40]:
		for x in [-34,-4,26,56]:
			cylinder(Vector3(x,2.2,z),0.07,4.4,Color("55595a"))
			block(Vector3(x+0.38,4.35,z),Vector3(0.85,0.13,0.26),Color("53595c"))
			block(Vector3(x+0.64,4.27,z),Vector3(0.32,0.035,0.19),Color("e7debd"))
			block(Vector3(x,0.32,z+2),Vector3(1.6,0.10,0.42),Color("756451"))
	for i in range(24):
		var angle:=TAU*float(i)/24.0
		var distance:=rng.randf_range(92.0,108.0)
		var center:=Vector3(cos(angle)*distance,0,sin(angle)*distance-15)
		skyline_tower(center,rng.randf_range(10.0,16.0),rng.randi_range(7,17),i)
	batch_skyline(skyline_glass,Vector3(1.0,1.0,1.0),Color("5a7180"))
	batch_skyline(skyline_frames,Vector3(1.0,1.0,1.0),Color("b1b8b8"))
	for x in [-77,77]:
		block(Vector3(x,2,-15),Vector3(1,4,160),Color.WHITE,true).visible=false
	for z in [-94,64]:
		block(Vector3(0,2,z),Vector3(156,4,1),Color.WHITE,true).visible=false
	for i in range(3):
		var p:Vector3=QUESTS[i]["pos"]
		var npc:=Node3D.new()
		npc.position=p
		add_child(npc)
		npc.rotation.y=PI/2 if p.x>0 else -PI/2
		add_contact_shadow(npc,0.75,0.55,0.32)
		person_collision(npc)
		var actor:=Assets.person(["nora","elia","nora"][i],npc)
		if actor==null:
			Human.build(npc,[Color("8a6957"),Color("516b80"),Color("746379")][i])
		sign3d(QUESTS[i]["place"],p+Vector3(2.8,2.4,0),32)
	block(Vector3(4.4,0.55,-54),Vector3(0.55,1.1,0.35),Color("575d60"))
	block(Vector3(4.4,1.17,-54),Vector3(0.60,0.35,0.30),Color("3a4b51"))
	for i in range(6):
		var npc:=Node3D.new()
		npc.position=Vector3([-25.5,-4.5,4.5,25.5,34.5,-34.5][i],0,-67+i*14)
		add_child(npc)
		add_contact_shadow(npc,0.72,0.54,0.31)
		var actor:=Assets.person(["hero","nora","elia"][i%3],npc)
		var rig:Array[Node3D]=[]
		if actor==null:
			rig=Human.build(npc,Color.from_hsv(rng.randf(),0.20,0.53))
		var origin:=npc.position
		pedestrians.append({"node":npc,"rig":rig,"actor":actor,"origin":origin,"phase":float(i)*0.31})
	street_details()
	street_upgrade()
	road_details()
	create_traffic()
	# Batch windows: one mesh submission instead of thousands of nodes.
	windows=MultiMeshInstance3D.new()
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	var mesh:=BoxMesh.new()
	mesh.size=Vector3(1.0,1.35,0.04)
	mm.mesh=mesh
	mm.instance_count=window_transforms.size()
	for i in range(window_transforms.size()):
		mm.set_instance_transform(i,window_transforms[i])
	windows.multimesh=mm
	var glass:=StandardMaterial3D.new()
	glass.cull_mode=BaseMaterial3D.CULL_DISABLED
	glass.albedo_color=Color("415560")
	glass.metallic=0.25
	glass.roughness=0.28
	windows.material_override=glass
	add_child(windows)

func building(p:Vector3) -> void:
	var floors:=rng.randi_range(2,7)
	var h:=float(floors)*3.1
	var w:=rng.randf_range(7.5,9.0)
	var palette:=[Color("969a98"),Color("b8ad99"),Color("8d969b"),Color("b1a59c")]
	var tint:Color=palette[rng.randi_range(0,3)]
	# Replace the nearest buildings with textured mesh scenes, retaining the footprint.
	if absf(p.x)<23.0 and p.z>-65.0 and p.z<38.0:
		var variant:=int(absf(p.x)+absf(p.z))%2
		var real_model:=Assets.instance_model("block1" if variant==0 else "block2",self)
		if real_model!=null:
			var size:=model_extent(real_model)
			if size.x<0.1 or size.y<0.1 or size.z<0.1:
				size=Vector3(14.72,13.61,23.18) if variant==0 else Vector3(11.22,12.61,19.98)
			real_model.position=p
			real_model.scale=Vector3(w/size.x,h/size.y,w/size.z)
			if p.x<0.0:
				real_model.rotation.y=PI/2
				real_model.scale=Vector3(w/size.x,h/size.y,w/size.z)
			else:
				real_model.rotation.y=-PI/2
			var bounds:=block(p+Vector3(0,h/2,0),Vector3(w,h,w),Color.WHITE,true)
			bounds.visible=false
			return
	var facade:=block(p+Vector3(0,h/2,0),Vector3(w,h,w),tint,true)
	var custom:=facade_material.duplicate() as ShaderMaterial
	custom.set_shader_parameter("tint",tint)
	if physical_stone!=null:
		var wall:=physical_stone.duplicate() as StandardMaterial3D
		wall.albedo_color=tint.lightened(0.18)
		facade.material_override=wall
	else:
		facade.material_override=custom
	if absf(p.x)<11.0 and p.z>-50.0 and p.z<25.0:
		storefront(p,w)
	block(p+Vector3(0,h+0.12,0),Vector3(w+0.16,0.24,w+0.16),Color("63696a"))
	for floor_i in range(floors):
		var y:=float(floor_i)*3.1+1.65
		for side in [-1,1]:
			for c in [-2.4,0.0,2.4]:
				window_transforms.append(Transform3D(Basis.IDENTITY,p+Vector3(c,y,side*(w/2+0.025))))
				window_transforms.append(Transform3D(Basis(Vector3.UP,PI/2),p+Vector3(side*(w/2+0.025),y,c)))
	block(p+Vector3(0,1.12,w/2+0.04),Vector3(1.25,2.24,0.09),Color("344249"))
	block(p+Vector3(0,2.42,w/2+0.18),Vector3(1.85,0.14,0.55),Color("6b6d69"))

func tree(p:Vector3) -> void:
	var real_tree:=Assets.instance_model("street_tree",self)
	if real_tree!=null:
		real_tree.position=p
		var tree_scale:=rng.randf_range(0.82,1.08)
		real_tree.scale=Vector3.ONE*tree_scale
		real_tree.rotation.y=rng.randf_range(0,TAU)
		return
	cylinder(p+Vector3(0,1.3,0),0.16,2.6,Color("766657"))
	for i in range(4):
		var crown:=MeshInstance3D.new()
		var mesh:=SphereMesh.new()
		mesh.radius=0.95
		mesh.height=1.9
		mesh.radial_segments=10
		mesh.rings=6
		crown.mesh=mesh
		crown.position=p+Vector3(cos(i*1.6)*0.55,2.7+float(i%2)*0.45,sin(i*1.6)*0.55)
		crown.material_override=material(Color("596b47"))
		add_child(crown)

func style(color:Color,radius:=12) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=color
	s.set_corner_radius_all(radius)
	s.content_margin_left=16
	s.content_margin_right=16
	s.content_margin_top=10
	s.content_margin_bottom=10
	return s

func button(title:String) -> Button:
	var b:=Button.new()
	b.text=title
	b.custom_minimum_size=Vector2(105,54)
	b.add_theme_font_size_override("font_size",22)
	b.add_theme_stylebox_override("normal",style(Color("34444f")))
	b.add_theme_stylebox_override("pressed",style(Color("816a49")))
	b.focus_mode=Control.FOCUS_NONE
	return b

func anchor(c:Control,a:Vector4,m:Vector4) -> void:
	c.anchor_left=a.x
	c.anchor_top=a.y
	c.anchor_right=a.z
	c.anchor_bottom=a.w
	c.offset_left=m.x
	c.offset_top=m.y
	c.offset_right=m.z
	c.offset_bottom=m.w

func create_hud() -> void:
	var layer:=CanvasLayer.new()
	add_child(layer)
	hud=Control.new()
	layer.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var info:=PanelContainer.new()
	hud.add_child(info)
	info.mouse_filter=Control.MOUSE_FILTER_IGNORE
	anchor(info,Vector4(0,0,0,0),Vector4(14,12,440,92))
	info.add_theme_stylebox_override("panel",style(Color(0.08,0.11,0.14,0.87)))
	var v:=VBoxContainer.new()
	info.add_child(v)
	v.mouse_filter=Control.MOUSE_FILTER_IGNORE
	quest_label=Label.new()
	quest_label.add_theme_font_size_override("font_size",25)
	quest_label.modulate=Color("e9cf9a")
	v.add_child(quest_label)
	distance_label=Label.new()
	distance_label.add_theme_font_size_override("font_size",20)
	v.add_child(distance_label)
	clock_label=Label.new()
	hud.add_child(clock_label)
	anchor(clock_label,Vector4(1,0,1,0),Vector4(-190,12,-16,42))
	clock_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var phone:=button("Telefono")
	hud.add_child(phone)
	anchor(phone,Vector4(1,0,1,0),Vector4(-180,48,-16,102))
	phone.pressed.connect(show_phone)
	var full:=button("Schermo intero")
	hud.add_child(full)
	anchor(full,Vector4(1,0,1,0),Vector4(-180,108,-16,162))
	full.pressed.connect(func():DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN))
	var recenter:=button("Visuale")
	hud.add_child(recenter)
	anchor(recenter,Vector4(1,1,1,1),Vector4(-150,-230,-24,-174))
	recenter.pressed.connect(player.recenter_camera)
	interact_button=button("Parla / Interagisci")
	hud.add_child(interact_button)
	anchor(interact_button,Vector4(1,1,1,1),Vector4(-250,-96,-24,-26))
	interact_button.pressed.connect(interact)
	run_toggle=button("Corri")
	run_toggle.toggle_mode=true
	hud.add_child(run_toggle)
	anchor(run_toggle,Vector4(1,1,1,1),Vector4(-160,-168,-24,-108))
	run_toggle.toggled.connect(func(enabled:bool):
		player.running=enabled
		run_toggle.text="Cammina" if enabled else "Corri"
	)
	var stick:=Panel.new()
	hud.add_child(stick)
	anchor(stick,Vector4(0,1,0,1),Vector4(28,-204,204,-28))
	stick.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stick.add_theme_stylebox_override("panel",style(Color(0.12,0.15,0.17,0.48),88))
	knob=Panel.new()
	stick.add_child(knob)
	knob.mouse_filter=Control.MOUSE_FILTER_IGNORE
	knob.size=Vector2(72,72)
	knob.position=Vector2(52,52)
	knob.add_theme_stylebox_override("panel",style(Color(0.8,0.83,0.84,0.67),36))
	panel=PanelContainer.new()
	hud.add_child(panel)
	anchor(panel,Vector4(0.5,0.5,0.5,0.5),Vector4(-320,-215,320,215))
	panel.add_theme_stylebox_override("panel",style(Color("18232b"),18))
	var content:=VBoxContainer.new()
	content.add_theme_constant_override("separation",14)
	panel.add_child(content)
	panel_title=Label.new()
	panel_title.add_theme_font_size_override("font_size",32)
	panel_title.modulate=Color("e8cc94")
	panel_title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	content.add_child(panel_title)
	panel_text=Label.new()
	panel_text.add_theme_font_size_override("font_size",23)
	panel_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	panel_text.size_flags_vertical=Control.SIZE_EXPAND_FILL
	content.add_child(panel_text)
	panel_actions=VBoxContainer.new()
	content.add_child(panel_actions)
	panel.hide()

func show_panel(title:String,body:String,actions:Array) -> void:
	modal=true
	player.active=false
	player.move_input=Vector2.ZERO
	player.running=false
	run_toggle.set_pressed_no_signal(false)
	run_toggle.text="Corri"
	move_finger=-1
	look_finger=-1
	knob.position=Vector2(52,52)
	panel_title.text=title
	panel_text.text=body
	for c in panel_actions.get_children():
		panel_actions.remove_child(c)
		c.queue_free()
	for action in actions:
		var b:=button(action[0])
		b.pressed.connect(action[1])
		panel_actions.add_child(b)
	panel.show()

func close_panel() -> void:
	modal=false
	panel.hide()
	player.active=true

func show_phone() -> void:
	if modal:
		return
	var body:="Archivio Echo\nMissioni completate: %d / %d" % [quest,QUESTS.size()]
	if quest<QUESTS.size():
		body+="\n\nProssima tappa: "+QUESTS[quest]["place"]
	if quest>=3:
		body+="\n\nIndizio: un sole, una luna e tre stelle."
	show_panel("Telefono",body,[["Torna in Piazza Aurora",return_to_district],["Crediti grafici",show_credits],["Chiudi",close_panel]])

func interact() -> void:
	if modal or quest>=QUESTS.size():
		return
	if player.position.distance_to(QUESTS[quest]["pos"])>4.5:
		return
	var q:Dictionary=QUESTS[quest]
	if quest==3:
		show_panel(q["speaker"],q["dialog"],[["Sole, luna e tre stelle",finish_quest],["Due lune e un fulmine",wrong_answer],["Una stella e due soli",wrong_answer]])
	else:
		show_panel(q["speaker"],q["dialog"],[["Continua",finish_quest]])

func wrong_answer() -> void:
	show_panel("Codice non riconosciuto","Rileggi l'indizio della biblioteca nel telefono.",[["Riprova",retry_answer],["Torna in città",close_panel]])

func retry_answer() -> void:
	close_panel()
	interact()

func finish_quest() -> void:
	quest+=1
	update_quest()
	save_game()
	if quest==QUESTS.size():
		show_panel("Capitolo 1 completato","L'archivio contiene migliaia di ricordi dei cittadini. Il progetto Echo non è mai stato chiuso.",[["Esplora la città",close_panel]])
	else:
		close_panel()

func update_quest() -> void:
	if quest>=QUESTS.size():
		marker.hide()
		quest_label.text="Esplorazione libera"
		return
	marker.position=QUESTS[quest]["pos"]+Vector3(0,2.65,0)
	marker.text="◆ "+QUESTS[quest]["place"]
	quest_label.text="%02d · %s" % [quest+1,QUESTS[quest]["title"]]

func _process(dt:float) -> void:
	if not modal:
		update_traffic(dt)
	if not modal:
		update_pedestrians(dt)
	update_contact_shadows()
	if quest<QUESTS.size():
		var delta:Vector3=QUESTS[quest]["pos"]-player.position
		var distance:=Vector2(delta.x,delta.z).length()
		var relative:=wrapf(atan2(-delta.x,-delta.z)-player.look_yaw,-PI,PI)
		var arrow:="AVANTI" if abs(relative)<0.6 else ("SINISTRA" if relative>0 else "DESTRA")
		if abs(relative)>2.6:
			arrow="INDIETRO"
		distance_label.text="%s  %s  ·  %d m" % [arrow,QUESTS[quest]["place"],int(distance)]
		interact_button.visible=distance<4.2 and not modal
	else:
		distance_label.text="Capitolo 1 completato"
		interact_button.hide()
	if not modal:
		day_time=11.0 if day_time>=14.5 else day_time+dt*0.006
		elapsed+=dt
		if elapsed>15.0:
			elapsed=0.0
			if started:
				save_game()
	var daylight:=clampf(sin((day_time-6.0)*PI/12.0),0.0,1.0)
	sun.light_energy=0.12+daylight*1.18
	sun.light_color=Color("e5c4a4").lerp(Color("fff3dc"),daylight)
	sun.rotation_degrees=Vector3(-maxf(10.0,daylight*75.0),35.0+(day_time-12.0)*12.0,0)
	env.ambient_light_energy=0.40+daylight*0.48
	env.background_color=Color("26394f").lerp(Color("a9c1d5"),daylight)
	clock_label.text="%02d:%02d · Aurora · 0.2.4" % [int(day_time),int(fmod(day_time,1.0)*60)]

func _unhandled_input(event:InputEvent) -> void:
	if modal:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_E:
			interact()
		elif event.keycode==KEY_M:
			show_phone()
	if event is InputEventScreenTouch and event.pressed:
		if event.position.x<get_viewport().get_visible_rect().size.x*0.48 and event.position.y>get_viewport().get_visible_rect().size.y*0.42 and move_finger==-1:
			move_finger=event.index
			move_origin=event.position
		elif look_finger==-1:
			look_finger=event.index
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_RIGHT)!=0:
		player.turn(event.relative)

func _input(event:InputEvent) -> void:
	if not is_instance_valid(player) or not is_instance_valid(knob) or modal:
		return
	if event is InputEventScreenTouch and not event.pressed:
		if event.index==move_finger:
			move_finger=-1
			player.move_input=Vector2.ZERO
			knob.position=Vector2(52,52)
		if event.index==look_finger:
			look_finger=-1
	if event is InputEventScreenDrag:
		if event.index==move_finger:
			player.move_input=((event.position-move_origin)/72.0).limit_length()
			knob.position=Vector2(52,52)+player.move_input*52.0
		elif event.index==look_finger:
			player.turn(event.relative)

func save_game() -> void:
	var file:=FileAccess.open(SAVE_PATH,FileAccess.WRITE)
	if file:
		var p:Vector3=player.position
		file.store_string(JSON.stringify({"quest":quest,"pos":[p.x,p.y,p.z],"yaw":player.look_yaw,"time":day_time,"started":started}))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file:=FileAccess.open(SAVE_PATH,FileAccess.READ)
	if not file:
		return
	var data=JSON.parse_string(file.get_as_text())
	if not data is Dictionary:
		return
	quest=clampi(int(data.get("quest",0)),0,QUESTS.size())
	var pos=data.get("pos",[])
	if pos is Array and pos.size()==3:
		player.position=Vector3(clampf(float(pos[0]),-75,75),clampf(float(pos[1]),0.1,4),clampf(float(pos[2]),-92,62))
	player.look_yaw=float(data.get("yaw",0))
	if not player.in_district(player.position):
		player.position=Vector3(0,0.12,12)
		player.look_yaw=0.0
	day_time=clampf(float(data.get("time",13)),11.0,14.0)
	started=bool(data.get("started",false))

func _notification(what:int) -> void:
	if (what==NOTIFICATION_APPLICATION_PAUSED or what==NOTIFICATION_WM_CLOSE_REQUEST) and is_instance_valid(player) and started:
		save_game()

# Small-scale street furniture, parked vehicles and a civic plaza.
func street_details() -> void:
	for p in [Vector3(-3.9,0,7),Vector3(3.9,0,-8),Vector3(-3.9,0,-22),Vector3(3.9,0,-43),Vector3(26.1,0,-20)]:
		parked_car(p,[Color("526b7a"),Color("c0bdb7"),Color("34484b")][rng.randi_range(0,2)])
	for z in [6,-6,-18,-42]:
		for x in [-5.4,5.4]:
			block(Vector3(x,0.075,z),Vector3(1.05,0.15,2.0),Color("8f8b80"))
			tree(Vector3(x,0.15,z))
	for x in [-4.6,4.6]:
		block(Vector3(x,0.23,-12),Vector3(1.3,0.46,2.2),Color("807b6c"))
		block(Vector3(x,0.48,-12),Vector3(1.45,0.11,2.35),Color("969182"))
	# Public-transport stops: canopy, glazed side and sign.
	for x in [-4.5,4.5]:
		for z in [-28.0,-25.5]:
			cylinder(Vector3(x,1.25,z),0.055,2.5,Color("50565a"))
		block(Vector3(x,2.58,-26.75),Vector3(1.35,0.10,3.0),Color("3e555c"))
		block(Vector3(x,0.49,-26.75),Vector3(0.45,0.12,2.15),Color("a68c68"))
		sign3d("AURORA · BUS",Vector3(x,2.8,-26.75),26)

func parked_car(p:Vector3,color:Color) -> void:
	# Only the closest three cars use high-detail assets to bound mobile GPU load.
	if p.z>-25.0 and absf(p.x)<10.0:
		var model:=Assets.instance_model("sedan" if p.x<0.0 else "hatch",self)
		if model!=null:
			model.position=p
			model.rotation.y=PI if p.x<0 else 0.0
			model.scale=Vector3.ONE*0.88
			var bounds:=block(p+Vector3(0,0.72,0),Vector3(1.95,1.44,4.35),Color.WHITE,true)
			bounds.hide()
			add_contact_shadow(model,2.4,4.9,0.45)
			return
	block(p+Vector3(0,0.49,0),Vector3(1.70,0.55,3.85),color,true)
	block(p+Vector3(0,0.90,0.12),Vector3(1.54,0.42,2.10),Color("344852"))
	block(p+Vector3(0,1.14,0.12),Vector3(1.48,0.10,1.85),color)
	block(p+Vector3(0,0.28,-1.92),Vector3(1.62,0.19,0.12),Color("3a3e40"))
	for side in [-1,1]:
		for z in [-1.25,1.25]:
			var wheel:=MeshInstance3D.new()
			var tire:=CylinderMesh.new()
			tire.top_radius=0.33
			tire.bottom_radius=0.33
			tire.height=0.21
			tire.radial_segments=16
			wheel.mesh=tire
			wheel.rotation.z=PI/2
			wheel.position=p+Vector3(side*0.83,0.33,z)
			wheel.material_override=material(Color("25282b"))
			add_child(wheel)
		block(p+Vector3(side*0.56,0.57,-1.94),Vector3(0.35,0.15,0.05),Color("e7e5d6"))
		block(p+Vector3(side*0.56,0.57,1.94),Vector3(0.35,0.13,0.05),Color("a33c36"))

func update_pedestrians(dt:float) -> void:
	for ped in pedestrians:
		var node:Node3D=ped["node"]
		var origin:Vector3=ped["origin"]
		var t:float=float(ped["phase"])+dt*0.20
		var next_pos:=origin+Vector3(0,0,sin(t)*4.0)
		if next_pos.distance_to(player.position)<1.55:
			var stopped:AnimationPlayer=ped.get("actor")
			if stopped!=null:
				Assets.animate(stopped,0.0)
			continue
		ped["phase"]=t
		var offset:=sin(t)*4.0
		node.position=origin+Vector3(0,0,offset)
		var forward:=cos(t)
		node.rotation.y=lerp_angle(node.rotation.y,PI if forward>0.0 else 0.0,minf(dt*4.0,1.0))
		var rig:Array[Node3D]=ped["rig"]
		var actor:AnimationPlayer=ped.get("actor")
		if actor!=null:
			Assets.animate(actor,absf(forward)*0.80)
		else:
			Human.gait(rig,t*5.0,minf(absf(forward)*0.85,1.0),0.0)

func storefront(p:Vector3,w:float) -> void:
	var side:float=-signf(p.x)
	var edge:=p.x+side*(w/2.0+0.07)
	var front:=Vector3(edge,1.45,p.z)
	block(front,Vector3(0.12,2.42,5.8),Color("354a52"))
	for z in [-2.9,-1.0,1.0,2.9]:
		block(Vector3(edge+side*0.08,1.45,p.z+z),Vector3(0.12,2.55,0.09),Color("b8b3a5"))
	block(Vector3(edge+side*0.08,2.73,p.z),Vector3(0.18,0.15,6.1),Color("9c9587"))
	block(Vector3(edge+side*0.10,3.10,p.z),Vector3(0.20,0.50,6.0),Color("304a4b"))
	block(Vector3(edge+side*0.55,2.85,p.z),Vector3(1.05,0.12,5.9),Color("777b70"))
	var names:=["CAFFÈ AURORA","LIBRERIA","FOTO & DESIGN","PANETTERIA","MERCATO"]
	var label:=sign3d(names[rng.randi_range(0,names.size()-1)],Vector3(edge+side*0.22,3.10,p.z),29)
	label.billboard=BaseMaterial3D.BILLBOARD_DISABLED
	label.rotation.y=side*PI/2
	label.modulate=Color("f0dfb8")

func street_upgrade() -> void:
	for pos in [Vector3(-5.3,0.12,2),Vector3(5.3,0.12,-32)]:
		var hydrant:=Assets.instance_model("hydrant",self)
		if hydrant!=null:
			hydrant.position=pos
	for z in [-53,-23,7,37]:
		for side in [-1,1]:
			var x:=float(side)*5.85
			# Raised curb strip and tactile crossing tile.
			block(Vector3(x,0.105,z),Vector3(0.23,0.21,16.0),Color("c4bfb4"))
			block(Vector3(x+float(side)*0.4,0.115,z+7),Vector3(0.8,0.02,1.2),Color("b9a375"))
			var tx:=float(side)*4.8
			cylinder(Vector3(tx,1.55,z-7),0.065,3.1,Color("5a605b"))
			block(Vector3(tx,2.75,z-7),Vector3(0.30,0.77,0.29),Color("383d3b"))
			for k in range(3):
				var lamp:=Color("79423a") if k==0 else (Color("a88239") if k==1 else Color("75aa65"))
				block(Vector3(tx,2.98-float(k)*0.23,z-6.84),Vector3(0.15,0.15,0.04),lamp)
	for z in [-8,-38,22]:
		for side in [-1,1]:
			var x:=float(side)*5.2
			block(Vector3(x,0.38,z),Vector3(0.48,0.76,0.48),Color("48534b"))
			block(Vector3(x,0.78,z),Vector3(0.51,0.08,0.51),Color("323b35"))

func show_credits() -> void:
	show_panel("Crediti grafici","Protagonista opzionale: MakeHuman/MPFB e CharacterCreator (Kasper Olesen, asset CC0, github.com/kblood/CharacterCreator), animazioni procedurali originali. Riserva: Man in Hoodie, Vinish.dev CC BY 4.0. Modelli: Man in Hoodie, Woman in Denim Jacket, Older Man in Cardigan, Apartment Block 01/02, Fire Hydrant, Executive Sedan, Hot Hatchback, Young Staked Tree. Autore: vinish.dev (vinish.dev/free-3d-models/). Licenza CC BY 4.0 (creativecommons.org/licenses/by/4.0/). Edifici ridimensionati per la mappa. Animazioni integrate con velocità adattata.",[["Chiudi",close_panel]])

func person_collision(npc:Node3D) -> void:
	var body:=StaticBody3D.new()
	npc.add_child(body)
	var shape:=CollisionShape3D.new()
	var capsule:=CapsuleShape3D.new()
	capsule.height=1.72
	capsule.radius=0.34
	shape.shape=capsule
	shape.position.y=0.86
	body.add_child(shape)

func add_contact_shadow(actor:Node3D,width:float,length:float,opacity:float) -> void:
	var decal:=MeshInstance3D.new()
	decal.mesh=shadow_mesh
	var mat:=shadow_material.duplicate() as ShaderMaterial
	mat.set_shader_parameter("opacity",opacity)
	decal.material_override=mat
	decal.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(decal)
	decal.scale=Vector3(width,1,length)
	contact_shadows.append({"actor":actor,"mesh":decal})

func update_contact_shadows() -> void:
	for entry in contact_shadows:
		var actor:Node3D=entry["actor"]
		var decal:MeshInstance3D=entry["mesh"]
		var pos:=actor.global_position
		decal.position=Vector3(pos.x,0.025,pos.z)
		decal.rotation.y=actor.global_rotation.y

func get_bounds(root:Node3D,node:Node,boxes:Array[AABB]) -> void:
	if node is MeshInstance3D:
		var mesh_node:=node as MeshInstance3D
		if mesh_node.mesh!=null:
			boxes.append((root.global_transform.affine_inverse()*mesh_node.global_transform)*mesh_node.get_aabb())
	for child in node.get_children():
		get_bounds(root,child,boxes)

func model_extent(root:Node3D) -> Vector3:
	var boxes:Array[AABB]=[]
	get_bounds(root,root,boxes)
	if boxes.is_empty():
		return Vector3.ZERO
	var bounds:=boxes[0]
	for i in range(1,boxes.size()):
		bounds=bounds.merge(boxes[i])
	return bounds.size

func photo_material(key:String,scale_per_meter:float,tint:Color) -> StandardMaterial3D:
	var base:="res://assets/surfaces/"+key
	if not ResourceLoader.exists(base+"_color.jpg"):
		return null
	var m:=StandardMaterial3D.new()
	m.albedo_texture=load(base+"_color.jpg") as Texture2D
	m.albedo_color=tint
	m.uv1_triplanar=true
	m.uv1_world_triplanar=true
	m.uv1_scale=Vector3.ONE*scale_per_meter
	m.roughness=1.0
	m.metallic=0.0
	m.metallic_specular=0.08
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if key!="asphalt" and ResourceLoader.exists(base+"_roughness.jpg"):
		m.roughness_texture=load(base+"_roughness.jpg") as Texture2D
	if ResourceLoader.exists(base+"_normalgl.jpg"):
		m.normal_enabled=true
		m.normal_texture=load(base+"_normalgl.jpg") as Texture2D
		m.normal_scale=0.12 if key=="asphalt" else 0.22
	return m

func skyline_tower(p:Vector3,w:float,floors:int,variant:int) -> void:
	var h:=float(floors)*3.25
	var depth:=w*0.82
	var palette:=[Color("a7a5a0"),Color("89989d"),Color("ac9c90"),Color("b3b5b2")]
	block(p+Vector3(0,h/2,0),Vector3(w,h,depth),palette[variant%4])
	block(p+Vector3(0,h+0.28,0),Vector3(w+0.25,0.56,depth+0.25),Color("858b8e"))
	block(p+Vector3(0,h+1.6,0),Vector3(w*0.38,2.4,depth*0.4),palette[(variant+1)%4])
	for floor_i in range(floors):
		var y:=float(floor_i)*3.25+1.8
		for side in [-1,1]:
			for col in range(4):
				var x:=w*(float(col)-1.5)/4.3
				skyline_glass.append(Transform3D(Basis.IDENTITY.scaled(Vector3(w/6.0,1.70,0.06)),p+Vector3(x,y,float(side)*(depth/2+0.04))))
			for col in range(3):
				var z:=depth*(float(col)-1.0)/3.3
				skyline_glass.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.06,1.70,depth/4.5)),p+Vector3(float(side)*(w/2+0.04),y,z)))
			if floor_i%2==0:
				skyline_frames.append(Transform3D(Basis.IDENTITY.scaled(Vector3(w+0.08,0.16,0.12)),p+Vector3(0,y+1.05,float(side)*depth/2)))
				skyline_frames.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.12,0.16,depth+0.08)),p+Vector3(float(side)*w/2,y+1.05,0)))

func batch_skyline(items:Array[Transform3D],size:Vector3,color:Color) -> void:
	if items.is_empty():
		return
	var mesh:=BoxMesh.new()
	mesh.size=size
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh
	mm.instance_count=items.size()
	for i in range(items.size()):
		mm.set_instance_transform(i,items[i])
	var inst:=MultiMeshInstance3D.new()
	inst.multimesh=mm
	inst.material_override=material(color)
	inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)

func plaza_garden(p:Vector3) -> void:
	var soil:=block(p+Vector3(0,0.13,0),Vector3(7.5,0.26,7.5),Color("68634e"))
	block(p+Vector3(0,0.27,0),Vector3(7.25,0.035,7.25),Color("667b45"))
	for side in [-1,1]:
		block(p+Vector3(float(side)*3.76,0.26,0),Vector3(0.18,0.36,7.7),Color("b0a99b"))
		block(p+Vector3(0,0.26,float(side)*3.76),Vector3(7.7,0.36,0.18),Color("b0a99b"))
	tree(p+Vector3(0,0.25,0))
	for side in [-1,1]:
		block(p+Vector3(float(side)*4.3,0.48,0),Vector3(0.55,0.13,2.0),Color("91765a"))
		block(p+Vector3(float(side)*4.50,0.76,0),Vector3(0.14,0.44,2.0),Color("91765a"))

func road_details() -> void:
	for z in [-70,-49,-19,11,41]:
		for side in [-1,1]:
			var x:=float(side)*3.7
			var drain:=block(Vector3(x,0.018,z),Vector3(0.55,0.026,0.36),Color("414747"))
			for j in range(6):
				block(Vector3(x-0.21+float(j)*0.084,0.034,z),Vector3(0.026,0.012,0.31),Color("212729"))
		var manhole:=MeshInstance3D.new()
		var disc:=CylinderMesh.new()
		disc.top_radius=0.35
		disc.bottom_radius=0.35
		disc.height=0.017
		disc.radial_segments=24
		manhole.mesh=disc
		manhole.position=Vector3(1.3,0.015,z+3.0)
		manhole.material_override=material(Color("686b68"))
		add_child(manhole)

func create_traffic() -> void:
	for i in range(2):
		var lane:float=-1.55 if i==0 else 1.55
		var dir:float=1.0 if i==0 else -1.0
		var root:=Node3D.new()
		add_child(root)
		root.position=Vector3(lane,0.025,-72.0 if i==0 else 45.0)
		var car:=Assets.instance_model("sedan" if i==0 else "hatch",root)
		if car==null:
			root.queue_free()
			continue
		var ext:=model_extent(car)
		if ext.x>ext.z:
			car.rotation.y=PI/2
		if dir<0.0:
			car.rotation.y+=PI
		car.scale=Vector3.ONE*(4.3/maxf(maxf(ext.x,ext.z),0.1))
		add_contact_shadow(root,2.4,4.8,0.35)
		traffic.append({"root":root,"direction":dir,"speed":0.0})

func update_traffic(dt:float) -> void:
	for item in traffic:
		var car:Node3D=item["root"]
		var dir:float=item["direction"]
		var speed:float=item["speed"]
		var delta:=player.position-car.position
		var stop:=absf(delta.x)<2.2 and delta.z*dir>-2.8 and delta.z*dir<8.0
		for ped in pedestrians:
			var node:Node3D=ped["node"]
			var gap:=node.position-car.position
			if absf(gap.x)<2.0 and gap.z*dir>-2.8 and gap.z*dir<7.0:
				stop=true
				break
		speed=0.0 if stop else move_toward(speed,2.8,dt*1.6)
		var next:=car.position.z+dir*speed*dt
		if next>61.0 or next<-91.0:
			var destination:float=-89.0 if dir>0.0 else 59.0
			if absf(player.position.z-destination)>24.0:
				next=destination
			else:
				next=car.position.z
				speed=0.0
		car.position.z=next
		item["speed"]=speed

func return_to_district() -> void:
	player.position=Vector3(0,0.12,12)
	player.velocity=Vector3.ZERO
	player.look_yaw=0.0
	player.orient_to_view()
	player.update_camera(false)
	close_panel()
	save_game()
