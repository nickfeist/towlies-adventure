extends SceneTree
## Repeatable material inspection on the same skinned model and lighting as gameplay.

func _initialize() -> void:
	review.call_deferred()

func review() -> void:
	var world := preload("res://dunes.tscn").instantiate()
	root.add_child(world)
	var player := world.get_node("Player")
	var camera: Camera3D = world.get_node("Camera")
	for i in 22:
		await physics_frame
	player.set_physics_process(false)
	assert(player.find_child("Core", true, false) == null)
	var tongue: MeshInstance3D = player.find_child("Tongue", true, false)
	assert(tongue.mesh.get_aabb().size.z > .02)
	var recessed := false
	var seams := 0
	var plush := 0
	for obj in player.find_children("*", "MeshInstance3D", true, false):
		for i in obj.mesh.get_surface_count():
			var mat: Material = obj.get_active_material(i)
			if mat.resource_name == "Velvet smile":
				assert(obj.name == "Outer fold")
				var points: PackedVector3Array = obj.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
				var bounds := AABB(points[0], Vector3.ZERO)
				for point in points:
					bounds = bounds.expand(point)
				recessed = bounds.size.z > .03
			if mat.resource_name == "Lockstitch":
				assert(mat is StandardMaterial3D and mat.normal_enabled)
				seams += 1
			if mat.resource_name in ["Ribbed terry", "Plush terry"]:
				assert(mat is ShaderMaterial and mat.next_pass != null)
				assert(mat.get_shader_parameter("relief") != null)
				plush += 1
	assert(recessed)
	assert(seams == 2 and plush == 6)
	print("Checked ", seams, " hem surfaces and ", plush, " cotton surfaces.")
	if DisplayServer.get_name() == "headless":
		quit()
		return
	await photo("fabric", camera, Vector3(0,.88,0), -.46, 2.62)
	await photo("profile", camera, Vector3(0,.88,0), PI/2, 2.76)
	await photo("smile", camera, Vector3(0,1.184,.152), .62, .785)
	await photo("seam", camera, Vector3(.19,1.36,0), 1.04, 1.37)
	quit()

func photo(label: String, camera: Camera3D, focus: Vector3, angle: float, distance: float) -> void:
	camera.position = focus + Vector3(0,.072,1).rotated(Vector3.UP,angle)*distance
	camera.look_at(focus)
	for i in 4:
		await RenderingServer.frame_post_draw
	var output := ProjectSettings.globalize_path("res://../previews/" + label + ".png")
	var result := root.get_texture().get_image().save_png(output)
	assert(result == OK)
