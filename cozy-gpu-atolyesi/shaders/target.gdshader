shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, shadows_disabled;
// Parçanın gideceği yer: yavaşça dönen tebeşir çizgisi.
uniform vec2 size = vec2(0.3, 0.3);
uniform vec3 tint : source_color = vec3(1.0, 0.91, 0.72);
uniform float strength = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * (size + 0.08);
	vec2 q = abs(p) - size * 0.5 + 0.03;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.03;
	float line = smoothstep(0.011, 0.005, abs(d));
	float run = abs(p.x) / size.x > abs(p.y) / size.y ? p.y * sign(p.x) : -p.x * sign(p.y);
	float dash = smoothstep(0.35, 0.45, abs(fract(run * 16.0 - TIME * 0.35) - 0.5) + 0.2);
	float fill = smoothstep(0.004, -0.004, d) * (0.10 + 0.06 * sin(TIME * 3.0));
	ALBEDO = tint;
	ALPHA = max(line * dash * 0.95, fill) * strength;
}
