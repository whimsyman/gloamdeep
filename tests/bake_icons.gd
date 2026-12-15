extends SceneTree
## Capture all five tiers in a single orthographic pass. The pack and HUD
## share the result so opening a chest never creates dozens of live worlds.
const Catalog=preload("res://game/catalog.gd")
const Loot=preload("res://models/loot.gd")
const TILE=128
const STEP=2.0

func _initialize():
	if not OS.has_feature("editor") or "--verify" not in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":
		quit(1)
		return
	bake.call_deferred()

func bake():
	var vp=SubViewport.new()
	vp.own_world_3d=true
	vp.transparent_bg=true
	vp.size=Vector2i(20,15)*TILE
	vp.msaa_3d=Viewport.MSAA_4X
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=STEP*15
	vp.add_child(camera)
	camera.position.z=8.0
	camera.current=true
	for i in 3:
		var light=DirectionalLight3D.new()
		vp.add_child(light)
		light.rotation_degrees=[Vector3(-29,42,0),Vector3(-12,-65,0),Vector3(-31,-146,0)][i]
		light.light_energy=[2.46,1.25,2.1][i]
		light.light_color=[Color("fff7ef"),Color("ceddf4"),Color("ffe2be")][i]
	var loot=Loot.new()
	for i in Catalog.COUNT:
		var item=Catalog.item(i)
		var model=loot.model(item)
		vp.add_child(model)
		var angled=item.kind=="weapon" or item.shape in ["map","torch","pickaxe","key","scroll","feather","carrot","fish"]
		model.rotation=Vector3(.28,-.49,-.68 if angled else -.12)
		if item.shape in ["crossbow","pie","stew","bread","cheese","ring","apple","whetstone"]: model.rotation.x=.65
		var rect=Rect2()
		var first=true
		for mesh in model.find_children("*","MeshInstance3D",true,false):
			for point in mesh.mesh.get_faces():
				var v=mesh.global_transform*point
				if first:
					rect.position=Vector2(v.x,v.y)
					first=false
				rect=rect.expand(Vector2(v.x,v.y))
		var fit=1.79/maxf(.1,maxf(rect.size.x,rect.size.y))
		model.scale*=fit
		model.position=Vector3((i%20-9.5)*STEP-rect.get_center().x*fit,(7-i/20)*STEP-rect.get_center().y*fit,0)
	for k in 4: await process_frame
	await RenderingServer.frame_post_draw
	var img=vp.get_texture().get_image()
	for i in Catalog.COUNT:
		var tile=img.get_region(Rect2i(Vector2i(i%20,i/20)*TILE,Vector2i.ONE*TILE))
		if tile.get_used_rect().size.max_axis_index()<0 or tile.get_used_rect().get_area()<1800:
			printerr("Missing ",i)
			quit(1)
			return
	if img.save_png("res://assets/miniatures.png")!=OK:
		quit(1)
		return
	print("Rendered and verified ",Catalog.COUNT," inventory miniatures")
	vp.queue_free()
	await process_frame
	quit()
