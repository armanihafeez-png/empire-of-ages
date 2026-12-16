extends Node3D
## Original parametric mesh kit. No borrowed game assets.
var mats={}
var meshes={}
var emitters=[]
var hover_nodes=[]
var rotators=[]
const STEEL=Color("39464f")
const DARK=Color("17262f")
const OLIVE=Color("626e58")
const GOLD=Color("bfa16b")
const CYAN=Color("43c6ed")
const IVORY=Color("e2ded1")
const PEARL=Color("9d9aaa")
const VIOLET=Color("bc62f4")
const DEEP=Color("39334e")

func material(c,glow=false,metal=0.4):
	var key=str(c)+str(glow)+str(metal)
	if mats.has(key): return mats[key]
	var m=StandardMaterial3D.new()
	m.albedo_color=c
	m.metallic=metal
	m.roughness=0.68 if metal>0.2 else 0.88
	if glow:
		m.emission_enabled=true
		m.emission=c
		m.emission_energy_multiplier=0.75
	mats[key]=m
	return m

func part(root,mesh,pos,c,rot=Vector3.ZERO,glow=false):
	var n=MeshInstance3D.new()
	n.mesh=mesh
	n.position=pos
	n.rotation=rot
	n.material_override=material(c,glow)
	root.add_child(n)
	if glow: n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func box(root,p,s,c,rot=Vector3.ZERO,glow=false):
	var k="b"+str(s)
	if not meshes.has(k):
		meshes[k]=chamfer_mesh(s)
	return part(root,meshes[k],p,c,rot,glow)

func cyl(root,p,r1,r2,h,c,rot=Vector3.ZERO,sides=10,glow=false):
	var k="c"+str([r1,r2,h,sides])
	if not meshes.has(k):
		var m=CylinderMesh.new()
		m.top_radius=r1
		m.bottom_radius=r2
		m.height=h
		m.radial_segments=sides
		m.rings=1
		meshes[k]=m
	return part(root,meshes[k],p,c,rot,glow)

func ball(root,p,s,c,glow=false):
	var k="sphere"
	if not meshes.has(k):
		var m=SphereMesh.new()
		m.radial_segments=12
		m.rings=8
		meshes[k]=m
	var n=part(root,meshes[k],p,c,Vector3.ZERO,glow)
	n.scale=s
	return n

func ring(root,p,inner,outer,c,rot=Vector3.ZERO,glow=false):
	var k="r"+str([inner,outer])
	if not meshes.has(k):
		var m=TorusMesh.new()
		m.inner_radius=inner
		m.outer_radius=outer
		m.rings=36
		m.ring_segments=7
		meshes[k]=m
	return part(root,meshes[k],p,c,rot,glow)

func joint(root,a,b,r,c):
	var v=b-a
	var n=cyl(root,(a+b)*0.5,r*0.8,r,v.length(),c)
	n.quaternion=Quaternion(Vector3.UP,v.normalized())
	return n

func mount(parent,p,heading=0.0):
	var n=Node3D.new()
	n.position=p
	n.rotation.y=heading
	parent.add_child(n)
	return n

func pad(root,p,r,alien=false):
	var trim=GOLD if alien else STEEL
	var energy=VIOLET if alien else CYAN
	cyl(root,p+Vector3.UP*0.10,r,r+0.25,0.22,trim,Vector3.ZERO,12)
	cyl(root,p+Vector3.UP*0.23,r-0.2,r-0.05,0.16,DEEP if alien else DARK,Vector3.ZERO,12)
	ring(root,p+Vector3.UP*0.34,r-0.29,r-0.22,energy,Vector3.ZERO,true)

