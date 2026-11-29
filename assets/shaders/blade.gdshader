shader_type canvas_item;
// A blade panel: slightly rounded, lighter at the top and deeper toward the bottom, with a soft
// highlight behind the header and a faint edge line. Original shader written for Blades.

uniform vec4 tint : source_color = vec4(0.4, 0.6, 0.9, 1.0);
uniform vec2 rect_size = vec2(100.0, 100.0);
uniform float radius = 8.0;
uniform float opacity = 0.92;

float rounded_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 px = UV * rect_size;
	float d = rounded_box(px - rect_size * 0.5, rect_size * 0.5, radius);
	float mask = 1.0 - smoothstep(-1.0, 0.5, d);

	vec3 top = mix(tint.rgb, vec3(1.0), 0.10);
	vec3 bottom = tint.rgb * 0.38;
	vec3 col = mix(top, bottom, smoothstep(0.0, 1.0, UV.y));
	// Soft highlight behind the header, fading out with no hard edge.
	col += vec3(0.08) * (1.0 - smoothstep(0.0, 140.0, px.y));
	// Faint edge line just inside the border.
	float edge = 1.0 - smoothstep(0.0, 1.2, abs(d + 1.0));
	col = mix(col, vec3(1.0), edge * 0.16);

	COLOR = vec4(col, opacity * mask);
}
