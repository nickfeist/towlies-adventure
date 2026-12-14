extends RefCounted

const COTTON = preload("res://character/terry.gdshader")
const RELIEF = preload("res://character/pile.png")

# Height thresholds run from the tips down to the opaque base. Surfaces inside
# the fold get the same yarn relief but need fewer passes at the silhouette.
static func material(source: StandardMaterial3D, part_name: StringName) -> Material:
	var inner := part_name == &"Inner pleat"
	var outer := part_name == &"Outer fold"
	var loft := .003 if inner else (.006 if outer else .005)
	var layers := [.86, .71, .55, .38, .0] if not inner else [.6, .0]
	var next: Material = null
	for height in layers:
		var shell := ShaderMaterial.new()
		shell.shader = COTTON
		shell.resource_name = source.resource_name
		shell.set_shader_parameter("relief", RELIEF)
		shell.set_shader_parameter("weave", source.albedo_texture)
		shell.set_shader_parameter("layer", height)
		shell.set_shader_parameter("loft", loft)
		shell.set_shader_parameter("inner", inner)
		shell.set_shader_parameter("outer_sheet", outer)
		shell.next_pass = next
		next = shell
	return next

static func dress(rig: Skeleton3D) -> void:
	var materials := {}
	for part in rig.get_children():
		if not part is MeshInstance3D:
			continue
		for i in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(i) as StandardMaterial3D
			if not source or source.resource_name not in ["Ribbed terry", "Plush terry"]:
				continue
			if not materials.has(source):
				materials[source] = {}
			var cache: Dictionary = materials[source]
			var kind: StringName = part.name if source.resource_name == "Ribbed terry" else &"Limb"
			if not cache.has(kind):
				cache[kind] = material(source, kind)
			part.set_surface_override_material(i, cache[kind])
