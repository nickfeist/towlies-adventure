shader_type spatial;
render_mode specular_disabled;
varying vec3 pos;

float grain(vec2 uv) {
	vec3 p = fract(uv.xyx * vec3(.1031,.103,.0973));
	p += dot(p,p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(grain(i),grain(i+vec2(1,0)),f.x),
			mix(grain(i+vec2(0,1)),grain(i+vec2(1)),f.x),f.y);
}

void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec2 p = pos.xz;
	float d = length(VERTEX);
	// Suppress individual grains as they become smaller than a pixel.
	float pixel = max(length(dFdx(p)), length(dFdy(p)));
	float drift = noise2(p*.46);
	float patches = noise2(p*2.3);
	float phase = 25.*(p.y + .27*p.x) + 14.*drift + 1.7*sin(p.x*3.2+p.y) + 1.35*patches;
	float crest = sin(phase) + .36*sin(2.*phase + 1.);
	float ripple = crest*smoothstep(.14,.82,drift*.65+patches*.35)*(1.-smoothstep(2.,20.,d));
	float close = 1.-smoothstep(.007,.035,pixel);
	float fine = 1.-smoothstep(.003,.013,pixel);
	float mottling = noise2(p*9.)-.5;
	float clumps = noise2(p*41.)-.5;
	float grit = noise2(p*128.)-.5;
	float fleck = grain(floor(p*243.))-.5;
	// Scattered darker and lighter grains where the wind has sorted the sand.
	vec2 cell = p*21.;
	vec2 id = floor(cell);
	float pick = grain(id);
	vec2 centre = .22 + .56*vec2(grain(id+17.),grain(id-34.));
	float radius = length((fract(cell)-centre)*vec2(.83,1.17));
	float mineral = (1.-smoothstep(.038,.15,radius)) * (step(.86,pick)-step(pick,.21)) * fine;
	float detail = (.085*mottling + .15*clumps)*close + .32*grit*fine + .27*fleck*fine;
	vec3 dune = mix(vec3(.47,.185,.053),vec3(.91,.548,.217),
		.26+.29*noise2(p*.125)+.23*drift);
	vec3 slope = mat3(INV_VIEW_MATRIX)*NORMAL;
	float shade = smoothstep(-.45,.48,dot(slope,vec3(.84,0.,.54)));
	ALBEDO = dune*(.59+.46*shade+.092*ripple + detail + .49*mineral*close);
	ROUGHNESS = .98;
	vec2 bump = vec2(.034,.119)*ripple + vec2(grit,fleck)*fine*.22 + vec2(clumps,mottling)*close*.078;
	NORMAL = normalize(NORMAL+(VIEW_MATRIX*vec4(bump.x,0.,bump.y,0.)).xyz);
}
