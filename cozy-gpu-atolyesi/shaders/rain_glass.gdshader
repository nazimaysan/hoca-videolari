shader_type spatial;
render_mode unshaded;
uniform sampler2D sky : source_color, filter_linear, repeat_disable;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.85); }

// Camdan süzülen damlalar: her sütunda farklı hızda kayan küçük mercekler.
vec3 drops(vec2 uv, float n, float speed) {
	vec2 g = uv * vec2(n, n * 0.45);
	float col = floor(g.x);
	g.y += TIME * speed * (0.4 + hash(vec2(col, 1.0))) + hash(vec2(col, 7.0)) * 9.0;
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	f.x += (hash(id) - 0.5) * 0.6;
	float on = step(0.55, hash(id + 3.0));
	float d = smoothstep(0.17, 0.05, length(f * vec2(1.0, 0.45)));
	float trail = smoothstep(0.07, 0.0, abs(f.x)) * smoothstep(0.0, 0.5, -f.y + 0.1) * 0.25;
	return vec3(f * d * on, (d + trail) * on);
}

void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	vec3 a = drops(uv, 16.0, 0.10);
	vec3 b = drops(uv + 0.37, 27.0, 0.05);
	vec2 bend = (a.xy + b.xy) * 0.10;
	vec3 c = texture(sky, UV + bend).rgb;
	ALBEDO = c * 0.95 + vec3(0.55, 0.68, 0.85) * (a.z + b.z) * 0.16;
}
