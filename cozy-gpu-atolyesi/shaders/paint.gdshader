shader_type spatial;
// Kapak ve fan boyası. Maske: kırmızı = kapak, yeşil = fan rengi.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic;
uniform sampler2D mask_tex : filter_linear_mipmap;
uniform sampler2D cover : filter_linear, repeat_disable; // üstten bakışla nereye boya sürüldü
uniform vec3 shell_base : source_color = vec3(0.914, 0.863, 0.765);
uniform vec3 fan_base : source_color = vec3(0.851, 0.475, 0.227);
uniform vec3 shell_old : source_color = vec3(0.914, 0.863, 0.765);
uniform vec3 shell_new : source_color = vec3(0.914, 0.863, 0.765);
uniform vec3 fan_color : source_color = vec3(0.851, 0.475, 0.227);
uniform int pattern = 0; // 0 düz, 1 delikli, 2 kalın (oluklu)
varying vec3 local;

float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.9, 78.2)), dot(i + vec2(1.0, 0.0), vec2(12.9, 78.2)), dot(i + vec2(0.0, 1.0), vec2(12.9, 78.2)), dot(i + 1.0, vec2(12.9, 78.2)))) * 4375.5);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

// Dokudaki aşınma ve gölge, yeni rengin üstünde de kalır.
float shade(vec3 tex, vec3 base) {
	vec3 w = vec3(0.2126, 0.7152, 0.0722);
	return min(dot(tex, w) / dot(base, w), 1.12);
}

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec3 tex = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	vec2 mask = texture(mask_tex, UV).rg;
	float c = texture(cover, local.xz / vec2(1.24, 0.60) + 0.5).r;
	float grain = n(local.xz * 46.0) * 0.6 + n(local.xz * 110.0) * 0.4;
	float wet = smoothstep(0.32, 0.58, c + (grain - 0.5) * 0.35 * (1.0 - step(0.995, c)));
	vec3 shell = shade(tex, shell_base) * mix(shell_old, shell_new, wet);
	vec3 fan = shade(tex, fan_base) * fan_color;
	// Kapağın ön ve arka yüzündeki delikler ya da oluklar.
	float side = step(0.285, abs(local.z)) * step(abs(local.x), 0.54) * step(0.02, local.y) * step(local.y, 0.092);
	if (pattern == 1) {
		vec2 cell = fract(vec2(local.x, local.y - 0.02) / 0.036) - 0.5;
		shell *= 1.0 - 0.82 * side * smoothstep(0.34, 0.26, length(cell));
	} else if (pattern == 2) {
		shell *= 1.0 - 0.42 * side * smoothstep(0.30, 0.42, abs(fract((local.y - 0.02) / 0.024) - 0.5));
	}
	ALBEDO = mix(mix(tex, shell, mask.r), fan, mask.g);
	AO = orm.r;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
}
