shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// Far mountains under the moon. They carry their own light, so a game's lamp and
// fog leave them alone.

uniform sampler2D look : filter_linear_mipmap, repeat_enable;
uniform sampler2D relief : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 moon = vec3(-0.72, 0.50, 0.50);
uniform vec3 mist : source_color = vec3(0.115, 0.165, 0.235); // the sky at the horizon
uniform vec3 sheen : source_color = vec3(0.13, 0.25, 0.21); // what the northern lights lay on snow
uniform float mist_top = 12.0;
uniform float bright = 1.15;
uniform float snow_line = -0.22; // higher is less snow

varying float tall;
varying float far;

void vertex() {
	tall = VERTEX.y;
	far = COLOR.r;
}

void fragment() {
	vec4 m = texture(look, UV);
	vec4 stone = texture(relief, UV * vec2(23.0, 8.6));
	vec3 n = vec3(m.r * 2.0 - 1.0, 0.0, m.g * 2.0 - 1.0);
	n.xz += (stone.rg - 0.5) * 0.7;
	n.y = sqrt(max(0.05, 1.0 - dot(n.xz, n.xz)));
	float snow = smoothstep(0.35, 0.6, m.b - snow_line + (stone.b - 0.5) * 0.5);
	float light = max(0.0, dot(normalize(n), normalize(moon)));
	vec3 rock = vec3(0.10 + 0.12 * stone.b);
	vec3 c = mix(rock, vec3(0.92), snow) * (vec3(0.11, 0.13, 0.165) * m.a + light * m.a * m.a * 1.05 * vec3(0.96, 0.98, 1.04)) * bright;
	c += sheen * snow * m.a * (0.35 + 0.65 * n.y) * bright;
	float haze = clamp(far * 0.35 + 0.95 * exp(-max(0.0, tall) / mist_top), 0.0, 1.0);
	ALBEDO = mix(c, mist, haze);
}
