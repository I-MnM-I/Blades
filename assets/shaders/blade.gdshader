shader_type canvas_item;
// A blade. Closed, it is a pale silver strip shaded as if it curves away from you. Open, it is a
// saturated colour with a glossy sheen over the top, a slightly darker title strip and a light
// rim. `colour` blends between the two. Original shader written for Blades.

uniform vec4 tint : source_color = vec4(0.4, 0.6, 0.9, 1.0);
uniform vec2 rect_size = vec2(100.0, 100.0);
uniform float radius = 10.0;
uniform float colour : hint_range(0.0, 1.0) = 1.0;
uniform float header_h = 52.0;
uniform float tab_w = 46.0;

float rounded_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 px = UV * rect_size;
	float d = rounded_box(px - rect_size * 0.5, rect_size * 0.5, radius);
	float mask = 1.0 - smoothstep(-1.0, 0.5, d);

	// Silver: light at the top, a little darker low down, rounded across the tab's width.
	float across = clamp(px.x / tab_w, 0.0, 1.0);
	float curve = 0.80 + 0.20 * sin(across * 3.14159);
	vec3 silver = mix(vec3(0.90, 0.91, 0.93), vec3(0.66, 0.68, 0.72), UV.y) * curve;

	// Colour: bright top, full colour in the middle, deeper at the bottom.
	vec3 c = mix(mix(tint.rgb, vec3(1.0), 0.28), tint.rgb, smoothstep(0.0, 0.35, UV.y));
	c = mix(c, tint.rgb * 0.72, smoothstep(0.5, 1.0, UV.y));
	// Title strip: a touch darker, with a fine light line under it.
	float in_header = 1.0 - step(header_h, px.y);
	c = mix(c, c * 0.82, in_header);
	c += vec3(0.25) * (1.0 - smoothstep(0.0, 1.5, abs(px.y - header_h)));
	// Gloss: a soft sheen over the upper part of the blade.
	float gloss = (1.0 - smoothstep(header_h, header_h + 120.0, px.y)) * 0.10;
	c += vec3(gloss);
	// The hinge edge catches a little light.
	c += vec3(0.08) * (1.0 - smoothstep(0.0, tab_w, px.x));

	vec3 col = mix(silver, c, colour);
	// Light rim just inside the edge.
	float rim = 1.0 - smoothstep(0.0, 1.4, abs(d + 1.2));
	col = mix(col, vec3(1.0), rim * mix(0.5, 0.35, colour));

	COLOR = vec4(col, mix(0.97, 0.94, colour) * mask);
}
