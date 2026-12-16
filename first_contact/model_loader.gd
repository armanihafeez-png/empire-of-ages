extends RefCounted
const VANGUARD = "res://first_contact/models/vanguard_mk1.glb"

static func collect_mesh_bounds(node, tr, bounds):
	if node is MeshInstance3D and node.mesh!=null:
		var a=tr*node.get_aabb()
		bounds.append(a)
	for c in node.get_children():
		if c is Node3D:
			collect_mesh_bounds(c,tr*c.transform,bounds)

static func load_into(parent,path,height):
	if not ResourceLoader.exists(path,"PackedScene"): return false
	var scene=ResourceLoader.load(path,"PackedScene")
	if not scene is PackedScene: return false
	var model=scene.instantiate()
	if not model is Node3D:
		model.free()
		return false
	var wrap=Node3D.new()
	wrap.name="ImportedModel"
	wrap.add_child(model)
	var boxes=[]
	collect_mesh_bounds(model,model.transform,boxes)
	if boxes.is_empty():
		wrap.free()
		return false
	var box=boxes[0]
	for i in range(1,boxes.size()): box=box.merge(boxes[i])
	if box.size.y<0.001:
		wrap.free()
		return false
	var factor=height/box.size.y
	wrap.scale=Vector3.ONE*factor
	wrap.position=-Vector3(box.get_center().x,box.position.y,box.get_center().z)*factor
	parent.add_child(wrap)
	parent.set_meta("imported_asset",true)
	parent.set_meta("imported_height",height)
	var players=model.find_children("*","AnimationPlayer",true,false)
	if not players.is_empty():
		parent.set_meta("asset_animation",players[0])
		set_motion(parent,false)
	return true

static func set_motion(parent,moving):
	if not parent.has_meta("asset_animation"): return
	var p=parent.get_meta("asset_animation")
	if not is_instance_valid(p): return
	var keys=["walk","run","locomotion"] if moving else ["idle","stand","rest"]
	for k in keys:
		for name in p.get_animation_list():
			if str(name).to_lower().contains(k):
				if p.current_animation!=name or not p.is_playing():
					p.play(name)
				return
	if moving and p.is_playing(): p.stop()