func human_colony(parent,p):
	var root=mount(parent,p)
	pad(root,Vector3.ZERO,7.6)
	box(root,Vector3(0,0.7,0),Vector3(6.3,0.8,5.4),DARK)
	box(root,Vector3(0,1.5,0),Vector3(5.8,1.6,4.6),OLIVE)
	box(root,Vector3(0,2.7,-0.3),Vector3(3.8,1.0,3.2),STEEL)
	box(root,Vector3(0,3.35,-0.3),Vector3(2.8,0.33,2.6),GOLD)
	box(root,Vector3(0,3.7,-0.3),Vector3(2.4,0.45,2.2),DARK)
	for x in [-1,1]:
		box(root,Vector3(x*2.8,1.55,0),Vector3(0.65,1.9,4.2),STEEL)
		for z in [-1.65,-0.55,0.55,1.65]:
			box(root,Vector3(x*3.15,1.8,z),Vector3(0.055,0.25,0.72),CYAN,Vector3.ZERO,true)
		box(root,Vector3(x*1.6,2.8,1.33),Vector3(0.85,0.40,0.11),CYAN,Vector3.ZERO,true)
		box(root,Vector3(x*1.5,1.6,2.38),Vector3(1.05,1.45,0.18),DARK)
		for i in range(5):
			box(root,Vector3(x*1.5,0.98+i*0.24,2.5),Vector3(0.93,0.065,0.1),GOLD)
	box(root,Vector3(0,1.2,2.43),Vector3(1.5,1.65,0.24),DARK)
	box(root,Vector3(0,2.25,2.56),Vector3(1.5,0.12,0.12),CYAN,Vector3.ZERO,true)
	for i in range(4):
		var a=i*PI/2.0+PI/4.0
		var q=Vector3(cos(a)*5.4,0.35,sin(a)*5.4)
		var module=mount(root,q,-a)
		box(module,Vector3(0,0.4,0),Vector3(2.5,0.7,2.3),STEEL)
		box(module,Vector3(0,1.05,0),Vector3(2.15,0.85,1.85),OLIVE)
		box(module,Vector3(0,1.55,0),Vector3(1.85,0.22,1.60),DARK)
		for n in range(4): box(module,Vector3(-0.75+n*0.5,0.93,1.0),Vector3(0.26,0.33,0.10),CYAN,Vector3.ZERO,true)
		if i%2==0:
			cyl(module,Vector3(0,2.0,0),0.52,0.72,1.0,DARK)
			cyl(module,Vector3(0,2.55,0),0.43,0.43,0.28,CYAN,Vector3.ZERO,12,true)
			ring(module,Vector3(0,2.57,0),0.52,0.65,GOLD)
		else:
			box(module,Vector3(0,1.95,0),Vector3(1.5,0.55,1.35),STEEL)
			for x in [-0.48,0.48]: box(module,Vector3(x,1.98,0.78),Vector3(0.33,0.20,0.05),GOLD)
	# Radar mast and rotating dish.
	cyl(root,Vector3(0,4.3,-0.3),0.14,0.22,1.1,STEEL)
	var dish=mount(root,Vector3(0,4.95,-0.3))
	cyl(dish,Vector3.ZERO,1.1,0.40,0.33,STEEL,Vector3(0.45,0,0),16)
	cyl(dish,Vector3(0,0.2,0),0.18,0.18,0.45,GOLD,Vector3(0.45,0,0))
	rotators.append(dish)
	for x in [-1,1]:
		for z in [-1,1]:
			var t=mount(root,Vector3(x*4.7,0.32,z*2.65))
			cyl(t,Vector3(0,0.38,0),0.48,0.75,0.75,STEEL)
			box(t,Vector3(0,0.91,0),Vector3(0.68,0.46,0.72),DARK)
			box(t,Vector3(0,0.99,0.58),Vector3(0.21,0.20,0.95),GOLD)
	# Landing apron and approach markings.
	box(root,Vector3(0,0.35,5.65),Vector3(3.2,0.10,2.8),DARK)
	for x in [-1,1]:
		box(root,Vector3(x*1.3,0.42,5.65),Vector3(0.12,0.04,2.5),GOLD)
	return root

