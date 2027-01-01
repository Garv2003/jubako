shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled;
// The sky at night: stars, thin cloud and a moon, on the inside of a ball.

uniform sampler2D relief : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 low : source_color = vec3(0.16); // at the horizon
uniform vec3 high : source_color = vec3(0.10);
uniform float river = 1.0; // the Milky Way
uniform float stars = 1.0;
uniform float cloud = 0.5;
uniform vec3 lights : source_color = vec3(0.0); // northern lights, black for none
uniform vec3 moon_at = vec3(0.3, 0.25, -1.0);
uniform float moon_size = 0.036; // 0 for none

varying vec3 way;

void vertex() {
	way = VERTEX;
}

float dice(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec3 d = normalize(way);
	float up = max(d.y, 0.0);
	vec3 c = mix(low, high * mix(1.0, 0.25, up), 1.0 - exp(-up * 5.0));
	// One star at most in each square of a grid on the ball.
	// Overhead the grid lies flat, or the stars there would be long streaks.
	float round_it = atan(d.x, -d.z);
	vec2 at = (d.y > 0.64 ? d.xz / d.y + 9.0 : vec2(round_it, d.y / length(d.xz))) * 46.0;
	vec2 cell = floor(at);
	float pick = dice(cell);
	vec2 off = vec2(dice(cell + 7.1), dice(cell + 3.7)) * 0.7 + 0.15;
	float size = fwidth(at.y);
	float near = length(fract(at) - off);
	float big = pick > 0.985 ? 1.5 : 0.8;
	float star = step(0.80, pick) * (1.0 - smoothstep(size * 0.4, size * (0.9 + big), near)) * (pick - 0.55) * 2.0;
	star *= 0.8 + 0.2 * sin(TIME * (1.0 + pick * 3.0) + pick * 60.0);
	star += step(0.982, pick) * exp(-near * near * 26.0) * 0.22;
	// The Milky Way: a pale band with dark lanes and dust of small stars.
	float side = dot(d, normalize(vec3(0.72, 0.46, 0.30)));
	vec2 along = vec2(atan(d.y, -d.z), side);
	float lanes = texture(relief, along * vec2(0.22, 0.42) + 0.13).b;
	float band = exp(-side * side * 22.0) * smoothstep(0.30, 0.85, lanes + 0.18) * river;
	vec2 fine = at * 3.1;
	float speck = dice(floor(fine) + 31.0);
	float dust = step(0.90, speck) * (1.0 - smoothstep(0.05, 0.35, length(fract(fine) - 0.5))) * (speck - 0.86) * 4.0;
	star += dust * band * 0.75;
	// Cloud, flattened towards the horizon.
	vec2 over = d.xz / (up + 0.16);
	float puff = texture(relief, over * 0.07 + TIME * 0.0006).a * 0.5 + texture(relief, over * 0.021 - TIME * 0.0003).b * 0.9;
	puff = smoothstep(0.62, 1.05, puff) * cloud * smoothstep(0.0, 0.12, up);
	c += star * stars * (1.0 - puff) * smoothstep(0.02, 0.16, up);
	c += vec3(0.055) * band * (1.0 - puff) * smoothstep(0.02, 0.2, up);
	// The moon lights the cloud round it, most at the thin edges.
	float by_moon = moon_size > 0.0 ? exp(-length(d - normalize(moon_at)) * 3.2) : 0.0;
	float rim = puff * (1.0 - puff) * 4.0;
	c = mix(c, vec3(0.045 + 0.13 * by_moon + rim * (0.02 + 0.30 * by_moon)), puff * 0.85);
	if (lights.r + lights.g + lights.b > 0.0) {
		// Curtains: bright at the lower edge, streaks that reach up.
		float a = round_it;
		float fold = texture(relief, vec2(a * 0.16 + TIME * 0.002, 0.3)).a;
		float foot = 0.10 + fold * 0.16;
		float ray = texture(relief, vec2(a * 0.9 + fold * 0.6 + TIME * 0.004, 0.7)).a;
		float glow = smoothstep(foot - 0.03, foot + 0.03, up) * exp(-max(0.0, up - foot) * 7.0);
		c += lights * glow * (0.55 + ray * 0.7) * smoothstep(0.35, 0.75, fold + 0.15) * (1.0 - puff);
	}
	if (moon_size > 0.0) {
		vec3 m = normalize(moon_at);
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), m));
		vec2 p = vec2(dot(d, right), dot(d, cross(m, right))) / moon_size;
		float r = length(p);
		float ahead = step(0.0, dot(d, m));
		float face = (1.0 - smoothstep(1.0 - size * 0.03 / moon_size, 1.0, r)) * ahead;
		float seas = smoothstep(0.40, 0.60, textureLod(relief, p * 0.10 + 0.37, 4.0).b);
		float pits = textureLod(relief, p * 0.16 + 0.11, 2.5).b;
		float round_off = sqrt(max(0.0, 1.0 - r * r));
		c = mix(c, vec3(1.0) * (0.66 + 0.26 * seas + 0.16 * (pits - 0.5)) * (0.62 + 0.38 * round_off), face * (1.0 - puff * 0.5));
		float out_of = max(0.0, r - 1.0);
		c += (0.26 * exp(-out_of * 1.1) + 0.10 * exp(-out_of * 0.22)) * ahead * (1.0 - face);
	}
	ALBEDO = c;
}
