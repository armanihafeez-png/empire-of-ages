extends Node3D
const Rules = preload("res://rules.gd")
const S = 3.2
var game = Rules.new()
var rng = RandomNumberGenerator.new()
var camera: Camera3D
var focus = Vector3(8*S,0,8*S)
var yaw = 0.2
var zoom = 32.0
var selected = Vector2i(7,8)
var material_cache = {}
var pieces: Node3D
var sun: DirectionalLight3D
var headline: Label
var detail: Label
var status: Label
var fps: Label
var found_button: Button
var recruit_button: Button
var settler_button: Button
var merge_button: Button
var end_button: Button
var grid_mesh: MeshInstance3D
var high = true
var drag = false
var hud: CanvasLayer

func _ready():
	game.setup()
	rng.seed = 39754
	setup_lighting()
	create_terrain()
	create_vegetation()
	pieces = Node3D.new()
	add_child(pieces)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 0.2
	camera.far = 300
	add_child(camera)
	camera.current = true
	update_camera()
	create_hud()
	refresh()
	if "--smoke-test" in OS.get_cmdline_user_args():
		await get_tree().process_frame
		assert(game.found(game.unit_at(Vector2i(7,8))))
		game.next_turn()
		refresh()
		await get_tree().process_frame
		print("WORLD_SMOKE_OK")
		get_tree().quit()

func setup_lighting():
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("244354")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("b6cedc")
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55,-38,0)
	sun.light_color = Color("fff0d5")
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 95
	add_child(sun)

func mat(c,rough=0.85,metal=0.0):
	var key = str(c)+str(rough)+str(metal)
	if material_cache.has(key): return material_cache[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	material_cache[key] = m
	return m

func center(p):
	return Vector3(p.x*S, elevation(p), p.y*S)

func elevation(p):
	match game.tiles.get(p,"water"):
		"water": return -0.55
		"mountain": return 3.7 + 1.2*sin(p.x*6.7+p.y*2.2)
		"hill": return 1.15 + 0.35*sin(p.x*3.1+p.y*2.5)
		"forest": return 0.28
		_: return 0.15 + 0.10*sin(p.x*1.8+p.y*1.2)

func corner(x,z):
	var v = 0.0
	var count = 0
	for dx in [-1,0]:
		for dz in [-1,0]:
			v += elevation(Vector2i(x+dx,z+dz))
			count += 1
	return Vector3((x-0.5)*S,v/count,(z-0.5)*S)

func terrain_color(p,kind):
	var c = Color("7d9559")
	match kind:
		"forest": c = Color("4b7148")
		"hill": c = Color("a4a168")
		"mountain": c = Color("99978c")
		"water": c = Color("347d82")
	if kind != "water":
		for d in Rules.DIRECTIONS:
			if game.tiles.get(p+d,"water") == "water":
				c = Color("c9b984")
				break
	return c.lerp(Color.WHITE, rng.randf_range(0.0,0.11)).darkened(rng.randf_range(0.0,0.08))

func create_terrain():
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in game.tiles:
		var kind = game.tiles[p]
		var c = terrain_color(p,kind)
		var a = corner(p.x,p.y)
		var b = corner(p.x+1,p.y)
		var d = corner(p.x,p.y+1)
		var f = corner(p.x+1,p.y+1)
		var mid = center(p)
		for face in [[a,b,mid],[b,f,mid],[f,d,mid],[d,a,mid]]:
			for v in face:
				var col = c
				if kind == "mountain" and v.y > 3.0: col = Color("e2e2d4")
				st.set_color(col)
				st.add_vertex(v)
	st.generate_normals()
	var ground = MeshInstance3D.new()
	ground.mesh = st.commit()
	var m = StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.94
	ground.material_override = m
	add_child(ground)
	var plane = PlaneMesh.new()
	plane.size = Vector2(Rules.W*S+28,Rules.H*S+28)
	var ocean = MeshInstance3D.new()
	ocean.mesh = plane
	ocean.position = Vector3((Rules.W-1)*S*0.5,-0.26,(Rules.H-1)*S*0.5)
	var shader = Shader.new()
	shader.code = """shader_type spatial;
render_mode cull_disabled;
varying vec3 wp;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment(){
 float w=sin(wp.x*2.0+wp.z*1.3+TIME*1.1)*0.5+sin(wp.z*3.1-wp.x*0.6+TIME*0.65)*0.5;
 ALBEDO=mix(vec3(0.035,0.23,0.31),vec3(0.16,0.43,0.46),w*0.5+0.5);
 ALBEDO+=vec3(0.11,0.16,0.15)*smoothstep(0.82,0.99,w);
 ROUGHNESS=0.45; SPECULAR=0.65;
}"""
	var sm = ShaderMaterial.new()
	sm.shader = shader
	ocean.material_override = sm
	add_child(ocean)
	var lines = SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_LINES)
	for p in game.tiles:
		if game.tiles[p] == "water": continue
		for pair in [[corner(p.x,p.y),corner(p.x+1,p.y)],[corner(p.x,p.y),corner(p.x,p.y+1)]]:
			for v in pair: lines.add_vertex(v+Vector3.UP*0.05)
	grid_mesh = MeshInstance3D.new()
	grid_mesh.mesh = lines.commit()
	var gm = StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color("50644b")
	grid_mesh.material_override = gm
	grid_mesh.visible = false
	add_child(grid_mesh)