func alien_colony(parent,p):
	var root=mount(parent,p)
	pad(root,Vector3.ZERO,7.6,true)
	cyl(root,Vector3(0,0.52,0),4.6,5.3,0.65,IVORY,Vector3.ZERO,12)
	cyl(root,Vector3(0,1.0,0),3.6,4.6,0.55,GOLD,Vector3.ZERO,12)
	cyl(root,Vector3(0,1.65,0),2.5,3.6,1.0,IVORY,Vector3.ZERO,12)
	cyl(root,Vector3(0,2.5,0),1.4,2.45,1.1,PEARL,Vector3.ZERO,12)
	ball(root,Vector3(0,3.2,0),Vector3(1.65,2.1,1.65),VIOLET,true)
	ring(root,Vector3(0,3.25,0),2.5,2.62,GOLD)
	var halo=mount(root,Vector3(0,5.15,0))
	ring(halo,Vector3.ZERO,2.7,2.91,GOLD)
	ring(halo,Vector3.UP*0.13,2.76,2.82,VIOLET,Vector3.ZERO,true)
	rotators.append(halo)
	for i in range(6):
		var a=i*TAU/6.0
		var t=mount(root,Vector3(cos(a)*3.6,0.70,sin(a)*3.6),-a)
		cyl(t,Vector3(0,0.65,0),0.63,1.15,1.30,IVORY,Vector3.ZERO,6)
		cyl(t,Vector3(0,1.52,0),0.34,0.65,0.45,GOLD,Vector3.ZERO,6)
		cyl(t,Vector3(-0.23,2.4,0),0.045,0.64,1.9,IVORY,Vector3(0,0,0.19),6)
		cyl(t,Vector3(-0.40,3.52,0),0.015,0.26,0.88,VIOLET,Vector3(0,0,0.19),5,true)
		for side in [-1,1]:
			joint(t,Vector3(0.42,0.75,side*0.50),Vector3(0.15,2.55,side*0.28),0.10,GOLD)
	for i in range(4):
		var a=i*TAU/4.0+PI/4.0
		var t=mount(root,Vector3(cos(a)*6.0,0.38,sin(a)*6.0),a)
		cyl(t,Vector3(0,0.27,0),0.65,1.0,0.55,IVORY,Vector3.ZERO,8)
		ball(t,Vector3(0,0.72,0),Vector3(1.10,0.8,1.10),PEARL)
		ring(t,Vector3(0,0.94,0),0.49,0.57,VIOLET,Vector3.ZERO,true)
		cyl(t,Vector3(0,1.25,0),0.025,0.27,0.65,GOLD,Vector3.ZERO,6)
	return root

