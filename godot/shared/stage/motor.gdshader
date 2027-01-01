shader_type spatial;
// Cars, lorries and people. The alpha of a corner says what it is made of, so a
// whole car is one mesh: 1.0 car paint, 0.9 cloth in the tint, 0.8 plain,
// 0.7 glass, 0.6 metal, 0.5 a white lamp, 0.4 a lamp in the tint.

uniform vec3 tint : source_color = vec3(1.0);

varying flat float kind;
varying vec3 up;

void vertex() {
	kind = COLOR.a;
	up = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	vec3 ink = pow(COLOR.rgb, vec3(2.2));
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = pow(1.0 - face, 4.0); // fresnel: all things mirror more at their edge
	vec3 back = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	// What a shiny thing mirrors: a dark ground, a pale horizon and a long lamp.
	float sky = smoothstep(-0.1, 0.15, back.y) * (1.0 - 0.7 * smoothstep(0.1, 0.9, back.y));
	float lamp = smoothstep(0.80, 0.93, back.y) * (1.0 - smoothstep(0.22, 0.34, abs(back.x + 0.1)));
	SPECULAR = 0.5;
	if (kind > 0.95) { // colour below, clear coat above
		ALBEDO = ink * tint * 0.80; // room for the shine on top
		ROUGHNESS = 0.22;
		EMISSION = ink * tint * 0.10 + vec3(0.10 * sky + 0.40 * lamp) * (0.25 + 0.75 * edge);
	} else if (kind > 0.85) {
		ALBEDO = ink * tint;
		ROUGHNESS = 0.9;
		EMISSION = ink * tint * (0.08 + 0.30 * edge);
	} else if (kind > 0.75) {
		ALBEDO = ink;
		ROUGHNESS = 0.8;
		EMISSION = ink * 0.15 * edge;
	} else if (kind > 0.65) {
		ALBEDO = vec3(0.01);
		ROUGHNESS = 0.06;
		EMISSION = vec3(0.16 * sky + 0.55 * lamp) * (0.35 + 0.65 * edge);
	} else if (kind > 0.55) {
		ALBEDO = ink * 0.6;
		ROUGHNESS = 0.3;
		EMISSION = ink * (0.35 * sky + 0.5 * lamp) * 0.6;
	} else {
		ALBEDO = vec3(0.0);
		EMISSION = (kind > 0.45 ? vec3(1.0) : tint) * (0.8 + 0.3 * face);
	}
}
