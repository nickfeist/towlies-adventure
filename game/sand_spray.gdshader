shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform float clock;
varying flat float dust;
varying flat float fade;
varying flat float seed;

void vertex() {
	// One draw call for a mixture of heavy grains and slow, expanding dust.
	float id = float(INSTANCE_ID);
	seed = fract(id * .618034);
	dust = float(INSTANCE_ID % 4 == 0);
	float age = clock - INSTANCE_CUSTOM.w;
	vec3 velocity = INSTANCE_CUSTOM.xyz;
	float life = mix(velocity.y * .205, .5 + .25*seed, dust);
	float t = clamp(age/max(life, .001), 0., 1.);
	fade = 1. - smoothstep(.18, 1., t);
	vec3 travel = velocity * age;
	travel.y -= 4.9*age*age;
	vec3 haze = velocity * (1.-exp(-3.8*age)) * .31;
	haze.y *= .62;
	vec3 center = MODEL_MATRIX[3].xyz + mix(travel, haze, dust);
	float size = mix(.009 + seed*.015, .14 + (.39+.2*seed)*t, dust);
	vec4 view = VIEW_MATRIX * vec4(center, 1.);
	view.xy += VERTEX.xy * size;
	POSITION = fade > 0. ? PROJECTION_MATRIX * view : vec4(2.,2.,2.,1.);
}

void fragment() {
	vec2 p = UV*2.-1.;
	float r = length(p);
	float edge = sin(p.x*12.+seed*34.)*cos(p.y*9.-seed*45.);
	float puff = pow(max(0.,1.-r+.10*edge), 1.6);
	vec3 sand = mix(vec3(.18,.07,.025), vec3(1.52,1.21,.62), seed*seed);
	ALBEDO = mix(sand,vec3(1.48,1.05,.54),dust);
	ALPHA = mix(.96*(1.-smoothstep(.55,1.,r)), .58*puff, dust)*fade;
}