func human_soldier(parent,p,elite=false):
	var root=mount(parent,p)
	var body=mount(root,Vector3.ZERO)
	var color=STEEL if elite else OLIVE
	var energy=CYAN
	var scale_factor=1.42 if elite else 1.0
	body.scale=Vector3(scale_factor*(1.1 if elite else 1.0),scale_factor,scale_factor)
	# Sculpted segmented limbs, articulated joints, boots and armour plates.
	for x in [-1,1]:
		var hip=Vector3(x*0.17,0.80,0)
		var knee=Vector3(x*0.20,0.46,0.045)
		var foot=Vector3(x*0.22,0.13,-0.025)
		joint(body,hip,knee,0.15,color)
		ball(body,knee,Vector3(0.27,0.25,0.28),DARK)
		joint(body,knee,foot,0.12,STEEL)
		box(body,Vector3(x*0.22,0.08,0.085),Vector3(0.27,0.15,0.39),DARK)
		box(body,Vector3(x*0.20,0.42,0.14),Vector3(0.25,0.27,0.10),GOLD if elite else STEEL)
		if elite: box(body,Vector3(x*0.19,0.69,0.11),Vector3(0.08,0.22,0.06),energy,Vector3.ZERO,true)
	box(body,Vector3(0,0.82,0),Vector3(0.48,0.20,0.30),DARK)
	cyl(body,Vector3(0,1.08,0),0.33,0.22,0.44,color,Vector3.ZERO,6)
	box(body,Vector3(0,1.17,0.12),Vector3(0.50,0.25,0.15),STEEL)
	box(body,Vector3(0,1.17,0.212),Vector3(0.23,0.075,0.035),energy,Vector3.ZERO,true)
	box(body,Vector3(0,1.13,-0.19),Vector3(0.39,0.38,0.18),DARK)
	for x in [-1,1]:
		var shoulder=Vector3(x*0.35,1.22,0)
		var elbow=Vector3(x*0.41,0.98,0.13)
		var hand=Vector3(x*0.27,0.98,0.36)
		ball(body,shoulder,Vector3(0.40,0.29,0.36) if elite else Vector3(0.32,0.24,0.30),GOLD if elite else color)
		joint(body,shoulder,elbow,0.12,DARK)
		joint(body,elbow,hand,0.105,color)
		ball(body,hand,Vector3(0.15,0.16,0.16),STEEL)
		if elite: box(body,shoulder+Vector3(0,0.02,0.17),Vector3(0.18,0.11,0.05),energy,Vector3.ZERO,true)
	ball(body,Vector3(0,1.52,0),Vector3(0.35,0.42,0.36),color)
	box(body,Vector3(0,1.54,0.17),Vector3(0.25,0.095,0.075),energy if elite else GOLD,Vector3.ZERO,elite)
	box(body,Vector3(0,1.42,0.14),Vector3(0.20,0.13,0.10),DARK)
	box(body,Vector3(0.12,0.99,0.44),Vector3(0.17,0.23,0.62),DARK)
	box(body,Vector3(0.12,1.13,0.48),Vector3(0.12,0.055,0.34),GOLD if elite else STEEL)
	cyl(body,Vector3(0.12,1.01,0.84),0.035,0.055,0.36,STEEL,Vector3(PI/2,0,0))
	if elite:
		for x in [-1,1]:
			box(body,Vector3(x*0.17,1.20,-0.25),Vector3(0.11,0.48,0.11),GOLD)
			box(body,Vector3(x*0.17,1.20,-0.32),Vector3(0.07,0.31,0.05),energy,Vector3.ZERO,true)
	return root

