shader_type canvas_item;
// A glossy glass blade: rounded corners, deeper toward the bottom, a curved shine across the
// top and a thin bright rim. Original shader written for Blades.

uniform vec4 tint : source_color = vec4(0.4, 0.6, 0.9, 1.0);
uniform vec2 rect_size = vec2(100.0, 100.0);
uniform float radius = 18.0;
uniform float opacity = 0.9;

float rounded_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 px = UV * rect_size;
	float d = rounded_box(px - rect_size * 0.5, rect_size * 0.5, radius);
	float mask = 1.0 - smoothstep(-1.0, 0.5, d);

	vec3 top = mix(tint.rgb, vec3(1.0), 0.16);
	vec3 bottom = tint.rgb * 0.40;
	vec3 col = mix(top, bottom, smoothstep(0.0, 1.0, UV.y));
	// Soft light along the hinge edge.
	col += vec3(0.10) * (1.0 - smoothstep(0.0, 80.0, px.x));
	// Glass shine over the top, with a gently curved lower edge.
	float curve = 0.28 + 0.05 * sin(UV.x * 3.14159);
	float shine = (1.0 - smoothstep(curve - 0.015, curve + 0.01, UV.y)) * (0.20 - 0.14 * UV.y / curve);
	col += vec3(shine);
	// Bright rim just inside the edge.
	float rim = 1.0 - smoothstep(0.0, 1.6, abs(d + 1.4));
	col = mix(col, vec3(1.0), rim * 0.4);

	COLOR = vec4(col, opacity * mask);
}
