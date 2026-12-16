extends Node3D
## Seamless terrain and instanced vegetation. All units use this height field.
const X = 60.0
const Z = 45.0
const HUMAN = Vector2(-24,12)
const ALIEN = Vector2(25,-9)
var noise = FastNoiseLite.new()
var rng = RandomNumberGenerator.new()
var material_cache = {}
var water: ShaderMaterial
var falls: ShaderMaterial

func _init():
	noise.seed = 32127
	noise.frequency = 0.062
	noise.fractal_octaves = 3
	rng.seed = 7933

func river_x(z):
	return 1.0 + 6.5*sin(z*0.105) + 1.7*cos(z*0.20)

func river_level(z):
	return 0.8 + 4.3*(1.0-smoothstep(-19.0,-14.0,z))

func river_width(z):
	return 3.4 + 0.65*sin(z*0.16) + 0.85*exp(-pow((z-23.0)/11.0,2.0))

func height(x,z):
	var n = noise.get_noise_2d(x,z)
	var ridge = 15.0*exp(-pow((x+46.0)/13.0,2.0)-pow((z+27.0)/23.0,2.0))
	ridge += 18.0*exp(-pow((x-43.0)/12.0,2.0)-pow((z+29.0)/17.0,2.0))
	ridge += 8.0*exp(-pow((x+33.0)/17.0,2.0)-pow((z-36.0)/15.0,2.0))
	var detail = noise.get_noise_2d(x*2.7+71.0,z*2.7-39.0)
	var raw = 2.0 + 5.0*n + ridge*(0.83+0.48*detail) + 2.8*sin(x*0.14)*cos(z*0.12)
	var cliff = 5.8*exp(-pow((z+17.0)/13.0,2.0))*smoothstep(5.0,10.0,absf(x-river_x(z)))*(1.0-smoothstep(12.0,22.0,absf(x-river_x(z))))
	raw += cliff
	var d = absf(x-river_x(z))
	var shore = river_level(z)-0.7 + 0.12*n
	raw = lerpf(shore,raw,smoothstep(river_width(z)-0.8,river_width(z)+3.8,d))
	for c in [HUMAN,ALIEN]:
		var dist = Vector2(x,z).distance_to(c)
		raw = lerpf(2.65 if c==HUMAN else 3.0,raw,smoothstep(9.0,16.0,dist))
	return raw

func point(x,z):
	return Vector3(x,height(x,z),z)

func normal_at(x,z):
	var e = 0.22
	return Vector3(height(x-e,z)-height(x+e,z),2*e,height(x,z-e)-height(x,z+e)).normalized()

func mat(c,emission=false):
	var k = str(c)+str(emission)
	if material_cache.has(k): return material_cache[k]
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.92
	if emission:
		m.emission_enabled=true
		m.emission=c
		m.emission_energy_multiplier=1.6
	material_cache[k]=m
	return m

func build():
	build_ground()
	build_water()
	build_forest()
	build_ruins()
	build_territory(HUMAN,13.5,Color("3ca8d9"))
	build_territory(ALIEN,13.5,Color("bd72f3"))

func vertex(st,x,z):
	var y = height(x,z)
	var normal = normal_at(x,z)
	var c = Color("576b37").lerp(Color("294a38"),clampf(noise.get_noise_2d(x*1.4,z*1.4)+0.5,0.0,1.0))
	var slope = 1.0-normal.y
	c = c.lerp(Color("5a5651"),smoothstep(0.07,0.37,slope))
	c = c.lerp(Color("8d7857"),(1.0-smoothstep(0.0,3.5,absf(x-river_x(z))-river_width(z)))*0.8)
	c = c.lerp(Color("a6aaa4"),smoothstep(9.5,15.5,y))
	for b in [HUMAN,ALIEN]:
		c=c.lerp(Color("525b45"),(1.0-smoothstep(9.0,11.0,Vector2(x,z).distance_to(b)))*0.5)
	st.set_normal(normal)
	st.set_color(c)
	st.add_vertex(Vector3(x,y,z))