func alien_soldier(parent,p,elite=false):
	var root=mount(parent,p)
	var body=mount(root,Vector3.ZERO)
	body.scale=Vector3.ONE*(1.48 if elite else 1.0)
	for x in [-1,1]:
		var hip=Vector3(x*0.16,0.80,0)
		var knee=Vector3(x*0.22,0.46,0.06)
		var ankle=Vector3(x*0.17,0.10,-0.04)
		joint(body,hip,knee,0.12,IVORY)
		joint(body,knee,ankle,0.095,PEARL)
		ball(body,knee,Vector3(0.24,0.23,0.22),GOLD)
		box(body,Vector3(x*0.18,0.075,0.09),Vector3(0.22,0.13,0.38),IVORY)
		cyl(body,Vector3(x*0.2,0.4,0.04),0.045,0.12,0.28,GOLD,Vector3(0,0,-x*0.13),6)
	cyl(body,Vector3(0,0.87,0),0.18,0.29,0.32,DEEP,Vector3.ZERO,8)
	cyl(body,Vector3(0,1.12,0),0.30,0.16,0.42,IVORY,Vector3.ZERO,8)
	ball(body,Vector3(0,1.12,0.19),Vector3(0.25,0.31,0.15),GOLD)
	ball(body,Vector3(0,1.13,0.275),Vector3(0.12,0.17,0.06),VIOLET,true)
	for x in [-1,1]:
		var shoulder=Vector3(x*0.32,1.22,0)
		var elbow=Vector3(x*0.37,1.0,0.12)
		var hand=Vector3(x*0.28,1.0,0.36)
		ball(body,shoulder,Vector3(0.37,0.23,0.33),IVORY)
		cyl(body,shoulder+Vector3(x*0.11,0.13,0),0.015,0.18,0.35,GOLD,Vector3(0,0,-x*0.32),6)
		joint(body,shoulder,elbow,0.10,DEEP)
		joint(body,elbow,hand,0.10,IVORY)
		ball(body,hand,Vector3(0.13,0.15,0.14),GOLD)
	ball(body,Vector3(0,1.51,0),Vector3(0.29,0.41,0.31),IVORY)
	cyl(body,Vector3(0,1.78,-0.02),0.025,0.14,0.33,GOLD,Vector3.ZERO,6)
	box(body,Vector3(0,1.52,0.16),Vector3(0.21,0.075,0.06),VIOLET,Vector3.ZERO,true)
	if elite:
		var h=mount(body,Vector3(0,1.96,0))
		ring(h,Vector3.ZERO,0.45,0.49,GOLD,Vector3.ZERO)
		ring(h,Vector3.UP*0.03,0.44,0.46,VIOLET,Vector3.ZERO,true)
		rotators.append(h)
		for x in [-1,1]:
			box(body,Vector3(x*0.2,0.58,-0.19),Vector3(0.23,0.83,0.045),DEEP,Vector3(-0.14,0,x*0.08))
			box(body,Vector3(x*0.2,0.58,-0.22),Vector3(0.04,0.8,0.03),GOLD,Vector3(-0.14,0,x*0.08))
		var blade=mount(body,Vector3(0.29,1.0,0.37),0)
		cyl(blade,Vector3(0,0.51,0),0.015,0.075,1.06,VIOLET,Vector3(0,0,-0.18),4,true)
		cyl(blade,Vector3(0,0.08,0),0.11,0.08,0.20,GOLD,Vector3.ZERO,6)
		var shield=mount(body,Vector3(-0.38,1.05,0.22))
		cyl(shield,Vector3.ZERO,0.39,0.39,0.09,IVORY,Vector3(PI/2,0,0),6)
		ring(shield,Vector3(0,0,0.07),0.32,0.37,VIOLET,Vector3(PI/2,0,0),true)
	else:
		cyl(body,Vector3(0.10,1.00,0.5),0.075,0.13,0.64,DEEP,Vector3(PI/2,0,0),6)
		cyl(body,Vector3(0.10,1.00,0.84),0.04,0.06,0.16,VIOLET,Vector3(PI/2,0,0),6,true)
	return root

