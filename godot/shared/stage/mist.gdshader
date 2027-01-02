shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never;
// Clouds seen from above, filling a valley.

uniform sampler2D drifts : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.30);
uniform float thick = 0.9;
uniform float size = 1.0;
uniform vec2 moved = vec2(0.0);

varying vec3 place;
varying vec2 at;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at = UV * 2.0 - 1.0;
}

void fragment() {
	vec2 p = (place.xz + moved) / size;
	float a = texture(drifts, p * 0.012 + TIME * 0.0012).a;
	vec4 b = texture(drifts, p * 0.035 - TIME * 0.0022);
	float puff = a * 0.62 + b.a * 0.38;
	// Soft and round: large shapes carry the light, small ones hardly any.
	float soft = textureLod(drifts, p * 0.010 - TIME * 0.0008, 3.0).a;
	float light = clamp(0.62 + (b.r - b.g) * 0.10 + (puff - 0.5) * 0.7 + (soft - 0.5) * 1.1, 0.12, 1.4);
	ALBEDO = tint * light * vec3(0.84, 0.97, 1.20);
	ALPHA = clamp((0.55 + 0.45 * smoothstep(0.22, 0.62, puff)) * thick, 0.0, 1.0) * smoothstep(1.0, 0.72, length(at));
}
