shader_type canvas_item;
// A blade. Closed, it is a chrome strip with a bright highlight and a dark groove, darker the
// further it sits from the open blade. Open, it is a glowing colour panel with curved silver
// bezels top and bottom, soft light streaks and darker corners. `colour` blends the two.
// Original shader written for Blades.

uniform vec4 tint : source_color = vec4(0.4, 0.6, 0.9, 1.0);
uniform vec2 rect_size = vec2(100.0, 100.0);
uniform float radius = 12.0;
uniform float colour : hint_range(0.0, 1.0) = 1.0;
uniform float depth : hint_range(0.0, 1.0) = 0.0;
uniform float tab_w = 46.0;
uniform float tuck = 0.0;

float rounded_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

vec3 chrome(float a, float v) {
	// a: 0..1 across the strip, v: 0..1 down it.
	float base = mix(0.86, 0.62, v);
	float spec = 0.30 * exp(-pow((a - 0.32) / 0.11, 2.0));
	float groove = smoothstep(0.78, 1.0, a) * 0.40 + (1.0 - smoothstep(0.0, 0.07, a)) * 0.25;
	return vec3(base + spec - groove) * vec3(0.97, 0.98, 1.0);
}

void fragment() {
	vec2 px = UV * rect_size;
	float d = rounded_box(px - rect_size * 0.5, rect_size * 0.5, radius);
	float mask = 1.0 - smoothstep(-1.0, 0.5, d);

	// --- closed: chrome tab ---
	vec3 tab = chrome(clamp(px.x / tab_w, 0.0, 1.0), UV.y);
	tab *= 1.0 - 0.38 * depth;

	// --- open: glowing colour panel ---
	vec3 c = mix(tint.rgb * 1.08, tint.rgb * 0.62, smoothstep(0.15, 1.0, UV.y));
	float body_w = max(rect_size.x - tuck - tab_w, 1.0);
	float u = clamp((px.x - tab_w) / body_w, 0.0, 1.0) * 2.0 - 1.0;  // -1..1 across the body
	// Glow near the top centre.
	vec2 g = vec2(u / 0.95, (UV.y - 0.10) / 0.34);
	c += vec3(0.42) * exp(-dot(g, g) * 1.6) * mix(vec3(1.0), tint.rgb + 0.4, 0.4);
	// Two soft light streaks sweeping across.
	float s1 = rect_size.y * (0.60 + 0.07 * sin(u * 1.7 + 0.6));
	float s2 = rect_size.y * (0.76 + 0.05 * sin(u * 2.3 + 2.1));
	c += vec3(0.09) * exp(-pow((px.y - s1) / 26.0, 2.0));
	c += vec3(0.06) * exp(-pow((px.y - s2) / 18.0, 2.0));
	// Darker corners.
	vec2 vc = vec2(u, UV.y * 2.0 - 0.9);
	c *= 1.0 - 0.32 * smoothstep(0.7, 1.45, length(vc * vec2(0.9, 1.0)));
	// Hinge edge catches the light.
	c += vec3(0.10) * (1.0 - smoothstep(0.0, tab_w, px.x));
	// Curved silver bezels: thin in the middle, thicker toward the sides.
	float bez = 7.0 + 15.0 * u * u;
	float top_in = 1.0 - step(bez, px.y);
	float bot_in = step(rect_size.y - bez, px.y);
	float in_bez = max(top_in, bot_in) * step(tab_w, px.x);
	float bv = top_in > 0.5 ? px.y / bez : (rect_size.y - px.y) / bez;  // 0 at the outer edge
	vec3 metal = vec3(mix(0.95, 0.70, bv)) + vec3(0.12) * exp(-pow((bv - 0.35) / 0.18, 2.0));
	c = mix(c, metal, in_bez);
	// Shadow and highlight where the bezel meets the panel.
	float edge_t = abs(px.y - bez);
	float edge_b = abs(px.y - (rect_size.y - bez));
	float on_body = step(tab_w, px.x);
	c *= 1.0 - 0.35 * on_body * (1.0 - smoothstep(0.0, 4.0, px.y - bez)) * step(bez, px.y);
	c += vec3(0.35) * on_body * (1.0 - smoothstep(0.0, 1.2, edge_t));
	c += vec3(0.25) * on_body * (1.0 - smoothstep(0.0, 1.2, edge_b));

	vec3 col = mix(tab, c, colour);
	// Light rim just inside the outer edge.
	float rim = 1.0 - smoothstep(0.0, 1.4, abs(d + 1.2));
	col = mix(col, vec3(1.0), rim * 0.45);

	COLOR = vec4(col, 0.98 * mask);
}
