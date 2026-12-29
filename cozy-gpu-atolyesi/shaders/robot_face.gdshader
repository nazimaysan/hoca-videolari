shader_type spatial;
render_mode unshaded;
// Robotun ekranı: göz kırpar, bakar, konuşurken ağzı oynar.
uniform float awake = 1.0;
uniform float happy = 0.0;
uniform float talk = 0.0;
uniform vec3 ink : source_color = vec3(1.0, 0.80, 0.52);

float oval(vec2 p, vec2 r) {
	return smoothstep(1.12, 0.92, length(p / r));
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.6, 1.0);
	float beat = fract(TIME * 0.23);
	float blink = 1.0 - smoothstep(0.02, 0.0, abs(beat - 0.5) - 0.012) * 0.92;
	vec2 look = vec2(sin(TIME * 0.6) * 0.035, sin(TIME * 0.43) * 0.02);
	vec2 e = vec2(abs(p.x - look.x) - 0.33, p.y + 0.09 - look.y);
	float open_eye = oval(e, vec2(0.105, 0.16 * mix(0.10, blink, awake)));
	float smile_eye = smoothstep(0.035, 0.02, abs(length(e - vec2(0.0, 0.06)) - 0.12)) * step(e.y, 0.03);
	float face = mix(open_eye, smile_eye, step(0.5, happy) * awake);
	vec2 m = p - vec2(look.x, 0.15);
	float smile = smoothstep(0.03, 0.017, abs(length(m) - 0.11)) * step(0.04, m.y);
	float mouth = oval(m - vec2(0.0, 0.10), vec2(0.075, 0.03 + 0.06 * abs(sin(TIME * 13.0))));
	face = max(face, mix(smile, mouth, talk) * awake);
	ALBEDO = mix(vec3(0.035, 0.032, 0.036), ink * mix(0.35, 1.0, awake), face);
}
