shader_type spatial;
// Every solid thing on the lamp stage. One picture holds the relief: slope in
// red and green, tone in blue, shine in alpha, so a pixel costs one look-up.

uniform sampler2D relief : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D walls : hint_default_black, filter_linear, repeat_disable; // white where a wall stands
uniform vec4 tint : source_color = vec4(1.0);
uniform float shine = 0.0; // seen without any light, in its own colours
uniform vec3 glow : source_color = vec3(0.0);
uniform vec2 board = vec2(1.0); // tiles across and along
uniform float bump = 0.6;
uniform float grain = 0.4; // pictures of stone per tile
uniform float rough = 0.8;
uniform float spots = 0.5; // how much the tone varies
uniform float worn = 0.0; // how much paler the edges are, as on old stone
uniform vec2 slabs = vec2(1.0); // slabs or boards in a tile
uniform float joints = 1.0;
uniform float chess = 0.0; // how much darker every other tile is
uniform bool is_floor = false;
uniform bool moves = false; // the stone moves with the thing

varying vec3 place;
varying vec3 facing;

void vertex() {
	place = moves ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = moves ? NORMAL : normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 a = abs(n);
	bool top = a.y > 0.6;
	bool side = a.x > a.z;
	vec2 uv = top ? place.xz : side ? place.zy : place.xy;
	vec4 stone = texture(relief, uv * grain);
	vec2 slope = (stone.rg - 0.5) * bump;
	float shade = 1.0;
	if (is_floor) {
		// Joints between the slabs, and the dark along the foot of a wall.
		vec2 tile = place.xz + board * 0.5;
		vec2 slab = tile * slabs;
		slab.y += slabs.x > 1.5 ? 0.37 * floor(slab.x) : 0.0; // boards start at odd places
		vec2 joint = abs(fract(slab) - 0.5);
		vec2 edge = joints * smoothstep(vec2(0.5) - 0.045 * slabs, vec2(0.5) - 0.005 * slabs, joint);
		shade = 1.0 - 0.75 * max(edge.x, edge.y);
		slope += edge * sign(fract(slab) - 0.5) * 0.5;
		shade *= 1.0 - chess * mod(floor(tile.x) + floor(tile.y), 2.0);
		shade *= 1.0 - 0.8 * smoothstep(0.08, 0.62, texture(walls, tile / board).r);
	}
	n += top ? vec3(slope.x, 0.0, slope.y) : side ? vec3(0.0, slope.y, slope.x) : vec3(slope.x, slope.y, 0.0);
	NORMAL = normalize(VIEW_MATRIX * (moves ? MODEL_MATRIX * vec4(n, 0.0) : vec4(n, 0.0))).xyz;
	ALBEDO = COLOR.rgb * tint.rgb * mix(1.0, stone.b * 1.7 + 0.15, spots) * shade;
	float edge = smoothstep(0.02, 0.28, 1.0 - max(a.x, max(a.y, a.z)));
	ALBEDO *= 1.0 + worn * edge * (0.4 + stone.a);
	ROUGHNESS = clamp(rough + (stone.a - 0.5) * 0.5, 0.2, 1.0);
	SPECULAR = 0.45;
	// Edges that turn away catch a little light (fresnel).
	// A wall can shine by itself: its share is one minus alpha.
	EMISSION = glow + ALBEDO * (shine + (1.0 - COLOR.a) * 2.0) + ALBEDO * 0.25 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
}
