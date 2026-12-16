extends Node3D
const Terrain=preload("res://first_contact/terrain.gd")
const Assets=preload("res://first_contact/assets.gd")
const MapView=preload("res://first_contact/minimap.gd")
const ModelLoader=preload("res://first_contact/model_loader.gd")
var land
var kit
var entities=[]
var camera:Camera3D
var sun:DirectionalLight3D
var focus=Vector3(1,2,-3)
var target_focus=Vector3(1,2,-3)
var yaw=0.18
var target_yaw=0.18
var zoom=67.0
var target_zoom=67.0
var drag=false
var elapsed=0.0
var selected=-1
var faction=0
var turn=1
var high=true
var grid_enabled=false
var selection:Node3D
var map_view
var status:Label
var info:Label
var stats:Label
var title_label:Label
var turn_label:Label
var perf:Label
var end_button:Button
var accent=Color("55c9f2")
var panels=[]
var buttons=[]
var nav_buttons=[]
var move_button:Button
var root_ui:Control
var moving=false
var show_details=true
var last_mouse=Vector2.ZERO

func _ready():
	setup_lighting()
	land=Terrain.new()
	add_child(land)
	land.build()
	kit=Assets.new()
	add_child(kit)
	build_forces()
	for h in kit.hover_nodes: kit.consolidate(h.node)
	for r in kit.rotators: kit.consolidate(r)
	camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.near=0.2
	camera.far=320.0
	add_child(camera)
	camera.current=true
	update_camera()
	selection=Node3D.new()
	add_child(selection)
	kit.ring(selection,Vector3.ZERO,1.24,1.34,Color("f1d89e"),Vector3.ZERO,true)
	selection.visible=false
	build_hud()
	select_entity(0)
	print("FIRST_CONTACT_READY")
	if "--smoke-test" in OS.get_cmdline_user_args():
		await get_tree().process_frame
		assert(entities.size()==10)
		assert(land.get_child_count()>=6)
		assert(camera.current)
		var fixture=Node3D.new()
		add_child(fixture)
		assert(ModelLoader.load_into(fixture,"res://tests/fixture.glb",2.35))
		assert(fixture.get_meta("imported_height")==2.35)
		fixture.queue_free()
		print("GLB_IMPORT_FIXTURE_OK")
		if ResourceLoader.exists(ModelLoader.VANGUARD,"PackedScene"):
			assert(entities[2].node.has_meta("imported_asset"))
		select_entity(1)
		assert(selected==1)
		var old=entities[1].node.position
		move_to(old+Vector3(1.0,0,0))
		assert(entities[1].target.distance_to(old)>0.5)
		advance()
		assert(turn==2)
		print("WORLD_SMOKE_OK")
		get_tree().quit()

func setup_lighting():
	var env=WorldEnvironment.new()
	var e=Environment.new()
	var sky=Sky.new()
	var sky_m=ProceduralSkyMaterial.new()
	sky_m.sky_top_color=Color("28475e")
	sky_m.sky_horizon_color=Color("b0bcc3")
	sky_m.ground_bottom_color=Color("475866")
	sky_m.ground_horizon_color=Color("9ca5a5")
	sky.sky_material=sky_m
	e.sky=sky
	e.background_mode=Environment.BG_SKY
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("bccbdf")
	e.ambient_light_energy=0.30
	e.ambient_light_sky_contribution=0.0
	e.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	e.fog_enabled=true
	e.fog_light_color=Color("a9b5c2")
	e.fog_density=0.0015
	env.environment=e
	add_child(env)
	sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-35,-50,0)
	sun.light_color=Color("ffe4b4")
	sun.light_energy=0.62
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=150.0
	add_child(sun)

func add_entity(name,kind,owner,p,desc,health,attack,defense):
	var root
	match kind:
		"colony":
			root=kit.human_colony(self,p) if owner==0 else kit.alien_colony(self,p)
		"infantry":
			root=Node3D.new()
			root.position=p
			add_child(root)
			for i in range(3):
				var offset=Vector3((i-1)*0.85,0,absf(i-1)*0.30)
				if owner==0: kit.human_soldier(root,offset)
				else: kit.alien_soldier(root,offset)
		"elite":
			if owner==0:
				root=Node3D.new()
				root.position=p
				add_child(root)
				if ModelLoader.load_into(root,ModelLoader.VANGUARD,2.35):
					print("VANGUARD_TEXTURED_MODEL_LOADED")
				else:
					root.queue_free()
					root=kit.human_soldier(self,p,true)
					print("VANGUARD_PLACEHOLDER_ACTIVE")
			else:
				root=kit.alien_soldier(self,p,true)
		"tank": root=kit.tank(self,p,owner==1)
		"air": root=kit.aircraft(self,p,owner==1)
	root.rotation.y=PI/2.0 if owner==0 else -PI/2.0
	if not root.has_meta("imported_asset"): kit.consolidate(root)
	entities.append({"name":name,"kind":kind,"faction":owner,"node":root,"desc":desc,"health":health,"attack":attack,"defense":defense,"moves":2,"target":p})
	if kind in ["colony","elite"]:
		var l=Label3D.new()
		l.text=name.to_upper()
		l.font_size=45 if kind=="colony" else 32
		l.pixel_size=0.015 if kind=="colony" else 0.012
		l.outline_size=7
		l.modulate=Color("d7ecff") if owner==0 else Color("f0d9ff")
		l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		l.position=Vector3(0,5.9 if kind=="colony" else 2.9,0)
		root.add_child(l)

