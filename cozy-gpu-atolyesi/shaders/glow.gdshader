shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
// Ampulün kendisi ve duvardaki sıcak halkası.
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float bulb = smoothstep(0.17, 0.09, d);
	float halo = pow(max(0.0, 1.0 - d), 2.2);
	ALBEDO = vec3(1.0, 0.74, 0.40) * (bulb * 1.3 + halo * 0.42);
}
