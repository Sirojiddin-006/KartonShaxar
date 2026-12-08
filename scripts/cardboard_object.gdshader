shader_type spatial;
// Cardboard skin for the weapon models: box projection in object space (the GLBs carry no UVs we
// rely on), so the fibres stay glued to the gun while it moves. One repeat = `repeat_metres`.

uniform vec4 tint : source_color = vec4(0.8, 0.6, 0.4, 1.0);
uniform sampler2D board_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform float repeat_metres = 0.45;
uniform float gain = 1.25;
uniform float roughness = 0.85;

varying vec3 local_position;
varying vec3 local_normal;

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 axis = abs(local_normal);
	vec2 plane = axis.y >= axis.x && axis.y >= axis.z ? local_position.xz
		: (axis.x >= axis.z ? local_position.zy : local_position.xy);
	vec3 detail = texture(board_albedo, plane / repeat_metres).rgb;
	ALBEDO = tint.rgb * detail * gain;
	ROUGHNESS = roughness;
}
