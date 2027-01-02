shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled;
// The sky at night in its own colours: deep blue, warm and cold stars, the Milky
// Way, thin cloud, a moon and northern lights, on the inside of a ball.

uniform sampler2D relief : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 low : source_color = vec3(0.115, 0.165, 0.235); // at the horizon
uniform vec3 high : source_color = vec3(0.055, 0.085, 0.165);
uniform float river = 1.0; // the Milky Way
uniform float stars = 1.0;
uniform float cloud = 0.5;
uniform float lights = 0.0; // how strong the northern lights are
uniform int steps = 26; // fewer on a weak phone
uniform float night = 0.0; // another number, other curtains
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

// Where a curtain stands, seen from above: a line that swings and folds.
float swing(float x, float t) {
	return 0.62 * sin(x * 0.55 + night + t) + 0.30 * sin(x * 1.31 + night * 2.3 - t * 1.4) + 0.11 * sin(x * 3.7 + t * 2.2 + night);
}

// What a layer of air glows like. Real ones are pink at the lower edge (nitrogen),
// green above it (oxygen) and turn violet and red at the top, where the air is thin.
vec3 glow_at(float h) {
	vec3 c = mix(vec3(0.95, 0.22, 0.55), vec3(0.10, 1.00, 0.42), smoothstep(0.0, 0.10, h));
	c = mix(c, vec3(0.10, 0.62, 0.60), smoothstep(0.35, 0.85, h));
	c = mix(c, vec3(0.42, 0.20, 0.78), smoothstep(0.65, 1.25, h));
	return mix(c, vec3(0.62, 0.08, 0.26), smoothstep(1.2, 2.0, h));
}

// Walks up through the layers the light shines in, as a camera would see them.
vec3 aurora(vec3 d, float jitter) {
	vec3 sum = vec3(0.0);
	float t = TIME * 0.035;
	float each = 2.0 / float(steps);
	for (int i = 0; i < steps; i++) {
		// Closer together near the lower edge, which is sharp.
		float part = (float(i) + jitter) / float(steps);
		float h = 2.0 * part * part;
		float thick = 2.0 * part * each;
		vec2 p = d.xz * (1.0 + h) / max(d.y, 0.03);
		// Never thinner than the gap between two layers, or ripples show.
		float gap = thick * length(d.xz) / max(d.y, 0.03);
		float thin = 0.055 + 0.05 * h;
		float wide = max(thin, gap * 0.75);
		float a = (p.y + 3.0 + swing(p.x, t)) / wide;
		float b = (p.y + 5.6 + 1.5 * swing(p.x * 0.7 + 4.0, -t)) / (wide * 1.7);
		float on = exp(-a * a) + 0.75 * exp(-b * b);
		on *= pow(thin / wide, 0.75);
		if (on > 0.004) {
			// Rays: streaks that stand upright and reach up differently far.
			float ray = textureLod(relief, vec2(p.x * 0.085 + t * 0.10, 0.31 + night * 0.07), 0.0).a;
			float soft = textureLod(relief, vec2(p.x * 0.017 - t * 0.06, 0.77 + night * 0.05), 1.0).b;
			float reach = 1.0 + 2.4 * (1.0 - smoothstep(0.30, 0.72, ray));
			float patchy = smoothstep(0.22, 0.62, soft);
			sum += glow_at(h) * on * exp(-h * reach) * (0.22 + 1.6 * smoothstep(0.32, 0.72, ray)) * (0.25 + patchy) * thick;
		}
	}
	return sum;
}

void fragment() {
	vec3 d = normalize(way);
	float up = max(d.y, 0.0);
	vec3 c = mix(low, high * mix(1.0, 0.35, up), 1.0 - exp(-up * 4.5));
	// One star at most in each square of a grid on the ball.
	// Overhead the grid lies flat, or the stars there would be long streaks.
	float round_it = atan(d.x, -d.z);
	vec2 at = (d.y > 0.64 ? d.xz / d.y + 9.0 : vec2(round_it, d.y / length(d.xz))) * 46.0;
	vec2 cell = floor(at);
	float pick = dice(cell);
	vec2 off = vec2(dice(cell + 7.1), dice(cell + 3.7)) * 0.7 + 0.15;
	float size = max(fwidth(d.y), fwidth(d.x)) * 52.0; // not of `at`, which jumps where the grids meet
	float near = length(fract(at) - off);
	float big = pick > 0.985 ? 1.5 : 0.8;
	float star = step(0.85, pick) * (1.0 - smoothstep(size * 0.4, size * (0.9 + big), near)) * (pick - 0.55) * 2.0;
	star *= 0.8 + 0.2 * sin(TIME * (1.0 + pick * 3.0) + pick * 60.0);
	star += step(0.982, pick) * exp(-near * near * 26.0) * 0.22;
	// Cool ones are orange, hot ones blue.
	float heat = dice(cell + 17.3);
	vec3 burn = mix(mix(vec3(1.0, 0.66, 0.42), vec3(1.0, 0.95, 0.88), smoothstep(0.0, 0.35, heat)), vec3(0.66, 0.80, 1.0), smoothstep(0.45, 0.95, heat));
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
	c += star * burn * stars * (1.0 - puff) * smoothstep(0.02, 0.16, up);
	// Its middle is warm, its edges are blue, with a few rosy clouds of gas.
	vec3 milk = mix(vec3(0.035, 0.048, 0.085), vec3(0.085, 0.064, 0.052), exp(-side * side * 90.0));
	milk += vec3(0.060, 0.012, 0.030) * smoothstep(0.62, 0.85, textureLod(relief, along * vec2(0.6, 0.9) + 0.5, 2.0).b);
	c += milk * 1.25 * band * (1.0 - puff) * smoothstep(0.02, 0.2, up);
	// The moon lights the cloud round it, most at the thin edges.
	float by_moon = moon_size > 0.0 ? exp(-length(d - normalize(moon_at)) * 3.2) : 0.0;
	float rim = puff * (1.0 - puff) * 4.0;
	c = mix(c, vec3(0.030, 0.040, 0.058) + vec3(0.92, 0.96, 1.0) * (0.13 * by_moon + rim * (0.02 + 0.30 * by_moon)), puff * 0.85);
	if (lights > 0.0 && d.y > 0.02) {
		// Each pixel starts a little higher or lower, so the layers do not show.
		float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		vec3 shine = aurora(d, jitter) * lights * smoothstep(0.02, 0.10, d.y) * (1.0 - puff * 0.6);
		c += 1.0 - exp(-shine * 6.0);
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
		c = mix(c, vec3(1.0, 0.965, 0.90) * (0.66 + 0.26 * seas + 0.16 * (pits - 0.5)) * (0.62 + 0.38 * round_off), face * (1.0 - puff * 0.5));
		float out_of = max(0.0, r - 1.0);
		c += vec3(0.90, 0.95, 1.0) * (0.26 * exp(-out_of * 1.1) + 0.10 * exp(-out_of * 0.22)) * smoothstep(0.0, 0.5, dot(d, m)) * (1.0 - face);
	}
	ALBEDO = c;
}