func build_forces():
	add_entity("Fort Meridian","colony",0,land.point(-24,12),"UCC stronghold • industrial command, fusion power and orbital landing apron.",1200,0,100)
	add_entity("Marine squad","infantry",0,land.point(-13,10),"Powered infantry • three soldiers, ballistic rifles and practical olive armor.",100,25,20)
	add_entity("Vanguard Commando","elite",0,land.point(-14,17),"Elite superhuman • layered gunmetal armor, gold pauldrons, blue energy conduits.",300,65,60)
	add_entity("Siege tank","tank",0,land.point(-13,4),"Tracked heavy armor • long-barrel cannon, reinforced plating and advanced optics.",400,90,75)
	add_entity("Falcon gunship","air",0,land.point(-25,21),"Atmospheric support • twin engines and agile battlefield deployment.",240,75,40)
	add_entity("Velaris Sanctum","colony",1,land.point(25,-9),"Conclave stronghold • ivory and gold spires, resonance core and hovering halo.",1200,0,100)
	add_entity("Skirmisher squad","infantry",1,land.point(14,-9),"Resonant infantry • sculpted ivory armor and violet pulse weapons.",100,25,20)
	add_entity("Ascendant Guard","elite",1,land.point(15,-3),"Celestial warrior • ceremonial gold armor, radiant halo, energy blade and shield.",250,75,50)
	add_entity("Crescent grav tank","tank",1,land.point(15,-16),"Exotic hover armor • twin energy cannons and gravitic engines.",380,95,70)
	add_entity("Phase harrier","air",1,land.point(25,-19),"Violet energy propulsion • atmospheric strike craft.",240,75,40)

func update_camera():
	camera.position=focus+Vector3(sin(yaw)*85.0,62.0,cos(yaw)*85.0)
	camera.look_at(focus,Vector3.UP)
	camera.size=zoom

func _process(dt):
	if camera==null: return
	elapsed+=dt
	kit.animate(elapsed,dt)
	var d=Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): d.y-=1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): d.y+=1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): d.x-=1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): d.x+=1
	if d!=Vector2.ZERO:
		target_focus+=(Vector3(cos(yaw),0,-sin(yaw))*d.x+Vector3(sin(yaw),0,cos(yaw))*d.y).normalized()*target_zoom*dt*0.85
	if Input.is_physical_key_pressed(KEY_Q): target_yaw-=dt
	if Input.is_physical_key_pressed(KEY_E): target_yaw+=dt
	target_focus.x=clampf(target_focus.x,-52,52)
	target_focus.z=clampf(target_focus.z,-39,39)
	focus=focus.lerp(target_focus,1.0-exp(-dt*9.0))
	yaw=lerpf(yaw,target_yaw,1.0-exp(-dt*9.0))
	zoom=lerpf(zoom,target_zoom,1.0-exp(-dt*9.0))
	update_camera()
	for e in entities:
		var n=e.node
		var delta=e.target-n.position
		ModelLoader.set_motion(n,delta.length()>0.03)
		if delta.length()>0.03:
			if Vector2(delta.x,delta.z).length()>0.05: n.rotation.y=atan2(delta.x,delta.z)
			var next=n.position.move_toward(e.target,dt*7.0)
			next.y=land.height(next.x,next.z)
			n.position=next
	if selected>=0:
		selection.position=entities[selected].node.position+Vector3.UP*0.15
	if map_view: map_view.queue_redraw()
	if perf: perf.text="%d FPS   •   %s" % [Engine.get_frames_per_second(),"HIGH" if high else "LOW"]

func pick_ground(screen):
	var a=camera.project_ray_origin(screen)
	var dir=camera.project_ray_normal(screen)
	var lo=0.0
	var hi=200.0
	for i in range(24):
		var mid=(lo+hi)*0.5
		var p=a+dir*mid
		if p.y>land.height(p.x,p.z): lo=mid
		else: hi=mid
	var q=a+dir*hi
	return land.point(clampf(q.x,-58,58),clampf(q.z,-43,43))

