shader_type spatial;
// The painted greys of the island with the grain of what they stand for: turf on
// flat ground, sand and rock where the land falls to the sea, and a little wear
// on everything that is built.

uniform sampler2D grass : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D soil : hint_default_white, filter_linear_mipmap, repeat_enable;

varying vec3 place;
varying vec3 facing;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float tone = COLOR.r;
	bool up = facing.y > 0.9;
	vec3 blade = texture(grass, place.xz * 0.55).rgb;
	vec3 rough = texture(soil, (up ? place.xz : vec2(place.x + place.z, place.y * 1.6)) * 0.9).rgb;
	float low = 1.0 - smoothstep(0.20, 0.27, place.y); // the side of the land
	float turf = up && place.y < 0.32 ? 1.0 : 0.0;
	float ink = tone * (0.80 + 0.40 * rough.b);
	ink = mix(ink, tone * (0.95 + 0.9 * blade.b) + 0.05 * blade.b, turf);
	// Wet and dark at the water, pale sand over it.
	float sand = mix(0.10, 0.62, smoothstep(-0.26, 0.02, place.y)) * (0.55 + 0.9 * rough.b);
	ink = mix(ink, sand, low * (up ? 0.0 : 1.0));
	vec2 slope = mix(rough.rg - 0.5, blade.rg - 0.5, turf) * (up ? 0.9 : 0.35);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(facing + vec3(slope.x, 0.0, slope.y)), 0.0)).xyz);
	ALBEDO = vec3(pow(min(ink, 0.55 + 0.3 * rough.b), 2.0));
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