func tank(parent,p,alien=false):
	var root=mount(parent,p)
	if alien:
		var hull=mount(root,Vector3.UP*0.42)
		ball(hull,Vector3(0,0.63,0),Vector3(3.0,0.80,3.8),IVORY)
		ball(hull,Vector3(0,0.99,-0.10),Vector3(1.55,0.86,2.0),DEEP)
		for x in [-1,1]:
			ball(hull,Vector3(x*1.10,0.48,0.12),Vector3(0.91,0.55,3.35),PEARL)
			cyl(hull,Vector3(x*1.10,0.16,0),0.35,0.45,0.20,VIOLET,Vector3.ZERO,10,true)
			cyl(hull,Vector3(x*0.48,1.02,1.02),0.10,0.18,1.6,GOLD,Vector3(PI/2,0,0),8)
			cyl(hull,Vector3(x*0.48,1.02,1.88),0.055,0.09,0.20,VIOLET,Vector3(PI/2,0,0),8,true)
		ring(hull,Vector3(0,1.21,-0.10),0.55,0.60,VIOLET,Vector3.ZERO,true)
		hover_nodes.append({"node":hull,"height":0.42,"phase":p.x})
	else:
		for x in [-1,1]:
			box(root,Vector3(x*1.05,0.47,0),Vector3(0.80,0.78,3.45),DARK)
			for z in [-1.35,-0.9,-0.45,0,0.45,0.9,1.35]:
				cyl(root,Vector3(x*1.49,0.45,z),0.31,0.31,0.13,STEEL,Vector3(0,0,PI/2),12)
			for z in [-1.2,-0.6,0,0.6,1.2]:
				box(root,Vector3(x*1.05,0.91,z),Vector3(0.89,0.13,0.5),OLIVE)
		box(root,Vector3(0,0.76,0),Vector3(2.0,0.67,3.25),OLIVE)
		box(root,Vector3(0,1.13,-0.14),Vector3(1.75,0.44,2.20),STEEL)
		cyl(root,Vector3(0,1.43,-0.10),0.73,0.93,0.42,DARK,Vector3.ZERO,8)
		box(root,Vector3(0,1.71,-0.10),Vector3(1.3,0.40,1.25),OLIVE)
		cyl(root,Vector3(0,1.75,1.15),0.13,0.19,2.30,STEEL,Vector3(PI/2,0,0),10)
		cyl(root,Vector3(0,1.75,2.33),0.17,0.21,0.30,GOLD,Vector3(PI/2,0,0),8)
		for x in [-1,1]:
			box(root,Vector3(x*0.55,1.40,0.91),Vector3(0.32,0.13,0.06),CYAN,Vector3.ZERO,true)
	return root

func aircraft(parent,p,alien=false):
	var root=mount(parent,p)
	var h=mount(root,Vector3.UP*5.2)
	if alien:
		ball(h,Vector3.ZERO,Vector3(1.3,0.6,2.6),IVORY)
		for x in [-1,1]:
			ball(h,Vector3(x*1.15,0,-0.15),Vector3(2.3,0.24,2.0),PEARL)
			cyl(h,Vector3(x*1.5,0,-0.4),0.2,0.36,0.26,VIOLET,Vector3.ZERO,8,true)
			joint(h,Vector3(x*0.6,0.12,0.3),Vector3(x*2.1,0.12,-0.7),0.05,GOLD)
		ball(h,Vector3(0,0.29,0.25),Vector3(0.58,0.22,0.9),VIOLET,true)
	else:
		box(h,Vector3.ZERO,Vector3(0.85,0.5,2.9),OLIVE)
		box(h,Vector3(0,0.19,0.65),Vector3(0.64,0.32,0.85),DARK)
		for x in [-1,1]:
			box(h,Vector3(x*1.1,0,-0.25),Vector3(1.8,0.17,0.9),STEEL,Vector3(0,x*0.16,0))
			cyl(h,Vector3(x*1.45,0,-0.31),0.37,0.37,0.85,DARK,Vector3(PI/2,0,0),12)
			cyl(h,Vector3(x*1.45,0,-0.78),0.27,0.31,0.11,CYAN,Vector3(PI/2,0,0),12,true)
			box(h,Vector3(x*0.41,0.34,-0.85),Vector3(0.10,0.65,0.75),OLIVE,Vector3(0,0,x*0.2))
		box(h,Vector3(0,0.35,0.95),Vector3(0.4,0.09,0.52),CYAN,Vector3.ZERO,true)
	hover_nodes.append({"node":h,"height":5.2,"phase":p.z})
	return root

func animate(t,dt):
	for h in hover_nodes:
		if is_instance_valid(h.node): h.node.position.y=h.height+sin(t*1.35+h.phase)*0.15
	for r in rotators:
		if is_instance_valid(r): r.rotation.y+=dt*0.24