func pick_entity(screen):
	var best=-1
	var dist=INF
	for i in range(entities.size()):
		var e=entities[i]
		var pos=e.node.position+Vector3.UP*(2.0 if e.kind=="colony" else (5.2 if e.kind=="air" else 0.8))
		if camera.is_position_behind(pos): continue
		var p=camera.unproject_position(pos)
		var range_px=80.0 if e.kind=="colony" else 36.0
		var dd=screen.distance_to(p)
		if dd<range_px and dd<dist:
			best=i
			dist=dd
	return best

func select_entity(i):
	if i<0 or i>=entities.size(): return
	selected=i
	var e=entities[i]
	selection.visible=true
	selection.scale=Vector3.ONE*(5.5 if e.kind=="colony" else (1.7 if e.kind in ["tank","air"] else 1.0))
	selection.position=e.node.position+Vector3.UP*0.15
	update_hud()

func move_to(p):
	if selected<0: return
	var e=entities[selected]
	if e.kind=="colony" or e.faction!=faction or e.moves<=0:
		status.text="Select a ready unit from the active faction."
		return
	var origin=e.node.position
	var d=Vector2(p.x-origin.x,p.z-origin.z)
	var target=origin
	var limit=10.0 if e.kind=="air" else 6.0
	if d.length()>limit: d=d.normalized()*limit
	target.x+=d.x
	target.z+=d.y
	if e.kind!="air":
		for i in range(1,13):
			var q=origin.lerp(target,i/12.0)
			if absf(q.x-land.river_x(q.z))<land.river_width(q.z)+0.2 or land.normal_at(q.x,q.z).y<0.62:
				status.text="Route blocked by water or steep terrain."
				return
	target.y=land.height(target.x,target.z)
	if target.distance_to(origin)<0.2: return
	e.target=target
	e.moves-=1
	status.text="Movement ordered • %s" % e.name
	update_hud()

func _unhandled_input(event):
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_MIDDLE:
			drag=event.pressed
			return
		if not event.pressed: return
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: target_zoom=maxf(12,target_zoom*0.86)
			MOUSE_BUTTON_WHEEL_DOWN: target_zoom=minf(82,target_zoom*1.16)
			MOUSE_BUTTON_LEFT:
				if moving:
					move_to(pick_ground(event.position))
					moving=false
				else:
					var i=pick_entity(event.position)
					if i>=0: select_entity(i)
			MOUSE_BUTTON_RIGHT: move_to(pick_ground(event.position))
	elif event is InputEventMouseMotion and drag:
		var speed=target_zoom/get_viewport().get_visible_rect().size.y
		target_focus-=Vector3(cos(yaw),0,-sin(yaw))*event.relative.x*speed
		target_focus-=Vector3(sin(yaw),0,cos(yaw))*event.relative.y*speed*1.4
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ENTER: advance()
			KEY_TAB: next_unit()
			KEY_F: focus_selected()
			KEY_V: inspect_vanguard()
			KEY_F1: toggle_quality()
			KEY_ESCAPE: moving=false

func advance():
	turn+=1
	for e in entities: e.moves=2
	status.text="Turn %d • movement orders reset. Visual sandbox; combat and economy not yet active." % turn
	update_hud()

func next_unit():
	for n in range(1,entities.size()+1):
		var i=(maxi(0,selected)+n)%entities.size()
		if entities[i].faction==faction and entities[i].kind!="colony":
			select_entity(i)
			focus_selected()
			return

func inspect_vanguard():
	select_entity(2)
	target_focus=entities[2].node.position+Vector3.UP*1.2
	target_zoom=5.8
	target_yaw=-0.65
	print("VANGUARD_INSPECTION")

func focus_selected():
	if selected>=0:
		target_focus=entities[selected].node.position
		target_focus.y=2.0
		target_zoom=22.0 if entities[selected].kind=="colony" else 13.0

func overview():
	target_focus=Vector3(1,2,-3)
	target_zoom=67.0
	target_yaw=0.18

func switch_faction():
	faction=1-faction
	accent=Color("55c9f2") if faction==0 else Color("c58aff")
	select_entity(0 if faction==0 else 5)
	status.text="Viewing %s forces." % ("UCC" if faction==0 else "Ascendant Conclave")
	for p in panels: p.add_theme_stylebox_override("panel",panel_style())
	update_hud()

func toggle_quality():
	high=not high
	sun.shadow_enabled=high
	get_viewport().msaa_3d=Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED

func panel_style():
	var style=StyleBoxFlat.new()
	style.bg_color=Color(0.045,0.075,0.105,0.94) if faction==0 else Color(0.105,0.065,0.13,0.94)
	style.border_color=Color("9a845d")
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.shadow_color=Color(0,0,0,0.45)
	style.shadow_size=5
	style.content_margin_left=12
	style.content_margin_right=12
	style.content_margin_top=8
	style.content_margin_bottom=8
	return style

