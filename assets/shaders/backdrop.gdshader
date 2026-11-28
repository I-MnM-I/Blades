shader_type canvas_item;
// Soft glowing backdrop behind the blades: a dark field tinted by the open blade, with a few
// slow-drifting blurred lights. Original shader written for Blades.

uniform vec4 tint : source_color = vec4(0.4, 0.6, 0.9, 1.0);
uniform vec2 rect_size = vec2(1280.0, 720.0);

float orb(vec2 p, vec2 c, float r) {
	float d = length(p - c) / r;
	return exp(-d * d * 2.0);
}

void fragment() {
	float ax = rect_size.x / max(rect_size.y, 1.0);
	vec2 p = vec2(UV.x * ax, UV.y);
	float t = TIME * 0.12;
	vec3 base = mix(vec3(0.025, 0.03, 0.045), tint.rgb * 0.30, 1.0 - UV.y * 0.75);
	float g = orb(p, vec2(ax * (0.25 + 0.10 * sin(t * 1.3)), 0.35 + 0.10 * cos(t * 1.7)), 0.55);
	g += 0.7 * orb(p, vec2(ax * (0.70 + 0.12 * cos(t * 1.1)), 0.65 + 0.08 * sin(t * 1.9)), 0.45);
	g += 0.5 * orb(p, vec2(ax * (0.50 + 0.20 * sin(t * 0.7 + 1.0)), 0.15 + 0.10 * sin(t * 1.3 + 2.0)), 0.35);
	vec3 col = base + tint.rgb * g * 0.45 + vec3(g * 0.04);
	COLOR = vec4(col, 1.0);
}
