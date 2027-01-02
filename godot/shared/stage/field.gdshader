shader_type spatial;
// Grass seen from above, mown in stripes if asked, with bare earth where feet
// have been. The blades that stand up near the camera are in blade.gdshader.

uniform sampler2D grass : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.34);
uniform vec3 earth : source_color = vec3(0.24);
uniform float size = 1.5; // how wide one tile is
uniform vec2 stripe = vec2(0.0); // across the stripes, as long as they are often
uniform vec4 worn[4]; // x, z, how wide, how bare
uniform vec2 moved = vec2(0.0);

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	place.xz += moved;
}

void fragment() {
	vec2 p = place.xz;
	float away = length(VERTEX);
	vec3 a = texture(grass, p / size).rgb;
	// The same tile turned and larger, so that no pattern shows.
	vec3 b = texture(grass, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / (size * 1.7)).rgb;
	vec3 wide = texture(soil, p * 0.021).rgb;
	float patchy = smoothstep(0.3, 0.7, wide.b);
	vec3 blade = mix(a, b, 0.35 + 0.3 * patchy);
	float near = smoothstep(34.0, 6.0, away);
	float tone = mix(0.50, blade.b * 1.25, 0.25 + 0.75 * near) * (0.80 + 0.40 * patchy);
	float band = 0.0;
	if (dot(stripe, stripe) > 0.0) {
		float s = sin(dot(p, stripe) * PI);
		band = clamp(s * 9.0, -1.0, 1.0);
		tone *= 1.0 + 0.24 * band;
	}
	vec2 slope = (blade.rg - 0.5) * 1.1 * near + stripe * band * 0.18;
	vec3 ink = tint * tone;
	float bare = 0.0;
	for (int i = 0; i < 4; i++) {
		if (worn[i].z > 0.0) {
			bare = max(bare, worn[i].w * smoothstep(1.0, 0.25, length(p - worn[i].xy) / worn[i].z));
		}
	}
	if (bare > 0.0) {
		vec3 dirt = texture(soil, p * 0.55).rgb;
		// Tufts hold out at the edge.
		float mixed = smoothstep(0.35, 0.65, bare + (0.5 - blade.b) * 0.7);
		ink = mix(ink, earth * (0.35 + 1.1 * dirt.b), mixed);
		slope = mix(slope, (dirt.rg - 0.5) * 1.5, mixed);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(slope.x, 1.0, slope.y, 0.0)).xyz);
	ALBEDO = ink;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	EMISSION = ink * 0.04;
}
