extends Node3D

# Decals project down onto just the dunes, including across triangle edges.
const SAND_LAYER := 2
const PRINT_COUNT := 96
const DURATION := 14.
const PARTICLE_COUNT := 192
const SPRAY := preload("res://sand_spray.gdshader")

var prints: Array[Decal] = []
var ages := PackedFloat32Array()
var next_print := 0
var spray := MultiMesh.new()
var material := ShaderMaterial.new()
var next_particle := 0
var clock := 0.
var last_burst := 0.
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	var maps := sole_maps()
	for i in PRINT_COUNT:
		var stamp := Decal.new()
		stamp.size = Vector3(.32, .65, .42)
		stamp.cull_mask = SAND_LAYER
		stamp.texture_albedo = maps[0]
		stamp.texture_normal = maps[1]
		stamp.distance_fade_enabled = true
		stamp.distance_fade_begin = 12.
		stamp.distance_fade_length = 6.
		stamp.visible = false
		add_child(stamp)
		prints.append(stamp)
	ages.resize(PRINT_COUNT)

	var particles := MultiMeshInstance3D.new()
	var quad := QuadMesh.new()
	material.shader = SPRAY
	quad.material = material
	spray.transform_format = MultiMesh.TRANSFORM_3D
	spray.use_custom_data = true
	spray.mesh = quad
	spray.instance_count = PARTICLE_COUNT
	particles.multimesh = spray
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.custom_aabb = AABB(Vector3(-40,-8,-40), Vector3(80,24,80))
	add_child(particles)
	clear()

func clear() -> void:
	for stamp in prints:
		stamp.visible = false
	next_print = 0
	clear_spray()

func clear_spray() -> void:
	next_particle = 0
	spray.visible_instance_count = 0
	clock = 0.
	last_burst = 0.
	material.set_shader_parameter("clock", clock)

func _physics_process(dt: float) -> void:
	if spray.visible_instance_count > 0:
		clock += dt
		# Stop drawing once even the slowest dust puff has dispersed.
		if clock - last_burst > .8:
			clear_spray()
		else:
			material.set_shader_parameter("clock", clock)
	for i in PRINT_COUNT:
		if not prints[i].visible:
			continue
		ages[i] += dt
		if ages[i] >= DURATION:
			prints[i].visible = false
		elif ages[i] > DURATION*.6:
			prints[i].modulate.a = 1. - smoothstep(DURATION*.6, DURATION, ages[i])

func plant(sole: Vector3, yaw: float, speed: float, impact: float) -> void:
	sole.y = get_parent().height(sole.x, sole.z)
	var stamp := prints[next_print]
	stamp.position = sole
	stamp.rotation.y = yaw
	stamp.modulate = Color.WHITE
	stamp.visible = true
	ages[next_print] = 0.
	next_print = (next_print + 1) % PRINT_COUNT

	var landing := impact > 0.
	var power := clampf(impact/6.45, .4, 1.2) if landing else smoothstep(3., 5.5, speed)
	if power <= 0.:
		return
	# Steps throw sand behind the heel. Landings send it out in a low ring.
	last_burst = clock
	var count := roundi((52 if landing else 32) * power)
	var spread := PI if landing else .86
	for i in count:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, yaw + rng.randf_range(-spread, spread))
		var start := sole + dir * rng.randf_range(.06, .15)
		start.y = get_parent().height(start.x, start.z) + .024
		var velocity := dir * rng.randf_range(.86, 2.45) * power
		velocity.y = rng.randf_range(1.1, 2.48) * power
		spray.set_instance_transform(next_particle, Transform3D(Basis.IDENTITY, start))
		spray.set_instance_custom_data(next_particle, Color(velocity.x, velocity.y, velocity.z, clock))
		next_particle = (next_particle + 1) % PARTICLE_COUNT
	spray.visible_instance_count = mini(PARTICLE_COUNT, spray.visible_instance_count + count)

# Generate a shared pair of textures once. A wider toe, compressed centre and
# broken rim follow the shape of Towlie's soft feet. Use the same profile for
# the colour and the slope so the raised lip catches the desert sunlight.
func sole_maps() -> Array[ImageTexture]:
	const SIZE := 128
	var colour := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var normals := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	var edge := FastNoiseLite.new()
	edge.frequency = .13
	for y in SIZE:
		for x in SIZE:
			var p := (Vector2(x,y) + Vector2.ONE*.5) / SIZE - Vector2.ONE*.5
			p *= Vector2(.32/.087, .42/.139)
			p.x /= 1. + .16*p.y - .085*exp(-18.*pow(p.y+.19,2))
			var grit := edge.get_noise_2d(x,y)
			var r := p.length() + .085*grit + rng.randf_range(-.018,.018)
			var wall := smoothstep(.39,1.05,r)
			var lip := smoothstep(.88,1.06,r) * (1.-smoothstep(1.06,1.36,r))
			var tone := Color("#966638").lerp(Color("#e5ad68"), smoothstep(.52,1.08,r))
			tone.a = .65 + .05*sin(PI*wall) + grit*.15
			tone.a *= 1.-smoothstep(1.,1.34,r+grit*.14)
			colour.set_pixel(x,y,tone)
			var slope := -1.65*sin(PI*wall) + .92*lip
			var n := Vector3(p.x*slope,-p.y*slope,1.).normalized()
			normals.set_pixel(x,y,Color(n.x*.5+.5,n.y*.5+.5,n.z*.5+.5))
	colour.generate_mipmaps()
	normals.generate_mipmaps()
	return [ImageTexture.create_from_image(colour), ImageTexture.create_from_image(normals)]