func cylinder(r1,r2,h,segments=8):
	var mesh = CylinderMesh.new()
	mesh.top_radius = r1
	mesh.bottom_radius = r2
	mesh.height = h
	mesh.radial_segments = segments
	mesh.rings = 1
	return mesh

func box_mesh(size):
	var mesh = BoxMesh.new()
	mesh.size = size
	return mesh

func shape(parent,mesh,pos,m,rotation=Vector3.ZERO):
	var n = MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = m
	n.position = pos
	n.rotation = rotation
	parent.add_child(n)
	return n

func batch(mesh,m,transforms):
	if transforms.is_empty(): return
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()): mm.set_instance_transform(i,transforms[i])
	var obj = MultiMeshInstance3D.new()
	obj.multimesh = mm
	obj.material_override = m
	add_child(obj)

func create_vegetation():
	var trunks = []
	var leaves = []
	var crowns = []
	var rocks = []
	for p in game.tiles:
		var kind = game.tiles[p]
		if kind not in ["forest","hill","grass"]: continue
		var count = 12 if kind == "forest" else (2 if kind == "hill" else 0)
		if p in [Vector2i(7,8),Vector2i(8,8),Vector2i(20,12),Vector2i(19,12)]: count = 0
		for i in range(count):
			var angle = rng.randf_range(0,TAU)
			var r = rng.randf_range(0.85,1.27)
			var pos = center(p)+Vector3(cos(angle)*r,0,sin(angle)*r)
			var sc = rng.randf_range(0.65,1.15)
			var basis = Basis.from_scale(Vector3.ONE*sc)
			trunks.append(Transform3D(basis,pos+Vector3.UP*0.36*sc))
			leaves.append(Transform3D(basis,pos+Vector3.UP*0.94*sc))
			crowns.append(Transform3D(basis,pos+Vector3.UP*1.38*sc))
		if kind == "hill":
			var pos = center(p)+Vector3(1.0,0.10,0.7)
			rocks.append(Transform3D(Basis.from_scale(Vector3(0.65,0.34,0.48)),pos))
	batch(cylinder(0.055,0.11,0.8,5),mat(Color("604a32")),trunks)
	batch(cylinder(0.0,0.54,1.18,7),mat(Color("305b42")),leaves)
	batch(cylinder(0.0,0.39,0.9,7),mat(Color("557c4a")),crowns)
	var rock = SphereMesh.new()
	rock.radial_segments = 7
	rock.rings = 4
	batch(rock,mat(Color("88857b")),rocks)

func owner_color(owner): return Color("b64b32") if owner == 0 else Color("417c9d")

func building(parent,pos,w,h,d,roof_color):
	var stone = mat(Color("d5c4a0"))
	shape(parent,box_mesh(Vector3(w+0.12,0.11,d+0.12)),pos+Vector3.UP*0.055,mat(Color("a89c82")))
	shape(parent,box_mesh(Vector3(w,h,d)),pos+Vector3.UP*(h/2+0.11),stone)
	for side in [-1,1]:
		shape(parent,box_mesh(Vector3(w+0.2,0.08,d*0.6)),pos+Vector3(0,h+0.22,side*d*0.24),mat(roof_color),Vector3(side*0.42,0,0))
	shape(parent,box_mesh(Vector3(w*0.23,h*0.55,0.035)),pos+Vector3(0,h*0.32+0.1,d/2+0.022),mat(Color("594438")))
	for side in [-1,1]:
		shape(parent,box_mesh(Vector3(w*0.13,h*0.24,0.04)),pos+Vector3(side*w*0.32,h*0.7+0.1,d/2+0.025),mat(Color("625b4e")))

