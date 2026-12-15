shader_type spatial;
// Skin from the base textures, with jersey / shorts / shoes / socks painted from vertex masks.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D rough_tex : hint_roughness_r, filter_linear_mipmap;
uniform vec4 skin_tint : source_color = vec4(1.0);
uniform vec4 jersey_col : source_color = vec4(0.12, 0.31, 0.62, 1.0);
uniform vec4 trim_col : source_color = vec4(1.0, 0.48, 0.1, 1.0);
uniform vec4 shorts_col : source_color = vec4(0.12, 0.31, 0.62, 1.0);
uniform vec4 shoe_col : source_color = vec4(0.95, 0.95, 0.95, 1.0);
uniform vec4 sock_col : source_color = vec4(0.95, 0.95, 0.95, 1.0);

varying vec4 masks;

void vertex() {
	masks = COLOR;
}

void fragment() {
	vec3 tex = texture(albedo_tex, UV).rgb;
	vec3 skin = tex * skin_tint.rgb;
	float lum = dot(tex, vec3(0.3, 0.59, 0.11));
	float fold = 0.82 + 0.35 * lum;
	vec3 c = skin;
	c = mix(c, jersey_col.rgb * fold, masks.r);
	c = mix(c, shorts_col.rgb * fold, masks.g);
	c = mix(c, shoe_col.rgb * fold, masks.b);
	c = mix(c, sock_col.rgb * fold, masks.a);
	float cloth = clamp(masks.r + masks.g + masks.b + masks.a, 0.0, 1.0);
	ALBEDO = c;
	ROUGHNESS = mix(texture(rough_tex, UV).r, 0.85, cloth);
	NORMAL_MAP = mix(texture(normal_tex, UV).rgb, vec3(0.5, 0.5, 1.0), cloth * 0.85);
	SPECULAR = mix(0.5, 0.25, cloth);
}