# 26 planar faces, clipped edges and explicit outward normals.
func chamfer_mesh(s):
	var h=s*0.5
	var b=minf(minf(h.x,h.y),h.z)*0.32
	var points=[]
	for x in [-1,1]:
		for y in [-1,1]:
			for z in [-1,1]:
				points.append(Vector3(x*h.x,y*(h.y-b),z*(h.z-b)))
				points.append(Vector3(x*(h.x-b),y*h.y,z*(h.z-b)))
				points.append(Vector3(x*(h.x-b),y*(h.y-b),z*h.z))
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [-1,0,1]:
		for y in [-1,0,1]:
			for z in [-1,0,1]:
				var n=Vector3(x,y,z)
				if n==Vector3.ZERO: continue
				n=n.normalized()
				var plane=-INF
				for v in points: plane=maxf(plane,n.dot(v))
				var face=[]
				var mid=Vector3.ZERO
				for v in points:
					if absf(n.dot(v)-plane)<0.00001:
						face.append(v)
						mid+=v
				if face.size()<3: continue
				mid/=face.size()
				var axis=n.cross(Vector3.UP if absf(n.y)<0.9 else Vector3.RIGHT).normalized()
				var tangent=n.cross(axis)
				face.sort_custom(func(p,q): return atan2((p-mid).dot(tangent),(p-mid).dot(axis))>atan2((q-mid).dot(tangent),(q-mid).dot(axis)))
				for i in range(1,face.size()-1):
					for v in [face[0],face[i],face[i+1]]:
						st.set_normal(n)
						st.set_uv(Vector2(v.dot(axis),v.dot(tangent)))
						st.add_vertex(v)
	return st.commit()

# Reduce draw submissions without removing individual unit transforms.
# Keep rotating and hovering subassemblies independent.
func collect_static(root,node,groups,remove):
	for child in node.get_children():
		if child in rotators: continue
		var animated=false
		for h in hover_nodes:
			if child==h.node:
				animated=true
				break
		if animated: continue
		if child is MeshInstance3D and child.mesh!=null:
			var m=child.material_override
			if not groups.has(m): groups[m]=[]
			groups[m].append(child)
			remove.append(child)
		elif child is Node3D and not child is Label3D:
			collect_static(root,child,groups,remove)

func consolidate(root):
	var groups={}
	var remove=[]
	collect_static(root,root,groups,remove)
	for m in groups:
		var verts=PackedVector3Array()
		var norms=PackedVector3Array()
		var uvs=PackedVector2Array()
		var inds=PackedInt32Array()
		for n in groups[m]:
			var tr=root.global_transform.affine_inverse()*n.global_transform
			var normal_basis=tr.basis.inverse().transposed()
			var mesh=n.mesh
			for surface in range(mesh.get_surface_count()):
				var ar=mesh.surface_get_arrays(surface)
				var start=verts.size()
				var vs=ar[Mesh.ARRAY_VERTEX]
				var ns=ar[Mesh.ARRAY_NORMAL]
				var ts=ar[Mesh.ARRAY_TEX_UV]
				for i in range(vs.size()):
					verts.append(tr*vs[i])
					norms.append((normal_basis*ns[i]).normalized() if ns!=null and ns.size()>i else Vector3.UP)
					uvs.append(ts[i] if ts!=null and ts.size()>i else Vector2.ZERO)
				var ix=ar[Mesh.ARRAY_INDEX]
				if ix!=null and ix.size()>0:
					for i in ix: inds.append(start+i)
				else:
					for i in range(vs.size()): inds.append(start+i)
		if verts.is_empty(): continue
		var ar=[]
		ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX]=verts
		ar[Mesh.ARRAY_NORMAL]=norms
		ar[Mesh.ARRAY_TEX_UV]=uvs
		ar[Mesh.ARRAY_INDEX]=inds
		var merged=ArrayMesh.new()
		merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar)
		var instance=MeshInstance3D.new()
		instance.mesh=merged
		instance.material_override=m
		if m is StandardMaterial3D and m.emission_enabled:
			instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(instance)
	for n in remove:
		n.get_parent().remove_child(n)
		n.queue_free()
