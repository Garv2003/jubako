shader_type spatial;
render_mode unshaded, cull_disabled;
// People in the stands: pictures on cards. Custom data: which one, when it
// hops, and whether its scarf is in the colour of the game.

uniform sampler2D fans : hint_default_white, filter_linear_mipmap;
uniform vec3 accent : source_color = vec3(1.0);

varying flat vec3 own;

void vertex() {
	own = INSTANCE_CUSTOM.xyz;
	float hop = max(0.0, sin(TIME * (3.0 + own.y * 2.0) + own.y * 40.0));
	VERTEX.y += hop * 0.10 * step(0.5, own.y);
}

void fragment() {
	vec4 c = texture(fans, vec2((UV.x + own.x) / 6.0, UV.y));
	if (c.a < 0.5) {
		discard;
	}
	// The scarf was photographed in red.
	float scarf = smoothstep(0.08, 0.25, c.r - c.g);
	vec3 ink = mix(c.rrr, mix(vec3(c.r * 0.8), accent * c.r * 1.3, own.z), scarf);
	ALBEDO = ink * COLOR.rgb * 0.62;
}
