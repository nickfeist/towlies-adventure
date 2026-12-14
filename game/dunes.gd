extends Node3D

# Fine tessellation in the playable basin, with more distant crests for the horizon.
const N := 260
const SandTrail = preload("res://sand_trail.gd")

func height(x: float, z: float) -> float:
	var distance := Vector2(x, z).length()
	var far_dunes := smoothstep(12, 65, distance)
	var crest := .5 + .5 * cos(.237 * z + .093 * x + 1.5 * sin(.15 * x + .07 * z))
	var swell := .48 * sin(.36*x + .16*z) + .38 * cos(.53*z + sin(.23*x))
	var ridge := 1.0 - sqrt(1.014 - crest)
	return smoothstep(1.3, 7.0, distance) * (
			swell * (1.0 - far_dunes) + ridge * (1.45 + 6.5 * far_dunes)
			+ far_dunes * (2.8 + 2.6 * sin(.1 * x - .12 * z)))

func axis(i: int) -> float:
	var t := float(i) / N * 2.0 - 1.0
	return 44.0 * t + 108.0 * pow(t, 5)

func make_dunes() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in N+1:
		for col in N+1:
			var x := axis(col)
			var z := axis(row)
			surface.add_vertex(Vector3(x, height(x,z), z))
	for row in N:
		for col in N:
			var i := row*(N+1)+col
			for index in [i,i+1,i+N+1, i+1,i+N+2,i+N+1]:
				surface.add_index(index)
	surface.generate_normals()
	var terrain := MeshInstance3D.new()
	terrain.mesh = surface.commit()
	terrain.name = "WindblownSand"
	terrain.layers |= SandTrail.SAND_LAYER
	var sand := ShaderMaterial.new()
	sand.shader = preload("res://sand.gdshader")
	terrain.material_override = sand
	add_child(terrain)
	terrain.create_trimesh_collision()

func _ready() -> void:
	make_dunes()
	var trail := SandTrail.new()
	trail.name = "SandTrail"
	add_child(trail)
	$Player.footfall.connect(trail.plant)
	$Player.reset_trail.connect(trail.clear)
	var light := DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = Vector3(-43, 59, 0)
	light.light_color = Color("#fff0d8")
	light.light_energy = 1.42
	light.shadow_enabled = true
	light.light_angular_distance = .58
	light.directional_shadow_max_distance = 45.0
	light.shadow_normal_bias = 1.25
	light.shadow_bias = 0.06
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#247bd2")
	sky_mat.sky_horizon_color = Color("#c0e6fc")
	sky_mat.sky_curve = .31
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	sky_mat.ground_bottom_color = Color("#d49362")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d5e4ff")
	env.ambient_light_energy = .72
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 4.2
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 10.0
	env.fog_depth_end = 142.0
	env.fog_depth_curve = 1.2
	env.fog_light_color = Color("#ffe3c9")
	env.ssao_enabled = true
	env.ssao_radius = .34
	env.ssao_intensity = 2.1
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
