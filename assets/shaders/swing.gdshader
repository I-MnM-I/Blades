shader_type canvas_item;
render_mode unshaded;
// Turns a whole blade on its left-hand hinge in perspective. The blade is drawn flat into a
// buffer first; each screen pixel is mapped back to the point of the flat blade that lands
// there once the blade is rotated `angle` degrees away from the viewer. Matches
// Blade.swing_point / Blade.unswing_point. Original shader written for Blades.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float angle = 0.0;          // degrees; 0 = flat, facing you
uniform vec2 rect_pos = vec2(0.0);  // blade's top-left on screen, in pixels
uniform vec2 rect_size = vec2(100.0);
uniform float focal = 1400.0;       // camera distance in pixels

void fragment() {
	vec2 uv = SCREEN_UV;
	float shade = 1.0;
	if (angle > 0.01) {
		vec2 p = SCREEN_UV / SCREEN_PIXEL_SIZE - rect_pos;
		float a = radians(angle);
		float den = focal * cos(a) - p.x * sin(a);
		float x = p.x * focal / max(den, 0.0001);
		float cy = rect_size.y * 0.5;
		float y = cy + (p.y - cy) * (focal + x * sin(a)) / focal;
		if (den <= 0.0 || x < 0.0 || x > rect_size.x || y < 0.0 || y > rect_size.y) {
			COLOR = vec4(0.0);
		} else {
			uv = (rect_pos + vec2(x, y)) * SCREEN_PIXEL_SIZE;
			shade = mix(1.0, 0.55, sin(a));  // turned away, it catches less light
		}
	}
	if (angle <= 0.01 || COLOR.a > 0.0) {
		vec4 c = textureLod(screen_tex, uv, 0.0);
		if (c.a > 0.0001) {
			c.rgb /= c.a;
		}
		c.rgb *= shade;
		COLOR *= c;
	}
}
