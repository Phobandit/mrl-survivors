shader_type canvas_item;
// Test Lab's anime effects, computed per art pixel (1 art px = 1 world px), drawn the loud way (notes in
// tools/fx_art/style_notes_ttgl_klk.md): spikes not bubbles, one hue plus white and heavy ink, held frames.
// Draw any rectangle around the effect; coordinates are the node's local pixels.

uniform int mode = 0;            // 0 shockwave ring, 1 explosion, 2 spark, 3 beam / lightning, 4 ground zone, 5 ground cracks, 6 hit mark,
                                 // ground areas: 7 smoke, 8 toxic pool, 9 fire, 10 ice, 11 strike warning (t = how full)
uniform vec4 tint : source_color = vec4(1.0);
uniform float radius = 50.0;     // ring / explosion / zone radius, or the line's width
uniform float t = 0.0;           // 0..1 over the effect's life (zones: strength)
uniform float seed = 0.0;
uniform vec2 pts[12];            // mode 3: the polyline
uniform int count = 2;
uniform float jag = 0.0;         // mode 3: 1 = the beam's edge ripples

varying vec2 local;

void vertex() { local = VERTEX; }

float hash(float n) { return fract(sin(n * 91.345 + seed * 13.7) * 47453.21); }

float cell(vec2 c) { return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453); }

float noise(vec2 v) {
	vec2 i = floor(v);
	vec2 f = fract(v);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(cell(i), cell(i + vec2(1.0, 0.0)), f.x), mix(cell(i + vec2(0.0, 1.0)), cell(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec4 put(vec3 c, float a) { return vec4(c, a); }

// A crown of sharp, uneven spikes round the circle: 0 in the valleys, up to 1 at the tips.
float spikes(float a, float n, float shift) {
	float x = fract(a / TAU + shift / TAU) * n;
	float f = abs(fract(x) - 0.5) * 2.0;
	return pow(1.0 - f, 1.5) * (0.4 + 0.6 * hash(floor(x) + n));
}

void fragment() {
	vec2 p = floor(local) + 0.5;
	float d = length(p);
	float a = atan(p.y, p.x);
	vec3 mid = tint.rgb;
	vec3 hi = mix(mid, vec3(1.0, 0.98, 0.94), 0.65);
	vec3 white = vec3(1.0, 0.98, 0.93);
	vec3 lo = mid * vec3(0.62, 0.38, 0.72);
	vec3 ink = vec3(0.06, 0.015, 0.07);
	vec4 col = vec4(0.0);
	float dither = mod(p.x - 0.5 + p.y - 0.5, 2.0);
	float fade_at = 2.0;

	if (mode == 0) {  // shockwave: a toothed front with an ink back edge, dragging speed wedges
		float k = 1.0 - pow(1.0 - t, 3.0);
		float r = radius * (0.35 + 0.65 * k);
		float ro = r + radius * 0.16 * spikes(a, 19.0, seed) * (1.0 - t * 0.7);
		float th = max(2.5, radius * 0.17 * (1.0 - t)) * (0.6 + 1.1 * spikes(a, 27.0, seed * 2.0));
		float w = (ro - d) / th;
		if (w >= 0.0 && w <= 1.0) col = put(w < 0.38 ? white : (w < 0.7 ? mid : ink), 0.97);
		if (ro - d < 0.0 && ro - d > -2.0) col = put(ink, 0.95);
		float wedge = fract(a / TAU * 36.0 + seed);
		if (w > 1.0 && d > r * (0.45 + 0.25 * hash(floor(a / TAU * 36.0 + seed))) && hash(floor(a / TAU * 36.0 + seed) + 4.0) > 0.62
				&& abs(wedge - 0.5) < 0.16 * (d / r)) col = put(mod(floor(a / TAU * 36.0 + seed), 2.0) < 1.0 ? ink : mid, 0.75);
		fade_at = 0.72;
	} else if (mode == 1) {  // explosion: a held impact frame, then jagged fire eaten by black, rubble and a cross flare
		float r = radius;
		if (t < 0.22) {
			float big = r * (0.55 + 0.75 * spikes(a, 11.0, seed));
			float inner = r * (0.38 + 0.5 * spikes(a, 9.0, seed + 2.0));
			float core = r * (0.24 + 0.2 * spikes(a, 7.0, seed + 4.0));
			float lane = floor(a / TAU * 40.0 + seed);
			float across = abs(fract(a / TAU * 40.0 + seed) - 0.5);
			bool flip = t >= 0.11;  // the second held frame is the first one's negative
			big *= flip ? 1.35 : 1.1;
			inner *= flip ? 1.25 : 1.0;
			if (d > r * 1.0 && d < r * (1.8 + 0.7 * hash(lane)) && hash(lane + 8.0) > 0.4 && across < 0.24 * (d / r - 0.8)) col = put(hash(lane + 2.0) > 0.5 ? mid : ink, 0.97);
			if (d < big + 3.0) col = put(flip ? ink : mid, 1.0);
			if (d < big) col = put(flip ? white : ink, 1.0);
			if (d < inner) col = put(flip ? ink : mid, 1.0);
			if (d < core) col = put(flip ? mid : white, 1.0);
		} else {
			float k = (t - 0.22) / 0.78;
			float grow = 1.0 - pow(1.0 - min(k * 2.4, 1.0), 2.0);
			vec2 q = p + vec2(0.0, r * 0.24 * k * k);
			float qd = length(q);
			float qa = atan(q.y, q.x);
			float edge = r * (0.5 + 0.38 * grow) * (0.66 + 0.4 * spikes(qa, 13.0, seed + k) + 0.22 * spikes(qa, 23.0, seed * 3.0 - k)) - qd;
			float churn = noise(q / (r * 0.24) + vec2(seed * 7.0, k * 3.0)) * 0.7 + noise(q / (r * 0.1) - vec2(k * 4.0, seed)) * 0.3;
			float low = dot(q / r, normalize(vec2(0.55, 0.83)));  // away from the moonlight: where the black sits
			float dark = churn + low * 0.45 + k * 0.75;
			float holes = noise(q / (r * 0.2) + vec2(seed * 3.0, -k * 2.0));
			if (edge > -2.5 && holes > smoothstep(0.55, 1.0, k) * 1.05 - 0.05) {
				if (edge <= 0.0) col = put(ink, 0.95);
				else if (dark > 0.84) col = put(churn > 0.64 && k > 0.35 ? mid * 0.55 : ink, k > 0.6 ? 0.7 : 0.96);
				else {
					float heat = 1.0 - qd / r - k * 0.6 + (churn - 0.5) * 1.1;
					col = put(heat > 0.5 ? white : (heat > 0.22 ? hi : mid), 0.97);
				}
			}
			// the true blast edge, so the reach stays readable
			float rim = radius - d;
			if (k < 0.5 && rim >= -1.0 && rim < 3.0 && hash(floor(a / TAU * 30.0) + 5.0) > 0.18 + k) col = put(rim < 1.0 ? ink : hi, 0.95);
			// a Kanada cross flare: two hair-thin lines with rings at their ends
			if (k < 0.46) {
				for (int i = 0; i < 3; i++) {
					float turn = seed + float(i) * 1.9;
					vec2 dir = vec2(cos(turn), sin(turn));
					float along = dot(p, dir);
					float off = abs(dot(p, vec2(-dir.y, dir.x)));
					float len = r * (2.3 - float(i) * 0.55) * (0.6 + k);
					if (abs(along) < len && off < 0.8 + 2.0 * max(0.0, 1.0 - abs(along) / (r * 0.6))) col = put(white, 1.0);
					if (abs(length(p - dir * len * sign(along)) - 6.5) < 1.1) col = put(hi, 1.0);
				}
			}
		}
		// rubble: black shards with one lit edge
		for (int i = 0; i < 16; i++) {
			float fi = float(i);
			float ang = fi * TAU / 16.0 + seed + hash(fi + 30.0) * 0.5;
			float far = radius * (0.8 + 1.3 * hash(fi + 40.0)) * (1.0 - pow(1.0 - t, 2.2)) + radius * 0.25;
			vec2 o = p - floor(vec2(cos(ang), sin(ang)) * far + vec2(0.0, radius * 0.35 * t * t));
			float turn = fi * 2.0 + t * 6.0 * (hash(fi) - 0.5);
			o = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * o;
			float size = (radius * 0.11 + 2.5) * (0.5 + 1.2 * hash(fi + 50.0)) * (1.0 - t * 0.6);
			float shard = abs(o.x) * 0.75 + abs(o.y) * 1.4 + o.x * 0.25;
			if (t > 0.1 && shard < size) col = put(o.y < -size * 0.22 ? mid : ink, 1.0);
		}
		fade_at = 0.84;
	} else if (mode == 2) {  // glint: a long four-point cross with ink round it
		float k = 1.0 - pow(1.0 - t, 2.0);
		float turn = hash(1.0) * 1.57;
		vec2 q = abs(mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p);
		float len = radius * (3.6 - 1.7 * k) + 6.0;
		float wid = max(1.6, radius * 0.42 * (1.0 - k * 0.6));
		float arm = min(q.x / len + q.y / wid, q.y / (len * 0.66) + q.x / wid);
		float core = (q.x + q.y) / (wid * 2.6);
		if (arm < 1.55 || core < 1.35) col = put(ink, 0.95);
		if (arm < 1.0 || core < 1.0) col = put(mid, 1.0);
		if (arm < 0.55 || core < 0.62) col = put(white, 1.0);
		float rr = radius * (0.9 + 1.1 * k);
		if (col.a == 0.0 && abs(d - rr) < 1.0 && spikes(a, 9.0, seed) > 0.18) col = put(hi, 0.9);
		fade_at = 0.72;
	} else if (mode == 3) {  // beam or lightning: white core, colour, dark edge, tapering as it dies
		float best = 1e5;
		float along = 0.0;
		float run = 0.0;
		for (int i = 0; i < count - 1; i++) {
			vec2 s0 = pts[i];
			vec2 s = pts[i + 1] - s0;
			float l = length(s);
			float h = clamp(dot(p - s0, s) / max(dot(s, s), 0.001), 0.0, 1.0);
			float dd = length(p - s0 - s * h);
			if (dd < best) { best = dd; along = run + h * l; }
			run += l;
		}
		float ends = min(1.0, min(along + 3.0, run - along + 3.0) / (radius * 1.5 + 4.0));
		float w = radius * 0.5 * (1.0 - t * t) * (0.4 + 0.6 * ends);
		float saw = abs(fract(along / 13.0 - floor(TIME * 12.0) * 0.37) - 0.5) * 2.0;
		float teeth = (1.0 - saw) * (0.5 + 0.9 * hash(floor(along / 13.0 - floor(TIME * 12.0) * 0.37)));
		float body = w * 1.25 + teeth * w * mix(0.55, 0.85, jag);
		if (best < body + 3.5) col = put(ink, 0.97);
		if (best < body) col = put(mid, 1.0);
		if (best < w * 0.9) col = put(hi, 1.0);
		if (best < w * 0.62) col = put(white, 1.0);
		float hoop = abs(mod(along - floor(TIME * 12.0) * 11.0, 54.0) - 27.0);
		if (jag > 0.5 && hoop < 3.5 && best > body + 4.0 && best < w * 3.2 + 5.0) col = put(hoop < 1.8 ? mid : ink, 0.95 * (1.0 - t));
		for (int e = 0; e < 2; e++) {  // bursts where it starts and where it lands
			vec2 o = p - pts[e == 0 ? 0 : count - 1];
			float br = radius * (e == 0 ? 0.9 : 1.6) * (1.0 - t * 0.6) + 3.0;
			float star = br * (0.5 + 1.1 * spikes(atan(o.y, o.x), 9.0, seed + float(e) + floor(TIME * 12.0)));
			if (length(o) < star + 2.5) col = put(ink, 0.97);
			if (length(o) < star) col = put(length(o) < star * 0.55 ? white : mid, 1.0);
		}
		fade_at = 0.7;
	} else if (mode == 5) {  // cracks radiating from where something heavy landed
		float best = 1e5;
		float wide = 0.0;
		for (int i = 0; i < 9; i++) {
			float fi = float(i);
			float ang = fi * TAU / 9.0 + seed + (hash(fi) - 0.5) * 0.5;
			vec2 dir = vec2(cos(ang), sin(ang));
			float len = radius * (0.65 + 0.55 * hash(fi + 20.0));
			float along = dot(p, dir);
			if (along < 0.0 || along > len) continue;
			float zig = (abs(fract(along / 14.0 + hash(fi + 5.0)) - 0.5) - 0.25) * 11.0;
			float off = abs(dot(p, vec2(-dir.y, dir.x)) - zig);
			float w = mix(3.2, 0.4, along / len);
			if (off - w < best - wide) { best = off; wide = w; }
		}
		if (best < wide + 1.0 && d > radius * 0.12) col = put(ink, 0.8);
		if (best < wide * 0.4 && t < 0.25) col = put(mid, 0.9);
		float pit = radius * 0.2 * (0.7 + 0.7 * spikes(a, 11.0, seed));
		if (d < pit) col = put(ink, 0.6);
		col.a *= 1.0 - smoothstep(0.65, 1.0, t);
		fade_at = 0.85;
	} else if (mode == 6) {  // hit mark: a crossed cut through the target with a burst behind it
		float k = 1.0 - pow(1.0 - t, 2.5);
		float star = radius * (0.5 + 0.8 * spikes(a, 8.0, seed)) * (1.0 - k * 0.7);
		if (d < star + 2.0) col = put(ink, 0.95);
		if (d < star) col = put(d < star * 0.5 ? white : mid, 1.0);
		for (int i = 0; i < 2; i++) {
			float turn = (i == 0 ? 0.8 : 2.35) + (hash(float(i)) - 0.5) * 0.5;
			vec2 dir = vec2(cos(turn), sin(turn));
			float len = radius * (1.9 - float(i) * 0.5) * min(1.0, 0.5 + k * 2.0);
			float along = dot(p, dir);
			float off = abs(dot(p, vec2(-dir.y, dir.x)));
			float w = (radius * 0.2 + 1.0) * max(0.0, 1.0 - abs(along) / len) * (1.0 - k * 0.8);
			if (abs(along) < len && off < w + 1.8) col = put(ink, 1.0);
			if (abs(along) < len && off < w) col = put(white, 1.0);
		}
		fade_at = 0.75;
	} else if (mode == 7) {  // smoke: stacked cel clouds that boil slowly, each lit from the upper left, inked round the bank
		float beat = floor(TIME * 8.0) / 8.0;
		float best = -1.0;
		float edge_in = 0.0;
		float shade = 0.0;
		for (int i = 0; i < 11; i++) {
			float fi = float(i);
			float ang = fi * 2.399 + beat * 0.18 * (mod(fi, 2.0) < 1.0 ? 1.0 : -1.0) + seed;
			float far = i == 0 ? 0.0 : (i < 7 ? 0.66 : 0.34);
			float rad = radius * (i == 0 ? 0.5 : 0.28 + 0.08 * hash(fi)) * (0.92 + 0.08 * sin(beat * 2.4 + fi * 1.7));
			vec2 o = p - vec2(cos(ang), sin(ang)) * radius * far;
			if (length(o) < rad) {
				edge_in = max(edge_in, rad - length(o));
				float prio = hash(fi + 3.0);
				if (prio > best) { best = prio; shade = dot(o / rad, vec2(-0.6, -0.8)) + (length(o) / rad - 0.6) * 0.5; }
			}
		}
		if (best >= 0.0) {
			vec3 c = shade > 0.62 ? hi : (shade > -0.35 ? mid : lo);
			col = put(c, 0.6);
			if (edge_in < 2.5) col = put(ink, 0.9);
		}
		col.a *= t;
	} else if (mode == 8) {  // toxic pool: a blotted ink-edged slick with popping bubbles and rising skull-white glints
		float beat = floor(TIME * 10.0) / 10.0;
		float edge = radius * (0.9 + 0.1 * sin(a * 7.0 + beat * 2.0 + seed) * sin(a * 3.0 - beat * 1.3)) + radius * 0.07 * spikes(a, 13.0, seed);
		if (d < edge) {
			col = put(lo, 0.38);
			if (noise(p / (radius * 0.22) + vec2(seed * 5.0, beat * 0.6)) > 0.58) col = put(mid, 0.34);
			if (edge - d < 5.0) col = put(mid, 0.8);
			if (edge - d < 2.0) col = put(ink, 0.95);
		}
		for (int i = 0; i < 9; i++) {
			float fi = float(i);
			float life = fract(beat * (0.55 + 0.4 * hash(fi)) + hash(fi + 7.0));
			float ang = hash(fi + 2.0) * TAU + seed;
			vec2 o = p - floor(vec2(cos(ang), sin(ang)) * radius * 0.72 * sqrt(hash(fi + 5.0)) - vec2(0.0, life * 7.0));
			float rad = (2.0 + radius * 0.09 * hash(fi + 9.0)) * (0.4 + life);
			float l = length(o);
			if (life < 0.8) {
				if (l < rad + 1.5) col = put(ink, 0.9);
				if (l < rad) col = put(mid, 0.9);
				if (length(o + vec2(rad * 0.35)) < rad * 0.3) col = put(white, 1.0);
			} else if (abs(l - rad * 1.5) < 1.2 && spikes(atan(o.y, o.x), 6.0, fi) > 0.2) col = put(hi, 1.0);
		}
		col.a *= t;
	} else if (mode == 9) {  // fire: a scorched disc inside a ring of inked flame tongues, on held frames
		float beat = floor(TIME * 12.0);
		if (d < radius * 0.94) col = put(ink, 0.3);
		if (d < radius * (0.6 + 0.2 * spikes(a, 9.0, seed + beat))) col = put(lo, 0.34);
		int n = int(clamp(radius / 5.0, 8.0, 20.0));
		for (int i = 0; i < 28; i++) {
			if (i >= n + n / 2) break;
			float fi = float(i);
			bool inner = i >= n;
			float ang = (inner ? (fi - float(n)) * TAU / float(n / 2) + 0.4 : fi * TAU / float(n)) + seed;
			vec2 root = vec2(cos(ang), sin(ang)) * radius * (inner ? 0.42 : 0.86);
			float flick = hash(fi + beat * 0.37);
			float h = clamp(radius * 0.34, 8.0, 30.0) * (0.55 + 0.75 * flick);
			float w = clamp(radius * 0.13, 3.5, 10.0);
			vec2 o = p - floor(root);
			float up = -o.y / h;
			if (up < -0.25 || up > 1.05) continue;
			float sway = sin(up * 4.0 + fi + beat) * w * 0.45 * up;
			float half_w = w * (up < 0.0 ? 1.0 + up * 3.0 : 1.0 - up);
			float off = abs(o.x - sway);
			if (off < half_w + 1.6) col = put(ink, 0.9);
			if (off < half_w) col = put(mid, 0.94);
			if (off < half_w * 0.62 && up < 0.62) col = put(hi, 0.96);
			if (off < half_w * 0.3 && up < 0.34) col = put(white, 1.0);
		}
		col.a *= t;
	} else if (mode == 10) {  // ice: a faceted sheet bristling with crystals
		float sides = 14.0;
		float sector = floor(fract(a / TAU + seed) * sides);
		float edge = radius * (0.93 + 0.07 * hash(sector));
		if (d < edge) {
			col = put(mix(mid, white, 0.25 + 0.45 * hash(sector + floor(d / (radius * 0.34)) * 7.0)), 0.3);
			if (abs(fract(a / TAU * sides + seed * sides) - 0.5) > 0.48 && d > radius * 0.2) col = put(white, 0.6);
			if (edge - d < 2.0) col = put(white, 0.85);
		}
		for (int i = 0; i < 11; i++) {
			float fi = float(i);
			float ang = fi * TAU / 11.0 + seed + hash(fi) * 0.4;
			vec2 dir = vec2(cos(ang), sin(ang));
			float base = radius * 0.82;
			float len = radius * (0.14 + 0.2 * hash(fi + 11.0)) + 4.0;
			float along = dot(p, dir) - base;
			float off = abs(dot(p, vec2(-dir.y, dir.x)));
			float w = (radius * 0.07 + 2.0) * (1.0 - along / len);
			if (along > -2.0 && along < len + 1.5 && off < w + 1.4) col = put(ink, 0.92);
			if (along > 0.0 && along < len && off < w) col = put(dot(p, vec2(-dir.y, dir.x)) < 0.0 ? white : mid, 0.95);
		}
		col.a *= t;
	} else if (mode == 11) {  // strike warning: turning hazard tape round the reach, teeth closing in as it fills
		float rim = radius - d;
		if (rim >= 0.0) {
			if (d < radius * t) col = put(mid, 0.2);
			if (abs(d - radius * t) < 1.2 && t > 0.08) col = put(hi, 0.9);
			if (rim < 7.0) col = put(fract(a / TAU * floor(radius / 5.0) + (rim / radius) * 1.6 + TIME * 0.7) < 0.5 ? mid : ink, 0.92);
			if (rim < 1.5 || (rim >= 7.0 && rim < 8.5)) col = put(ink, 0.95);
			float tooth = fract(a / TAU * 8.0 - TIME * 0.5);
			float reach = 8.0 + radius * 0.3 * t * max(0.0, 1.0 - abs(tooth - 0.5) * 5.0);
			if (rim >= 8.5 && rim < reach) col = put(mid, 0.9);
		}
		if (t > 0.72 && mod(floor(TIME * 16.0), 2.0) < 1.0 && col.a > 0.0) col.rgb = mix(col.rgb, white, 0.6);
	} else {  // ground zone: drifting cel puffs and a turning dashed rim, thin enough to read what's under it
		float wob = radius + 2.0 * sin(a * 5.0 + TIME * 2.2);
		if (d < wob) col = put(lo, 0.12);
		for (int i = 0; i < 6; i++) {
			float fi = float(i);
			float ang = fi * 2.399 + TIME * (0.25 + 0.3 * hash(fi)) * (mod(fi, 2.0) < 1.0 ? 1.0 : -1.0);
			vec2 c = vec2(cos(ang), sin(ang)) * radius * (0.2 + 0.55 * hash(fi + 4.0));
			float rad = radius * (0.14 + 0.14 * hash(fi + 8.0)) * (0.85 + 0.15 * sin(TIME * 3.0 + fi * 2.0));
			vec2 o = p - c;
			if (length(o) < rad) {
				float shade = dot(o / rad, normalize(vec2(-0.6, -0.8)));
				col = put(shade > 0.35 ? hi : (shade > -0.3 ? mid : lo), 0.22);
				if (rad - length(o) < 1.2) col = put(mid, 0.34);
			}
		}
		if (wob - d >= 0.0 && wob - d < 2.0 && fract((a + TIME * 0.6) / TAU * 16.0) < 0.62) col = put(hi, 0.8);
		col.a *= t;
	}

	if (t > fade_at && mode != 4 && mode < 7 && dither > 0.5) col.a = 0.0;
	COLOR = col;
}