func build_ground():
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step = 0.85
	var nx = ceili(X*2/step)
	var nz = ceili(Z*2/step)
	for i in range(nx):
		var x = -X+float(i)*step
		for j in range(nz):
			var z = -Z+float(j)*step
			vertex(st,x,z)
			vertex(st,x+step,z)
			vertex(st,x,z+step)
			vertex(st,x+step,z)
			vertex(st,x+step,z+step)
			vertex(st,x,z+step)
	var g = MeshInstance3D.new()
	g.mesh=st.commit()
	var shader=Shader.new()
	shader.code="""shader_type spatial;
render_mode cull_disabled;
varying vec3 wp;
varying vec4 tint;
float hash(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float n(vec2 p){ vec2 i=floor(p); vec2 f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y); }
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; tint=COLOR; }
void fragment(){
	float large=n(wp.xz*0.45);
	float detail=n(wp.xz*7.0)*0.65+n(wp.xz*18.0)*0.35;
	ALBEDO=tint.rgb*tint.rgb*(0.67+large*0.44+detail*0.32);
	ROUGHNESS=0.94;
	SPECULAR=0.18;
}"""
	var sm=ShaderMaterial.new()
	sm.shader=shader
	g.material_override=sm
	add_child(g)

func build_water():
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step = 0.45
	for i in range(200):
		var z=-Z+i*step
		var zz=z+step
		var x=river_x(z)
		var xx=river_x(zz)
		var w=river_width(z)
		var ww=river_width(zz)
		var a=Vector3(x-w,river_level(z),z)
		var b=Vector3(x+w,river_level(z),z)
		var c=Vector3(xx-ww,river_level(zz),zz)
		var d=Vector3(xx+ww,river_level(zz),zz)
		for v in [a,b,c,b,d,c]:
			st.set_uv(Vector2((v.x-river_x(v.z))/river_width(v.z)*0.5+0.5,v.z))
			st.add_vertex(v)
	st.generate_normals()
	var m=MeshInstance3D.new()
	m.mesh=st.commit()
	var sh=Shader.new()
	sh.code="""shader_type spatial;
render_mode cull_disabled;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	float a=sin(wp.z*2.8-wp.x*1.2-TIME*2.3);
	float b=sin(wp.x*5.0+wp.z*0.8+TIME*0.8);
	float c=sin(wp.x*9.0-wp.z*6.0+TIME*3.0);
	float ripple=a*0.45+b*0.35+c*0.20;
	float edge=smoothstep(0.37,0.49,abs(UV.x-0.5));
	float foam=smoothstep(0.58,0.87,ripple);
	float fall=1.0-smoothstep(1.0,4.0,abs(wp.z+16.4));
	ALBEDO=mix(vec3(0.012,0.085,0.12),vec3(0.025,0.26,0.30),ripple*0.5+0.5);
	ALBEDO=mix(ALBEDO,vec3(0.28,0.43,0.43),clamp(edge*0.20+foam*0.12+fall*0.45,0.,0.92));
	ROUGHNESS=0.28; SPECULAR=0.7;
}"""
	water=ShaderMaterial.new()
	water.shader=sh
	m.material_override=water
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)

func mesh_cylinder(r1,r2,h,sides=7):
	var m=CylinderMesh.new()
	m.top_radius=r1
	m.bottom_radius=r2
	m.height=h
	m.radial_segments=sides
	m.rings=1
	return m

func batch(mesh,material,transforms):
	if transforms.is_empty(): return
	var mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh
	mm.instance_count=transforms.size()
	for i in range(transforms.size()): mm.set_instance_transform(i,transforms[i])
	var inst=MultiMeshInstance3D.new()
	inst.multimesh=mm
	inst.material_override=material
	add_child(inst)

