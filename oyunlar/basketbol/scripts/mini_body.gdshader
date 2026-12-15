shader_type spatial;
// Kenney skin atlas (measured): head 0..0.625 x 0..0.47; shirt 0..0.625 x 0.47..1
// (arms are the outer columns x<0.156 and x>0.469, torso back y<0.73, front y>0.73);
// shoes 0.625..0.82 x 0.12..0.51; legs 0.6..1 x 0.74..1 (thighs on top).
uniform sampler2D skin_tex : source_color, filter_nearest;
uniform vec3 jersey : source_color;
uniform vec3 trim : source_color;
uniform vec3 shorts : source_color;
uniform vec3 shoes : source_color;
uniform vec3 skin : source_color;
uniform vec3 hair : source_color;
const vec3 BASE_SKIN = vec3(0.96, 0.584, 0.455);

void fragment() {
	vec2 uv = UV;
	vec3 c = texture(skin_tex, uv).rgb;
	vec3 outc = c;
	float sk = distance(c, BASE_SKIN);
	if (uv.x < 0.625 && uv.y < 0.47) {
		if (sk < 0.2) { outc = skin * (c.r / BASE_SKIN.r); }
		else if (c.r < 0.45 && c.g < 0.2 && c.b < 0.15) { outc = hair * (0.6 + c.r); }
	} else if (uv.x < 0.625) {
		if (uv.x < 0.156 || uv.x > 0.469) {
			outc = skin;   // sleeveless jersey: bare arms
		} else {
			outc = jersey;
			float edge = min(uv.x - 0.156, 0.469 - uv.x);
			if (edge < 0.018) { outc = trim; }
		}
	} else if (uv.x > 0.6 && uv.y > 0.74) {
		if (uv.y < 0.875) { outc = shorts; if (uv.y > 0.86) { outc = trim; } }
		else if (uv.y > 0.975) { outc = vec3(0.95); }
		else { outc = skin; }
	} else if (uv.x > 0.625 && uv.x < 0.82 && uv.y > 0.12 && uv.y < 0.51) {
		float lum = dot(c, vec3(0.33));
		outc = lum > 0.8 ? vec3(0.96) : shoes * (0.6 + lum * 0.5);
	} else if (sk < 0.2) {
		outc = skin * (c.r / BASE_SKIN.r);
	}
	ALBEDO = outc;
	ROUGHNESS = 0.7;
}
