extends SceneTree
## Capture all five tiers in a single orthographic pass. The pack and HUD
## share the result so opening a chest never creates dozens of live worlds.
const Catalog=preload("res://game/catalog.gd")
const Loot=preload("res://models/loot.gd")
const TILE=128
const STEP=2.0

func _initialize():
	if not OS.has_feature("editor") or "--verify" not in OS.get_cmdline_user_args() or AudioServer.get_driver_name()!="Dummy" or DisplayServer.get_name()=="headless":
		quit(1)
		return
	bake.call_deferred()

func bake():
	var vp=SubViewport.new()
	vp.own_world_3d=true
	vp.transparent_bg=true
	vp.size=Vector2i(20,20)*TILE
	vp.msaa_3d=Viewport.MSAA_4X
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=STEP*20
	vp.add_child(camera)
	camera.position.z=8.0
	camera.current=true
	var loot=Loot.new()
	for i in Catalog.COUNT:
		var item=Catalog.item(i)
		var model=loot.model(item)
		vp.add_child(model)
		var angled=item.kind=="weapon" or item.shape in ["map","torch","pickaxe","key","scroll","feather","carrot","fish"]
		model.rotation=Vector3(.19,-.36,-.76 if angled else -.14)
		if item.shape in ["crossbow","pie","stew","bread","cheese","ring","apple","whetstone"]: model.rotation.x=.65
		if item.shape=="tome": model.rotation=Vector3(.19,-.29,-.19)
		if item.shape in ["shield","buckler","mask","helmet"]: model.rotation=Vector3(.21,-.52,-.09)
		if item.shape in ["bow","longbow"]: model.rotation=Vector3(.2,-.28,-.47)
		var ink=ShaderMaterial.new()
		ink.shader=preload("res://tests/icon.gdshader")
		ink.set_shader_parameter("enamel",Color(item.color))
		ink.set_shader_parameter("steel",1.0 if item.kind in ["weapon","armor"] else .2)
		var rect=Rect2()
		var first=true
		for mesh in model.find_children("*","MeshInstance3D",true,false):
			mesh.material_override=ink
			for point in mesh.mesh.get_faces():
				var v=mesh.global_transform*point
				if first:
					rect.position=Vector2(v.x,v.y)
					first=false
				rect=rect.expand(Vector2(v.x,v.y))
		var fit=1.82/maxf(.1,maxf(rect.size.x,rect.size.y))
		model.scale*=fit
		model.position=Vector3((i%20-9.5)*STEP-rect.get_center().x*fit,(9.5-i/20)*STEP-rect.get_center().y*fit,0)
	for k in 4: await process_frame
	await RenderingServer.frame_post_draw
	var img=vp.get_texture().get_image()
	# Raised highlights and a narrow ink contour keep narrow blades and
	# bowstrings readable on dark inventory backgrounds.
	var silhouette=img.duplicate()
	for y in range(4,img.get_height()-4):
		for x in range(4,img.get_width()-4):
			var here=silhouette.get_pixel(x,y)
			if here.a>.26: continue
			if silhouette.get_pixel(x+1,y+1).a>.67 or silhouette.get_pixel(x+1,y).a>.64 or silhouette.get_pixel(x,y+1).a>.64:
				img.set_pixel(x,y,Color("ffe1adcf"))
			elif silhouette.get_pixel(x+2,y).a>.4 or silhouette.get_pixel(x-2,y).a>.4 or silhouette.get_pixel(x,y-3).a>.4 or silhouette.get_pixel(x,y+2).a>.4 or silhouette.get_pixel(x-2,y-2).a>.4:
				img.set_pixel(x,y,Color("0e0b0afa"))
	for i in Catalog.COUNT:
		var tile=img.get_region(Rect2i(Vector2i(i%20,i/20)*TILE,Vector2i.ONE*TILE))
		if tile.get_used_rect().size.max_axis_index()<0 or tile.get_used_rect().get_area()<1800:
			printerr("Missing ",i)
			quit(1)
			return
	var preview=img.duplicate()
	preview.resize(1280,1280,Image.INTERPOLATE_LANCZOS)
	preview.save_png("res://.godot/icon_grid.png")
	if img.save_png("res://assets/miniatures.png")!=OK:
		quit(1)
		return
	print("Rendered and verified ",Catalog.COUNT," inventory miniatures")
	vp.queue_free()
	await process_frame
	quit()
