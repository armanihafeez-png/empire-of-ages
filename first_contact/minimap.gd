extends Control
var world
var map_texture:Texture2D
func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var img=Image.create(120,90,false,Image.FORMAT_RGB8)
	for i in range(120):
		for j in range(90):
			var x=-60.0+i
			var z=-45.0+j
			var h=world.land.height(x,z)
			var col=Color("486b54").lerp(Color("9d9d83"),clampf(h/15.0,0.0,1.0))
			if absf(x-world.land.river_x(z))<world.land.river_width(z): col=Color("277a88")
			img.set_pixel(i,j,col)
	map_texture=ImageTexture.create_from_image(img)
func _draw():
	if not is_instance_valid(world) or map_texture==null: return
	var rect=Rect2(Vector2.ZERO,size)
	draw_texture_rect(map_texture,rect,false)
	var tex=Vector2(size.x/120.0,size.y/90.0)
	for e in world.entities:
		var p=e.node.position
		var loc=Vector2((p.x+60.0)*tex.x,(p.z+45.0)*tex.y)
		var color=Color("56d8ff") if e.faction==0 else Color("d58aff")
		draw_circle(loc,5.0 if e.kind=="colony" else 2.6,color)
	var c=world.focus
	var a=Vector2((c.x+60.0)*tex.x,(c.z+45.0)*tex.y)
	var s=Vector2(world.zoom*1.55*tex.x,world.zoom*tex.y)
	draw_rect(Rect2(a-s/2.0,s),Color("f2d39c"),false,1.2)
	draw_rect(rect,Color("93815c"),false,1.0)
