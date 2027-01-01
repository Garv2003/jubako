shader_type spatial;
// People. The alpha of a corner says what it is: 1.0 cloth in the tint, 0.9 cloth,
// 0.8 skin, 0.7 hair, 0.6 something shiny, 0.5 something shiny in the tint.
// Light goes softly round them, as in Team Fortress 2 (half Lambert), and their
// edges are pale, so they stand out from a dark place.

uniform vec3 tint : source_color = vec3(1.0);
uniform float edge = 0.30;
uniform float dim = 2.2; // lower where copies are dimmed by their own colour
uniform bool band = false; // a dark band round the waist and the socks

varying float kind;

void vertex() {
	kind = COLOR.a;
}

void fragment() {
	vec3 ink = pow(COLOR.rgb, vec3(dim));
	bool shiny = kind < 0.65;
	if (kind > 0.95 || kind < 0.55) {
		ink *= tint;
	}
	if (band && kind > 0.95 && (abs(UV.y - 0.925) < 0.028 || abs(UV.y - 0.365) < 0.022)) {
		ink = vec3(0.01);
	}
	ALBEDO = ink;
	ROUGHNESS = shiny ? 0.25 : kind < 0.75 ? 0.5 : kind < 0.85 ? 0.68 : 0.95;
	SPECULAR = 0.5;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float above = 0.35 + 0.65 * clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, 0.0, 1.0);
	EMISSION = (ink + 0.04) * rim * edge * above * 2.0 + ink * 0.05;
}

void light() {
	float wrap = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	wrap *= wrap;
	// In its own shadow a body still gets a little light from around.
	DIFFUSE_LIGHT += LIGHT_COLOR * wrap * mix(0.35, 1.0, ATTENUATION) / PI;
	float hard = exp2(10.0 * (1.0 - ROUGHNESS) + 1.0);
	float glint = pow(clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0), hard) * clamp(dot(NORMAL, LIGHT) * 4.0, 0.0, 1.0);
	SPECULAR_LIGHT += LIGHT_COLOR * glint * ATTENUATION * (1.0 - ROUGHNESS) * 0.35;
}
