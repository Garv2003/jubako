shader_type spatial;
render_mode blend_mix, shadows_disabled;
// A round hole in the floor, drawn on a flat square: each pixel looks down into
// a stone pipe and sees how deep its look goes.

uniform sampler2D relief : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float deep = 2.2; // in radii

varying vec3 place;
varying vec3 eye;

void vertex() {
	place = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec2 p = place.xz; // the hole has radius 1
	float r = length(p);
	float soft = fwidth(r);
	vec3 way = normalize(place - eye);
	// Where the look meets the pipe.
	float a = dot(way.xz, way.xz) + 0.00001;
	float b = dot(p, way.xz);
	float far = (-b + sqrt(max(0.0, b * b + a * (1.0 - r * r)))) / a;
	float down = far * -way.y;
	vec2 at = p + way.xz * far;
	float stone = texture(relief, vec2(atan(at.y, at.x) * 0.3, down * 0.4)).b;
	float lit = (0.35 + 0.65 * clamp(dot(at, vec2(0.75, -0.66)), 0.0, 1.0)) * exp(-down * 1.9) * (0.4 + stone);
	float rim = smoothstep(0.84, 0.92, r);
	ALBEDO = vec3(0.0);
	EMISSION = mix(vec3(lit * 0.42), vec3(0.75), rim);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = 1.0 - smoothstep(1.0 - soft, 1.0 + soft, r);
}
