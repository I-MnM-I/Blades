shader_type canvas_item;
// Backdrop behind the blades: a dark field tinted by the open blade, with two faint, very slow
// lights. Original shader written for Blades.

uniform vec4 tint : source_color = vec4(0.4, 0.6, 0.9, 1.0);
uniform vec2 rect_size = vec2(1280.0, 720.0);

float orb(vec2 p, vec2 c, float r) {
	float d = length(p - c) / r;
	return exp(-d * d * 2.0);
}

void fragment() {
	float ax = rect_size.x / max(rect_size.y, 1.0);
	vec2 p = vec2(UV.x * ax, UV.y);
	float t = TIME * 0.04;
	vec3 base = mix(vec3(0.02, 0.022, 0.03), tint.rgb * 0.22, 1.0 - UV.y * 0.8);
	float g = orb(p, vec2(ax * (0.25 + 0.10 * sin(t * 1.3)), 0.35 + 0.10 * cos(t * 1.7)), 0.55);
	g += 0.7 * orb(p, vec2(ax * (0.70 + 0.12 * cos(t * 1.1)), 0.65 + 0.08 * sin(t * 1.9)), 0.45);
	vec3 col = base + tint.rgb * g * 0.22;
	// Darker toward the edges, framing the blades.
	vec2 v = UV - 0.5;
	col *= 1.0 - 0.55 * smoothstep(0.25, 0.75, length(v * vec2(1.0, 1.3)));
	COLOR = vec4(col, 1.0);
}
