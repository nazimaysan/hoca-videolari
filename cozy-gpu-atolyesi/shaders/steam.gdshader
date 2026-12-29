shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.9, 78.2)), dot(i + vec2(1.0, 0.0), vec2(12.9, 78.2)), dot(i + vec2(0.0, 1.0), vec2(12.9, 78.2)), dot(i + 1.0, vec2(12.9, 78.2)))) * 4375.5);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void vertex() {
	// Hep kameraya dönük dur, ama dik kal.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float up = 1.0 - UV.y;
	float wob = (n(vec2(up * 3.0 - TIME * 0.35, 2.0)) - 0.5) * 0.7 * up;
	float w = abs(UV.x - 0.5 + wob);
	float body = smoothstep(0.17 + up * 0.12, 0.0, w);
	float puff = n(vec2(UV.x * 4.0, up * 4.5 - TIME * 0.5));
	ALBEDO = vec3(1.0, 0.93, 0.84);
	ALPHA = body * puff * smoothstep(0.0, 0.15, up) * smoothstep(1.0, 0.35, up) * 0.42;
}
