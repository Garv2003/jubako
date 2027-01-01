shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
// Torch light on a stone floor.
uniform sampler2D relief : hint_default_white, filter_linear_mipmap, repeat_enable;
varying vec3 place;
void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	ALBEDO = COLOR.rgb * (0.45 + 1.1 * texture(relief, place.xz * 0.4).b);
}
