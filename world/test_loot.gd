extends SceneTree
const Catalog = preload("res://game/catalog.gd")
func _initialize():
	var loot = preload("res://models/loot.gd").new()
	var hashes := {}
	var errors=0
	for id in Catalog.COUNT:
		var item := Catalog.item(id)
		var node := loot.model(item)
		var body: MeshInstance3D = node.get_meta("rig").body
		var mesh := body.mesh
		var signature := hash(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
		if hashes.has(signature):
			printerr("Duplicate geometry: ",item.name," and ",Catalog.item(hashes[signature]).name)
			errors+=1
		hashes[signature] = id
		var size: Vector3 = mesh.get_aabb().size * body.get_parent().scale
		if size.y>=1.6 or Vector2(size.x,size.z).length()>=1.6:
			printerr("Outside inventory bounds: ",item.name)
			errors+=1
		node.free()
	print("Distinct loot meshes tested: ",hashes.size())
	quit(1 if errors>0 else 0)