func city_visual(c):
	var root = Node3D.new()
	root.position = center(c.p)+Vector3.UP*0.04
	pieces.add_child(root)
	var color = owner_color(c.owner)
	var stone = mat(Color("dfd2b6"))
	shape(root,box_mesh(Vector3(2.45,0.12,2.3)),Vector3(0,0.06,0),mat(Color("b6a98b")))
	shape(root,box_mesh(Vector3(1.1,0.18,0.95)),Vector3(0,0.18,-0.30),stone)
	shape(root,box_mesh(Vector3(0.72,0.66,0.60)),Vector3(0,0.58,-0.3),stone)
	for i in [-1,0,1]:
		shape(root,cylinder(0.055,0.08,0.72),Vector3(i*0.36,0.64,0.12),stone)
	shape(root,box_mesh(Vector3(1.18,0.13,1.02)),Vector3(0,1.05,-0.3),stone)
	for side in [-1,1]:
		shape(root,box_mesh(Vector3(1.24,0.10,0.61)),Vector3(0,1.2,-0.3+side*0.24),mat(color),Vector3(side*0.42,0,0))
	for q in [Vector3(-0.76,0.1,0.55),Vector3(0.76,0.1,0.55),Vector3(-0.92,0.1,-0.58),Vector3(0.92,0.1,-0.58)]:
		building(root,q,0.56,0.5,0.62,color)
	if c.pop >= 2:
		for x in [-1,1]:
			shape(root,box_mesh(Vector3(0.20,0.52,2.2)),Vector3(x*1.2,0.26,0),stone)
			for z in [-1,1]: shape(root,box_mesh(Vector3(0.33,0.85,0.33)),Vector3(x*1.2,0.43,z*1.04),stone)
	var nameplate = Label3D.new()
	nameplate.text = "%s  •  %d" % [c.name,c.pop]
	nameplate.position = Vector3(0,1.8,0)
	nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nameplate.font_size = 52
	nameplate.pixel_size = 0.013
	nameplate.outline_size = 10
	nameplate.modulate = Color("fff2cf")
	root.add_child(nameplate)

func unit_visual(u):
	var root = Node3D.new()
	root.position = center(u.p)+Vector3.UP*0.06
	pieces.add_child(root)
	var color = owner_color(u.owner)
	var bronze = mat(Color("b99c61"),0.48,0.35)
	var skin = mat(Color("c89970"))
	var count = 2 if u.kind == "Settler" else u.size*3
	for i in range(count):
		var pos = Vector3((i%3-1)*0.43,0,(floori(i/3.0)-1)*0.42)
		if u.kind == "Settler": pos = Vector3((i-0.5)*0.46,0,0)
		for x in [-1,1]: shape(root,cylinder(0.062,0.07,0.31,6),pos+Vector3(x*0.08,0.18,0),mat(Color("514334")))
		shape(root,box_mesh(Vector3(0.23,0.32,0.17)),pos+Vector3.UP*0.46,mat(color))
		var head = SphereMesh.new()
		head.radius = 0.105
		head.height = 0.21
		head.radial_segments = 8
		head.rings = 4
		shape(root,head,pos+Vector3.UP*0.72,skin if u.kind=="Settler" else bronze)
		if u.kind == "Legion":
			shape(root,box_mesh(Vector3(0.26,0.33,0.06)),pos+Vector3(-0.14,0.43,0.13),mat(color))
			shape(root,cylinder(0.018,0.018,0.94,5),pos+Vector3(0.18,0.5,0.07),mat(Color("6c5740")))
			shape(root,cylinder(0,0.055,0.22,4),pos+Vector3(0.18,1.03,0.07),bronze)
		else:
			shape(root,box_mesh(Vector3(0.20,0.23,0.16)),pos+Vector3(0,0.46,-0.16),mat(Color("786249")))
	shape(root,cylinder(0.025,0.025,1.55,5),Vector3(0.8,0.77,-0.35),bronze)
	shape(root,box_mesh(Vector3(0.5,0.30,0.035)),Vector3(0.57,1.36,-0.35),mat(color))
	var tag = Label3D.new()
	tag.text = "SETTLER" if u.kind == "Settler" else "%s  ·  %d HP" % ["ARMY" if u.size>1 else "LEGION",u.hp]
	tag.position = Vector3(0,1.62,0.05)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 36
	tag.pixel_size = 0.009
	tag.outline_size = 8
	root.add_child(tag)

