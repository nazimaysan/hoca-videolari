shader_type spatial;
render_mode unshaded;
// Kablo: ışık hesabı yok, üstü açık altı koyu.
uniform vec3 tint : source_color = vec3(0.8, 0.4, 0.2);

void fragment() {
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	ALBEDO = tint * mix(0.42, 1.05, smoothstep(-0.8, 0.9, up.y + up.z * 0.35));
}
