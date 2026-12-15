shader_type spatial;
render_mode cull_disabled;
// Jersey / shorts shell: fabric colour with a fine mesh pattern; COLOR.r marks trim edges.
uniform vec4 cloth_col : source_color = vec4(0.12, 0.31, 0.62, 1.0);
uniform vec4 trim_col : source_color = vec4(1.0);
varying float trim;

void vertex() {
	trim = COLOR.r;
}

void fragment() {
	vec2 g = fract(UV * vec2(420.0, 420.0)) - 0.5;
	float holes = smoothstep(0.18, 0.12, length(g));
	vec3 c = mix(cloth_col.rgb, trim_col.rgb, smoothstep(0.35, 0.65, trim));
	c *= 1.0 - holes * 0.12;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		c *= 0.55;
	}
	ALBEDO = c;
	ROUGHNESS = 0.72;
	SPECULAR = 0.3;
	RIM = 0.15;
	RIM_TINT = 0.5;
}
