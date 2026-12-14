shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

// Each pass follows the skinned mesh. Only the taller loops reach the outer
// passes, breaking up the silhouette without transparent sorting artifacts.
uniform sampler2D weave : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float layer = 0.;
uniform float loft = .006;
uniform bool inner = false;
uniform bool outer_sheet = false;

void vertex() {
	// Shorter loops where the fabric turns inward at the mouth. Use the
	// cloth coordinates so this stays registered as the upper body bends.
	float length_factor = 1.;
	if (outer_sheet) {
		vec2 cloth = vec2(UV.x, 1.-UV.y) * .25;
		float edge = length((cloth-vec2(0.,1.048))/vec2(.081,.046));
		length_factor = mix(.27,1.,smoothstep(.94,1.36,edge));
	}
	VERTEX += NORMAL * (loft * layer * length_factor);
}

void fragment() {
	// Loose bunches of yarn disrupt the regular rib pattern. Both scales
	// follow the same UVs as the cloth, including during the run cycle.
	vec3 bunch = texture(relief, UV*vec2(.155,.098)).rgb;
	vec2 grain = UV*.83 + .006*(bunch.rg-.5);
	vec3 fibre = texture(relief, grain, -.25).rgb;
	vec3 thread = texture(weave, UV).rgb;
	if (layer > 0. && fibre.b + .10*(bunch.b-.68) < layer) {
		discard;
	}

	// UV.x runs across the towel in 25 cm units. Recessed cloth sees less
	// skylight than the exposed selvedge. The shadows move with the pleat.
	float open = smoothstep(.91,1.48,abs(UV.x));
	float ambient = inner ? mix(.21, .96, open) : 1.;
	float softness = smoothstep(.31,.92,fibre.b);
	float value = .57 + .34*softness + .085*layer + .15*(bunch.b-.60);
	vec3 cotton = mix(vec3(.99,.94,.89), thread, .41)*value;
	ALBEDO = cotton * (inner ? .84 : .92) * ambient;
	EMISSION = cotton * vec3(1.,.91,.73) * (inner ? .072 : .175) * ambient;
	NORMAL_MAP = vec3(mix(fibre.rg,bunch.rg,.20),1.);
	NORMAL_MAP_DEPTH = .58;
	ROUGHNESS = .98;
}
