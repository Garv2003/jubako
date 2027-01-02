shader_type spatial;
render_mode cull_disabled;
// Trees made of cards: a fir branch or a twig with leaves. UV2.x is 0 on wood.

uniform sampler2D card : hint_default_white, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.26);
uniform vec3 wood : source_color = vec3(0.16);
uniform float snowy = 0.0;
uniform float wind = 1.0;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	VERTEX.x += sin(TIME * 1.3 + root.x + root.z * 0.7 + VERTEX.y * 2.0) * 0.012 * UV2.y * wind;
}

void fragment() {
	// A card has one lit side wherever it is seen from.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 ink = wood;
	float white = 0.0;
	if (UV2.x > 0.5) {
		vec4 c = texture(card, UV);
		if (c.a < 0.38) {
			discard;
		}
		ink = tint * (0.35 + 0.95 * c.r);
		vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		white = snowy * smoothstep(0.38, 0.72, c.g + up.y * 0.14) * 0.92;
	}
	ink = mix(ink, vec3(0.85), white);
	ALBEDO = ink * COLOR.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
	EMISSION = ALBEDO * 0.05;
}