func refresh():
	for n in pieces.get_children():
		pieces.remove_child(n)
		n.queue_free()
	var ownership = {}
	for c in game.cities:
		for p in game.tiles:
			if game.passable(p) and game.distance(c.p,p) <= 2: ownership[p] = c.owner
	for p in ownership:
		for d in Rules.DIRECTIONS:
			if ownership.get(p+d,-1) == ownership[p]: continue
			var pos = center(p)+Vector3(d.x*S/2.0,0.09,d.y*S/2.0)
			var size = Vector3(0.10,0.04,S) if d.x != 0 else Vector3(S,0.04,0.10)
			shape(pieces,box_mesh(size),pos,mat(owner_color(ownership[p])))
	for c in game.cities: city_visual(c)
	for u in game.units: unit_visual(u)
	if game.tiles.has(selected):
		for d in [-1,1]:
			shape(pieces,box_mesh(Vector3(S*0.87,0.045,0.065)),center(selected)+Vector3(0,0.11,d*S*0.44),mat(Color("ffe7a6")))
			shape(pieces,box_mesh(Vector3(0.065,0.045,S*0.87)),center(selected)+Vector3(d*S*0.44,0.11,0),mat(Color("ffe7a6")))
	update_hud()

func update_camera():
	focus.x = clampf(focus.x,0,(Rules.W-1)*S)
	focus.z = clampf(focus.z,0,(Rules.H-1)*S)
	camera.position = focus+Vector3(sin(yaw)*35,44,cos(yaw)*35)
	camera.look_at(focus,Vector3.UP)
	camera.size = zoom

func _process(dt):
	if camera == null: return
	var dir = Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): dir.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): dir.y += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): dir.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): dir.x += 1
	if dir != Vector2.ZERO:
		focus += (Vector3(cos(yaw),0,-sin(yaw))*dir.x+Vector3(sin(yaw),0,cos(yaw))*dir.y).normalized()*zoom*dt*0.95
	if Input.is_physical_key_pressed(KEY_Q): yaw -= dt
	if Input.is_physical_key_pressed(KEY_E): yaw += dt
	update_camera()
	if fps: fps.text = "%d FPS  |  %s" % [Engine.get_frames_per_second(),"HIGH" if high else "LOW"]

func pick(screen):
	var a = camera.project_ray_origin(screen)
	var b = camera.project_ray_normal(screen)
	var result = Vector2i(-1,-1)
	var best = INF
	if absf(b.y) < 0.001: return result
	for p in game.tiles:
		var t = (elevation(p)-a.y)/b.y
		if t < 0: continue
		var w = a+b*t
		var c = center(p)
		if absf(w.x-c.x) <= S/2 and absf(w.z-c.z) <= S/2 and t < best:
			best=t
			result=p
	return result

func _unhandled_input(event):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			drag = event.pressed
			return
		if not event.pressed: return
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: zoom = maxf(12,zoom*0.88)
			MOUSE_BUTTON_WHEEL_DOWN: zoom = minf(65,zoom*1.13)
			MOUSE_BUTTON_LEFT:
				var p = pick(event.position)
				if game.tiles.has(p): selected=p; refresh()
			MOUSE_BUTTON_RIGHT:
				var p = pick(event.position)
				var u = game.unit_at(selected)
				if not u.is_empty() and u.owner==0 and game.tiles.has(p):
					game.move(u,p)
					if u in game.units: selected=u.p
					refresh()
	elif event is InputEventMouseMotion and drag:
		var speed = zoom / get_viewport().get_visible_rect().size.y
		focus -= Vector3(cos(yaw),0,-sin(yaw))*event.relative.x*speed
		focus -= Vector3(sin(yaw),0,cos(yaw))*event.relative.y*speed*1.45
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ENTER: advance()
			KEY_F: found()
			KEY_B: recruit("Legion")
			KEY_N: recruit("Settler")
			KEY_M: merge()
			KEY_G: grid_mesh.visible = not grid_mesh.visible
			KEY_TAB: next_unit()
			KEY_F1: toggle_quality()

func panel(parent,rect):
	var p = PanelContainer.new()
	p.position=rect.position
	p.size=rect.size
	var st=StyleBoxFlat.new()
	st.bg_color=Color(0.055,0.085,0.095,0.93)
	st.border_color=Color("917c53")
	st.set_border_width_all(1)
	st.set_corner_radius_all(7)
	st.content_margin_left=15
	st.content_margin_right=15
	st.content_margin_top=12
	st.content_margin_bottom=12
	p.add_theme_stylebox_override("panel",st)
	parent.add_child(p)
	return p

