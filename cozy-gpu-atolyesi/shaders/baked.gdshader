shader_type spatial;
// Işık Blender'da dokuya işlendi; telefonda hesap yapılmaz. Doku yarı parlaklıkta kayıtlı.
render_mode unshaded, cull_back;
uniform sampler2D lit : source_color, filter_linear_mipmap_anisotropic;
uniform float gain : hint_range(0.0, 4.0) = 2.0;
uniform vec3 tint : source_color = vec3(1.0);

void fragment() {
	ALBEDO = texture(lit, UV).rgb * gain * tint;
}