func build_forest():
	var trunks=[]
	var leaves=[]
	var crowns=[]
	var upper=[]
	var stones=[]
	var crystals=[]
	for i in range(2100):
		var x=rng.randf_range(-X+2,X-2)
		var z=rng.randf_range(-Z+2,Z-2)
		var p=Vector2(x,z)
		if p.distance_to(HUMAN)<15 or p.distance_to(ALIEN)<15: continue
		if absf(x-river_x(z))<river_width(z)+1.8: continue
		var h=height(x,z)
		var slope=normal_at(x,z).y
		if h>10.0 or slope<0.72:
			if rng.randf()<0.28: stones.append(Transform3D(Basis.from_scale(Vector3(rng.randf_range(0.35,1.4),rng.randf_range(0.35,0.9),rng.randf_range(0.4,1.0))),Vector3(x,h,z)))
			continue
		if noise.get_noise_2d(x*1.25,z*1.25) < -0.08 and rng.randf()<0.8:
			var s=rng.randf_range(0.6,1.35)
			var b=Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*s)
			trunks.append(Transform3D(b,Vector3(x,h+0.7*s,z)))
			leaves.append(Transform3D(b,Vector3(x,h+1.20*s,z)))
			crowns.append(Transform3D(b,Vector3(x,h+1.80*s,z)))
			upper.append(Transform3D(b,Vector3(x,h+2.40*s,z)))
		elif rng.randf()<0.12:
			stones.append(Transform3D(Basis.from_scale(Vector3(0.35,0.28,0.44)),Vector3(x,h,z)))
	for spot in [Vector2(-12,-20),Vector2(15,27),Vector2(39,10)]:
		for i in range(8):
			var p=spot+Vector2(rng.randf_range(-2,2),rng.randf_range(-2,2))
			var s=rng.randf_range(0.55,1.4)
			var b=Basis(Vector3.FORWARD,rng.randf_range(-0.3,0.3)).scaled(Vector3.ONE*s)
			crystals.append(Transform3D(b,point(p.x,p.y)+Vector3.UP*0.65*s))
	batch(mesh_cylinder(0.065,0.17,1.5,6),mat(Color("514235")),trunks)
	batch(mesh_cylinder(0.13,0.85,1.55,9),mat(Color("1c3d31")),leaves)
	batch(mesh_cylinder(0.05,0.66,1.42,8),mat(Color("31513b")),crowns)
	batch(mesh_cylinder(0.0,0.44,1.22,7),mat(Color("496444")),upper)
	var rock=SphereMesh.new()
	rock.radial_segments=7
	rock.rings=4
	batch(rock,mat(Color("777c77")),stones)
	batch(mesh_cylinder(0.03,0.4,1.6,6),mat(Color("daa95d"),true),crystals)

func add_mesh(parent,mesh,pos,material,rot=Vector3.ZERO):
	var n=MeshInstance3D.new()
	n.mesh=mesh
	n.position=pos
	n.rotation=rot
	n.material_override=material
	parent.add_child(n)
	return n

func build_ruins():
	var root=Node3D.new()
	root.position=point(-13,-25)
	add_child(root)
	var stone=mat(Color("686e74"))
	var light=mat(Color("6fc2d1"),true)
	for i in range(5):
		var b=BoxMesh.new()
		b.size=Vector3(1.5,4.5-i*0.3,1.2)
		var a=i*TAU/5.0
		add_mesh(root,b,Vector3(cos(a)*3.4,b.size.y*0.5,sin(a)*3.4),stone,Vector3(0,a,0.16))
	var tor= TorusMesh.new()
	tor.inner_radius=2.6
	tor.outer_radius=3.0
	tor.rings=36
	tor.ring_segments=8
	add_mesh(root,tor,Vector3(0,2.6,0),light,Vector3(PI/2,0,0))

func build_territory(c,r,color):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(96):
		var a=i*TAU/96.0
		var b=(i+1)*TAU/96.0
		var ps=[]
		for entry in [[a,r-0.055],[a,r+0.055],[b,r-0.055],[b,r+0.055]]:
			var p=c+Vector2(cos(entry[0]),sin(entry[0]))*entry[1]
			ps.append(point(p.x,p.y)+Vector3.UP*0.08)
		for v in [ps[0],ps[1],ps[2],ps[1],ps[3],ps[2]]: st.add_vertex(v)
	st.generate_normals()
	var obj=MeshInstance3D.new()
	obj.mesh=st.commit()
	var m=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.albedo_color=color
	obj.material_override=m
	add_child(obj)