func panel(parent,r):
	var p=PanelContainer.new()
	p.position=r.position
	p.size=r.size
	p.add_theme_stylebox_override("panel",panel_style())
	parent.add_child(p)
	panels.append(p)
	return p

func label(parent,t,size,color=Color("e6e8e5")):
	var l=Label.new()
	l.text=t
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	parent.add_child(l)
	return l

func button(parent,t,fn):
	var b=Button.new()
	b.text=t
	b.custom_minimum_size=Vector2(0,30)
	b.add_theme_font_size_override("font_size",14)
	b.focus_mode=Control.FOCUS_NONE
	var st=StyleBoxFlat.new()
	st.bg_color=Color("263746")
	st.border_color=Color("7d7259")
	st.set_border_width_all(1)
	st.set_corner_radius_all(4)
	st.content_margin_left=10
	st.content_margin_right=10
	st.content_margin_top=5
	st.content_margin_bottom=5
	b.add_theme_stylebox_override("normal",st)
	var hover=st.duplicate()
	hover.bg_color=Color("3d5261")
	b.add_theme_stylebox_override("hover",hover)
	b.pressed.connect(fn)
	parent.add_child(b)
	return b

func build_hud():
	var layer=CanvasLayer.new()
	add_child(layer)
	root_ui=Control.new()
	layer.add_child(root_ui)
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var top=panel(root_ui,Rect2(14,12,1252,70))
	var stack=VBoxContainer.new()
	top.add_child(stack)
	var tr=HBoxContainer.new()
	stack.add_child(tr)
	title_label=label(tr,"",21,Color("e5c68a"))
	var space=Control.new()
	space.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	tr.add_child(space)
	turn_label=label(tr,"",16,Color("d5e5ee"))
	var nav=HBoxContainer.new()
	stack.add_child(nav)
	label(nav,"PLANETARY COMMAND   /   FIRST CONTACT",13,accent)
	var nav_sp=Control.new()
	nav_sp.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	nav.add_child(nav_sp)
	button(nav,"Overview",overview)
	button(nav,"Inspect",focus_selected)
	button(nav,"Vanguard [V]",inspect_vanguard)
	button(nav,"Switch faction",switch_faction)
	button(nav,"Graphics [F1]",toggle_quality)
	var right=panel(root_ui,Rect2(1004,100,262,300))
	var rv=VBoxContainer.new()
	rv.add_theme_constant_override("separation",9)
	right.add_child(rv)
	label(rv,"FIELD INTELLIGENCE",17,Color("e5c68a"))
	info=label(rv,"",16)
	info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size=Vector2(232,100)
	stats=label(rv,"",15,Color("a8c8dc"))
	stats.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	move_button=button(rv,"Issue movement order",func():
		moving=true
		status.text="Select a destination on the terrain."
	)
	button(rv,"Next unit [Tab]",next_unit)
	button(rv,"Focus selected [F]",focus_selected)
	var mini=panel(root_ui,Rect2(14,512,200,195))
	var mv=VBoxContainer.new()
	mini.add_child(mv)
	label(mv,"SECTOR 07   /   VAELOR",13,Color("e5c68a"))
	map_view=MapView.new()
	map_view.world=self
	map_view.custom_minimum_size=Vector2(174,130)
	mv.add_child(map_view)
	perf=label(mv,"",12,Color("a8c8dc"))
	var bottom=panel(root_ui,Rect2(225,627,1041,80))
	var bv=VBoxContainer.new()
	bottom.add_child(bv)
	var br=HBoxContainer.new()
	bv.add_child(br)
	status=label(br,"Select units, inspect colonies and explore the map.",15)
	status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	end_button=button(br,"  END TURN  [Enter]  ",advance)
	label(bv,"WASD / arrows pan   •   Q/E rotate   •   Scroll zoom   •   Middle drag   •   Left select   •   Right move",12,Color("a8c8dc"))

func update_hud():
	if title_label==null: return
	title_label.text="UNITED COLONIAL COMMAND" if faction==0 else "ASCENDANT CONCLAVE"
	turn_label.text="FIRST CONTACT  |  TURN %02d  |  VISUAL TEST" % turn
	if selected<0: return
	var e=entities[selected]
	info.text="%s\n%s\n\n%s" % [e.name.to_upper(),"UCC" if e.faction==0 else "CONCLAVE",e.desc]
	if e.name=="Vanguard Commando":
		info.text+="\n\n"+("Imported textured model" if e.node.has_meta("imported_asset") else "Procedural placeholder — awaiting asset")
	stats.text="HP %d   ATK %d   DEF %d\nMovement %d/2" % [e.health,e.attack,e.defense,e.moves]
	move_button.disabled=e.kind=="colony" or e.faction!=faction or e.moves<=0
