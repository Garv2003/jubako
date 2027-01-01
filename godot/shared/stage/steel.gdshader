shader_type spatial;
// Polished steel in a dark room: the lamp, a pale ceiling and a dark floor are
// worked out from the way a look bounces, so nothing has to be drawn twice.
// Three fine grooves show how a ball turns.

uniform vec4 tint : source_color = vec4(1.0);
uniform float grooves = 1.0;
uniform float dark = 0.0;
uniform float brushed = 0.0; // rings from a brush, as on a lid

varying vec3 body;
varying vec3 spot;

void vertex() {
	body = normalize(VERTEX);
	spot = VERTEX;
}

void fragment() {
	vec3 back = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float up = back.y;
	float room = mix(0.22, 0.95, smoothstep(-0.5, 0.8, up));
	room += 0.35 * smoothstep(0.02, 0.10, up) * smoothstep(0.30, 0.12, up); // the edge of the lit walls
	// Light on a brushed lid gathers in a bow tie.
	float turn = atan(spot.z, spot.x);
	float lid = 0.34 + 0.55 * pow(abs(cos(turn + 0.9)), 6.0) + 0.05 * sin(length(spot.xz) * 210.0);
	room = mix(room, lid, brushed * smoothstep(0.9, 0.99, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y));
	float lamp = (1.0 - brushed) * smoothstep(0.90, 0.97, dot(back, normalize(vec3(-0.35, 1.0, 0.25))));
	vec3 lines = smoothstep(vec3(0.075), vec3(0.045), abs(body)) * grooves;
	float groove = max(lines.x, max(lines.y, lines.z));
	ALBEDO = vec3(0.02);
	EMISSION = tint.rgb * (room * (1.0 - 0.85 * groove) + lamp * 1.1) * (1.0 - dark);
	ROUGHNESS = 0.25;
}