func label(parent,value,size,col=Color("efe4c7")):
	var l=Label.new()
	l.text=value
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",col)
	parent.add_child(l)
	return l

func button(parent,value,action):
	var b=Button.new()
	b.text=value
	b.custom_minimum_size=Vector2(0,36)
	b.add_theme_font_size_override("font_size",15)
	b.focus_mode=Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func create_hud():
	hud=CanvasLayer.new()
	add_child(hud)
	var root=Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)
	var top=panel(root,Rect2(16,14,1248,65))
	var top_row=HBoxContainer.new()
	top.add_child(top_row)
	label(top_row,"EMPIRE OF AGES",25,Color("e4c387"))
	var spacer=Control.new()
	spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)
	headline=label(top_row,"",19)
	var right=panel(root,Rect2(1003,94,261,350))
	var v=VBoxContainer.new()
	v.add_theme_constant_override("separation",9)
	right.add_child(v)
	label(v,"COMMAND",21,Color("e4c387"))
	detail=label(v,"",16)
	detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	found_button=button(v,"Found city [F]",found)
	recruit_button=button(v,"Recruit legion · 25g [B]",func(): recruit("Legion"))
	settler_button=button(v,"Recruit settler · 35g [N]",func(): recruit("Settler"))
	merge_button=button(v,"Combine legions [M]",merge)
	button(v,"Next unit [Tab]",next_unit)
	button(v,"Graphics quality [F1]",toggle_quality)
	var bottom=panel(root,Rect2(16,615,1248,89))
	var bv=VBoxContainer.new()
	bottom.add_child(bv)
	var br=HBoxContainer.new()
	bv.add_child(br)
	status=label(br,"",18)
	status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	end_button=button(br,"  END TURN  [Enter]  ",advance)
	label(bv,"WASD pan   •   Q/E rotate   •   Wheel zoom   •   Middle drag   •   Left select   •   Right move / attack   •   G grid",14,Color("a9b8b5"))
	var f=panel(root,Rect2(16,94,175,42))
	fps=label(f,"",14,Color("a9b8b5"))

func update_hud():
	if headline==null: return
	headline.text="ROME   |   Turn %d   •   %d BC   •   Gold %d   •   Science %d" % [game.turn,maxi(1,4000-(game.turn-1)*100),game.gold[0],game.science[0]]
	var u=game.unit_at(selected)
	var c=game.city_at(selected)
	var text="%s · %d, %d" % [game.tiles.get(selected,"Unknown").capitalize(),selected.x,selected.y]
	if not c.is_empty(): text += "\n%s · Pop %d\n%s" % [c.name,c.pop,"Roman" if c.owner==0 else "Persian"]
	if not u.is_empty(): text += "\n%s x%d · HP %d\nMovement %d/2" % [u.kind,u.size,u.hp,u.moves]
	detail.text=text
	found_button.disabled=u.is_empty() or u.owner!=0 or u.kind!="Settler" or game.winner!=-1
	recruit_button.disabled=c.is_empty() or c.owner!=0 or game.gold[0]<25 or game.winner!=-1
	settler_button.disabled=c.is_empty() or c.owner!=0 or game.gold[0]<35 or game.winner!=-1
	merge_button.disabled=u.is_empty() or u.owner!=0 or u.kind!="Legion" or game.winner!=-1
	end_button.disabled=game.winner!=-1
	status.text=game.notice if game.winner==-1 else ("VICTORY — rival capital captured" if game.winner==0 else "DEFEAT — Rome has fallen")

func found():
	var u=game.unit_at(selected)
	if not u.is_empty() and u.owner==0:
		if not game.found(u): game.notice="Cannot found a city on this tile."
	refresh()

func recruit(kind):
	var c=game.city_at(selected)
	if not c.is_empty() and c.owner==0:
		if not game.recruit(c,kind): game.notice="Insufficient gold or no open neighboring tile."
	refresh()

func merge():
	var u=game.unit_at(selected)
	if not u.is_empty() and u.owner==0:
		if not game.merge(u): game.notice="Select a ready legion next to another ready legion."
	refresh()

func advance():
	game.next_turn()
	refresh()

func next_unit():
	var own=[]
	for u in game.units:
		if u.owner==0: own.append(u.p)
	if own.is_empty(): return
	selected=own[(own.find(selected)+1)%own.size()]
	focus=center(selected)
	focus.y=0
	refresh()

func toggle_quality():
	high=not high
	sun.shadow_enabled=high
	get_viewport().msaa_3d=Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED
