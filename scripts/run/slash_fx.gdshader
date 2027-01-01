shader_type canvas_item;
// Anime sword slash, computed per art pixel (1 art px = 1 world px) so any reach and arc stays crisp.
// A crescent whose leading edge runs round the arc with the weapon, then the tail catches it up.
// Loud on purpose: white edge, one flat hue, ink teeth dragging behind, a burst where the blade is.

uniform float half_size = 128.0;  // half the side of the quad, in pixels
uniform float reach = 90.0;       // outer edge of the cut
uniform float facing = 0.0;       // middle of the arc, radians
uniform float arc = 2.4;          // width of the arc, radians
uniform float t = 0.0;            // 0..1 over the whole effect
uniform vec4 tint : source_color = vec4(0.85, 0.26, 0.31, 1.0);
uniform float sweep = 0.7;        // share of t the leading edge takes to cross the arc

float hash(float n) { return fract(sin(n * 91.345) * 47453.21); }

void fragment() {
	vec2 p = floor(UV * half_size * 2.0) + 0.5 - vec2(half_size);
	float d = length(p);
	float head = 1.0 - pow(1.0 - clamp(t / sweep, 0.0, 1.0), 3.0);   // fast out of the gate
	float tail = pow(clamp((t - 0.2) / 0.8, 0.0, 1.0), 1.4);
	float s = (mod(atan(p.y, p.x) - facing + PI, TAU) - PI + arc * 0.5) / arc;  // 0 where the swing starts, 1 where it ends
	vec4 col = vec4(0.0);
	vec3 pale = mix(tint.rgb, vec3(1.0, 0.97, 0.94), 0.68);
	vec3 ink = vec3(0.06, 0.015, 0.07);

	if (s >= tail && s <= head && head - tail > 0.02) {
		float u = (s - tail) / (head - tail);                       // 1 at the leading edge
		float front = 1.0 - pow(max(0.0, u - 0.74) / 0.26, 1.7);   // both ends come to a point
		float thick = reach * 0.74 * pow(u, 1.25) * front * (1.0 - 0.4 * tail);
		float outer = reach * (0.93 + 0.09 * sin(u * PI * 0.62));
		float tooth_x = u * 11.0 + 0.5;
		float tooth = pow(1.0 - abs(fract(tooth_x) - 0.5) * 2.0, 1.4) * (0.4 + 0.8 * hash(floor(tooth_x) + 2.0));
		float under = thick + reach * 0.27 * tooth * pow(u, 0.7) * front;   // ink teeth below the colour
		float depth = outer - d;
		float w = depth / max(thick, 0.001);
		if (depth >= -2.5 && depth <= under + 2.5 && thick >= 1.5) {
			float lane = floor(depth / 4.0);                              // the trail splits into speed lines
			bool torn = w > 0.34 && u < 0.28 + 0.55 * hash(lane + 3.0) && mod(lane, 2.0) > 0.5;
			if (!torn) {
				if (depth < 0.0 || depth > under) col = vec4(ink, 1.0);
				else if (w < 0.3 + 0.12 * u) col = vec4(1.0, 0.98, 0.95, 1.0);
				else if (w < 0.4 + 0.12 * u) col = vec4(ink, 1.0);            // an ink gap splits the white from the hue
				else if (w < 1.0) col = vec4(tint.rgb, 0.97);
				else col = vec4(ink, 0.92);
			}
		}
		// speed wedges inside, pointing along the cut
		float lane2 = floor(d / 9.0);
		float wide = 2.6 * clamp((u - 0.4) * 1.8, 0.0, 1.0);
		if (col.a == 0.0 && d > reach * 0.34 && d < reach * 0.8 && mod(d, 9.0) < wide && hash(lane2 + 20.0) > 0.42
				&& u > 0.4 + 0.3 * hash(lane2 + 40.0) && u < 0.93) col = mod(lane2, 2.0) < 1.0 ? vec4(ink, 0.8) : vec4(tint.rgb, 0.75);
		// a thin line of air just outside the cut
		float gap = d - reach * 1.08;
		if (gap >= 0.0 && gap < 1.6 && u > 0.3 && u < 0.88) col = vec4(pale, 0.85);
	}

	// an afterimage chasing inside the cut, and speed wedges thrown outward
	float lag = s + 0.16;
	if (col.a == 0.0 && lag >= tail && lag <= head && head - tail > 0.02) {
		float u2 = (lag - tail) / (head - tail);
		float th2 = reach * 0.16 * pow(u2, 1.4) * (1.0 - pow(max(0.0, u2 - 0.7) / 0.3, 2.0));
		float dep = reach * 0.52 - d;
		if (dep >= -2.0 && dep <= th2 + 2.0 && th2 > 2.0) col = dep < 0.0 || dep > th2 ? vec4(ink, 0.9) : vec4(dep < th2 * 0.4 ? pale : tint.rgb, 0.9);
	}
	float ray = floor(atan(p.y, p.x) * 22.0);
	float far = reach * (1.16 + 0.3 * hash(ray + 31.0));
	if (col.a == 0.0 && s > tail + 0.35 * (head - tail) && s < head && d > reach * 1.13 && d < far && hash(ray + 13.0) > 0.66
			&& fract(atan(p.y, p.x) * 22.0) < 0.5 * (d - reach * 1.1) / (far - reach * 1.1)) col = mod(ray, 2.0) < 1.0 ? vec4(ink, 0.95) : vec4(tint.rgb, 0.95);

	// where the blade is: a spiked burst with a cross glint
	if (t < sweep * 0.85) {
		float at = facing - arc * 0.5 + arc * head;
		vec2 o = p - floor(vec2(cos(at), sin(at)) * reach * 0.9);
		float oa = atan(o.y, o.x);
		float x = fract(oa / TAU + t * 3.0) * 8.0;
		float br = reach * 0.26 * (1.0 - t / sweep * 0.6) * (0.35 + 1.3 * pow(1.0 - abs(fract(x) - 0.5) * 2.0, 1.5) * (0.5 + hash(floor(x))));
		if (length(o) < br + 2.5) col = vec4(ink, 1.0);
		if (length(o) < br) col = length(o) < br * 0.55 ? vec4(1.0, 0.98, 0.95, 1.0) : vec4(tint.rgb, 1.0);
		vec2 q = abs(o);
		if (min(q.x / (reach * 0.62) + q.y / 2.6, q.y / (reach * 0.44) + q.x / 2.6) < 1.0) col = vec4(1.0, 0.98, 0.95, 1.0);
	}

	// sparks thrown off as the blade passes
	for (int i = 0; i < 9; i++) {
		float fi = float(i);
		float at = 0.15 + 0.85 * hash(fi + 11.0);                   // where along the arc
		float born = sweep * (1.0 - pow(1.0 - at, 0.333));          // when the edge gets there
		float age = (t - born) / 0.45;
		if (age <= 0.0 || age >= 1.0) continue;
		float a = facing - arc * 0.5 + arc * at + 0.25 * age;
		float r = reach * (0.98 + (0.14 + 0.2 * hash(fi + 5.0)) * (1.0 - (1.0 - age) * (1.0 - age)));
		vec2 q = abs(p - floor(vec2(cos(a), sin(a)) * r) - 0.5);
		float size = (5.0 + 5.0 * hash(fi + 2.0)) * (1.0 - age);
		if (q.x * 0.7 + q.y * 1.3 <= size) col = q.x * 0.7 + q.y * 1.3 <= size - 2.5 ? vec4(tint.rgb, 1.0) : vec4(ink, 1.0);  // black shards
	}

	// the last of it breaks up in a dither instead of fading smoothly
	if (t > 0.8 && mod(p.x - 0.5 + p.y - 0.5, 2.0) > 0.5) col.a = 0.0;
	COLOR = col;
}
